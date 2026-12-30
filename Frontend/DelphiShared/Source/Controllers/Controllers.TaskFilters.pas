/// <summary> Search, filters and sorting, shared by the list and the board, and the texts that
/// come from them. </summary>
unit Controllers.TaskFilters;

interface

uses
  Models.TaskQuery, Models.Period, Services.TimeZone;

type
  /// <summary> What the three fields of the period show. </summary>
  TPeriodState = record
    /// <summary> As on screen, which is not always what is applied. </summary>
    Period: TPeriod;
    /// <summary> The date fields to mark as in error. </summary>
    InvalidEnds: TPeriodEnds;
    /// <summary> Under the two dates; empty when there is none. </summary>
    Error: string;
    /// <summary> Muted, under the dates: they are days of UTC. Empty when there is nothing
    /// to tell. </summary>
    Note: string;
  end;

  ITaskFilters = interface
    ['{B7D2094E-1F6A-4C83-95B7-0AE3C8D4126F}']
    procedure Reset;
    /// <summary> Starts from a copy of another selection, at the first page. Its search is the
    /// text as typed and its period the one on screen, applied if it can be. </summary>
    procedure Start(const Query: TTaskQuery);
    /// <summary> Each key: false when the text is the one already known. </summary>
    function TypeSearch(const Text: string): Boolean;
    function HasPendingSearch: Boolean;
    procedure ApplySearch;
    /// <summary> Each change of a field of the period: false when the value is the one already
    /// on screen. </summary>
    function TypeDateField(Value: TDateField): Boolean;
    function TypeDate(PeriodEnd: TPeriodEnd; Day: TDate): Boolean;
    /// <summary> True when what is applied changed. A wrong period is told, and the last
    /// valid one stays applied. </summary>
    function ApplyPeriod: Boolean;
    function PeriodState: TPeriodState;
    /// <summary> For a screen that shows the period anew: it has no way to show a day half
    /// typed or impossible on another one. </summary>
    procedure DropUnshowableDays;
    /// <summary> The setters answer false when the value is the one already applied. </summary>
    function SetStatus(Value: Integer): Boolean;
    function SetPriority(Value: Integer): Boolean;
    function SetSort(Value: TSortOption): Boolean;
    /// <summary> The sorting is not a filter, so it stays. </summary>
    procedure Clear;
    /// <summary> The board has no status filter. </summary>
    procedure DropStatus;
    function SearchText: string;
    /// <summary> What is applied, at the first page. </summary>
    function Query: TTaskQuery;
    function Caption: string;
    function CanClear: Boolean;
  end;

  TTaskFilters = class(TInterfacedObject, ITaskFilters)
  private
    FSearchText: string;
    FQuery: TTaskQuery;
    FPeriod: TPeriod;
    FShowsPeriodError: Boolean;
    FZone: IListTimeZone;
    function PeriodNote: string;
  public
    /// <summary> Without a zone, no note about it: that of the report has its own list.
    /// </summary>
    constructor Create(const Zone: IListTimeZone = nil);
    procedure Reset;
    procedure Start(const Query: TTaskQuery);
    function TypeSearch(const Text: string): Boolean;
    function HasPendingSearch: Boolean;
    procedure ApplySearch;
    function TypeDateField(Value: TDateField): Boolean;
    function TypeDate(PeriodEnd: TPeriodEnd; Day: TDate): Boolean;
    function ApplyPeriod: Boolean;
    function PeriodState: TPeriodState;
    procedure DropUnshowableDays;
    function SetStatus(Value: Integer): Boolean;
    function SetPriority(Value: Integer): Boolean;
    function SetSort(Value: TSortOption): Boolean;
    procedure Clear;
    procedure DropStatus;
    function SearchText: string;
    function Query: TTaskQuery;
    function Caption: string;
    function CanClear: Boolean;
  end;

function CountCaption(Total: Integer): string;

implementation

uses
  System.SysUtils, System.DateUtils, UI.Texts;

function CountCaption(Total: Integer): string;
begin
  if Total = 1 then
    Result := STextListCountOne
  else
    Result := STextListCount.Replace('{count}', Total.ToString);
end;

function PeriodMessage(const Period: TPeriod): string;
const
  RangeMessages: array[TPeriodEnd] of string =
    (STextValidationPeriodStart, STextValidationPeriodEnd);
var
  PeriodEnd: TPeriodEnd;
begin
  if Period.InvalidEnds = [] then
    Exit('');
  if Period.OutOfRangeEnds = [] then
    Exit(STextValidationPeriodOrder);
  Result := '';
  for PeriodEnd in Period.OutOfRangeEnds do
  begin
    if Result <> '' then
      Result := Result + sLineBreak;
    Result := Result + RangeMessages[PeriodEnd];
  end;
end;

constructor TTaskFilters.Create(const Zone: IListTimeZone);
begin
  inherited Create;
  FZone := Zone;
  Reset;
end;

procedure TTaskFilters.Reset;
begin
  FSearchText := '';
  FQuery := TTaskQuery.Initial;
  FPeriod := FQuery.Period;
  FShowsPeriodError := False;
end;

procedure TTaskFilters.Start(const Query: TTaskQuery);
begin
  Reset;
  FSearchText := Query.Search;
  FQuery.Status := Query.Status;
  FQuery.Priority := Query.Priority;
  FQuery.Sort := Query.Sort;
  FPeriod := Query.Period;
  ApplySearch;
  ApplyPeriod;
end;

function TTaskFilters.TypeSearch(const Text: string): Boolean;
begin
  Result := Text <> FSearchText;
  FSearchText := Text;
end;

function TTaskFilters.HasPendingSearch: Boolean;
begin
  Result := FSearchText.Trim <> FQuery.Search;
end;

procedure TTaskFilters.ApplySearch;
begin
  FQuery.Search := FSearchText.Trim;
end;

function TTaskFilters.TypeDateField(Value: TDateField): Boolean;
begin
  Result := Value <> FPeriod.DateField;
  FPeriod.DateField := Value;
end;

// The time a date control may give with the day is dropped. An error on screen goes as soon as
// the days agree; a new one waits to be applied.
function TTaskFilters.TypeDate(PeriodEnd: TPeriodEnd; Day: TDate): Boolean;
begin
  Result := DateOf(Day) <> FPeriod.Days[PeriodEnd];
  FPeriod.Days[PeriodEnd] := DateOf(Day);
  FShowsPeriodError := FShowsPeriodError and (FPeriod.InvalidEnds <> []);
end;

function TTaskFilters.ApplyPeriod: Boolean;
begin
  FShowsPeriodError := FPeriod.InvalidEnds <> [];
  if not FPeriod.IsValid then
    Exit(False);
  Result := not FPeriod.SameAs(FQuery.Period);
  FQuery.Period := FPeriod;
end;

function TTaskFilters.PeriodState: TPeriodState;
begin
  Result := Default(TPeriodState);
  Result.Period := FPeriod;
  if FShowsPeriodError then
  begin
    Result.InvalidEnds := FPeriod.InvalidEnds;
    Result.Error := PeriodMessage(FPeriod);
  end;
  Result.Note := PeriodNote;
end;

procedure TTaskFilters.DropUnshowableDays;
begin
  FPeriod := FPeriod.WithoutUnshowableDays;
end;

function TTaskFilters.PeriodNote: string;
begin
  if FQuery.Period.HasDate and (FZone <> nil) and FZone.IsUtcFallback then
    Result := STextPeriodUtcDays
  else
    Result := '';
end;

function TTaskFilters.SetStatus(Value: Integer): Boolean;
begin
  Result := Value <> FQuery.Status;
  FQuery.Status := Value;
end;

function TTaskFilters.SetPriority(Value: Integer): Boolean;
begin
  Result := Value <> FQuery.Priority;
  FQuery.Priority := Value;
end;

function TTaskFilters.SetSort(Value: TSortOption): Boolean;
begin
  Result := Value <> FQuery.Sort;
  FQuery.Sort := Value;
end;

procedure TTaskFilters.Clear;
var
  Sort: TSortOption;
begin
  Sort := FQuery.Sort;
  Reset;
  FQuery.Sort := Sort;
end;

procedure TTaskFilters.DropStatus;
begin
  FQuery.Status := NoFilter;
end;

function TTaskFilters.SearchText: string;
begin
  Result := FSearchText;
end;

function TTaskFilters.Query: TTaskQuery;
begin
  Result := FQuery;
end;

function TTaskFilters.Caption: string;
var
  Count: Integer;
begin
  Count := FQuery.ActiveFilterCount;
  if Count = 0 then
    Result := STextListFilters
  else
    Result := STextListFiltersActive.Replace('{count}', Count.ToString);
end;

function TTaskFilters.CanClear: Boolean;
begin
  Result := (FSearchText <> '') or FQuery.IsFiltered or FPeriod.HasDate;
end;

end.
