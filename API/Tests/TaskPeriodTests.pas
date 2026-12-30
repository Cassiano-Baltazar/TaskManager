unit TaskPeriodTests;

// The period filter of the list and of the report (contract sections 4.1.1 and 5).

interface

uses
  System.SysUtils, DUnitX.TestFramework, TaskEntity, ApiErrors, TimeZones;

type
  [TestFixture]
  TTaskPeriodTests = class
  private
    FZones: ITimeZones;
    FParams: TTaskListParams;
    function Read: TTaskQuery;
    function Errors: TArray<TFieldError>;
    procedure CheckOnlyError(const AField, AMessage: string);
    function DateText(ADate: TDateTime): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoParameters_HaveNoPeriodAndLookNoZoneUp;
    [Test]
    procedure DateFieldWithoutDays_IsNoPeriod;
    [Test]
    procedure BothDays_AreBoundedByTheStartOfTheFirstAndOfTheDayAfterTheLast;
    [Test]
    procedure NoZone_CutsTheDaysInUtc;
    [Test]
    procedure OnlyTheFirstDay_IsOpenAtTheEnd;
    [Test]
    procedure OnlyTheLastDay_IsOpenAtTheStart;
    [Test]
    procedure SameDay_IsOneWholeDay;
    [Test]
    procedure FirstAndLastAcceptedDays_AreRead;
    [Test]
    [TestCase('NoSuchDay', '2026-02-30')]
    [TestCase('NoLeapDay', '2026-02-29')]
    [TestCase('Month13', '2026-13-01')]
    [TestCase('DayZero', '2026-01-00')]
    [TestCase('BeforeTheFirst', '1999-12-31')]
    [TestCase('AfterTheLast', '2100-01-01')]
    [TestCase('HalfTypedYear', '0002-12-01')]
    [TestCase('HalfTyped', '2026-12')]
    [TestCase('ShortDay', '2026-12-1')]
    [TestCase('DayFirst', '01-12-2026')]
    [TestCase('Slashes', '2026/12/01')]
    [TestCase('SecondSeparator', '2026-12x01')]
    [TestCase('WithTime', '2026-12-01T00:00:00Z')]
    [TestCase('Space', ' 2026-12-01')]
    [TestCase('Sign', '+026-12-01')]
    [TestCase('Hexadecimal', '2026-$1-01')]
    [TestCase('Text', 'yesterday')]
    procedure OtherText_IsRefusedAsEitherDay(const AText: string);
    [Test]
    [TestCase('Unknown', 'updated')]
    [TestCase('OtherCase', 'Created')]
    procedure OtherDateField_IsRefusedAlsoWithoutDays(const AText: string);
    [Test]
    procedure LastDayBeforeTheFirst_IsRefused;
    [Test]
    procedure InvalidLastDay_IsNotAlsoBeforeTheFirst;
    [Test]
    procedure UnknownZone_IsRefusedWithAndWithoutDays;
    [Test]
    procedure SeveralInvalid_AreAllReported;
    [Test]
    procedure ReadTimeZone_NotSent_IsUtc;
    [Test]
    procedure ReadTimeZone_Unknown_IsAFieldError;
  end;

implementation

uses
  TaskRules, Fakes;

const
  BRAZIL = 'America/Sao_Paulo';
  FIELD_MESSAGE = 'Date field must be created or finished.';
  FIRST_MESSAGE = 'Start date must be a valid date from 2000-01-01 to 2099-12-31.';
  LAST_MESSAGE = 'End date must be a valid date from 2000-01-01 to 2099-12-31.';
  ORDER_MESSAGE = 'End date must not be before the start date.';

procedure TTaskPeriodTests.Setup;
begin
  FZones := TFakeTimeZones.Create;
  FParams := Default(TTaskListParams);
end;

procedure TTaskPeriodTests.TearDown;
begin
  FZones := nil;
end;

function TTaskPeriodTests.Read: TTaskQuery;
begin
  Result := ReadTaskQuery(FParams, FZones);
end;

function TTaskPeriodTests.Errors: TArray<TFieldError>;
begin
  Result := nil;
  try
    Read;
  except
    on E: EValidationError do
      Result := E.FieldErrors;
  end;
end;

procedure TTaskPeriodTests.CheckOnlyError(const AField, AMessage: string);
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := Errors;
  Assert.AreEqual<Integer>(1, Length(LErrors), AField);
  Assert.AreEqual(AField, LErrors[0].Field);
  Assert.AreEqual(AMessage, LErrors[0].Message);
end;

function TTaskPeriodTests.DateText(ADate: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', ADate);
end;

procedure TTaskPeriodTests.NoParameters_HaveNoPeriodAndLookNoZoneUp;
var
  LQuery: TTaskQuery;
  LZones: TFakeTimeZones;
begin
  LZones := TFakeTimeZones.Create;
  FZones := LZones;

  LQuery := Read;

  Assert.IsFalse(LQuery.Period.HasFirstDay or LQuery.Period.HasLastDay);
  Assert.AreEqual(0, LZones.Lookups);
end;

procedure TTaskPeriodTests.DateFieldWithoutDays_IsNoPeriod;
var
  LQuery: TTaskQuery;
begin
  FParams.DateField := 'finished';
  FParams.TimeZone := BRAZIL;

  LQuery := Read;

  Assert.IsFalse(LQuery.Period.HasFirstDay or LQuery.Period.HasLastDay);
end;

procedure TTaskPeriodTests.BothDays_AreBoundedByTheStartOfTheFirstAndOfTheDayAfterTheLast;
var
  LQuery: TTaskQuery;
begin
  FParams.DateField := 'finished';
  FParams.DateFrom := '2026-12-01';
  FParams.DateTo := '2026-12-31';
  FParams.TimeZone := BRAZIL;

  LQuery := Read;

  Assert.AreEqual<TTaskDateField>(dfFinished, LQuery.Period.Field);
  Assert.AreEqual('2026-12-01 00:00:00.000', DateText(LQuery.Period.FirstDay));
  Assert.AreEqual('2026-12-31 00:00:00.000', DateText(LQuery.Period.LastDay));
  Assert.AreEqual('2026-12-01 03:00:00.000', DateText(LQuery.Period.FromUtc));
  Assert.AreEqual('2027-01-01 03:00:00.000', DateText(LQuery.Period.BeforeUtc));
end;

procedure TTaskPeriodTests.NoZone_CutsTheDaysInUtc;
var
  LQuery: TTaskQuery;
begin
  FParams.DateFrom := '2026-12-01';
  FParams.DateTo := '2026-12-31';

  LQuery := Read;

  Assert.AreEqual<TTaskDateField>(dfCreated, LQuery.Period.Field);
  Assert.AreEqual('2026-12-01 00:00:00.000', DateText(LQuery.Period.FromUtc));
  Assert.AreEqual('2027-01-01 00:00:00.000', DateText(LQuery.Period.BeforeUtc));
end;

procedure TTaskPeriodTests.OnlyTheFirstDay_IsOpenAtTheEnd;
var
  LQuery: TTaskQuery;
begin
  FParams.DateFrom := '2026-12-01';

  LQuery := Read;

  Assert.IsTrue(LQuery.Period.HasFirstDay);
  Assert.IsFalse(LQuery.Period.HasLastDay);
end;

procedure TTaskPeriodTests.OnlyTheLastDay_IsOpenAtTheStart;
var
  LQuery: TTaskQuery;
begin
  FParams.DateTo := '2026-12-31';

  LQuery := Read;

  Assert.IsFalse(LQuery.Period.HasFirstDay);
  Assert.IsTrue(LQuery.Period.HasLastDay);
  Assert.AreEqual('2027-01-01 00:00:00.000', DateText(LQuery.Period.BeforeUtc));
end;

procedure TTaskPeriodTests.SameDay_IsOneWholeDay;
var
  LQuery: TTaskQuery;
begin
  FParams.DateFrom := '2028-02-29';
  FParams.DateTo := '2028-02-29';

  LQuery := Read;

  Assert.AreEqual('2028-02-29 00:00:00.000', DateText(LQuery.Period.FromUtc));
  Assert.AreEqual('2028-03-01 00:00:00.000', DateText(LQuery.Period.BeforeUtc));
end;

procedure TTaskPeriodTests.FirstAndLastAcceptedDays_AreRead;
var
  LQuery: TTaskQuery;
begin
  FParams.DateFrom := '2000-01-01';
  FParams.DateTo := '2099-12-31';

  LQuery := Read;

  Assert.AreEqual('2000-01-01 00:00:00.000', DateText(LQuery.Period.FromUtc));
  Assert.AreEqual('2100-01-01 00:00:00.000', DateText(LQuery.Period.BeforeUtc));
end;

procedure TTaskPeriodTests.OtherText_IsRefusedAsEitherDay(const AText: string);
begin
  FParams.DateFrom := AText;
  CheckOnlyError('dateFrom', FIRST_MESSAGE);

  FParams.DateFrom := '';
  FParams.DateTo := AText;
  CheckOnlyError('dateTo', LAST_MESSAGE);
end;

procedure TTaskPeriodTests.OtherDateField_IsRefusedAlsoWithoutDays(const AText: string);
begin
  FParams.DateField := AText;
  CheckOnlyError('dateField', FIELD_MESSAGE);
end;

procedure TTaskPeriodTests.LastDayBeforeTheFirst_IsRefused;
begin
  FParams.DateFrom := '2026-12-02';
  FParams.DateTo := '2026-12-01';
  CheckOnlyError('dateTo', ORDER_MESSAGE);
end;

procedure TTaskPeriodTests.InvalidLastDay_IsNotAlsoBeforeTheFirst;
begin
  FParams.DateFrom := '2026-12-01';
  FParams.DateTo := '2026-02-30';
  CheckOnlyError('dateTo', LAST_MESSAGE);
end;

procedure TTaskPeriodTests.UnknownZone_IsRefusedWithAndWithoutDays;
begin
  FParams.TimeZone := 'Mars/Phobos';
  CheckOnlyError('timeZone', 'Time zone is not known.');

  FParams.DateFrom := '2026-12-01';
  CheckOnlyError('timeZone', 'Time zone is not known.');
end;

procedure TTaskPeriodTests.SeveralInvalid_AreAllReported;
var
  LErrors: TArray<TFieldError>;
  LFields: string;
  LError: TFieldError;
begin
  FParams.Status := '9';
  FParams.DateField := 'x';
  FParams.DateFrom := '2026-02-30';
  FParams.DateTo := 'x';
  FParams.SortBy := 'x';
  FParams.PageSize := '0';
  FParams.TimeZone := 'Mars/Phobos';

  LErrors := Errors;

  LFields := '';
  for LError in LErrors do
    LFields := LFields + LError.Field + ' ';
  Assert.AreEqual('status dateField dateFrom dateTo sortBy pageSize timeZone ', LFields);
end;

procedure TTaskPeriodTests.ReadTimeZone_NotSent_IsUtc;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;

  Assert.AreEqual('UTC', ReadTimeZone('', FZones, LErrors).Name);
  Assert.AreEqual<Integer>(0, Length(LErrors));
end;

procedure TTaskPeriodTests.ReadTimeZone_Unknown_IsAFieldError;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;

  ReadTimeZone('Mars/Phobos', FZones, LErrors);

  Assert.AreEqual<Integer>(1, Length(LErrors));
  Assert.AreEqual('timeZone', LErrors[0].Field);
  Assert.AreEqual('Time zone is not known.', LErrors[0].Message);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskPeriodTests);

end.
