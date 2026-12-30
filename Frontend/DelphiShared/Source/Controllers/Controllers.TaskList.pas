/// <summary> Screen logic of the task list: query, loading, paging and which tasks are busy. </summary>
unit Controllers.TaskList;

interface

uses
  System.SysUtils, System.Generics.Collections, Models.ApiFailure, Models.Task,
  Models.TaskQuery, Models.Period, Services.Tasks, Services.Background, Controllers.Messages,
  Controllers.TaskChanges, Controllers.TaskFilters;

type
  TListState = (lsLoading, lsFailed, lsEmpty, lsNoMatch, lsTasks);

  ITaskListView = interface
    ['{8C1D5A3E-F296-4B07-9D4E-2A6B7F10C85D}']
    /// <summary> The message is that of lsFailed, or what lsNoMatch says under its title.
    /// </summary>
    procedure ShowState(State: TListState; const Message: string);
    procedure ShowTasks(const Tasks: TArray<TTaskItem>);
    procedure ShowCount(const Text: string);
    /// <summary> While it loads: a spinner, and no paging. </summary>
    procedure ShowReloading(Value: Boolean);
    /// <summary> An empty position means there are no pages to walk. </summary>
    procedure ShowPaging(const Position: string; CanGoBack, CanGoForward: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Busy: Boolean);
    procedure ScrollToTop;
    /// <summary> The list is up to date again: a focus that a change took is given back.
    /// </summary>
    procedure RestoreFocus;
  end;

  ITaskListController = interface(ITaskViewController)
    ['{41E6B9C2-7A35-4D18-B0F9-5C82E3A1D764}']
    procedure Attach(const View: ITaskListView);
    procedure Detach;
    procedure PreviousPage;
    procedure NextPage;
  end;

  TTaskListController = class(TInterfacedObject, ITaskListController, ITaskViewController,
    ITaskChanges)
  private
    FService: ITaskService;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FView: ITaskListView;
    FFilters: ITaskFilters;
    FSending: ISendingTasks;
    FOutdated: TList<Int64>;
    FQuery: TTaskQuery;
    FShownQuery: TTaskQuery;
    FPage: TTaskPage;
    FHasPage: Boolean;
    FIsOpen: Boolean;
    FLoading: Boolean;
    FScrollPending: Boolean;
    /// <summary> Number of the newest load: answers to older ones are ignored. </summary>
    FRequest: Integer;
    procedure Forget;
    procedure Apply;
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
    /// <summary> Filters and sending are those shared with the board. </summary>
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const Filters: ITaskFilters; const Sending: ISendingTasks);
    destructor Destroy; override;
    procedure Attach(const View: ITaskListView);
    procedure Detach;
    procedure Show;
    procedure Hide;
    procedure Close;
    procedure TypeSearch(const Text: string);
    procedure SettleSearch;
    procedure SearchNow;
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    procedure SetDateField(Value: TDateField);
    procedure TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure ClearDate(PeriodEnd: TPeriodEnd);
    procedure SettlePeriod;
    procedure ApplyPeriodNow;
    procedure ClearFilters;
    procedure PreviousPage;
    procedure NextPage;
    procedure Reload;
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    procedure EndChange(Id: Int64);
    procedure ReloadAfterChange(Id: Int64);
    procedure ReloadAfterConflict(Id: Int64);
    procedure ReloadAfterCreate;
  end;

implementation

uses
  System.Math, UI.Texts;

constructor TTaskListController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier; const Filters: ITaskFilters;
  const Sending: ISendingTasks);
begin
  inherited Create;
  FService := Service;
  FRunner := Runner;
  FNotifier := Notifier;
  FFilters := Filters;
  FSending := Sending;
  FOutdated := TList<Int64>.Create;
  Forget;
end;

destructor TTaskListController.Destroy;
begin
  FOutdated.Free;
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

// What this view loaded; the filters and what is being sent are shared.
procedure TTaskListController.Forget;
begin
  Inc(FRequest);
  FQuery := TTaskQuery.Initial;
  FShownQuery := FQuery;
  FPage := Default(TTaskPage);
  FHasPage := False;
  FLoading := False;
  FScrollPending := False;
  FOutdated.Clear;
end;

procedure TTaskListController.Show;
begin
  Forget;
  FQuery := FFilters.Query;
  FIsOpen := True;
  FView.ShowTasks(nil);
  FView.ShowCount('');
  ShowPaging;
  ShowQuery;
  Load;
end;

// The tasks of one user are not left on screen for the next.
procedure TTaskListController.Hide;
begin
  FIsOpen := False;
  Forget;
  if FView <> nil then
    FView.ShowTasks(nil);
end;

procedure TTaskListController.Close;
begin
  Hide;
  FFilters.Reset;
  FSending.Clear;
end;

procedure TTaskListController.TypeSearch(const Text: string);
begin
  if FFilters.TypeSearch(Text) then
    ShowQuery;
end;

procedure TTaskListController.SettleSearch;
begin
  if FIsOpen and FFilters.HasPendingSearch then
    SearchNow;
end;

procedure TTaskListController.SearchNow;
begin
  FFilters.ApplySearch;
  Apply;
end;

procedure TTaskListController.SetStatusFilter(Value: Integer);
begin
  if FFilters.SetStatus(Value) then
    Apply;
end;

procedure TTaskListController.SetPriorityFilter(Value: Integer);
begin
  if FFilters.SetPriority(Value) then
    Apply;
end;

procedure TTaskListController.SetSort(Value: TSortOption);
begin
  if FFilters.SetSort(Value) then
    Apply;
end;

procedure TTaskListController.SetDateField(Value: TDateField);
begin
  if FFilters.TypeDateField(Value) then
    SettlePeriod;
end;

procedure TTaskListController.TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  if FFilters.TypeDate(PeriodEnd, Day) then
    ShowQuery;
end;

procedure TTaskListController.ClearDate(PeriodEnd: TPeriodEnd);
begin
  if FFilters.TypeDate(PeriodEnd, NoDate) then
    SettlePeriod;
end;

// Nothing is asked for a wrong period, or for the one already applied: only shown.
procedure TTaskListController.SettlePeriod;
begin
  if not FIsOpen then
    Exit;
  if FFilters.ApplyPeriod then
    Apply
  else
    ShowQuery;
end;

procedure TTaskListController.ApplyPeriodNow;
begin
  if not FIsOpen then
    Exit;
  FFilters.ApplyPeriod;
  if FFilters.PeriodState.Period.IsValid then
    Apply
  else
    ShowQuery;
end;

procedure TTaskListController.ClearFilters;
begin
  FFilters.Clear;
  Apply;
end;

// A new selection starts at its first page.
procedure TTaskListController.Apply;
begin
  if not FIsOpen then
    Exit;
  FQuery := FFilters.Query;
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
  // The answer may be what tells that the days are in UTC.
  FView.ShowPeriod(FFilters.PeriodState);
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
  else if FShownQuery.LooksForUnfinishedByFinishDate then
    FView.ShowState(lsNoMatch, STextPeriodOnlyDone)
  else if FShownQuery.IsFiltered then
    FView.ShowState(lsNoMatch, STextNoResultsMessage)
  else
    FView.ShowState(lsEmpty, '');
  FView.ShowTasks(FPage.Items);
  FView.ShowCount(CountCaption(FPage.TotalResults));
  for Id in FSending.ToArray do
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
  FView.ShowQuery(FFilters.SearchText, FQuery, FFilters.Caption, FFilters.CanClear);
  FView.ShowPeriod(FFilters.PeriodState);
end;

function TTaskListController.IsBusy(Id: Int64): Boolean;
begin
  Result := FSending.Contains(Id) or FOutdated.Contains(Id);
end;

procedure TTaskListController.ShowBusy(Id: Int64);
begin
  FView.SetTaskBusy(Id, IsBusy(Id));
end;

procedure TTaskListController.BeginChange(Id: Int64);
begin
  FSending.Add(Id);
  ShowBusy(Id);
end;

procedure TTaskListController.EndChange(Id: Int64);
begin
  if not FSending.Remove(Id) then
    Exit;
  ShowBusy(Id);
  FView.RestoreFocus;
end;

procedure TTaskListController.ReloadAfterChange(Id: Int64);
begin
  if not FIsOpen then
    Exit;
  FSending.Remove(Id);
  FOutdated.Add(Id);
  ShowBusy(Id);
  Load;
end;

procedure TTaskListController.ReloadAfterConflict(Id: Int64);
begin
  ReloadAfterChange(Id);
end;

procedure TTaskListController.ReloadAfterCreate;
begin
  Reload;
end;

end.
