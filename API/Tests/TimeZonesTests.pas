unit TimeZonesTests;

// Against the zones of the Windows that runs the tests.

interface

uses
  DUnitX.TestFramework, TimeZones;

type
  [TestFixture]
  TTimeZonesTests = class
  private
    FZones: ITimeZones;
    function Local(const AZone: string; AYear, AMonth, ADay, AHour, AMinute: Word): string;
    function Zone(const AName: string): ITimeZone;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ToLocal_NorthernZone_FollowsDaylightSaving;
    [Test]
    procedure ToLocal_SouthernZone_FollowsDaylightSaving;
    [Test]
    procedure ToLocal_EachYear_HasTheRulesItHadThen;
    [Test]
    procedure ToLocal_HalfHourZone_UnderBothSpellings;
    [Test]
    procedure ToLocal_Utc_IsUnchanged;
    [Test]
    [TestCase('Unknown', 'Mars/Phobos')]
    [TestCase('OtherCase', 'america/sao_paulo')]
    [TestCase('WindowsName', 'E. South America Standard Time')]
    [TestCase('NotGeographic', 'Etc/GMT+3')]
    [TestCase('Empty', '')]
    [TestCase('UtcOtherCase', 'utc')]
    procedure TryFind_NameNotListed_Fails(const AName: string);
    [Test]
    [TestCase('Utc', 'UTC|2026-12-01|2026-12-01 00:00', '|')]
    [TestCase('BehindUtc', 'America/Sao_Paulo|2026-12-01|2026-12-01 03:00', '|')]
    [TestCase('AheadOfUtc', 'Asia/Kolkata|2026-12-01|2026-11-30 18:30', '|')]
    [TestCase('FirstAcceptedDay', 'Asia/Kolkata|2000-01-01|1999-12-31 18:30', '|')]
    [TestCase('DayAfterTheLast', 'America/Sao_Paulo|2100-01-01|2100-01-01 03:00', '|')]
    [TestCase('MidnightSkipped', 'Africa/Cairo|2026-04-24|2026-04-23 22:00', '|')]
    [TestCase('MidnightTwice', 'America/Havana|2026-11-01|2026-11-01 04:00', '|')]
    procedure StartOfDay_IsTheFirstInstantOfTheDay(const AName, ADay, AExpectedUtc: string);
    [Test]
    [TestCase('MidnightSkipped', 'Africa/Cairo|2026-04-24|2026-04-24 01:00', '|')]
    [TestCase('MidnightTwice', 'America/Havana|2026-11-01|2026-11-01 00:00', '|')]
    procedure StartOfDay_WhereTheClocksChange_HasNothingOfTheDayBefore(const AName, ADay, AExpectedLocal: string);
    [Test]
    procedure StartOfDay_AroundAClockChange_GivesDaysOf23And25Hours;
    [Test]
    procedure WindowsZoneRules_AreThoseThatWindowsEnumerates;
    [Test]
    procedure WindowsZoneRules_UnknownZone_AreNotFound;
    [Test]
    procedure List_IsSortedByNameWithoutRepeats;
    [Test]
    procedure List_HasTheGeographicZonesAndUtcWithTheirOffsets;
    [Test]
    procedure List_EveryName_CanBeFound;
    [Test]
    [TestCase('Zero', '0,+00:00')]
    [TestCase('West', '-180,-03:00')]
    [TestCase('WestHalf', '-210,-03:30')]
    [TestCase('East', '345,+05:45')]
    procedure FormatUtcOffset_HasSignHoursAndMinutes(AMinutes: Integer; const AExpected: string);
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.DateUtils, System.StrUtils;

function EnumDynamicTimeZoneInformation(AIndex: DWORD; out AZone: TDynamicTimeZoneInformation): DWORD; stdcall;
  external advapi32 name 'EnumDynamicTimeZoneInformation';

procedure TTimeZonesTests.Setup;
begin
  FZones := TWindowsTimeZones.Create;
end;

procedure TTimeZonesTests.TearDown;
begin
  FZones := nil;
end;

function TTimeZonesTests.Local(const AZone: string; AYear, AMonth, ADay, AHour, AMinute: Word): string;
var
  LZone: ITimeZone;
begin
  Assert.IsTrue(FZones.TryFind(AZone, LZone), AZone);
  Result := FormatDateTime('yyyy-mm-dd hh:nn', LZone.ToLocal(EncodeDateTime(AYear, AMonth, ADay, AHour, AMinute, 0, 0)));
end;

function TTimeZonesTests.Zone(const AName: string): ITimeZone;
begin
  Assert.IsTrue(FZones.TryFind(AName, Result), AName);
end;

procedure TTimeZonesTests.StartOfDay_IsTheFirstInstantOfTheDay(const AName, ADay, AExpectedUtc: string);
var
  LStart: TDateTime;
begin
  LStart := Zone(AName).StartOfDay(ISO8601ToDate(ADay));

  Assert.AreEqual(AExpectedUtc, FormatDateTime('yyyy-mm-dd hh:nn', LStart));
end;

procedure TTimeZonesTests.StartOfDay_WhereTheClocksChange_HasNothingOfTheDayBefore(const AName, ADay,
  AExpectedLocal: string);
var
  LZone: ITimeZone;
  LDay, LStart: TDateTime;
begin
  LZone := Zone(AName);
  LDay := ISO8601ToDate(ADay);

  LStart := LZone.StartOfDay(LDay);

  Assert.AreEqual(AExpectedLocal, FormatDateTime('yyyy-mm-dd hh:nn', LZone.ToLocal(LStart)));
  Assert.IsTrue(LZone.ToLocal(IncMilliSecond(LStart, -1)) < LDay);
end;

procedure TTimeZonesTests.StartOfDay_AroundAClockChange_GivesDaysOf23And25Hours;
var
  LZone: ITimeZone;

  function HoursOfDay(AMonth, ADay: Word): Int64;
  begin
    Result := Round((LZone.StartOfDay(EncodeDate(2026, AMonth, ADay) + 1) -
      LZone.StartOfDay(EncodeDate(2026, AMonth, ADay))) * HoursPerDay);
  end;

begin
  LZone := Zone('America/New_York');

  Assert.AreEqual<Int64>(23, HoursOfDay(3, 8));
  Assert.AreEqual<Int64>(25, HoursOfDay(11, 1));
end;

// The rules of one zone are read straight from the registry: they must be the ones Windows itself would give.
procedure TTimeZonesTests.WindowsZoneRules_AreThoseThatWindowsEnumerates;
var
  LExpected, LActual: TDynamicTimeZoneInformation;
  LName: string;
  LIndex: DWORD;
begin
  LIndex := 0;
  while EnumDynamicTimeZoneInformation(LIndex, LExpected) = ERROR_SUCCESS do
  begin
    LName := PWideChar(@LExpected.TimeZoneKeyName);
    Assert.IsTrue(TryReadWindowsZoneRules(LName, LActual), LName);
    Assert.AreEqual(LName, string(PWideChar(@LActual.TimeZoneKeyName)));
    Assert.AreEqual(LExpected.Bias, LActual.Bias, LName);
    Assert.AreEqual(LExpected.StandardBias, LActual.StandardBias, LName);
    Assert.AreEqual(LExpected.DaylightBias, LActual.DaylightBias, LName);
    Assert.IsTrue(CompareMem(@LExpected.StandardDate, @LActual.StandardDate, SizeOf(TSystemTime)), LName);
    Assert.IsTrue(CompareMem(@LExpected.DaylightDate, @LActual.DaylightDate, SizeOf(TSystemTime)), LName);
    Assert.AreEqual(LExpected.DynamicDaylightTimeDisabled, LActual.DynamicDaylightTimeDisabled, LName);
    Inc(LIndex);
  end;
  Assert.IsTrue(LIndex > 100);
end;

procedure TTimeZonesTests.WindowsZoneRules_UnknownZone_AreNotFound;
var
  LRules: TDynamicTimeZoneInformation;
begin
  Assert.IsFalse(TryReadWindowsZoneRules('No Such Standard Time', LRules));
  Assert.IsFalse(TryReadWindowsZoneRules('', LRules));
end;

procedure TTimeZonesTests.ToLocal_NorthernZone_FollowsDaylightSaving;
begin
  Assert.AreEqual('2026-03-08 01:59', Local('America/New_York', 2026, 3, 8, 6, 59));
  Assert.AreEqual('2026-03-08 03:00', Local('America/New_York', 2026, 3, 8, 7, 0));
end;

procedure TTimeZonesTests.ToLocal_SouthernZone_FollowsDaylightSaving;
begin
  Assert.AreEqual('2026-04-05 02:59', Local('Australia/Sydney', 2026, 4, 4, 15, 59));
  Assert.AreEqual('2026-04-05 02:00', Local('Australia/Sydney', 2026, 4, 4, 16, 0));
end;

// Brazil had daylight saving until 2019.
procedure TTimeZonesTests.ToLocal_EachYear_HasTheRulesItHadThen;
begin
  Assert.AreEqual('2018-01-10 10:00', Local('America/Sao_Paulo', 2018, 1, 10, 12, 0));
  Assert.AreEqual('2026-01-10 09:00', Local('America/Sao_Paulo', 2026, 1, 10, 12, 0));
end;

procedure TTimeZonesTests.ToLocal_HalfHourZone_UnderBothSpellings;
begin
  Assert.AreEqual('2026-06-01 05:30', Local('Asia/Kolkata', 2026, 6, 1, 0, 0));
  Assert.AreEqual('2026-06-01 05:30', Local('Asia/Calcutta', 2026, 6, 1, 0, 0));
end;

procedure TTimeZonesTests.ToLocal_Utc_IsUnchanged;
begin
  Assert.AreEqual('2026-03-08 07:00', Local('UTC', 2026, 3, 8, 7, 0));
end;

procedure TTimeZonesTests.TryFind_NameNotListed_Fails(const AName: string);
var
  LZone: ITimeZone;
begin
  Assert.IsFalse(FZones.TryFind(AName, LZone));
end;

procedure TTimeZonesTests.List_IsSortedByNameWithoutRepeats;
var
  LList: TArray<TTimeZoneOffset>;
  I: Integer;
begin
  LList := FZones.List(EncodeDate(2026, 12, 28));

  for I := 1 to High(LList) do
    Assert.IsTrue(CompareStr(LList[I - 1].Name, LList[I].Name) < 0, LList[I].Name);
end;

procedure TTimeZonesTests.List_HasTheGeographicZonesAndUtcWithTheirOffsets;
var
  LList: TArray<TTimeZoneOffset>;
  LZone: TTimeZoneOffset;
  LFound: Integer;
begin
  LList := FZones.List(EncodeDate(2026, 12, 28));

  Assert.IsTrue(Length(LList) > 400, Length(LList).ToString);
  LFound := 0;
  for LZone in LList do
  begin
    Assert.IsTrue((LZone.Name = 'UTC') or (Pos('/', LZone.Name) > 0) and not StartsText('Etc/', LZone.Name),
      LZone.Name);
    if LZone.Name = 'UTC' then
      Assert.AreEqual(0, LZone.OffsetMinutes)
    else if LZone.Name = 'America/Sao_Paulo' then
      Assert.AreEqual(-180, LZone.OffsetMinutes)
    else if LZone.Name = 'Asia/Kolkata' then
      Assert.AreEqual(330, LZone.OffsetMinutes)
    else
      Continue;
    Inc(LFound);
  end;
  Assert.AreEqual(3, LFound);
end;

procedure TTimeZonesTests.List_EveryName_CanBeFound;
var
  LEntry: TTimeZoneOffset;
  LZone: ITimeZone;
begin
  for LEntry in FZones.List(EncodeDate(2026, 12, 28)) do
    Assert.IsTrue(FZones.TryFind(LEntry.Name, LZone), LEntry.Name);
end;

procedure TTimeZonesTests.FormatUtcOffset_HasSignHoursAndMinutes(AMinutes: Integer; const AExpected: string);
begin
  Assert.AreEqual(AExpected, FormatUtcOffset(AMinutes));
end;

initialization
  TDUnitX.RegisterTestFixture(TTimeZonesTests);

end.
