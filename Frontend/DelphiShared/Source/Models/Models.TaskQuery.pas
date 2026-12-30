/// <summary> What the list asks for: search, filters, sorting and page (contract 4.1). </summary>
unit Models.TaskQuery;

interface

uses
  Models.Period;

const
  /// <summary> Value of a filter that lets every task through. </summary>
  NoFilter = -1;
  DefaultPageSize = 20;
  MaxPageSize = 100;
  SearchMaxLength = 100;

type
  TSortOption = (soNewest, soOldest, soPriorityHigh, soPriorityLow, soDescription);

  TTaskQuery = record
    Search: string;
    /// <summary> NoFilter, or the ordinal of a TTaskStatus. </summary>
    Status: Integer;
    /// <summary> NoFilter, or the ordinal of a TTaskPriority. </summary>
    Priority: Integer;
    Sort: TSortOption;
    PageIndex: Integer;
    /// <summary> DefaultPageSize, or up to MaxPageSize when a column of the board reloads all
    /// it has loaded. </summary>
    PageSize: Integer;
    Period: TPeriod;
    class function Initial: TTaskQuery; static;
    function IsFiltered: Boolean;
    /// <summary> Status, priority and period; the search has its own field on screen.
    /// </summary>
    function ActiveFilterCount: Integer;
    /// <summary> Asks by finish date for tasks that are not Done, which have none. </summary>
    function LooksForUnfinishedByFinishDate: Boolean;
    function SameSelection(const Other: TTaskQuery): Boolean;
    /// <summary> The parameters of GET /tasks, starting with "?". </summary>
    function ToQueryString: string;
    /// <summary> The sorting and the filters, without the page, starting with "?": what the
    /// report takes too (contract 4.8). </summary>
    function SelectionQueryString: string;
  private
    function SortParameters: string;
    function FilterParameters: string;
  end;

/// <summary> Percent-encodes everything but the unreserved characters: the API reads "+" as a
/// space. </summary>
function EncodedQueryValue(const Value: string): string;

implementation

uses
  System.SysUtils, Models.Task;

class function TTaskQuery.Initial: TTaskQuery;
begin
  Result.Search := '';
  Result.Status := NoFilter;
  Result.Priority := NoFilter;
  Result.Sort := soNewest;
  Result.PageIndex := 1;
  Result.PageSize := DefaultPageSize;
  Result.Period := Default(TPeriod);
end;

function TTaskQuery.IsFiltered: Boolean;
begin
  Result := (Search <> '') or (ActiveFilterCount > 0);
end;

function TTaskQuery.ActiveFilterCount: Integer;
begin
  Result := Ord(Status <> NoFilter) + Ord(Priority <> NoFilter) + Ord(Period.HasDate);
end;

function TTaskQuery.LooksForUnfinishedByFinishDate: Boolean;
begin
  Result := Period.HasDate and (Period.DateField = dfFinished) and (Status <> NoFilter) and
    (Status <> Ord(tsDone));
end;

function TTaskQuery.SameSelection(const Other: TTaskQuery): Boolean;
begin
  Result := (Search = Other.Search) and (Status = Other.Status) and
    (Priority = Other.Priority) and (Sort = Other.Sort) and Period.SameAs(Other.Period);
end;

function EncodedQueryValue(const Value: string): string;
const
  Unreserved = ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~'];
var
  Code: Byte;
begin
  Result := '';
  for Code in TEncoding.UTF8.GetBytes(Value) do
    if AnsiChar(Code) in Unreserved then
      Result := Result + Char(Code)
    else
      Result := Result + '%' + IntToHex(Code, 2);
end;

function TTaskQuery.SortParameters: string;
const
  SortFields: array[TSortOption] of string =
    ('created', 'created', 'priority', 'priority', 'description');
  SortDirections: array[TSortOption] of string = ('desc', 'asc', 'desc', 'asc', 'asc');
begin
  Result := Format('?sortBy=%s&sortDirection=%s', [SortFields[Sort], SortDirections[Sort]]);
end;

function TTaskQuery.FilterParameters: string;
begin
  Result := '';
  if Search <> '' then
    Result := Result + '&search=' + EncodedQueryValue(Search);
  if Status <> NoFilter then
    Result := Result + '&status=' + Status.ToString;
  if Priority <> NoFilter then
    Result := Result + '&priority=' + Priority.ToString;
  Result := Result + Period.QueryParameters;
end;

function TTaskQuery.ToQueryString: string;
begin
  Result := SortParameters + Format('&pageIndex=%d&pageSize=%d', [PageIndex, PageSize]) +
    FilterParameters;
end;

function TTaskQuery.SelectionQueryString: string;
begin
  Result := SortParameters + FilterParameters;
end;

end.
