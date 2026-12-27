/// <summary> Screen logic of the task list: query, loading, paging and which tasks are busy. </summary>
unit Controllers.TaskList;

interface

uses
  System.SysUtils, System.Generics.Collections, Models.ApiFailure, Models.Task,
  Models.TaskQuery, Services.Tasks, Services.Background, Controllers.Messages,
  Controllers.Screens;

type
  TListState = (lsLoading, lsFailed, lsEmpty, lsNoMatch, lsTasks);

  ITaskListView = interface
    ['{8C1D5A3E-F296-4B07-9D4E-2A6B7F10C85D}']
    /// <summary> The message is that of lsFailed. </summary>
    procedure ShowState(State: TListState; const Message: string);
    procedure ShowTasks(const Tasks: TArray<TTaskItem>);
    procedure ShowCount(const Text: string);
    /// <summary> While it loads: a spinner, and no paging. </summary>
    procedure ShowReloading(Value: Boolean);
    /// <summary> An empty position means there are no pages to walk. </summary>
    procedure ShowPaging(const Position: string; CanGoBack, CanGoForward: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure SetTaskBusy(Id: Int64; Busy: Boolean);
    procedure ScrollToTop;
    /// <summary> The list is up to date again: a focus that a change took is given back.
    /// </summary>
    procedure RestoreFocus;
  end;

  ITaskListController = interface(ISignedInScreen)
    ['{41E6B9C2-7A35-4D18-B0F9-5C82E3A1D764}']
    procedure Attach(const View: ITaskListView);
    procedure Detach;
    /// <summary> Each key: the search itself waits for SettleSearch or SearchNow. </summary>
    procedure TypeSearch(const Text: string);
    procedure SettleSearch;
    procedure SearchNow;
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    procedure ClearFilters;
    procedure PreviousPage;
    procedure NextPage;
    procedure Reload;
    /// <summary> True while a change of the task is sent, or the list is behind it. </summary>
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    /// <summary> The change did not happen. </summary>
    procedure EndChange(Id: Int64);
    /// <summary> The task stays busy until the list is up to date. </summary>
    procedure ReloadAfterChange(Id: Int64);
  end;

  TTaskListController = class(TInterfacedObject, ITaskListController, ISignedInScreen)
  private
    FService: ITaskService;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FView: ITaskListView;
    FInFlight: TList<Int64>;
    FOutdated: TList<Int64>;
    FQuery: TTaskQuery;
    FShownQuery: TTaskQuery;
    FPage: TTaskPage;
    FHasPage: Boolean;
    FSearchText: string;
    FIsOpen: Boolean;
    FLoading: Boolean;
    FScrollPending: Boolean;
    /// <summary> Number of the newest load: answers to older ones are ignored. </summary>
    FRequest: Integer;
    procedure Reset;
    procedure Apply(const Query: TTaskQuery);
    procedure Load;
    procedure Loaded(const Query: TTaskQuery; const Page: TTaskPage);
    procedure LoadFailed(const Query: TTaskQuery; const Failure: TApiFailure);
    procedure Settle;
    procedure ShowPage;
    procedure ShowPaging;
    procedure ShowQuery;
    procedure ShowBusy(Id: Int64);
    procedure GoToPage(PageIndex: Integer);
  public
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier);
    destructor Destroy; override;
    procedure Attach(const View: ITaskListView);
    procedure Detach;
    procedure Open;
    procedure Close;
    procedure TypeSearch(const Text: string);
    procedure SettleSearch;
    procedure SearchNow;
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    procedure ClearFilters;
    procedure PreviousPage;
    procedure NextPage;
    procedure Reload;
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    procedure EndChange(Id: Int64);
    procedure ReloadAfterChange(Id: Int64);
  end;

implementation

uses
  System.Math, UI.Texts;

function CountCaption(Total: Integer): string;
begin
  if Total = 1 then
    Result := STextListCountOne
  else
    Result := STextListCount.Replace('{count}', Total.ToString);
end;

function FiltersCaption(Count: Integer): string;
begin
  if Count = 0 then
    Result := STextListFilters
  else
    Result := STextListFiltersActive.Replace('{count}', Count.ToString);
end;

constructor TTaskListController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier);
begin
  inherited Create;
  FService := Service;
  FRunner := Runner;
  FNotifier := Notifier;
  FInFlight := TList<Int64>.Create;
  FOutdated := TList<Int64>.Create;
  Reset;
end;

destructor TTaskListController.Destroy;
begin
  FOutdated.Free;
  FInFlight.Free;
  inherited;
end;

procedure TTaskListController.Attach(const View: ITaskListView);
begin
  FView := View;
end;

procedure TTaskListController.Detach;
begin
  Close;
  FView := nil;
  FNotifier := nil;
end;

procedure TTaskListController.Reset;
begin
  Inc(FRequest);
  FQuery := TTaskQuery.Initial;
  FShownQuery := FQuery;
  FPage := Default(TTaskPage);
  FHasPage := False;
  FSearchText := '';
  FLoading := False;
  FScrollPending := False;
  FInFlight.Clear;
  FOutdated.Clear;
end;

procedure TTaskListController.Open;
begin
  Reset;
  FIsOpen := True;
  FView.ShowTasks(nil);
  FView.ShowCount('');
  ShowPaging;
  ShowQuery;
  Load;
end;

// The tasks of one user are not left on screen for the next.
procedure TTaskListController.Close;
begin
  FIsOpen := False;
  Reset;
  if FView <> nil then
    FView.ShowTasks(nil);
end;

procedure TTaskListController.TypeSearch(const Text: string);
begin
  if Text = FSearchText then
    Exit;
  FSearchText := Text;
  ShowQuery;
end;

procedure TTaskListController.SettleSearch;
begin
  if FSearchText.Trim <> FQuery.Search then
    SearchNow;
end;

procedure TTaskListController.SearchNow;
var
  Query: TTaskQuery;
begin
  Query := FQuery;
  Query.Search := FSearchText.Trim;
  Apply(Query);
end;

procedure TTaskListController.SetStatusFilter(Value: Integer);
var
  Query: TTaskQuery;
begin
  if Value = FQuery.Status then
    Exit;
  Query := FQuery;
  Query.Status := Value;
  Apply(Query);
end;

procedure TTaskListController.SetPriorityFilter(Value: Integer);
var
  Query: TTaskQuery;
begin
  if Value = FQuery.Priority then
    Exit;
  Query := FQuery;
  Query.Priority := Value;
  Apply(Query);
end;

procedure TTaskListController.SetSort(Value: TSortOption);
var
  Query: TTaskQuery;
begin
  if Value = FQuery.Sort then
    Exit;
  Query := FQuery;
  Query.Sort := Value;
  Apply(Query);
end;

// The sorting is not a filter, so it stays.
procedure TTaskListController.ClearFilters;
var
  Query: TTaskQuery;
begin
  FSearchText := '';
  Query := TTaskQuery.Initial;
  Query.Sort := FQuery.Sort;
  Apply(Query);
end;

// A new selection starts at its first page.
procedure TTaskListController.Apply(const Query: TTaskQuery);
begin
  if not FIsOpen then
    Exit;
  FQuery := Query;
  FQuery.PageIndex := 1;
  ShowQuery;
  Load;
end;

procedure TTaskListController.PreviousPage;
begin
  GoToPage(FPage.PageIndex - 1);
end;

procedure TTaskListController.NextPage;
begin
  GoToPage(FPage.PageIndex + 1);
end;

procedure TTaskListController.GoToPage(PageIndex: Integer);
begin
  if FLoading or (PageIndex < 1) or (PageIndex > FPage.TotalPages) then
    Exit;
  FQuery.PageIndex := PageIndex;
  FScrollPending := True;
  Load;
end;

procedure TTaskListController.Reload;
begin
  if FIsOpen then
    Load;
end;

procedure TTaskListController.Load;
var
  KeepAlive: ITaskListController;
  Service: ITaskService;
  Query: TTaskQuery;
  Page: TTaskPage;
  Request: Integer;
begin
  KeepAlive := Self;
  Service := FService;
  Query := FQuery;
  Inc(FRequest);
  Request := FRequest;
  FLoading := True;
  FView.ShowReloading(True);
  if not FHasPage then
    FView.ShowState(lsLoading, '');
  FRunner.Run(
    procedure
    begin
      Page := Service.List(Query);
    end,
    procedure(Failure: TApiFailure)
    begin
      if (KeepAlive = nil) or (Request <> FRequest) then
        Exit;
      if Failure.Kind = fkNone then
        Loaded(Query, Page)
      else if Failure.Kind <> fkSessionEnded then
        LoadFailed(Query, Failure);
    end);
end;

procedure TTaskListController.Loaded(const Query: TTaskQuery; const Page: TTaskPage);
var
  LastPage: Integer;
begin
  LastPage := Max(Page.TotalPages, 1);
  // The page emptied, for instance by a delete: the last one there is takes its place.
  if (Page.Items = nil) and (Query.PageIndex > LastPage) then
  begin
    FQuery.PageIndex := LastPage;
    Load;
    Exit;
  end;
  FPage := Page;
  FShownQuery := Query;
  FHasPage := True;
  Settle;
  ShowPage;
  if FScrollPending then
    FView.ScrollToTop;
  FScrollPending := False;
  FView.RestoreFocus;
end;

// A list on screen stays there; the failure is only told.
procedure TTaskListController.LoadFailed(const Query: TTaskQuery; const Failure: TApiFailure);
begin
  FScrollPending := False;
  if FHasPage then
  begin
    FNotifier.Error(FirstFailureText(Failure));
    // After a failed page change, the next reload asks for the page on screen.
    if Query.SameSelection(FShownQuery) then
      FQuery.PageIndex := FPage.PageIndex;
  end
  else
    FView.ShowState(lsFailed, FirstFailureText(Failure));
  Settle;
  FView.RestoreFocus;
end;

procedure TTaskListController.Settle;
var
  Released: TArray<Int64>;
  Id: Int64;
begin
  FLoading := False;
  Released := FOutdated.ToArray;
  FOutdated.Clear;
  for Id in Released do
    ShowBusy(Id);
  FView.ShowReloading(False);
  ShowPaging;
end;

procedure TTaskListController.ShowPage;
var
  Id: Int64;
begin
  if FPage.TotalResults > 0 then
    FView.ShowState(lsTasks, '')
  else if FShownQuery.IsFiltered then
    FView.ShowState(lsNoMatch, '')
  else
    FView.ShowState(lsEmpty, '');
  FView.ShowTasks(FPage.Items);
  FView.ShowCount(CountCaption(FPage.TotalResults));
  for Id in FInFlight do
    ShowBusy(Id);
end;

procedure TTaskListController.ShowPaging;
var
  Position: string;
begin
  Position := '';
  if FPage.TotalPages > 1 then
    Position := STextPagingPosition.Replace('{page}', FPage.PageIndex.ToString)
      .Replace('{total}', FPage.TotalPages.ToString);
  FView.ShowPaging(Position, FPage.PageIndex > 1, FPage.PageIndex < FPage.TotalPages);
end;

procedure TTaskListController.ShowQuery;
begin
  FView.ShowQuery(FSearchText, FQuery, FiltersCaption(FQuery.ActiveFilterCount),
    (FSearchText <> '') or FQuery.IsFiltered);
end;

function TTaskListController.IsBusy(Id: Int64): Boolean;
begin
  Result := FInFlight.Contains(Id) or FOutdated.Contains(Id);
end;

procedure TTaskListController.ShowBusy(Id: Int64);
begin
  FView.SetTaskBusy(Id, IsBusy(Id));
end;

procedure TTaskListController.BeginChange(Id: Int64);
begin
  FInFlight.Add(Id);
  ShowBusy(Id);
end;

procedure TTaskListController.EndChange(Id: Int64);
begin
  if FInFlight.Remove(Id) < 0 then
    Exit;
  ShowBusy(Id);
  FView.RestoreFocus;
end;

procedure TTaskListController.ReloadAfterChange(Id: Int64);
begin
  if not FIsOpen then
    Exit;
  FInFlight.Remove(Id);
  FOutdated.Add(Id);
  ShowBusy(Id);
  Load;
end;

end.
