/// <summary> Stand-ins for the task service and the screens of the task list. </summary>
unit TaskFakes;

interface

uses
  System.SysUtils, System.Generics.Collections, Models.ApiFailure, Models.Task,
  Models.TaskQuery, Models.Period, Services.Tasks, Controllers.TaskList, Controllers.TaskActions,
  Controllers.Messages, Controllers.Screens, Controllers.TaskEditor, Controllers.TaskChanges,
  Controllers.TaskFilters;

type
  TFakeTaskService = class(TInterfacedObject, ITaskService)
  public
    /// <summary> What each list call answers; the query tells which page is asked. </summary>
    OnList: TFunc<TTaskQuery, TTaskPage>;
    Queries: TList<TTaskQuery>;
    Changes: string;
    Failure: TApiFailure;
    /// <summary> Of the task that Get answers. </summary>
    TaskStatus: TTaskStatus;
    constructor Create;
    destructor Destroy; override;
    function List(const Query: TTaskQuery): TTaskPage;
    function Get(Id: Int64): TTaskItem;
    procedure Add(const Draft: TTaskDraft);
    procedure Update(Id: Int64; const Draft: TTaskDraft);
    procedure ChangeStatus(Id: Int64; Status: TTaskStatus);
    procedure Remove(Id: Int64);
    function Last: TTaskQuery;
  end;

  TFakeTaskListView = class(TInterfacedObject, ITaskListView)
  public
    State: TListState;
    Message: string;
    Ids: string;
    Count: string;
    Reloading: Boolean;
    Position: string;
    CanGoBack: Boolean;
    CanGoForward: Boolean;
    SearchText: string;
    FiltersCaption: string;
    CanClear: Boolean;
    Period: TPeriodState;
    Busy: TList<Int64>;
    Scrolls: Integer;
    FocusRestores: Integer;
    procedure RestoreFocus;
    constructor Create;
    destructor Destroy; override;
    procedure ShowState(AState: TListState; const AMessage: string);
    procedure ShowTasks(const Tasks: TArray<TTaskItem>);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowPaging(const APosition: string; ACanGoBack, ACanGoForward: Boolean);
    procedure ShowQuery(const ASearchText: string; const Query: TTaskQuery;
      const AFiltersCaption: string; ACanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Value: Boolean);
    procedure ScrollToTop;
  end;

  TFakeDeleteView = class(TInterfacedObject, IDeleteView)
  public
    Question: string;
    Deleting: Boolean;
    IsShown: Boolean;
    Questions: Integer;
    procedure ShowDeleteQuestion(const AQuestion: string);
    procedure ShowDeleting(Value: Boolean);
    procedure HideDeleteQuestion;
  end;

  TFakeEditorController = class(TInterfacedObject, ITaskEditorController, ISignedInScreen)
  public
    Calls: string;
    Draft: TTaskDraft;
    procedure Open;
    procedure Close;
    procedure Attach(const View: ITaskEditorView);
    procedure Detach;
    procedure OpenNew;
    procedure OpenTask(const Task: TTaskItem);
    procedure Change(const ADraft: TTaskDraft);
    procedure Save;
    procedure MoveBack;
    procedure Cancel;
  end;

  TFakeEditorView = class(TInterfacedObject, ITaskEditorView)
  public
    IsShown: Boolean;
    Title: string;
    Draft: TTaskDraft;
    Task: TTaskItem;
    Activity: TEditorActivity;
    Counter: string;
    DescriptionError: string;
    Banner: string;
    MoveBackOffered: Boolean;
    MoveBackEnabled: Boolean;
    MoveBackHinted: Boolean;
    Focused: TEditorFocus;
    procedure Present(const ATitle: string; const ADraft: TTaskDraft);
    procedure ShowTask(const ATask: TTaskItem);
    procedure ShowActivity(AActivity: TEditorActivity);
    procedure ShowCounter(const Text: string);
    procedure ShowDescriptionError(const Text: string);
    procedure ShowBanner(const Text: string);
    procedure ShowMoveBack(Offered, Enabled, Hinted: Boolean);
    procedure Focus(Target: TEditorFocus);
    procedure Dismiss;
  end;

  TFakeNotifier = class(TInterfacedObject, INotifier)
  public
    Messages: string;
    procedure Success(const Text: string);
    procedure Error(const Text: string);
  end;

  /// <summary> Records what a screen asks of the list. </summary>
  TFakeListController = class(TInterfacedObject, ITaskListController, ITaskViewController,
    ITaskChanges)
  private
    procedure Note(const Call: string);
  public
    Calls: string;
    Busy: Boolean;
    procedure Show;
    procedure Hide;
    procedure Close;
    procedure Attach(const View: ITaskListView);
    procedure Detach;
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

  TFakeActionsController = class(TInterfacedObject, ITaskActionsController, ISignedInScreen)
  private
    procedure Note(const Call: string);
  public
    Calls: string;
    procedure Open;
    procedure Close;
    procedure Attach(const View: IDeleteView);
    procedure Detach;
    procedure Advance(const Task: TTaskItem);
    procedure ChangeStatus(const Task: TTaskItem; Target: TTaskStatus);
    procedure AskToDelete(const Task: TTaskItem);
    procedure ConfirmDelete;
    procedure CancelDelete;
  end;

function ATask(Id: Int64; Status: TTaskStatus = tsTodo): TTaskItem;
function APage(const Ids: array of Int64; PageIndex, TotalPages, TotalResults: Integer): TTaskPage;

implementation

procedure TFakeListController.Note(const Call: string);
begin
  Calls := Calls + Call + ' ';
end;

procedure TFakeListController.Show;
begin
  Note('show');
end;

procedure TFakeListController.Hide;
begin
  Note('hide');
end;

procedure TFakeListController.ReloadAfterConflict(Id: Int64);
begin
  ReloadAfterChange(Id);
end;

procedure TFakeListController.ReloadAfterCreate;
begin
  Note('created');
end;

procedure TFakeListController.Close;
begin
  Note('close');
end;

procedure TFakeListController.Attach(const View: ITaskListView);
begin
  Note('attach');
end;

procedure TFakeListController.Detach;
begin
  Note('detach');
end;

procedure TFakeListController.TypeSearch(const Text: string);
begin
  Note('type:' + Text);
end;

procedure TFakeListController.SettleSearch;
begin
  Note('settle');
end;

procedure TFakeListController.SearchNow;
begin
  Note('now');
end;

procedure TFakeListController.SetStatusFilter(Value: Integer);
begin
  Note('status:' + Value.ToString);
end;

procedure TFakeListController.SetPriorityFilter(Value: Integer);
begin
  Note('priority:' + Value.ToString);
end;

procedure TFakeListController.SetSort(Value: TSortOption);
begin
  Note('sort:' + Ord(Value).ToString);
end;

procedure TFakeListController.SetDateField(Value: TDateField);
begin
  Note('dateField:' + Ord(Value).ToString);
end;

procedure TFakeListController.TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  Note('date:' + Ord(PeriodEnd).ToString);
end;

procedure TFakeListController.ClearDate(PeriodEnd: TPeriodEnd);
begin
  Note('clearDate:' + Ord(PeriodEnd).ToString);
end;

procedure TFakeListController.SettlePeriod;
begin
  Note('settlePeriod');
end;

procedure TFakeListController.ApplyPeriodNow;
begin
  Note('applyPeriodNow');
end;

procedure TFakeListController.ClearFilters;
begin
  Note('clear');
end;

procedure TFakeListController.PreviousPage;
begin
  Note('previous');
end;

procedure TFakeListController.NextPage;
begin
  Note('next');
end;

procedure TFakeListController.Reload;
begin
  Note('reload');
end;

function TFakeListController.IsBusy(Id: Int64): Boolean;
begin
  Result := Busy;
end;

procedure TFakeListController.BeginChange(Id: Int64);
begin
  Note('begin:' + Id.ToString);
end;

procedure TFakeListController.EndChange(Id: Int64);
begin
  Note('end:' + Id.ToString);
end;

procedure TFakeListController.ReloadAfterChange(Id: Int64);
begin
  Note('changed:' + Id.ToString);
end;

procedure TFakeActionsController.Note(const Call: string);
begin
  Calls := Calls + Call + ' ';
end;

procedure TFakeActionsController.Open;
begin
  Note('open');
end;

procedure TFakeActionsController.Close;
begin
  Note('close');
end;

procedure TFakeActionsController.Attach(const View: IDeleteView);
begin
  Note('attach');
end;

procedure TFakeActionsController.Detach;
begin
  Note('detach');
end;

procedure TFakeActionsController.Advance(const Task: TTaskItem);
begin
  Note('advance:' + Task.Id.ToString);
end;

procedure TFakeActionsController.ChangeStatus(const Task: TTaskItem; Target: TTaskStatus);
begin
  Note(Format('status:%d=%d', [Task.Id, Ord(Target)]));
end;

procedure TFakeActionsController.AskToDelete(const Task: TTaskItem);
begin
  Note('ask:' + Task.Id.ToString);
end;

procedure TFakeActionsController.ConfirmDelete;
begin
  Note('confirm');
end;

procedure TFakeActionsController.CancelDelete;
begin
  Note('cancel');
end;

function ATask(Id: Int64; Status: TTaskStatus): TTaskItem;
begin
  Result := Default(TTaskItem);
  Result.Id := Id;
  Result.Description := 'Task ' + Id.ToString;
  Result.Status := Status;
end;

function APage(const Ids: array of Int64; PageIndex, TotalPages, TotalResults: Integer): TTaskPage;
var
  Id: Int64;
begin
  Result := Default(TTaskPage);
  for Id in Ids do
    Result.Items := Result.Items + [ATask(Id)];
  Result.PageIndex := PageIndex;
  Result.TotalPages := TotalPages;
  Result.TotalResults := TotalResults;
end;

constructor TFakeTaskService.Create;
begin
  inherited;
  Queries := TList<TTaskQuery>.Create;
  OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([1, 2], Query.PageIndex, 1, 2);
    end;
end;

destructor TFakeTaskService.Destroy;
begin
  Queries.Free;
  inherited;
end;

function TFakeTaskService.List(const Query: TTaskQuery): TTaskPage;
begin
  Queries.Add(Query);
  Result := OnList(Query);
end;

function TFakeTaskService.Get(Id: Int64): TTaskItem;
begin
  Changes := Changes + Format('get:%d ', [Id]);
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
  Result := ATask(Id, TaskStatus);
end;

procedure TFakeTaskService.Add(const Draft: TTaskDraft);
begin
  Changes := Changes + Format('add:%s:%d ', [Draft.Description, Ord(Draft.Priority)]);
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
end;

procedure TFakeTaskService.Update(Id: Int64; const Draft: TTaskDraft);
begin
  Changes := Changes + Format('update:%d:%s:%d ', [Id, Draft.Description, Ord(Draft.Priority)]);
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
end;

procedure TFakeTaskService.ChangeStatus(Id: Int64; Status: TTaskStatus);
begin
  Changes := Changes + Format('status:%d=%d ', [Id, Ord(Status)]);
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
end;

procedure TFakeTaskService.Remove(Id: Int64);
begin
  Changes := Changes + Format('remove:%d ', [Id]);
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
end;

function TFakeTaskService.Last: TTaskQuery;
begin
  Result := Queries.Last;
end;

constructor TFakeTaskListView.Create;
begin
  inherited;
  Busy := TList<Int64>.Create;
end;

destructor TFakeTaskListView.Destroy;
begin
  Busy.Free;
  inherited;
end;

procedure TFakeTaskListView.ShowState(AState: TListState; const AMessage: string);
begin
  State := AState;
  Message := AMessage;
end;

procedure TFakeTaskListView.ShowTasks(const Tasks: TArray<TTaskItem>);
var
  Task: TTaskItem;
begin
  Ids := '';
  for Task in Tasks do
    Ids := Ids + Task.Id.ToString + ' ';
  Busy.Clear;
end;

procedure TFakeTaskListView.ShowCount(const Text: string);
begin
  Count := Text;
end;

procedure TFakeTaskListView.ShowReloading(Value: Boolean);
begin
  Reloading := Value;
end;

procedure TFakeTaskListView.ShowPaging(const APosition: string;
  ACanGoBack, ACanGoForward: Boolean);
begin
  Position := APosition;
  CanGoBack := ACanGoBack;
  CanGoForward := ACanGoForward;
end;

procedure TFakeTaskListView.ShowQuery(const ASearchText: string; const Query: TTaskQuery;
  const AFiltersCaption: string; ACanClear: Boolean);
begin
  SearchText := ASearchText;
  FiltersCaption := AFiltersCaption;
  CanClear := ACanClear;
end;

procedure TFakeTaskListView.ShowPeriod(const State: TPeriodState);
begin
  Period := State;
end;

procedure TFakeTaskListView.SetTaskBusy(Id: Int64; Value: Boolean);
begin
  Busy.Remove(Id);
  if Value then
    Busy.Add(Id);
end;

procedure TFakeTaskListView.RestoreFocus;
begin
  Inc(FocusRestores);
end;

procedure TFakeTaskListView.ScrollToTop;
begin
  Inc(Scrolls);
end;

procedure TFakeDeleteView.ShowDeleteQuestion(const AQuestion: string);
begin
  Inc(Questions);
  Question := AQuestion;
  IsShown := True;
end;

procedure TFakeDeleteView.ShowDeleting(Value: Boolean);
begin
  Deleting := Value;
end;

procedure TFakeDeleteView.HideDeleteQuestion;
begin
  IsShown := False;
  Deleting := False;
end;

procedure TFakeEditorController.Open;
begin
end;

procedure TFakeEditorController.Close;
begin
end;

procedure TFakeEditorController.Attach(const View: ITaskEditorView);
begin
end;

procedure TFakeEditorController.Detach;
begin
end;

procedure TFakeEditorController.OpenNew;
begin
  Calls := Calls + 'new ';
end;

procedure TFakeEditorController.OpenTask(const Task: TTaskItem);
begin
  Calls := Calls + Format('edit:%d ', [Task.Id]);
end;

procedure TFakeEditorController.Change(const ADraft: TTaskDraft);
begin
  Draft := ADraft;
  Calls := Calls + 'change ';
end;

procedure TFakeEditorController.Save;
begin
  Calls := Calls + 'save ';
end;

procedure TFakeEditorController.MoveBack;
begin
  Calls := Calls + 'back ';
end;

procedure TFakeEditorController.Cancel;
begin
  Calls := Calls + 'cancel ';
end;

procedure TFakeEditorView.Present(const ATitle: string; const ADraft: TTaskDraft);
begin
  IsShown := True;
  Title := ATitle;
  Draft := ADraft;
  Task := Default(TTaskItem);
  DescriptionError := '';
  Banner := '';
end;

procedure TFakeEditorView.ShowTask(const ATask: TTaskItem);
begin
  Task := ATask;
  Draft.Description := ATask.Description;
  Draft.Priority := ATask.Priority;
end;

procedure TFakeEditorView.ShowActivity(AActivity: TEditorActivity);
begin
  Activity := AActivity;
end;

procedure TFakeEditorView.ShowCounter(const Text: string);
begin
  Counter := Text;
end;

procedure TFakeEditorView.ShowDescriptionError(const Text: string);
begin
  DescriptionError := Text;
end;

procedure TFakeEditorView.ShowBanner(const Text: string);
begin
  Banner := Text;
end;

procedure TFakeEditorView.ShowMoveBack(Offered, Enabled, Hinted: Boolean);
begin
  MoveBackOffered := Offered;
  MoveBackEnabled := Enabled;
  MoveBackHinted := Hinted;
end;

procedure TFakeEditorView.Focus(Target: TEditorFocus);
begin
  Focused := Target;
end;

procedure TFakeEditorView.Dismiss;
begin
  IsShown := False;
end;

procedure TFakeNotifier.Success(const Text: string);
begin
  Messages := Messages + 'ok:' + Text + ' ';
end;

procedure TFakeNotifier.Error(const Text: string);
begin
  Messages := Messages + 'error:' + Text + ' ';
end;

end.
