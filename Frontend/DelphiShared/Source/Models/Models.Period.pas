/// <summary> The period filter: the date it looks at and its first and last day, each optional
/// (contract 4.1.1). </summary>
unit Models.Period;

interface

const
  /// <summary> A day that was not filled in. </summary>
  NoDate = 0;
  /// <summary> Below this year a date is still being typed. </summary>
  FirstCompleteYear = 1000;

type
  TDateField = (dfCreated, dfFinished);
  TPeriodEnd = (peFrom, peTo);
  TPeriodEnds = set of TPeriodEnd;

  /// <summary> The default value is no period, by Created. </summary>
  TPeriod = record
    DateField: TDateField;
    Days: array[TPeriodEnd] of TDate;
    function HasDate: Boolean;
    /// <summary> A year below 1000: the day is still being typed. </summary>
    function IsHalfTyped: Boolean;
    /// <summary> A day still being typed is left empty. </summary>
    function WithoutHalfTypedDays: TPeriod;
    /// <summary> What another screen can take: a day half typed or impossible is left empty,
    /// as its fields cannot show it. </summary>
    function WithoutUnshowableDays: TPeriod;
    /// <summary> Can be applied: nothing half typed and nothing wrong. </summary>
    function IsValid: Boolean;
    /// <summary> The days out of range, or both when they are in the wrong order; none while
    /// one is half typed. </summary>
    function InvalidEnds: TPeriodEnds;
    function OutOfRangeEnds: TPeriodEnds;
    /// <summary> Without a day, the date it would look at makes no difference. </summary>
    function SameAs(const Other: TPeriod): Boolean;
    /// <summary> Each starting with "&amp;"; empty without a day. </summary>
    function QueryParameters: string;
  private
    function IsReversed: Boolean;
  end;

/// <summary> What a field gives for a date still being typed: its year is not whole, so a
/// period with it is not applied and nothing is said. </summary>
function HalfTypedDay: TDate;
/// <summary> What a field gives for a date like 31/02: outside every period, so it is said to
/// be wrong instead of being exchanged for another date. </summary>
function ImpossibleDay: TDate;
/// <summary> False for NoDate and for the two days above, which no calendar can show.
/// </summary>
function IsCalendarDay(Value: TDate): Boolean;
/// <summary> The limits of the days, for the calendars of the screens. </summary>
function FirstPeriodDay: TDate;
function LastPeriodDay: TDate;

implementation

uses
  System.SysUtils, System.DateUtils;

const
  FirstPeriodYear = 2000;
  LastPeriodYear = 2099;

function HalfTypedDay: TDate;
begin
  Result := EncodeDate(1, MonthJanuary, 1);
end;

function ImpossibleDay: TDate;
begin
  Result := EncodeDate(FirstCompleteYear, MonthJanuary, 1);
end;

function IsCalendarDay(Value: TDate): Boolean;
begin
  Result := (Value <> NoDate) and (Value <> HalfTypedDay) and (Value <> ImpossibleDay);
end;

function FirstPeriodDay: TDate;
begin
  Result := EncodeDate(FirstPeriodYear, MonthJanuary, 1);
end;

function LastPeriodDay: TDate;
begin
  Result := EncodeDate(LastPeriodYear, MonthDecember, 31);
end;

// Whatever the locale and the calendar of the machine.
function IsoDay(Day: TDate): string;
var
  Year, Month, DayOfMonth: Word;
begin
  DecodeDate(Day, Year, Month, DayOfMonth);
  Result := Format('%.4d-%.2d-%.2d', [Year, Month, DayOfMonth]);
end;

function TPeriod.HasDate: Boolean;
begin
  Result := (Days[peFrom] <> NoDate) or (Days[peTo] <> NoDate);
end;

function IsBeingTyped(Day: TDate): Boolean;
begin
  Result := (Day <> NoDate) and (YearOf(Day) < FirstCompleteYear);
end;

function TPeriod.IsHalfTyped: Boolean;
var
  Day: TDate;
begin
  Result := False;
  for Day in Days do
    Result := Result or IsBeingTyped(Day);
end;

function TPeriod.WithoutHalfTypedDays: TPeriod;
var
  PeriodEnd: TPeriodEnd;
begin
  Result := Self;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    if IsBeingTyped(Result.Days[PeriodEnd]) then
      Result.Days[PeriodEnd] := NoDate;
end;

function TPeriod.WithoutUnshowableDays: TPeriod;
var
  PeriodEnd: TPeriodEnd;
begin
  Result := WithoutHalfTypedDays;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    if Result.Days[PeriodEnd] = ImpossibleDay then
      Result.Days[PeriodEnd] := NoDate;
end;

function TPeriod.OutOfRangeEnds: TPeriodEnds;
var
  PeriodEnd: TPeriodEnd;
begin
  Result := [];
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    if (Days[PeriodEnd] <> NoDate) and
      ((Days[PeriodEnd] < FirstPeriodDay) or (Days[PeriodEnd] >= LastPeriodDay + 1)) then
      Include(Result, PeriodEnd);
end;

function TPeriod.IsReversed: Boolean;
begin
  Result := (Days[peFrom] <> NoDate) and (Days[peTo] <> NoDate) and
    (Days[peFrom] > Days[peTo]);
end;

function TPeriod.InvalidEnds: TPeriodEnds;
begin
  if IsHalfTyped then
    Exit([]);
  Result := OutOfRangeEnds;
  if (Result = []) and IsReversed then
    Result := [peFrom, peTo];
end;

function TPeriod.IsValid: Boolean;
begin
  Result := not IsHalfTyped and (InvalidEnds = []);
end;

function TPeriod.SameAs(const Other: TPeriod): Boolean;
begin
  if not HasDate then
    Exit(not Other.HasDate);
  Result := (DateField = Other.DateField) and (Days[peFrom] = Other.Days[peFrom]) and
    (Days[peTo] = Other.Days[peTo]);
end;

function TPeriod.QueryParameters: string;
const
  FieldValues: array[TDateField] of string = ('created', 'finished');
  DayNames: array[TPeriodEnd] of string = ('dateFrom', 'dateTo');
var
  PeriodEnd: TPeriodEnd;
begin
  if not HasDate then
    Exit('');
  Result := '&dateField=' + FieldValues[DateField];
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    if Days[PeriodEnd] <> NoDate then
      Result := Result + '&' + DayNames[PeriodEnd] + '=' + IsoDay(Days[PeriodEnd]);
end;

end.
