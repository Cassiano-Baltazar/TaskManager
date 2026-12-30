/// <summary> The board: its columns, the moves by drag and the screen that chooses between the
/// list and the board. </summary>
unit TaskBoardTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Generics.Collections, Models.ApiFailure,
  Models.Task, Models.TaskQuery, Models.ViewMode, Controllers.TaskChanges,
  Controllers.TaskFilters, Controllers.TaskList, Controllers.TaskBoard,
  Controllers.BoardColumn, Controllers.TaskActions, Controllers.TaskScreen, Fakes, TaskFakes;

type
  TFakeBoardView = class(TInterfacedObject, ITaskBoardView)
  public
    Columns: array[TTaskStatus] of TColumnState;
    Tab: TTaskStatus;
    Count: string;
    Reloading: Boolean;
    CursorRefreshes: Integer;
    Busy: TList<Int64>;
    Log: string;
    FocusRestores: Integer;
    Period: TPeriodState;
    constructor Create;
    destructor Destroy; override;
    function Ids(Status: TTaskStatus): string;
    procedure ShowColumn(Status: TTaskStatus; const State: TColumnState);
    procedure ShowTab(Status: TTaskStatus);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Value: Boolean);
    procedure RefreshDragCursors;
    procedure ScrollColumnToTop(Status: TTaskStatus);
    procedure EndDrag;
    procedure MoveRolledBack(Id: Int64);
    procedure ShowConflict(Id: Int64);
    procedure RestoreFocus;
  end;

  TFakeScreenView = class(TInterfacedObject, ITaskScreenView)
  public
    Mode: TTaskViewMode;
    procedure ShowViewMode(AMode: TTaskViewMode);
  end;

  /// <summary> The controllers of the board against a server that is a list of tasks, newest
  /// first. </summary>
  TBoardFixture = class
  protected
    FService: TFakeTaskService;
    FRunner: TFakeRunner;
    FNotifier: TFakeNotifier;
    FView: TFakeBoardView;
    FDialog: TFakeDeleteView;
    FFilters: ITaskFilters;
    FSending: ISendingTasks;
    FBoard: ITaskBoardController;
    FActions: ITaskActionsController;
    FServer: TList<TTaskItem>;
    FFailing: set of TTaskStatus;
    FKeep: TList<IInterface>;
    procedure Seed(Status: TTaskStatus; const Ids: array of Int64);
    procedure MoveOnServer(Id: Int64; Status: TTaskStatus);
    procedure RemoveOnServer(Id: Int64);
    function Page(Query: TTaskQuery): TTaskPage;
    function Drag(Id: Int64; Target: TTaskStatus): Boolean;
    function Totals: string;
  public
    [Setup]
    procedure Setup; virtual;
    [TearDown]
    procedure TearDown; virtual;
  end;

  [TestFixture]
  TBoardColumnsTests = class(TBoardFixture)
  public
    [Test]
    procedure Show_LoadsTwentyOfEachStatus_WithTheSharedSelection;
    [Test]
    procedure Show_OpensOnToDo_AndCountsWhenAllThreeAnswer;
    [Test]
    procedure Columns_LoadAndFailOnTheirOwn;
    [Test]
    procedure Reload_ThatFails_KeepsTheCardsAndTellsIt;
    [Test]
    procedure Retry_LoadsTheThreeAgain;
    [Test]
    procedure EmptyColumn_SaysWhetherItWasFiltered;
    [Test]
    procedure Filters_GoBackToTheFirstTwenty_ScrolledToTheTop;
    [Test]
    procedure Search_TrimmedAndAppliedOnTheThree;
    [Test]
    procedure LateAnswer_OfAnOlderCall_IsIgnored;
    [Test]
    procedure LoadMore_AddsTheNextPage_WithoutATaskTwice;
    [Test]
    procedure LoadMore_Running_IsShownAndSecondPressIgnored;
    [Test]
    procedure LoadMore_Failure_TellsAndOffersItAgain;
    [Test]
    procedure LoadMore_NothingNew_ReloadsTheColumn;
    [Test]
    procedure LoadMore_AnswerAfterAReload_IsIgnored;
    [Test]
    procedure Change_ReloadsAsManyPagesAsLoaded_UpToAHundred;
    [Test]
    procedure Change_WhileARestartIsUnanswered_StaysARestart;
    [Test]
    procedure Change_TaskBusyUntilTheThreeColumnsReload;
    [Test]
    procedure Create_SelectsToDo_ChangeKeepsTheTab;
    [Test]
    procedure Close_ForgetsTasksAndIgnoresLateAnswers;
  end;

  [TestFixture]
  TBoardDragTests = class(TBoardFixture)
  public
    [Setup]
    procedure Setup; override;
    [Test]
    procedure Drop_MovesToTheTopAtOnce_ChangesTheTotalsAndSends;
    [Test]
    procedure Drop_OneStepOnly_ForwardOrBack;
    [Test]
    procedure Drop_Refused_OwnColumnOrNowhere_SendsNothing;
    [Test]
    procedure Cancel_SendsNothing_EvenIfTheDragEndsAfterwards;
    [Test]
    procedure WhileDragging_AnswersWaitForTheEnd;
    [Test]
    procedure Drop_OfATaskGoneFromItsColumn_SendsNothing;
    [Test]
    procedure BusyCard_CannotBeDragged;
    [Test]
    procedure OneDraggedMoveAtATime_UntilItsReloadEnds;
    [Test]
    procedure Success_TheReloadTakesTheMoveOver;
    [Test]
    procedure Success_ReloadFails_CardStaysOnTopOfTheNewColumn;
    [Test]
    procedure Success_ServerShowsTheMoveInAnotherPage_CountedOnce;
    [Test]
    procedure Error500_CardBackWithTotals_NoReload;
    [Test]
    procedure Conflict_CardBack_ThenColumnsReloadToWhereItIs;
    [Test]
    procedure NotFound_TellsItAndRemovesTheCard;
    [Test]
    procedure LoadMoreAnswer_WhileSending_DoesNotBreakTheRollback;
    [Test]
    procedure OlderReloadAnswer_WhileSending_DoesNotTakeTheCardBack;
    [Test]
    procedure Rollback_AfterANewerReload_DoesNotBringAnOldMoveBack;
    [Test]
    procedure Rollback_WithoutANewerReload_RestoresTheOlderMove;
    [Test]
    procedure LoadMore_WithAConfirmedMoveHeld_ReloadsTheColumn;
    [Test]
    procedure Close_WhileDraggingOrSending_IsSafe;
    [Test]
    procedure HiddenAndShownAgain_TheDraggedMoveStillPends;
    [Test]
    procedure SettleSearch_OfAHiddenBoard_DoesNothing;
  end;

  [TestFixture]
  TTaskScreenTests = class(TBoardFixture)
  private
    FList: ITaskListController;
    FListView: TFakeTaskListView;
    FScreen: ITaskScreenController;
    FScreenView: TFakeScreenView;
    FSettings: TFakeSettings;
    procedure Compose(Mode: TTaskViewMode);
  public
    [TearDown]
    procedure TearDown; override;
    [Test]
    procedure Open_ShowsTheViewOfTheSettings;
    [Test]
    procedure Select_ChangesAndRemembers_OnlyWhenAnotherIsPressed;
    [Test]
    procedure Switching_KeepsSearchPriorityAndSort_AndDropsTheStatus;
    [Test]
    procedure Switching_LoadsAnewFromTheFirstPage;
    [Test]
    procedure Switching_WhileASearchIsTyped_SearchesForIt;
    [Test]
    procedure Switching_DuringAChange_TellsItAndReloadsTheViewOnScreen;
    [Test]
    procedure Close_ForgetsFiltersAndKeepsTheMode;
  end;

implementation

uses
  UI.Texts;

function Refusal(Status: Integer; const Message: string): TApiFailure;
begin
  Result := TApiFailure.Http(Status, Message, nil);
end;

{ TFakeBoardView }

constructor TFakeBoardView.Create;
begin
  inherited;
  Busy := TList<Int64>.Create;
end;

destructor TFakeBoardView.Destroy;
begin
  Busy.Free;
  inherited;
end;

function TFakeBoardView.Ids(Status: TTaskStatus): string;
var
  Task: TTaskItem;
begin
  Result := '';
  for Task in Columns[Status].Tasks do
    Result := Result + Task.Id.ToString + ' ';
  Result := Result.TrimRight;
end;

procedure TFakeBoardView.ShowColumn(Status: TTaskStatus; const State: TColumnState);
var
  Task: TTaskItem;
begin
  Columns[Status] := State;
  // A card shown anew is not busy until told so.
  for Task in State.Tasks do
    Busy.Remove(Task.Id);
end;

procedure TFakeBoardView.ShowTab(Status: TTaskStatus);
begin
  Tab := Status;
end;

procedure TFakeBoardView.ShowCount(const Text: string);
begin
  Count := Text;
end;

procedure TFakeBoardView.ShowReloading(Value: Boolean);
begin
  Reloading := Value;
end;

procedure TFakeBoardView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  const FiltersCaption: string; CanClear: Boolean);
begin
end;

procedure TFakeBoardView.ShowPeriod(const State: TPeriodState);
begin
  Period := State;
end;

procedure TFakeBoardView.SetTaskBusy(Id: Int64; Value: Boolean);
begin
  Busy.Remove(Id);
  if Value then
    Busy.Add(Id);
end;

procedure TFakeBoardView.RefreshDragCursors;
begin
  Inc(CursorRefreshes);
end;

procedure TFakeBoardView.ScrollColumnToTop(Status: TTaskStatus);
begin
  Log := Log + Format('top:%d ', [Ord(Status)]);
end;

procedure TFakeBoardView.EndDrag;
begin
  Log := Log + 'enddrag ';
end;

procedure TFakeBoardView.MoveRolledBack(Id: Int64);
begin
  Log := Log + Format('rolledback:%d ', [Id]);
end;

procedure TFakeBoardView.ShowConflict(Id: Int64);
begin
  Log := Log + Format('conflict:%d ', [Id]);
end;

procedure TFakeBoardView.RestoreFocus;
begin
  Inc(FocusRestores);
end;

procedure TFakeScreenView.ShowViewMode(AMode: TTaskViewMode);
begin
  Mode := AMode;
end;

{ TBoardFixture }

procedure TBoardFixture.Setup;
begin
  FKeep := TList<IInterface>.Create;
  FServer := TList<TTaskItem>.Create;
  FFailing := [];
  FService := TFakeTaskService.Create;
  FKeep.Add(FService);
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := Page(Query);
    end;
  FRunner := TFakeRunner.Create;
  FKeep.Add(FRunner);
  FNotifier := TFakeNotifier.Create;
  FKeep.Add(FNotifier);
  FView := TFakeBoardView.Create;
  FKeep.Add(FView);
  FDialog := TFakeDeleteView.Create;
  FKeep.Add(FDialog);
  FFilters := TTaskFilters.Create;
  FSending := TSendingTasks.Create;
  FBoard := TTaskBoardController.Create(FService, FRunner, FNotifier, FFilters, FSending);
  FBoard.Attach(FView);
  FActions := TTaskActionsController.Create(FService, FRunner, FNotifier, FBoard);
  FActions.Attach(FDialog);
  FBoard.SendThrough(FActions as ITaskMover);
end;

// Held calls refer back to the controllers, so they are dropped first.
procedure TBoardFixture.TearDown;
begin
  FRunner.Discard;
  FActions.Detach;
  FBoard.Detach;
  FActions := nil;
  FBoard := nil;
  FFilters := nil;
  FSending := nil;
  FService.OnList := nil;
  FServer.Free;
  FKeep.Free;
end;

procedure TBoardFixture.Seed(Status: TTaskStatus; const Ids: array of Int64);
var
  Id: Int64;
begin
  for Id in Ids do
    FServer.Add(ATask(Id, Status));
end;

procedure TBoardFixture.MoveOnServer(Id: Int64; Status: TTaskStatus);
var
  Index: Integer;
  Task: TTaskItem;
begin
  for Index := 0 to FServer.Count - 1 do
    if FServer[Index].Id = Id then
    begin
      Task := FServer[Index];
      Task.Status := Status;
      FServer[Index] := Task;
    end;
end;

procedure TBoardFixture.RemoveOnServer(Id: Int64);
var
  Index: Integer;
begin
  for Index := FServer.Count - 1 downto 0 do
    if FServer[Index].Id = Id then
      FServer.Delete(Index);
end;

function TBoardFixture.Page(Query: TTaskQuery): TTaskPage;
var
  Task: TTaskItem;
  Matching: TArray<TTaskItem>;
  Index: Integer;
begin
  if (Query.Status <> NoFilter) and (TTaskStatus(Query.Status) in FFailing) then
    raise EApiFailure.Create(Refusal(500, 'Broken.'));
  Matching := nil;
  for Task in FServer do
    if (Query.Status = NoFilter) or (Ord(Task.Status) = Query.Status) then
      Matching := Matching + [Task];
  Result := Default(TTaskPage);
  Result.PageIndex := Query.PageIndex;
  Result.TotalResults := Length(Matching);
  Result.TotalPages := (Length(Matching) + Query.PageSize - 1) div Query.PageSize;
  for Index := (Query.PageIndex - 1) * Query.PageSize to
    Query.PageIndex * Query.PageSize - 1 do
    if Index < Length(Matching) then
      Result.Items := Result.Items + [Matching[Index]];
end;

function TBoardFixture.Drag(Id: Int64; Target: TTaskStatus): Boolean;
begin
  Assert.IsTrue(FBoard.StartDrag(Id), 'the drag did not start');
  Result := FBoard.EndDrag(True, Target);
end;

function TBoardFixture.Totals: string;
begin
  Result := Format('%d %d %d', [FView.Columns[tsTodo].Total, FView.Columns[tsDoing].Total,
    FView.Columns[tsDone].Total]);
end;

{ TBoardColumnsTests }

procedure TBoardColumnsTests.Show_LoadsTwentyOfEachStatus_WithTheSharedSelection;
var
  Index: Integer;
begin
  FFilters.SetPriority(2);
  FFilters.SetSort(soDescription);
  FBoard.Show;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  for Index := 0 to 2 do
  begin
    Assert.AreEqual(Index, FService.Queries[Index].Status);
    Assert.AreEqual(2, FService.Queries[Index].Priority);
    Assert.AreEqual(Ord(soDescription), Ord(FService.Queries[Index].Sort));
    Assert.AreEqual(20, FService.Queries[Index].PageSize);
    Assert.AreEqual(1, FService.Queries[Index].PageIndex);
  end;
end;

procedure TBoardColumnsTests.Show_OpensOnToDo_AndCountsWhenAllThreeAnswer;
begin
  Seed(tsTodo, [1, 2, 3]);
  Seed(tsDoing, [4]);
  Seed(tsDone, [5, 6]);
  FRunner.Deferred := True;
  FBoard.Show;
  Assert.AreEqual(Ord(tsTodo), Ord(FView.Tab));
  Assert.AreEqual(Ord(cpLoading), Ord(FView.Columns[tsDone].Phase));
  Assert.AreEqual(UnknownTotal, FView.Columns[tsDone].Total);
  FRunner.FlushFirst;
  FRunner.FlushFirst;
  Assert.AreEqual('', FView.Count);
  Assert.AreEqual('1 2 3', FView.Ids(tsTodo));
  FRunner.FlushFirst;
  Assert.AreEqual(STextListCount.Replace('{count}', '6'), FView.Count);
  Assert.IsFalse(FView.Reloading);
end;

procedure TBoardColumnsTests.Columns_LoadAndFailOnTheirOwn;
begin
  Seed(tsTodo, [1]);
  FFailing := [tsDoing];
  FBoard.Show;
  Assert.AreEqual(Ord(cpTasks), Ord(FView.Columns[tsTodo].Phase));
  Assert.AreEqual(Ord(cpFailed), Ord(FView.Columns[tsDoing].Phase));
  Assert.AreEqual('Broken.', FView.Columns[tsDoing].Message);
  Assert.AreEqual(Ord(cpEmpty), Ord(FView.Columns[tsDone].Phase));
  Assert.AreEqual('', FView.Count);
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TBoardColumnsTests.Reload_ThatFails_KeepsTheCardsAndTellsIt;
begin
  Seed(tsTodo, [1]);
  FBoard.Show;
  FFailing := [tsTodo];
  FBoard.Reload;
  Assert.AreEqual('1', FView.Ids(tsTodo));
  Assert.AreEqual('error:Broken. ', FNotifier.Messages);
  Assert.IsFalse(FView.Reloading);
end;

procedure TBoardColumnsTests.Retry_LoadsTheThreeAgain;
begin
  FFailing := [tsDoing];
  FBoard.Show;
  FFailing := [];
  Seed(tsDoing, [4]);
  FService.Queries.Clear;
  FBoard.Retry;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual('4', FView.Ids(tsDoing));
end;

procedure TBoardColumnsTests.EmptyColumn_SaysWhetherItWasFiltered;
begin
  FBoard.Show;
  Assert.AreEqual(STextBoardEmptyColumn, FView.Columns[tsDone].EmptyText);
  FBoard.SetPriorityFilter(1);
  Assert.AreEqual(STextNoResultsTitle, FView.Columns[tsDone].EmptyText);
end;

procedure TBoardColumnsTests.Filters_GoBackToTheFirstTwenty_ScrolledToTheTop;
var
  Index: Integer;
begin
  for Index := 1 to 45 do
    Seed(tsTodo, [Index]);
  FBoard.Show;
  FBoard.LoadMore(tsTodo);
  FService.Queries.Clear;
  FView.Log := '';
  FBoard.SetSort(soOldest);
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual(20, FService.Queries[0].PageSize);
  Assert.AreEqual(20, Integer(Length(FView.Columns[tsTodo].Tasks)));
  Assert.AreEqual('top:0 top:1 top:2 ', FView.Log);
end;

procedure TBoardColumnsTests.Search_TrimmedAndAppliedOnTheThree;
begin
  FBoard.Show;
  FService.Queries.Clear;
  FBoard.TypeSearch('  milk ');
  Assert.AreEqual(0, Integer(FService.Queries.Count));
  FBoard.SettleSearch;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual('milk', FService.Queries[2].Search);
  FBoard.SettleSearch;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

procedure TBoardColumnsTests.LateAnswer_OfAnOlderCall_IsIgnored;
begin
  Seed(tsTodo, [1]);
  FRunner.HoldAnswers := True;
  FBoard.Show;
  Seed(tsTodo, [2]);
  FBoard.SetSort(soOldest);
  // The newest answers first, the older ones after.
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.Flush;
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
end;

procedure TBoardColumnsTests.LoadMore_AddsTheNextPage_WithoutATaskTwice;
var
  Index: Integer;
begin
  for Index := 1 to 30 do
    Seed(tsDone, [Index]);
  FBoard.Show;
  Assert.IsTrue(FView.Columns[tsDone].HasMore);
  // A task created meanwhile pushes one already shown into the second page.
  FServer.Insert(0, ATask(99, tsDone));
  FBoard.LoadMore(tsDone);
  Assert.AreEqual(2, FService.Last.PageIndex);
  Assert.AreEqual(20, FService.Last.PageSize);
  Assert.AreEqual(30, Integer(Length(FView.Columns[tsDone].Tasks)));
  Assert.AreEqual(31, FView.Columns[tsDone].Total);
  Assert.IsFalse(FView.Columns[tsDone].HasMore and FView.Columns[tsDone].LoadingMore);
end;

procedure TBoardColumnsTests.LoadMore_Running_IsShownAndSecondPressIgnored;
var
  Index: Integer;
begin
  for Index := 1 to 30 do
    Seed(tsDone, [Index]);
  FBoard.Show;
  FRunner.Deferred := True;
  FBoard.LoadMore(tsDone);
  Assert.IsTrue(FView.Columns[tsDone].LoadingMore);
  FBoard.LoadMore(tsDone);
  FService.Queries.Clear;
  FRunner.Flush;
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.IsFalse(FView.Columns[tsDone].LoadingMore);
  Assert.IsFalse(FView.Columns[tsDone].HasMore);
end;

procedure TBoardColumnsTests.LoadMore_Failure_TellsAndOffersItAgain;
var
  Index: Integer;
begin
  for Index := 1 to 30 do
    Seed(tsDone, [Index]);
  FBoard.Show;
  FFailing := [tsDone];
  FBoard.LoadMore(tsDone);
  Assert.AreEqual('error:Broken. ', FNotifier.Messages);
  Assert.IsFalse(FView.Columns[tsDone].LoadingMore);
  Assert.IsTrue(FView.Columns[tsDone].HasMore);
  Assert.AreEqual(20, Integer(Length(FView.Columns[tsDone].Tasks)));
end;

procedure TBoardColumnsTests.LoadMore_NothingNew_ReloadsTheColumn;
var
  Index: Integer;
begin
  for Index := 1 to 21 do
    Seed(tsDone, [Index]);
  FBoard.Show;
  // One leaves and one arrives on top: the second page holds only what is already shown.
  RemoveOnServer(21);
  FServer.Insert(0, ATask(50, tsDone));
  FService.Queries.Clear;
  FBoard.LoadMore(tsDone);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.AreEqual(40, FService.Last.PageSize);
  Assert.IsTrue(FView.Ids(tsDone).StartsWith('50 1 2'));
end;

procedure TBoardColumnsTests.LoadMore_AnswerAfterAReload_IsIgnored;
var
  Index: Integer;
begin
  for Index := 1 to 45 do
    Seed(tsDone, [Index]);
  FBoard.Show;
  FRunner.HoldAnswers := True;
  FBoard.LoadMore(tsDone);
  FBoard.Reload;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.Flush;
  Assert.AreEqual(20, Integer(Length(FView.Columns[tsDone].Tasks)));
  Assert.IsFalse(FView.Columns[tsDone].LoadingMore);
end;

procedure TBoardColumnsTests.Change_ReloadsAsManyPagesAsLoaded_UpToAHundred;
var
  Index: Integer;
begin
  for Index := 1 to 130 do
    Seed(tsTodo, [Index]);
  FBoard.Show;
  FBoard.LoadMore(tsTodo);
  FService.Queries.Clear;
  FBoard.Reload;
  Assert.AreEqual(40, FService.Queries[0].PageSize);
  Assert.AreEqual(20, FService.Queries[1].PageSize);
  for Index := 1 to 4 do
    FBoard.LoadMore(tsTodo);
  Assert.AreEqual(120, Integer(Length(FView.Columns[tsTodo].Tasks)));
  FService.Queries.Clear;
  FBoard.Reload;
  Assert.AreEqual(100, FService.Queries[0].PageSize);
  Assert.AreEqual(100, Integer(Length(FView.Columns[tsTodo].Tasks)));
  FBoard.LoadMore(tsTodo);
  Assert.AreEqual(6, FService.Last.PageIndex);
end;

procedure TBoardColumnsTests.Change_WhileARestartIsUnanswered_StaysARestart;
var
  Index: Integer;
begin
  for Index := 1 to 45 do
    Seed(tsTodo, [Index]);
  FBoard.Show;
  FBoard.LoadMore(tsTodo);
  FRunner.Deferred := True;
  FBoard.SetSort(soOldest);
  FBoard.Reload;
  FView.Log := '';
  FService.Queries.Clear;
  FRunner.Flush;
  Assert.AreEqual(20, FService.Last.PageSize);
  Assert.AreEqual('top:0 top:1 top:2 ', FView.Log);
end;

procedure TBoardColumnsTests.Change_TaskBusyUntilTheThreeColumnsReload;
begin
  Seed(tsTodo, [1, 2]);
  FBoard.Show;
  FRunner.Deferred := True;
  FActions.Advance(ATask(1));
  Assert.IsTrue(FView.Busy.Contains(1));
  FRunner.FlushFirst;
  Assert.AreEqual('status:1=1 ', FService.Changes);
  MoveOnServer(1, tsDoing);
  FView.FocusRestores := 0;
  FRunner.FlushFirst;
  FRunner.FlushFirst;
  Assert.IsTrue(FBoard.IsBusy(1), 'until the third column answers');
  Assert.AreEqual(0, FView.FocusRestores);
  Assert.IsTrue(FView.Reloading);
  FRunner.FlushFirst;
  Assert.IsFalse(FBoard.IsBusy(1));
  Assert.IsFalse(FView.Busy.Contains(1));
  Assert.AreEqual(1, FView.FocusRestores);
  Assert.AreEqual('1', FView.Ids(tsDoing));
end;

procedure TBoardColumnsTests.Create_SelectsToDo_ChangeKeepsTheTab;
begin
  Seed(tsDoing, [1]);
  FBoard.Show;
  FBoard.SelectTab(tsDoing);
  FActions.Advance(ATask(1, tsDoing));
  Assert.AreEqual(Ord(tsDoing), Ord(FView.Tab));
  FBoard.ReloadAfterCreate;
  Assert.AreEqual(Ord(tsTodo), Ord(FView.Tab));
end;

procedure TBoardColumnsTests.Close_ForgetsTasksAndIgnoresLateAnswers;
begin
  Seed(tsTodo, [1]);
  FBoard.Show;
  FRunner.Deferred := True;
  FBoard.Reload;
  FBoard.Close;
  FRunner.Flush;
  Assert.AreEqual('', FView.Ids(tsTodo));
  Assert.AreEqual('', FView.Count);
  Assert.AreEqual('', FNotifier.Messages);
end;

{ TBoardDragTests }

procedure TBoardDragTests.Setup;
begin
  inherited;
  Seed(tsTodo, [1, 2]);
  Seed(tsDoing, [3]);
  Seed(tsDone, [4]);
  FBoard.Show;
  FView.Log := '';
  FService.Queries.Clear;
end;

procedure TBoardDragTests.Drop_MovesToTheTopAtOnce_ChangesTheTotalsAndSends;
begin
  FRunner.HoldAnswers := True;
  Assert.IsTrue(Drag(2, tsDoing));
  Assert.AreEqual('1', FView.Ids(tsTodo));
  Assert.AreEqual('2 3', FView.Ids(tsDoing));
  Assert.AreEqual('1 2 1', Totals);
  Assert.AreEqual(Ord(tsDoing), Ord(FView.Columns[tsDoing].Tasks[0].Status));
  Assert.IsTrue(FView.Busy.Contains(2));
  Assert.AreEqual('status:2=1 ', FService.Changes);
  Assert.AreEqual('enddrag top:1 ', FView.Log);
end;

procedure TBoardDragTests.Drop_OneStepOnly_ForwardOrBack;
begin
  Assert.IsTrue(FBoard.StartDrag(3));
  Assert.AreEqual(Ord(dtNone), Ord(FBoard.DropTarget(tsDoing)));
  Assert.AreEqual(Ord(dtAllowed), Ord(FBoard.DropTarget(tsTodo)));
  Assert.AreEqual(Ord(dtAllowed), Ord(FBoard.DropTarget(tsDone)));
  FBoard.CancelDrag;
  Assert.AreEqual(Ord(dtNone), Ord(FBoard.DropTarget(tsDone)));
  Assert.IsTrue(FBoard.StartDrag(1));
  Assert.AreEqual(Ord(dtRefused), Ord(FBoard.DropTarget(tsDone)));
  FBoard.CancelDrag;
  Assert.IsTrue(FBoard.StartDrag(4));
  Assert.AreEqual(Ord(dtRefused), Ord(FBoard.DropTarget(tsTodo)));
  FBoard.CancelDrag;
end;

procedure TBoardDragTests.Drop_Refused_OwnColumnOrNowhere_SendsNothing;
begin
  Assert.IsFalse(Drag(1, tsDone));
  Assert.IsFalse(Drag(1, tsTodo));
  Assert.IsTrue(FBoard.StartDrag(1));
  Assert.IsFalse(FBoard.EndDrag(False, tsTodo));
  Assert.AreEqual('', FService.Changes);
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
  Assert.AreEqual('enddrag enddrag enddrag ', FView.Log);
end;

procedure TBoardDragTests.Cancel_SendsNothing_EvenIfTheDragEndsAfterwards;
begin
  Assert.IsTrue(FBoard.StartDrag(1));
  FBoard.CancelDrag;
  FBoard.CancelDrag;
  Assert.IsFalse(FBoard.EndDrag(True, tsDoing));
  Assert.AreEqual('', FService.Changes);
  Assert.AreEqual('enddrag ', FView.Log);
end;

procedure TBoardDragTests.WhileDragging_AnswersWaitForTheEnd;
begin
  Assert.IsTrue(FBoard.StartDrag(1));
  Seed(tsTodo, [9]);
  FBoard.Reload;
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
  FBoard.CancelDrag;
  Assert.AreEqual('1 2 9', FView.Ids(tsTodo));
end;

procedure TBoardDragTests.Drop_OfATaskGoneFromItsColumn_SendsNothing;
begin
  Assert.IsTrue(FBoard.StartDrag(1));
  MoveOnServer(1, tsDoing);
  FBoard.Reload;
  Assert.IsFalse(FBoard.EndDrag(True, tsDoing));
  Assert.IsTrue(FBoard.StartDrag(2));
  RemoveOnServer(2);
  FBoard.Reload;
  Assert.IsFalse(FBoard.EndDrag(True, tsDoing));
  Assert.AreEqual('', FService.Changes);
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  Assert.AreEqual('0 2 1', Totals);
end;

procedure TBoardDragTests.BusyCard_CannotBeDragged;
begin
  FRunner.HoldAnswers := True;
  FActions.Advance(ATask(1));
  Assert.IsFalse(FBoard.CanDrag(1));
  Assert.IsFalse(FBoard.StartDrag(1));
  Assert.IsTrue(FBoard.CanDrag(2));
end;

procedure TBoardDragTests.OneDraggedMoveAtATime_UntilItsReloadEnds;
var
  Refreshes: Integer;
begin
  FRunner.Deferred := True;
  Assert.IsTrue(Drag(1, tsDoing));
  Assert.IsFalse(FBoard.StartDrag(2));
  MoveOnServer(1, tsDoing);
  FRunner.FlushFirst;
  Assert.IsFalse(FBoard.StartDrag(2), 'the columns are still loading');
  Refreshes := FView.CursorRefreshes;
  FRunner.Flush;
  Assert.IsTrue(FView.CursorRefreshes > Refreshes, 'the view is told to show it');
  Assert.IsTrue(FBoard.StartDrag(2));
  FBoard.CancelDrag;
end;

procedure TBoardDragTests.Success_TheReloadTakesTheMoveOver;
begin
  FRunner.Deferred := True;
  Drag(1, tsDoing);
  // Where the sort order puts it: after the one there already.
  RemoveOnServer(1);
  Seed(tsDoing, [1]);
  FRunner.Flush;
  Assert.AreEqual('3 1', FView.Ids(tsDoing));
  Assert.AreEqual('2', FView.Ids(tsTodo));
  Assert.AreEqual('1 2 1', Totals);
  Assert.AreEqual('ok:' + STextToastStatus.Replace('{status}', STextStatusDoing) + ' ',
    FNotifier.Messages);
end;

procedure TBoardDragTests.Success_ReloadFails_CardStaysOnTopOfTheNewColumn;
begin
  FFailing := [tsTodo, tsDoing, tsDone];
  Drag(1, tsDoing);
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  Assert.AreEqual('2', FView.Ids(tsTodo));
  Assert.AreEqual('1 2 1', Totals);
  Assert.IsFalse(FBoard.IsBusy(1));
  Assert.IsTrue(FBoard.CanDrag(2));
end;

procedure TBoardDragTests.Success_ServerShowsTheMoveInAnotherPage_CountedOnce;
begin
  FRunner.Deferred := True;
  Drag(1, tsDoing);
  // The API has it done already, and only that column fails to reload.
  MoveOnServer(1, tsDoing);
  FFailing := [tsTodo];
  FRunner.Flush;
  Assert.AreEqual('1 2 1', Totals);
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  Assert.AreEqual('2', FView.Ids(tsTodo));
end;

procedure TBoardDragTests.Error500_CardBackWithTotals_NoReload;
begin
  FService.Failure := Refusal(500, 'Broken.');
  Drag(1, tsDoing);
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
  Assert.AreEqual('3', FView.Ids(tsDoing));
  Assert.AreEqual('2 1 1', Totals);
  Assert.AreEqual(0, Integer(FService.Queries.Count));
  Assert.AreEqual('error:Broken. ', FNotifier.Messages);
  Assert.IsTrue(FView.Log.Contains('rolledback:1 '));
  Assert.IsFalse(FView.Busy.Contains(1));
  Assert.IsTrue(FBoard.CanDrag(2));
end;

procedure TBoardDragTests.Conflict_CardBack_ThenColumnsReloadToWhereItIs;
begin
  FRunner.Deferred := True;
  FService.Failure := Refusal(409, 'Changed by someone else.');
  Drag(1, tsDoing);
  MoveOnServer(1, tsDone);
  FRunner.FlushFirst;
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
  Assert.IsTrue(FView.Log.Contains('rolledback:1 conflict:1 '));
  FRunner.Flush;
  Assert.AreEqual('2', FView.Ids(tsTodo));
  Assert.AreEqual('1 4', FView.Ids(tsDone));
  Assert.AreEqual('1 1 2', Totals);
end;

procedure TBoardDragTests.NotFound_TellsItAndRemovesTheCard;
begin
  FRunner.Deferred := True;
  FService.Failure := Refusal(404, 'Task not found.');
  Drag(1, tsDoing);
  RemoveOnServer(1);
  FRunner.Flush;
  Assert.AreEqual('error:' + STextErrorNotFound + ' ', FNotifier.Messages);
  Assert.AreEqual('1 1 1', Totals);
  Assert.AreEqual('2', FView.Ids(tsTodo));
end;

procedure TBoardDragTests.LoadMoreAnswer_WhileSending_DoesNotBreakTheRollback;
var
  Index: Integer;
begin
  for Index := 101 to 125 do
    Seed(tsTodo, [Index]);
  FBoard.Show;
  FRunner.HoldAnswers := True;
  FService.Failure := Refusal(500, 'Broken.');
  Drag(1, tsDoing);
  FBoard.LoadMore(tsTodo);
  FRunner.FlushLast;
  Assert.AreEqual(Ord(tsDoing), Ord(FView.Columns[tsDoing].Tasks[0].Status));
  Assert.IsFalse(FView.Ids(tsTodo).StartsWith('1 '), 'the card stays in its new column');
  Assert.AreEqual(26, FView.Columns[tsTodo].Total);
  FRunner.Flush;
  Assert.IsTrue(FView.Ids(tsTodo).StartsWith('1 2 '));
  Assert.AreEqual(27, FView.Columns[tsTodo].Total);
  Assert.AreEqual(27, Integer(Length(FView.Columns[tsTodo].Tasks)));
  Assert.AreEqual('3', FView.Ids(tsDoing));
end;

procedure TBoardDragTests.OlderReloadAnswer_WhileSending_DoesNotTakeTheCardBack;
begin
  FRunner.HoldAnswers := True;
  FBoard.Reload;
  Drag(1, tsDoing);
  FRunner.FlushFirst;
  FRunner.FlushFirst;
  FRunner.FlushFirst;
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  Assert.AreEqual('2', FView.Ids(tsTodo));
  Assert.AreEqual('1 2 1', Totals);
  FRunner.Discard;
end;

procedure TBoardDragTests.Rollback_AfterANewerReload_DoesNotBringAnOldMoveBack;
begin
  // A first move is confirmed and its reload fails, so it is held.
  FFailing := [tsTodo, tsDoing, tsDone];
  Drag(1, tsDoing);
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  // A second one is refused after a reload showed what another user did meanwhile.
  FFailing := [];
  FRunner.HoldAnswers := True;
  FService.Failure := Refusal(500, 'Broken.');
  Drag(1, tsDone);
  MoveOnServer(1, tsTodo);
  FBoard.Reload;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.Flush;
  Assert.AreEqual('3', FView.Ids(tsDoing));
  Assert.AreEqual('1 2', FView.Ids(tsTodo));
  Assert.AreEqual('2 1 1', Totals);
end;

procedure TBoardDragTests.Rollback_WithoutANewerReload_RestoresTheOlderMove;
begin
  FFailing := [tsTodo, tsDoing, tsDone];
  Drag(1, tsDoing);
  FService.Failure := Refusal(500, 'Broken.');
  Drag(1, tsDone);
  Assert.AreEqual('1 3', FView.Ids(tsDoing));
  Assert.AreEqual('2', FView.Ids(tsTodo));
  Assert.AreEqual('4', FView.Ids(tsDone));
  Assert.AreEqual('1 2 1', Totals);
end;

procedure TBoardDragTests.LoadMore_WithAConfirmedMoveHeld_ReloadsTheColumn;
var
  Index: Integer;
begin
  for Index := 101 to 125 do
    Seed(tsTodo, [Index]);
  FBoard.Show;
  FRunner.Deferred := True;
  Drag(1, tsDoing);
  MoveOnServer(1, tsDoing);
  FFailing := [tsTodo];
  FRunner.Flush;
  FFailing := [];
  FRunner.Deferred := False;
  FService.Queries.Clear;
  FBoard.LoadMore(tsTodo);
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.AreEqual(1, FService.Last.PageIndex);
  Assert.AreEqual(20, FService.Last.PageSize);
end;

procedure TBoardDragTests.Close_WhileDraggingOrSending_IsSafe;
begin
  Assert.IsTrue(FBoard.StartDrag(1));
  FBoard.Close;
  Assert.IsFalse(FBoard.EndDrag(True, tsDoing));
  FBoard.Show;
  FRunner.Deferred := True;
  Drag(1, tsDoing);
  FActions.Close;
  FBoard.Close;
  FRunner.Flush;
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('', FView.Ids(tsDoing));
end;

// Back from the list while the move is still being sent.
procedure TBoardDragTests.HiddenAndShownAgain_TheDraggedMoveStillPends;
begin
  FRunner.HoldAnswers := True;
  Drag(1, tsDoing);
  FBoard.Hide;
  FBoard.Show;
  FRunner.FlushLast;
  FRunner.FlushLast;
  FRunner.FlushLast;
  Assert.IsFalse(FBoard.CanDrag(2), 'while the first is sent');
  FRunner.Flush;
  Assert.IsTrue(FBoard.CanDrag(2), 'once it is done');
end;

procedure TBoardDragTests.SettleSearch_OfAHiddenBoard_DoesNothing;
begin
  FBoard.Hide;
  FFilters.TypeSearch('milk');
  FBoard.SettleSearch;
  Assert.IsTrue(FFilters.HasPendingSearch);
end;

{ TTaskScreenTests }

procedure TTaskScreenTests.Compose(Mode: TTaskViewMode);
begin
  FSettings := TFakeSettings.Create;
  FSettings.Mode := Mode;
  FKeep.Add(FSettings);
  FListView := TFakeTaskListView.Create;
  FKeep.Add(FListView);
  FScreenView := TFakeScreenView.Create;
  FKeep.Add(FScreenView);
  FList := TTaskListController.Create(FService, FRunner, FNotifier, FFilters, FSending);
  FList.Attach(FListView);
  FScreen := TTaskScreenController.Create(FList, FBoard, FFilters, FSending, FSettings);
  FScreen.Attach(FScreenView);
  FActions.Detach;
  FActions := TTaskActionsController.Create(FService, FRunner, FNotifier, FScreen);
  FActions.Attach(FDialog);
  FBoard.SendThrough(FActions as ITaskMover);
end;

procedure TTaskScreenTests.TearDown;
begin
  FRunner.Discard;
  FScreen.Detach;
  FList.Detach;
  FScreen := nil;
  FList := nil;
  inherited;
end;

procedure TTaskScreenTests.Open_ShowsTheViewOfTheSettings;
begin
  Compose(vmBoard);
  Assert.AreEqual(Ord(vmBoard), Ord(FScreenView.Mode));
  Assert.AreEqual(0, Integer(FService.Queries.Count));
  FScreen.Open;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual(0, FSettings.ModeWrites);
end;

procedure TTaskScreenTests.Switching_WhileASearchIsTyped_SearchesForIt;
var
  Query: TTaskQuery;
begin
  Compose(vmList);
  FScreen.Open;
  FList.TypeSearch('milk');
  FService.Queries.Clear;
  FScreen.Select(vmBoard);
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  for Query in FService.Queries do
    Assert.AreEqual('milk', Query.Search);
end;

procedure TTaskScreenTests.Select_ChangesAndRemembers_OnlyWhenAnotherIsPressed;
begin
  Compose(vmList);
  FScreen.Open;
  FService.Queries.Clear;
  FScreen.Select(vmList);
  Assert.AreEqual(0, Integer(FService.Queries.Count));
  Assert.AreEqual(0, FSettings.ModeWrites);
  FScreen.Select(vmBoard);
  Assert.AreEqual(1, FSettings.ModeWrites);
  Assert.AreEqual(Ord(vmBoard), Ord(FSettings.Mode));
  Assert.AreEqual(Ord(vmBoard), Ord(FScreenView.Mode));
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

procedure TTaskScreenTests.Switching_KeepsSearchPriorityAndSort_AndDropsTheStatus;
begin
  Compose(vmList);
  FScreen.Open;
  FList.TypeSearch('milk');
  FList.SearchNow;
  FList.SetStatusFilter(2);
  FList.SetPriorityFilter(1);
  FList.SetSort(soDescription);
  FScreen.Select(vmBoard);
  Assert.AreEqual('milk', FService.Last.Search);
  Assert.AreEqual(1, FService.Last.Priority);
  Assert.AreEqual(Ord(soDescription), Ord(FService.Last.Sort));
  Assert.AreEqual(STextListFiltersActive.Replace('{count}', '1'), FFilters.Caption);
  FBoard.SetSort(soOldest);
  FScreen.Select(vmList);
  Assert.AreEqual(NoFilter, FService.Last.Status);
  Assert.AreEqual(Ord(soOldest), Ord(FService.Last.Sort));
  Assert.AreEqual('milk', FListView.SearchText);
end;

procedure TTaskScreenTests.Switching_LoadsAnewFromTheFirstPage;
var
  Index: Integer;
begin
  for Index := 1 to 45 do
    Seed(tsTodo, [Index]);
  Compose(vmList);
  FScreen.Open;
  FList.NextPage;
  FScreen.Select(vmBoard);
  FBoard.LoadMore(tsTodo);
  FBoard.SelectTab(tsDone);
  FScreen.Select(vmList);
  Assert.AreEqual(1, FService.Last.PageIndex);
  FScreen.Select(vmBoard);
  Assert.AreEqual(20, Integer(Length(FView.Columns[tsTodo].Tasks)));
  Assert.AreEqual(Ord(tsTodo), Ord(FView.Tab));
end;

procedure TTaskScreenTests.Switching_DuringAChange_TellsItAndReloadsTheViewOnScreen;
begin
  Seed(tsTodo, [1, 2]);
  Compose(vmList);
  FScreen.Open;
  FRunner.Deferred := True;
  FActions.Advance(ATask(1));
  FScreen.Select(vmBoard);
  Assert.IsTrue(FScreen.IsBusy(1), 'still being sent');
  FService.Queries.Clear;
  FRunner.FlushFirst;
  Assert.AreEqual('ok:' + STextToastStatus.Replace('{status}', STextStatusDoing) + ' ',
    FNotifier.Messages);
  FRunner.Flush;
  Assert.IsFalse(FScreen.IsBusy(1));
  Assert.IsFalse(FView.Busy.Contains(1));
end;

procedure TTaskScreenTests.Close_ForgetsFiltersAndKeepsTheMode;
begin
  Compose(vmBoard);
  FScreen.Open;
  FBoard.SetPriorityFilter(1);
  FScreen.Close;
  Assert.AreEqual(NoFilter, FFilters.Query.Priority);
  Assert.AreEqual(Ord(vmBoard), Ord(FScreen.Mode));
  FScreen.Open;
  Assert.AreEqual(NoFilter, FService.Last.Priority);
end;

initialization
  TDUnitX.RegisterTestFixture(TBoardColumnsTests);
  TDUnitX.RegisterTestFixture(TBoardDragTests);
  TDUnitX.RegisterTestFixture(TTaskScreenTests);

end.
