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
  System.SysUtils, System.DateUtils, System.StrUtils;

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
