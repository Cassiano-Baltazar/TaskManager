/// <summary> Screen logic of the board: its three columns, the tab of the phone and the moves by
/// drag, design system sections 3.12 to 4.9. </summary>
unit Controllers.TaskBoard;

interface

uses
  System.SysUtils, System.Generics.Collections, Models.Task, Models.TaskQuery, Models.Period,
  Services.Tasks, Services.Background, Controllers.Messages, Controllers.TaskChanges,
  Controllers.TaskFilters, Controllers.BoardColumn;

type
  /// <summary> What a column is to the card being dragged; nothing without a drag, or for its
  /// own column. </summary>
  TDropTarget = (dtNone, dtAllowed, dtRefused);

  ITaskBoardView = interface
    ['{93D7E6A1-40C2-4F5B-A918-B5C3027DE4F9}']
    procedure ShowColumn(Status: TTaskStatus; const State: TColumnState);
    procedure ShowTab(Status: TTaskStatus);
    /// <summary> Empty until the three totals are known. </summary>
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Busy: Boolean);
    /// <summary> Which cards can be dragged may have changed: CanDrag is asked again.
    /// </summary>
    procedure RefreshDragCursors;
    procedure ScrollColumnToTop(Status: TTaskStatus);
    /// <summary> The drag is over, dropped or not: the copy and the empty slot go. </summary>
    procedure EndDrag;
    /// <summary> The API refused a move by drag: the focus goes back with the card. </summary>
    procedure MoveRolledBack(Id: Int64);
    /// <summary> Another user moved or removed the task: its button is not where it was.
    /// </summary>
    procedure ShowConflict(Id: Int64);
    /// <summary> The columns are up to date: a focus that a change took is given back.
    /// </summary>
    procedure RestoreFocus;
  end;

  ITaskBoardController = interface(ITaskViewController)
    ['{07B4C9D2-6E81-4A3F-9D05-F1C87A2B643E}']
    procedure Attach(const View: ITaskBoardView);
    procedure Detach;
    /// <summary> Who sends the status of a dragged card. </summary>
    procedure SendThrough(const Mover: ITaskMover);
    /// <summary> Try again: the three columns. </summary>
    procedure Retry;
    procedure LoadMore(Status: TTaskStatus);
    procedure SelectTab(Status: TTaskStatus);
    function CanDrag(Id: Int64): Boolean;
    /// <summary> False when this card cannot be dragged now. </summary>
    function StartDrag(Id: Int64): Boolean;
    function DropTarget(Status: TTaskStatus): TDropTarget;
    /// <summary> The card was let go, over a column or not. False when nothing moved.
    /// </summary>
    function EndDrag(HasTarget: Boolean; Target: TTaskStatus): Boolean;
    /// <summary> Escape, the window left or narrowed: the card returns, nothing is sent.
    /// </summary>
    procedure CancelDrag;
  end;

  TTaskBoardController = class(TInterfacedObject, ITaskBoardController, ITaskViewController,
    ITaskChanges)
  private
    FNotifier: INotifier;
    FFilters: ITaskFilters;
    FSending: ISendingTasks;
    FView: ITaskBoardView;
    FMover: ITaskMover;
    FColumns: array[TTaskStatus] of TBoardColumn;
    FOutdated: TList<Int64>;
    FIsOpen: Boolean;
    FDrag: TTaskItem;
    FIsDragging: Boolean;
    /// <summary> The task of the last move by drag, until it is no longer busy. </summary>
    FDragged: Int64;
    procedure ColumnChanged(Column: TBoardColumn);
    procedure ColumnScrolled(Column: TBoardColumn);
    procedure ColumnFailed(const Message: string);
    procedure ColumnSettled(Call: TColumnCall);
    procedure ShowColumn(Status: TTaskStatus);
    procedure ShowAll;
    procedure ShowTotals;
    procedure ShowBusy(Id: Int64);
    procedure MoveUndone(Id: Int64);
    procedure ShowQuery;
    procedure Apply;
    procedure RestartAll;
    procedure ReloadAll;
    function IsLoading: Boolean;
    function IsDragPending: Boolean;
    procedure Move(const Task: TTaskItem; Target: TTaskStatus);
    procedure CancelledDrag;
  public
    /// <summary> Filters and sending are those shared with the list. </summary>
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const Filters: ITaskFilters;
      const Sending: ISendingTasks);
    destructor Destroy; override;
    procedure Attach(const View: ITaskBoardView);
    procedure Detach;
    procedure SendThrough(const Mover: ITaskMover);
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
    procedure Retry;
    procedure Reload;
    procedure LoadMore(Status: TTaskStatus);
    procedure SelectTab(Status: TTaskStatus);
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    procedure EndChange(Id: Int64);
    procedure ReloadAfterChange(Id: Int64);
    procedure ReloadAfterConflict(Id: Int64);
    procedure ReloadAfterCreate;
    function CanDrag(Id: Int64): Boolean;
    function StartDrag(Id: Int64): Boolean;
    function DropTarget(Status: TTaskStatus): TDropTarget;
    function EndDrag(HasTarget: Boolean; Target: TTaskStatus): Boolean;
    procedure CancelDrag;
  end;

implementation

type
  /// <summary> The two halves of a move: the task leaves one column and arrives at another.
  /// </summary>
  TBoardMove = class(TInterfacedObject, IShownMove)
  private
    // No view in here: the last reference may be let go on a background thread.
    FOwner: TTaskBoardController;
    FKeepAlive: ITaskBoardController;
    FId: Int64;
    FLeaving: IShownMove;
    FArriving: IShownMove;
  public
    procedure Confirm;
    procedure Undo;
  end;

procedure TBoardMove.Confirm;
begin
  FLeaving.Confirm;
  FArriving.Confirm;
end;

procedure TBoardMove.Undo;
begin
  FLeaving.Undo;
  FArriving.Undo;
  FOwner.MoveUndone(FId);
end;

constructor TTaskBoardController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier; const Filters: ITaskFilters;
  const Sending: ISendingTasks);
var
  Status: TTaskStatus;
begin
  inherited Create;
  FNotifier := Notifier;
  FFilters := Filters;
  FSending := Sending;
  FOutdated := TList<Int64>.Create;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FColumns[Status] := TBoardColumn.Create(Self, Status, Service, Runner);
    FColumns[Status].OnChanged := ColumnChanged;
    FColumns[Status].OnScrollToTop := ColumnScrolled;
    FColumns[Status].OnFailed := ColumnFailed;
    FColumns[Status].OnSettled := ColumnSettled;
  end;
end;

destructor TTaskBoardController.Destroy;
var
  Status: TTaskStatus;
begin
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].Free;
  FOutdated.Free;
  inherited;
end;

procedure TTaskBoardController.Attach(const View: ITaskBoardView);
begin
  FView := View;
end;

procedure TTaskBoardController.Detach;
begin
  Close;
  FView := nil;
  FMover := nil;
  FNotifier := nil;
end;

procedure TTaskBoardController.SendThrough(const Mover: ITaskMover);
begin
  FMover := Mover;
end;

// The board opens on To do, and loads anew.
procedure TTaskBoardController.Show;
var
  Status: TTaskStatus;
begin
  Hide;
  FIsOpen := True;
  FView.ShowTab(tsTodo);
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FView.ScrollColumnToTop(Status);
  ShowQuery;
  RestartAll;
end;

procedure TTaskBoardController.Hide;
var
  Status: TTaskStatus;
begin
  CancelDrag;
  FIsOpen := False;
  FOutdated.Clear;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].Reset;
  if FView <> nil then
    ShowAll;
end;

procedure TTaskBoardController.Close;
begin
  Hide;
  FFilters.Reset;
  FSending.Clear;
  FDragged := 0;
end;

procedure TTaskBoardController.TypeSearch(const Text: string);
begin
  if FFilters.TypeSearch(Text) then
    ShowQuery;
end;

procedure TTaskBoardController.SettleSearch;
begin
  if FIsOpen and FFilters.HasPendingSearch then
    SearchNow;
end;

procedure TTaskBoardController.SearchNow;
begin
  FFilters.ApplySearch;
  Apply;
end;

// The columns are the statuses.
procedure TTaskBoardController.SetStatusFilter(Value: Integer);
begin
end;

procedure TTaskBoardController.SetPriorityFilter(Value: Integer);
begin
  if FFilters.SetPriority(Value) then
    Apply;
end;

procedure TTaskBoardController.SetSort(Value: TSortOption);
begin
  if FFilters.SetSort(Value) then
    Apply;
end;

procedure TTaskBoardController.SetDateField(Value: TDateField);
begin
  if FFilters.TypeDateField(Value) then
    SettlePeriod;
end;

procedure TTaskBoardController.TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  if FFilters.TypeDate(PeriodEnd, Day) then
    ShowQuery;
end;

procedure TTaskBoardController.ClearDate(PeriodEnd: TPeriodEnd);
begin
  if FFilters.TypeDate(PeriodEnd, NoDate) then
    SettlePeriod;
end;

// Nothing is asked for a wrong period, or for the one already applied: only shown.
procedure TTaskBoardController.SettlePeriod;
begin
  if not FIsOpen then
    Exit;
  if FFilters.ApplyPeriod then
    Apply
  else
    ShowQuery;
end;

procedure TTaskBoardController.ApplyPeriodNow;
begin
  if not FIsOpen then
    Exit;
  FFilters.ApplyPeriod;
  if FFilters.PeriodState.Period.IsValid then
    Apply
  else
    ShowQuery;
end;

procedure TTaskBoardController.ClearFilters;
begin
  FFilters.Clear;
  Apply;
end;

procedure TTaskBoardController.Apply;
begin
  if not FIsOpen then
    Exit;
  ShowQuery;
  RestartAll;
end;

procedure TTaskBoardController.Retry;
begin
  if FIsOpen then
    RestartAll;
end;

procedure TTaskBoardController.Reload;
begin
  if FIsOpen then
    ReloadAll;
end;

procedure TTaskBoardController.RestartAll;
var
  Status: TTaskStatus;
begin
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].Restart(FFilters.Query);
end;

procedure TTaskBoardController.ReloadAll;
var
  Status: TTaskStatus;
begin
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].Reload(FFilters.Query);
end;

procedure TTaskBoardController.LoadMore(Status: TTaskStatus);
begin
  if FIsOpen then
    FColumns[Status].LoadMore;
end;

procedure TTaskBoardController.SelectTab(Status: TTaskStatus);
begin
  FView.ShowTab(Status);
end;

function TTaskBoardController.IsLoading: Boolean;
var
  Status: TTaskStatus;
begin
  Result := False;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    Result := Result or FColumns[Status].Loading;
end;

// While a card is dragged the screen stays as it was; what arrives shows when it is let go.
procedure TTaskBoardController.ColumnChanged(Column: TBoardColumn);
begin
  if FIsDragging or (FView = nil) then
    Exit;
  ShowColumn(Column.Status);
  ShowTotals;
end;

procedure TTaskBoardController.ColumnScrolled(Column: TBoardColumn);
begin
  FView.ScrollColumnToTop(Column.Status);
end;

procedure TTaskBoardController.ColumnFailed(const Message: string);
begin
  FNotifier.Error(Message);
end;

procedure TTaskBoardController.ColumnSettled(Call: TColumnCall);
var
  Released: TArray<Int64>;
  Id: Int64;
begin
  // An answer may be what tells that the days are in UTC.
  FView.ShowPeriod(FFilters.PeriodState);
  if IsLoading then
    Exit;
  Released := FOutdated.ToArray;
  FOutdated.Clear;
  if FIsDragging then
    Exit;
  for Id in Released do
    ShowBusy(Id);
  FView.RefreshDragCursors;
  ShowTotals;
  FView.RestoreFocus;
end;

procedure TTaskBoardController.ShowColumn(Status: TTaskStatus);
var
  State: TColumnState;
  Task: TTaskItem;
begin
  State := FColumns[Status].State;
  FView.ShowColumn(Status, State);
  for Task in State.Tasks do
    if IsBusy(Task.Id) then
      ShowBusy(Task.Id);
end;

procedure TTaskBoardController.ShowAll;
var
  Status: TTaskStatus;
begin
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    ShowColumn(Status);
  ShowTotals;
  FView.RefreshDragCursors;
end;

procedure TTaskBoardController.ShowTotals;
var
  Status: TTaskStatus;
  Sum, Total: Integer;
  Reloading: Boolean;
begin
  Sum := 0;
  Reloading := False;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    Total := FColumns[Status].State.Total;
    if (Total = UnknownTotal) or (Sum = UnknownTotal) then
      Sum := UnknownTotal
    else
      Sum := Sum + Total;
    // The first load of a column has its own spinner, in the column.
    Reloading := Reloading or (FColumns[Status].Loading and FColumns[Status].HasContent);
  end;
  if Sum = UnknownTotal then
    FView.ShowCount('')
  else
    FView.ShowCount(CountCaption(Sum));
  FView.ShowReloading(Reloading);
end;

procedure TTaskBoardController.ShowQuery;
begin
  FView.ShowQuery(FFilters.SearchText, FFilters.Query, FFilters.Caption, FFilters.CanClear);
  FView.ShowPeriod(FFilters.PeriodState);
end;

function TTaskBoardController.IsBusy(Id: Int64): Boolean;
begin
  Result := FSending.Contains(Id) or FOutdated.Contains(Id);
end;

procedure TTaskBoardController.ShowBusy(Id: Int64);
begin
  if not FIsDragging then
    FView.SetTaskBusy(Id, IsBusy(Id));
end;

function TTaskBoardController.IsDragPending: Boolean;
begin
  Result := (FDragged <> 0) and IsBusy(FDragged);
end;

procedure TTaskBoardController.MoveUndone(Id: Int64);
begin
  if FView <> nil then
    FView.MoveRolledBack(Id);
end;

procedure TTaskBoardController.BeginChange(Id: Int64);
begin
  FSending.Add(Id);
  ShowBusy(Id);
end;

procedure TTaskBoardController.EndChange(Id: Int64);
begin
  if not FSending.Remove(Id) then
    Exit;
  ShowBusy(Id);
  FView.RefreshDragCursors;
  FView.RestoreFocus;
end;

procedure TTaskBoardController.ReloadAfterChange(Id: Int64);
begin
  if not FIsOpen then
    Exit;
  FSending.Remove(Id);
  FOutdated.Add(Id);
  ShowBusy(Id);
  ReloadAll;
end;

procedure TTaskBoardController.ReloadAfterConflict(Id: Int64);
begin
  if FIsOpen then
    FView.ShowConflict(Id);
  ReloadAfterChange(Id);
end;

// A new task is a To do one.
procedure TTaskBoardController.ReloadAfterCreate;
begin
  if not FIsOpen then
    Exit;
  SelectTab(tsTodo);
  ReloadAll;
end;

function TTaskBoardController.CanDrag(Id: Int64): Boolean;
begin
  Result := FIsOpen and not FIsDragging and not IsBusy(Id) and not IsDragPending;
end;

function TTaskBoardController.StartDrag(Id: Int64): Boolean;
var
  Status: TTaskStatus;
begin
  Result := False;
  if not CanDrag(Id) then
    Exit;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    if FColumns[Status].Find(Id, FDrag) then
      Result := True;
  FIsDragging := Result;
end;

function TTaskBoardController.DropTarget(Status: TTaskStatus): TDropTarget;
begin
  if not FIsDragging or (Status = FDrag.Status) then
    Result := dtNone
  else if CanStep(FDrag.Status, Status) then
    Result := dtAllowed
  else
    Result := dtRefused;
end;

// By the number of the task, as it is now: a reload during the drag may have moved or removed
// it, and then nothing is sent.
function TTaskBoardController.EndDrag(HasTarget: Boolean; Target: TTaskStatus): Boolean;
var
  Task: TTaskItem;
begin
  if not FIsDragging then
    Exit(False);
  FIsDragging := False;
  Result := HasTarget and FColumns[FDrag.Status].Find(FDrag.Id, Task) and
    CanStep(Task.Status, Target) and CanDrag(Task.Id);
  FView.EndDrag;
  if Result then
    Move(Task, Target)
  else
    CancelledDrag;
end;

procedure TTaskBoardController.Move(const Task: TTaskItem; Target: TTaskStatus);
var
  Shown: TBoardMove;
  Kept: IShownMove;
  Moved: TTaskItem;
begin
  Moved := Task;
  Moved.Status := Target;
  Moved.Finished := 0;
  Shown := TBoardMove.Create;
  Kept := Shown;
  Shown.FOwner := Self;
  Shown.FKeepAlive := Self;
  Shown.FId := Task.Id;
  Shown.FLeaving := FColumns[Task.Status].ShowMove(Task, False);
  Shown.FArriving := FColumns[Target].ShowMove(Moved, True);
  FDragged := Task.Id;
  ShowAll;
  FView.RestoreFocus;
  FMover.Move(Task, Target, Kept);
  FView.RefreshDragCursors;
end;

// Nothing is sent; what arrived during the drag shows now.
procedure TTaskBoardController.CancelledDrag;
begin
  ShowAll;
  if not IsLoading then
    FView.RestoreFocus;
end;

procedure TTaskBoardController.CancelDrag;
begin
  if not FIsDragging then
    Exit;
  FIsDragging := False;
  FView.EndDrag;
  CancelledDrag;
end;

end.
