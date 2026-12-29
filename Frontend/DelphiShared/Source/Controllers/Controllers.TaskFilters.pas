/// <summary> Search, filters and sorting, shared by the list and the board, and the texts that
/// come from them. </summary>
unit Controllers.TaskFilters;

interface

uses
  Models.TaskQuery;

type
  ITaskFilters = interface
    ['{B7D2094E-1F6A-4C83-95B7-0AE3C8D4126F}']
    procedure Reset;
    /// <summary> Starts from a copy of another selection, at the first page. Its search is the
    /// text as typed. </summary>
    procedure Start(const Query: TTaskQuery);
    /// <summary> Each key: false when the text is the one already known. </summary>
    function TypeSearch(const Text: string): Boolean;
    function HasPendingSearch: Boolean;
    procedure ApplySearch;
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
  public
    constructor Create;
    procedure Reset;
    procedure Start(const Query: TTaskQuery);
    function TypeSearch(const Text: string): Boolean;
    function HasPendingSearch: Boolean;
    procedure ApplySearch;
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
  System.SysUtils, UI.Texts;

function CountCaption(Total: Integer): string;
begin
  if Total = 1 then
    Result := STextListCountOne
  else
    Result := STextListCount.Replace('{count}', Total.ToString);
end;

constructor TTaskFilters.Create;
begin
  inherited;
  Reset;
end;

procedure TTaskFilters.Reset;
begin
  FSearchText := '';
  FQuery := TTaskQuery.Initial;
end;

procedure TTaskFilters.Start(const Query: TTaskQuery);
begin
  Reset;
  FSearchText := Query.Search;
  FQuery.Status := Query.Status;
  FQuery.Priority := Query.Priority;
  FQuery.Sort := Query.Sort;
  ApplySearch;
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
  Result := (FSearchText <> '') or FQuery.IsFiltered;
end;

end.
