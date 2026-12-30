/// <summary> A date typed part by part, in the order of the short date format of the machine.
/// It holds only what was typed, so no other date fills the parts that are missing. </summary>
unit UI.DateTyping;

interface

type
  TDateSegment = (dsDay, dsMonth, dsYear);
  TTypedParts = array[TDateSegment] of string;

  TDateTyping = class
  private
    FOrder: array[0..2] of TDateSegment;
    FSeparators: array[0..1] of string;
    // A year picked or stepped is kept whole, also where the format shows two digits of it.
    FTyped: TTypedParts;
    FIsPadded: array[TDateSegment] of Boolean;
    FYearDigits: Integer;
    FCurrent: Integer;
    // The next digit joins the current part; otherwise it starts it again.
    FIsOpen: Boolean;
    // A full part moved to the next one, so a separator typed now is already obeyed.
    FHasAdvanced: Boolean;
    function ReadFormat(const ShortDateFormat: string; DateSeparator: Char): Boolean;
    procedure SetPart(Index: Integer; Value: TDateSegment; RunLength: Integer);
    function Segment: TDateSegment;
    function MaxDigits(Value: TDateSegment): Integer;
    function IsFull(Value: TDateSegment): Boolean;
    function SegmentText(Index: Integer): string;
    function NumberOf(Value: TDateSegment): Integer;
    function IsFilled(Value: TDateSegment): Boolean;
    function FullYear(Today: TDate): Integer;
    function DaysInTypedMonth(Today: TDate): Integer;
    function Stepped(Offset: Integer; Today: TDate): Integer;
    procedure Advance;
    procedure KeepDayInMonth(Today: TDate);
  public
    constructor Create(const ShortDateFormat: string; DateSeparator: Char);
    procedure TypeDigit(Digit: Char);
    procedure TypeSeparator;
    /// <summary> Ends the part being typed, as it is. </summary>
    procedure Commit;
    procedure Move(Offset: Integer);
    procedure GoToStart;
    procedure GoToEnd;
    procedure GoToChar(CharIndex: Integer);
    /// <summary> Up and down arrows. An empty part takes the one of today. </summary>
    procedure Step(Offset: Integer; Today: TDate);
    procedure SetDate(Value: TDate);
    /// <summary> Takes a date written exactly as this one writes it; anything else changes
    /// nothing and answers false. </summary>
    function TryPaste(const Value: string; Today: TDate): Boolean;
    procedure Clear;
    function IsEmpty: Boolean;
    /// <summary> NoDate when empty; see Models.Period for a date half typed or impossible.
    /// </summary>
    function Day(Today: TDate): TDate;
    function Text: string;
    function SelectionStart: Integer;
    function SelectionLength: Integer;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, System.Math, System.Character, Models.Period;

const
  SegmentCount = 3;
  // A first digit above these cannot be followed by another one.
  LargestFirstDigit: array[dsDay..dsMonth] of Integer = (3, 1);
  MaskChar = '_';
  ShortYearDigits = 2;
  LongYearDigits = 4;
  YearsPerCentury = 100;
  LargestYear = 9999;
  LongestMonth = 31;
  // Any leap year: February has 29 days while the year is not known.
  SomeLeapYear = 2000;
  FallbackFormat = 'dd/MM/yyyy';

constructor TDateTyping.Create(const ShortDateFormat: string; DateSeparator: Char);
begin
  inherited Create;
  if not ReadFormat(ShortDateFormat, DateSeparator) then
    ReadFormat(FallbackFormat, DateSeparator);
end;

// What starts here: a run of one letter, or a quoted word with its quotes.
function TokenLength(const Format: string; Index: Integer): Integer;
var
  First: Char;
  IsQuote: Boolean;
begin
  First := Format[Index].ToLower;
  IsQuote := CharInSet(First, ['''', '"']);
  Result := 1;
  while (Index + Result <= Format.Length) and
    ((Format[Index + Result].ToLower = First) <> IsQuote) do
    Inc(Result);
  if IsQuote then
    Inc(Result);
end;

// A day of one or two letters, a month or a year; more letters of the day name the week day.
function IsDatePart(const Token: string): Boolean;
begin
  Result := CharInSet(Token[1], ['m', 'M', 'y', 'Y']) or
    (CharInSet(Token[1], ['d', 'D']) and (Token.Length <= 2));
end;

function PartOf(Letter: Char): TDateSegment;
begin
  case Letter.ToLower of
    'd': Result := dsDay;
    'm': Result := dsMonth;
  else
    Result := dsYear;
  end;
end;

// What a token writes between the parts: names of week days and quoted words are passed over.
function LiteralText(const Token: string; DateSeparator: Char): string;
begin
  if Token[1] = '/' then
    Result := StringOfChar(DateSeparator, Token.Length)
  else if CharInSet(Token[1], ['d', 'D', '''', '"']) then
    Result := ''
  else
    Result := Token;
end;

// False for a format without one day, one month and one year.
function TDateTyping.ReadFormat(const ShortDateFormat: string; DateSeparator: Char): Boolean;
var
  Index, Found: Integer;
  Token, Literal: string;
  Seen: set of TDateSegment;
begin
  Found := 0;
  Seen := [];
  Literal := '';
  Index := 1;
  while Index <= ShortDateFormat.Length do
  begin
    Token := ShortDateFormat.Substring(Index - 1, TokenLength(ShortDateFormat, Index));
    Inc(Index, Token.Length);
    if not IsDatePart(Token) then
    begin
      Literal := Literal + LiteralText(Token, DateSeparator);
      Continue;
    end;
    if (PartOf(Token[1]) in Seen) or (Found = SegmentCount) then
      Exit(False);
    if Found > 0 then
      FSeparators[Found - 1] := Literal;
    Literal := '';
    Include(Seen, PartOf(Token[1]));
    SetPart(Found, PartOf(Token[1]), Token.Length);
    Inc(Found);
  end;
  Result := Found = SegmentCount;
end;

procedure TDateTyping.SetPart(Index: Integer; Value: TDateSegment; RunLength: Integer);
begin
  FOrder[Index] := Value;
  FIsPadded[Value] := RunLength > 1;
  if Value = dsYear then
    FYearDigits := IfThen(RunLength > ShortYearDigits, LongYearDigits, ShortYearDigits);
end;

function TDateTyping.Segment: TDateSegment;
begin
  Result := FOrder[FCurrent];
end;

function TDateTyping.MaxDigits(Value: TDateSegment): Integer;
begin
  if Value = dsYear then
    Result := FYearDigits
  else
    Result := 2;
end;

function TDateTyping.IsFull(Value: TDateSegment): Boolean;
begin
  Result := (FTyped[Value].Length = MaxDigits(Value)) or
    ((Value <> dsYear) and (NumberOf(Value) > LargestFirstDigit[Value]));
end;

function TDateTyping.NumberOf(Value: TDateSegment): Integer;
begin
  Result := StrToIntDef(FTyped[Value], 0);
end;

function TDateTyping.IsFilled(Value: TDateSegment): Boolean;
begin
  if Value = dsYear then
    Result := FTyped[Value].Length >= FYearDigits
  else
    Result := NumberOf(Value) > 0;
end;

procedure TDateTyping.TypeDigit(Digit: Char);
begin
  if not FIsOpen then
    FTyped[Segment] := '';
  FHasAdvanced := False;
  // There is no day and no month 00.
  if (Segment <> dsYear) and (FTyped[Segment] = '0') and (Digit = '0') then
    Exit;
  FTyped[Segment] := FTyped[Segment] + Digit;
  FIsOpen := not IsFull(Segment);
  if not FIsOpen then
    Advance;
end;

procedure TDateTyping.Advance;
begin
  if FCurrent = SegmentCount - 1 then
    Exit;
  Inc(FCurrent);
  FHasAdvanced := True;
end;

procedure TDateTyping.TypeSeparator;
var
  IsObeyed: Boolean;
begin
  IsObeyed := FHasAdvanced;
  FHasAdvanced := False;
  if not IsObeyed and (FTyped[Segment] <> '') then
    Move(1);
end;

procedure TDateTyping.Commit;
begin
  FIsOpen := False;
  FHasAdvanced := False;
end;

procedure TDateTyping.Move(Offset: Integer);
begin
  Commit;
  FCurrent := EnsureRange(FCurrent + Offset, 0, SegmentCount - 1);
end;

procedure TDateTyping.GoToStart;
begin
  Move(-SegmentCount);
end;

procedure TDateTyping.GoToEnd;
begin
  Move(SegmentCount);
end;

procedure TDateTyping.GoToChar(CharIndex: Integer);
var
  Index, SegmentEnd: Integer;
begin
  GoToStart;
  SegmentEnd := SegmentText(0).Length;
  for Index := 1 to SegmentCount - 1 do
  begin
    if CharIndex <= SegmentEnd then
      Exit;
    Move(1);
    Inc(SegmentEnd, FSeparators[Index - 1].Length + SegmentText(Index).Length);
  end;
end;

// A year typed with two digits is one of the century of today.
function TDateTyping.FullYear(Today: TDate): Integer;
begin
  Result := NumberOf(dsYear);
  if FTyped[dsYear].Length = ShortYearDigits then
    Inc(Result, YearOf(Today) div YearsPerCentury * YearsPerCentury);
end;

function TDateTyping.DaysInTypedMonth(Today: TDate): Integer;
var
  Year: Integer;
begin
  if not InRange(NumberOf(dsMonth), MonthJanuary, MonthDecember) then
    Exit(LongestMonth);
  Year := SomeLeapYear;
  if IsFilled(dsYear) and (FullYear(Today) > 0) then
    Year := FullYear(Today);
  Result := DaysInAMonth(Year, NumberOf(dsMonth));
end;

// What the current part becomes with an arrow: around at both ends.
function TDateTyping.Stepped(Offset: Integer; Today: TDate): Integer;
var
  Largest: Integer;
begin
  if not IsFilled(Segment) then
    case Segment of
      dsDay: Exit(DayOf(Today));
      dsMonth: Exit(MonthOf(Today));
    else
      Exit(YearOf(Today));
    end;
  case Segment of
    dsDay: Largest := DaysInTypedMonth(Today);
    dsMonth: Largest := MonthDecember;
  else
    Largest := LargestYear;
  end;
  if Segment = dsYear then
    Result := FullYear(Today) + Offset
  else
    Result := NumberOf(Segment) + Offset;
  if Result < 1 then
    Result := Largest
  else if Result > Largest then
    Result := 1;
end;

procedure TDateTyping.Step(Offset: Integer; Today: TDate);
begin
  Commit;
  FTyped[Segment] := Format('%.*d', [MaxDigits(Segment), Stepped(Offset, Today)]);
  if Segment <> dsDay then
    KeepDayInMonth(Today);
end;

// The arrows of the month and of the year never leave a day the month does not have.
procedure TDateTyping.KeepDayInMonth(Today: TDate);
begin
  if NumberOf(dsDay) > DaysInTypedMonth(Today) then
    FTyped[dsDay] := IntToStr(DaysInTypedMonth(Today));
end;

procedure TDateTyping.SetDate(Value: TDate);
var
  Year, Month, DayOfMonth: Word;
begin
  DecodeDate(Value, Year, Month, DayOfMonth);
  FTyped[dsDay] := IntToStr(DayOfMonth);
  FTyped[dsMonth] := IntToStr(Month);
  FTyped[dsYear] := Format('%.*d', [FYearDigits, Year]);
  Commit;
end;

function TDateTyping.TryPaste(const Value: string; Today: TDate): Boolean;
var
  Typed: TTypedParts;
  Current: Integer;
  IsOpen, HasAdvanced: Boolean;
  Character: Char;
begin
  Typed := FTyped;
  Current := FCurrent;
  IsOpen := FIsOpen;
  HasAdvanced := FHasAdvanced;
  Clear;
  for Character in Value.Trim do
    if Character.IsDigit then
      TypeDigit(Character)
    else
      TypeSeparator;
  Commit;
  Result := (Text = Value.Trim) and IsCalendarDay(Day(Today));
  if Result then
    Exit;
  // As if nothing had been pasted: the part being typed goes on.
  FTyped := Typed;
  FCurrent := Current;
  FIsOpen := IsOpen;
  FHasAdvanced := HasAdvanced;
end;

procedure TDateTyping.Clear;
var
  Value: TDateSegment;
begin
  for Value := Low(TDateSegment) to High(TDateSegment) do
    FTyped[Value] := '';
  GoToStart;
end;

function TDateTyping.IsEmpty: Boolean;
begin
  Result := (FTyped[dsDay] = '') and (FTyped[dsMonth] = '') and (FTyped[dsYear] = '');
end;

function TDateTyping.Day(Today: TDate): TDate;
var
  Encoded: TDateTime;
begin
  if IsEmpty then
    Result := NoDate
  // A year below the first whole one counts as not typed yet, whatever comes with it.
  else if not (IsFilled(dsDay) and IsFilled(dsMonth) and IsFilled(dsYear)) or
    (FullYear(Today) < FirstCompleteYear) then
    Result := HalfTypedDay
  else if TryEncodeDate(FullYear(Today), NumberOf(dsMonth), NumberOf(dsDay), Encoded) then
    Result := Encoded
  else
    Result := ImpossibleDay;
end;

function TDateTyping.SegmentText(Index: Integer): string;
var
  Value: TDateSegment;
  Width: Integer;
begin
  Value := FOrder[Index];
  Width := MaxDigits(Value);
  Result := FTyped[Value];
  if (Value = dsYear) and (Result.Length > Width) then
    Result := Result.Substring(Result.Length - Width)
  else if (Value = dsYear) or not IsFilled(Value) or (FIsOpen and (Index = FCurrent)) then
    Result := Result + StringOfChar(MaskChar, Width - Result.Length)
  else if FIsPadded[Value] then
    Result := Format('%.*d', [Width, NumberOf(Value)])
  else
    Result := IntToStr(NumberOf(Value));
end;

function TDateTyping.Text: string;
begin
  Result := SegmentText(0) + FSeparators[0] + SegmentText(1) + FSeparators[1] + SegmentText(2);
end;

function TDateTyping.SelectionStart: Integer;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 0 to FCurrent - 1 do
    Inc(Result, SegmentText(Index).Length + FSeparators[Index].Length);
end;

function TDateTyping.SelectionLength: Integer;
begin
  Result := SegmentText(FCurrent).Length;
end;

end.
