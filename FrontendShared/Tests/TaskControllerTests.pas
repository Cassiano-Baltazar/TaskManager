unit TaskControllerTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Models.ApiFailure, Models.Task, Models.TaskQuery,
  Controllers.TaskList, Controllers.TaskActions, Controllers.TaskChanges,
  Controllers.TaskFilters, Fakes, TaskFakes;

type
  [TestFixture]
  TTaskControllerTests = class
  private
    FService: TFakeTaskService;
    FView: TFakeTaskListView;
    FViewReference: ITaskListView;
    FDialog: TFakeDeleteView;
    FDialogReference: IDeleteView;
    FNotifier: TFakeNotifier;
    FRunner: TFakeRunner;
    FList: ITaskListController;
    FActions: ITaskActionsController;
    FNotifierReference: IInterface;
    FServiceReference: IInterface;
    FRunnerReference: IInterface;
    procedure AnswerPages(TotalPages: Integer);
    procedure FailNextList(const Failure: TApiFailure);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Show_LoadsTheFirstPageNewestFirst;
    [Test]
    procedure SettleSearch_OfAHiddenList_DoesNothing;
    [Test]
    procedure Show_FirstLoadRunning_ShowsLoading;
    [Test]
    procedure Load_NoTasksAtAll_IsEmpty;
    [Test]
    procedure Load_NothingForTheFilters_IsNoMatch;
    [Test]
    procedure Load_FirstOneFails_ShowsTheMessageAndRetries;
    [Test]
    procedure Load_ReloadFails_KeepsTheListAndTells;
    [Test]
    procedure Load_BadRequest_ShowsTheFirstFieldMessage;
    [Test]
    procedure Search_AppliesWhenSettledAndOnlyIfChanged;
    [Test]
    procedure Search_Enter_AppliesTrimmedAtOnce;
    [Test]
    procedure Filters_CountAndClear_KeepTheSorting;
    [Test]
    procedure Filters_SameValueAgain_DoesNotLoad;
    [Test]
    procedure Paging_WalksAndScrollsToTheTop;
    [Test]
    procedure Paging_WhileLoading_CountsOnce;
    [Test]
    procedure Paging_Failed_NextReloadAsksForThePageOnScreen;
    [Test]
    procedure Load_EmptyPageBeyondTheLast_LoadsTheLast;
    [Test]
    procedure Load_OlderAnswerLate_IsIgnored;
    [Test]
    procedure Load_AnswerAfterClose_IsIgnored;
    [Test]
    procedure Load_SessionEnded_SaysNothing;
    [Test]
    [TestCase('start', '0,1')]
    [TestCase('complete', '1,2')]
    [TestCase('reopen', '2,1')]
    procedure Advance_SendsTheNextStatusAndReloads(Status, Target: Integer);
    [Test]
    procedure Advance_Twice_CountsOnceUntilTheListIsUpToDate;
    [Test]
    procedure Advance_Conflict_TellsAndReloads;
    [Test]
    procedure Advance_NetworkFailure_TellsAndFreesTheTask;
    [Test]
    procedure Advance_NotFound_SaysTheTaskIsGone;
    [Test]
    procedure Delete_AsksAndRemovesOnConfirm;
    [Test]
    procedure Delete_ConfirmTwice_RemovesOnce;
    [Test]
    procedure Delete_WhileDeleting_CannotBeCancelled;
    [Test]
    procedure Delete_Cancelled_DoesNothing;
    [Test]
    procedure Delete_Failed_ClosesTheDialogAndTells;
    [Test]
    procedure Filter_OnAnotherPage_StartsAtTheFirst;
    [Test]
    procedure Load_PageEmptied_LoadsTheLastThereIs;
    [Test]
    procedure Load_FailedFilterChange_IsRetriedFromItsFirstPage;
    [Test]
    procedure Paging_Failed_TheNextLoadDoesNotScroll;
    [Test]
    procedure Change_InFlight_StaysBusyAfterAnotherLoad;
    [Test]
    procedure Close_LeavesNoTasksOfTheLastUser;
    [Test]
    procedure Close_DismissesTheQuestion;
    [Test]
    procedure Change_SessionEnded_SaysNothing;
    [Test]
    procedure Delete_SecondQuestionAndBusyTask_AreIgnored;
    [Test]
    procedure Delete_InFlight_MarksTheTaskBusy;
    [Test]
    procedure Focus_IsAskedBackWhenTheListIsUpToDate;
    [Test]
    procedure Delete_LateAnswerOfAnEndedSession_LeavesTheNextQuestion;
    [Test]
    procedure Change_LateAnswerOfAnEndedSession_SaysNothing;
  end;

implementation

uses
  UI.Texts;

procedure TTaskControllerTests.Setup;
begin
  FService := TFakeTaskService.Create;
  FServiceReference := FService;
  FView := TFakeTaskListView.Create;
  FViewReference := FView;
  FDialog := TFakeDeleteView.Create;
  FDialogReference := FDialog;
  FNotifier := TFakeNotifier.Create;
  FNotifierReference := FNotifier;
  FRunner := TFakeRunner.Create;
  FRunnerReference := FRunner;
  FList := TTaskListController.Create(FService, FRunner, FNotifier, TTaskFilters.Create,
    TSendingTasks.Create);
  FList.Attach(FView);
  FActions := TTaskActionsController.Create(FService, FRunner, FNotifier, FList);
  FActions.Attach(FDialog);
end;

// Held calls refer back to the controllers, so they are dropped first.
procedure TTaskControllerTests.TearDown;
begin
  FRunner.Discard;
  FActions.Detach;
  FList.Detach;
  FActions := nil;
  FList := nil;
  FService.OnList := nil;
end;

procedure TTaskControllerTests.AnswerPages(TotalPages: Integer);
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([Query.PageIndex * 10], Query.PageIndex, TotalPages, TotalPages * 20);
    end;
end;

procedure TTaskControllerTests.FailNextList(const Failure: TApiFailure);
var
  Reason: TApiFailure;
begin
  Reason := Failure;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      raise EApiFailure.Create(Reason);
    end;
end;

procedure TTaskControllerTests.Show_LoadsTheFirstPageNewestFirst;
begin
  FList.Show;
  Assert.AreEqual('?sortBy=created&sortDirection=desc&pageIndex=1&pageSize=20',
    FService.Last.ToQueryString);
  Assert.IsTrue(FView.State = lsTasks);
  Assert.AreEqual('1 2 ', FView.Ids);
  Assert.AreEqual('2 tasks', FView.Count);
  Assert.AreEqual('', FView.Position);
  Assert.IsFalse(FView.Reloading);
end;

procedure TTaskControllerTests.SettleSearch_OfAHiddenList_DoesNothing;
var
  Filters: ITaskFilters;
  List: ITaskListController;
begin
  Filters := TTaskFilters.Create;
  List := TTaskListController.Create(FService, FRunner, FNotifier, Filters, TSendingTasks.Create);
  List.Attach(FView);
  Filters.TypeSearch('milk');
  List.SettleSearch;
  Assert.IsTrue(Filters.HasPendingSearch);
  List.Detach;
end;

procedure TTaskControllerTests.Show_FirstLoadRunning_ShowsLoading;
begin
  FRunner.Deferred := True;
  FList.Show;
  Assert.IsTrue(FView.State = lsLoading);
  Assert.IsTrue(FView.Reloading);
end;

procedure TTaskControllerTests.Load_NoTasksAtAll_IsEmpty;
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([], 1, 0, 0);
    end;
  FList.Show;
  Assert.IsTrue(FView.State = lsEmpty);
  Assert.AreEqual('0 tasks', FView.Count);
end;

procedure TTaskControllerTests.Load_NothingForTheFilters_IsNoMatch;
begin
  FList.Show;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([], 1, 0, 0);
    end;
  FList.SetStatusFilter(Ord(tsDone));
  Assert.IsTrue(FView.State = lsNoMatch);
end;

procedure TTaskControllerTests.Load_FirstOneFails_ShowsTheMessageAndRetries;
begin
  FailNextList(TApiFailure.Network);
  FList.Show;
  Assert.IsTrue(FView.State = lsFailed);
  Assert.AreEqual(STextErrorNetwork, FView.Message);
  AnswerPages(1);
  FList.Reload;
  Assert.IsTrue(FView.State = lsTasks);
end;

procedure TTaskControllerTests.Load_ReloadFails_KeepsTheListAndTells;
begin
  FList.Show;
  FailNextList(TApiFailure.Network);
  FList.Reload;
  Assert.IsTrue(FView.State = lsTasks);
  Assert.AreEqual('1 2 ', FView.Ids);
  Assert.AreEqual('error:' + STextErrorNetwork + ' ', FNotifier.Messages);
  Assert.IsFalse(FView.Reloading);
end;

procedure TTaskControllerTests.Load_BadRequest_ShowsTheFirstFieldMessage;
var
  Error: TFieldError;
begin
  Error.Field := 'search';
  Error.Message := 'Search must be at most 100 characters.';
  FailNextList(TApiFailure.Http(400, 'Validation failed.', [Error]));
  FList.Show;
  Assert.AreEqual(Error.Message, FView.Message);
end;

procedure TTaskControllerTests.Search_AppliesWhenSettledAndOnlyIfChanged;
begin
  FList.Show;
  FList.TypeSearch('rea');
  FList.TypeSearch('readme');
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.IsTrue(FView.CanClear);
  FList.SettleSearch;
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.AreEqual('readme', FService.Last.Search);
  FList.SettleSearch;
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Search_Enter_AppliesTrimmedAtOnce;
begin
  FList.Show;
  FList.TypeSearch('  a+b  ');
  FList.SearchNow;
  Assert.AreEqual('a+b', FService.Last.Search);
  Assert.IsTrue(FService.Last.ToQueryString.EndsWith('&search=a%2Bb'));
end;

procedure TTaskControllerTests.Filters_CountAndClear_KeepTheSorting;
begin
  FList.Show;
  FList.SetSort(soDescription);
  FList.SetStatusFilter(Ord(tsDoing));
  FList.SetPriorityFilter(Ord(tpHigh));
  FList.TypeSearch('x');
  FList.SearchNow;
  Assert.AreEqual('Filters (2)', FView.FiltersCaption);
  FList.ClearFilters;
  Assert.AreEqual('', FView.SearchText);
  Assert.AreEqual(STextListFilters, FView.FiltersCaption);
  Assert.IsFalse(FView.CanClear);
  Assert.IsFalse(FService.Last.IsFiltered);
  Assert.IsTrue(FService.Last.Sort = soDescription);
end;

procedure TTaskControllerTests.Filters_SameValueAgain_DoesNotLoad;
begin
  FList.Show;
  FList.SetStatusFilter(NoFilter);
  FList.SetPriorityFilter(NoFilter);
  FList.SetSort(soNewest);
  Assert.AreEqual(1, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Paging_WalksAndScrollsToTheTop;
begin
  AnswerPages(3);
  FList.Show;
  Assert.AreEqual('Page 1 of 3', FView.Position);
  Assert.IsFalse(FView.CanGoBack);
  FList.PreviousPage;
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  FList.NextPage;
  FList.NextPage;
  Assert.AreEqual('Page 3 of 3', FView.Position);
  Assert.IsFalse(FView.CanGoForward);
  Assert.AreEqual(2, FView.Scrolls);
  FList.NextPage;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Paging_WhileLoading_CountsOnce;
begin
  AnswerPages(3);
  FList.Show;
  FRunner.Deferred := True;
  FList.NextPage;
  FList.NextPage;
  FRunner.Flush;
  Assert.AreEqual('Page 2 of 3', FView.Position);
end;

procedure TTaskControllerTests.Paging_Failed_NextReloadAsksForThePageOnScreen;
begin
  AnswerPages(3);
  FList.Show;
  FailNextList(TApiFailure.Network);
  FList.NextPage;
  AnswerPages(3);
  FList.Reload;
  Assert.AreEqual(1, FService.Last.PageIndex);
end;

procedure TTaskControllerTests.Load_EmptyPageBeyondTheLast_LoadsTheLast;
begin
  AnswerPages(3);
  FList.Show;
  FList.NextPage;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      if Query.PageIndex > 1 then
        Result := APage([], Query.PageIndex, 1, 20)
      else
        Result := APage([7], 1, 1, 20);
    end;
  FList.Reload;
  Assert.AreEqual(1, FService.Last.PageIndex);
  Assert.AreEqual('7 ', FView.Ids);
end;

procedure TTaskControllerTests.Load_OlderAnswerLate_IsIgnored;
begin
  FList.Show;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([Length(Query.Search)], 1, 1, 1);
    end;
  FRunner.Deferred := True;
  FList.TypeSearch('a');
  FList.SearchNow;
  FList.TypeSearch('abc');
  FList.SearchNow;
  // The newer call answers first.
  FRunner.FlushLast;
  FRunner.Flush;
  Assert.AreEqual('3 ', FView.Ids);
  Assert.IsFalse(FView.Reloading);
end;

procedure TTaskControllerTests.Load_AnswerAfterClose_IsIgnored;
begin
  FRunner.Deferred := True;
  FList.Show;
  FList.Close;
  FRunner.Flush;
  Assert.AreEqual('', FView.Ids);
end;

procedure TTaskControllerTests.Load_SessionEnded_SaysNothing;
begin
  FList.Show;
  FailNextList(TApiFailure.SessionEnded);
  FList.Reload;
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TTaskControllerTests.Advance_SendsTheNextStatusAndReloads(Status, Target: Integer);
begin
  FList.Show;
  FActions.Advance(ATask(1, TTaskStatus(Status)));
  Assert.AreEqual(Format('status:1=%d ', [Target]), FService.Changes);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.IsTrue(FNotifier.Messages.StartsWith('ok:Task moved to '));
  Assert.AreEqual(0, Integer(FView.Busy.Count));
end;

procedure TTaskControllerTests.Advance_Twice_CountsOnceUntilTheListIsUpToDate;
begin
  FList.Show;
  FRunner.Deferred := True;
  FActions.Advance(ATask(1));
  FActions.Advance(ATask(1));
  Assert.IsTrue(FView.Busy.Contains(1));
  // The change ends; the reload it asks for is still held.
  FRunner.FlushFirst;
  FActions.Advance(ATask(1));
  Assert.IsTrue(FList.IsBusy(1));
  FRunner.Flush;
  Assert.AreEqual('status:1=1 ', FService.Changes);
  Assert.IsFalse(FList.IsBusy(1));
end;

procedure TTaskControllerTests.Advance_Conflict_TellsAndReloads;
begin
  FList.Show;
  FService.Failure := TApiFailure.Http(409, 'Task is already "Doing".', nil);
  FActions.Advance(ATask(1));
  Assert.AreEqual('error:Task is already "Doing". ', FNotifier.Messages);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Advance_NetworkFailure_TellsAndFreesTheTask;
begin
  FList.Show;
  FService.Failure := TApiFailure.Network;
  FActions.Advance(ATask(1));
  Assert.AreEqual('error:' + STextErrorNetwork + ' ', FNotifier.Messages);
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.IsFalse(FList.IsBusy(1));
end;

procedure TTaskControllerTests.Advance_NotFound_SaysTheTaskIsGone;
begin
  FList.Show;
  FService.Failure := TApiFailure.Http(404, 'Task not found.', nil);
  FActions.Advance(ATask(1));
  Assert.AreEqual('error:' + STextErrorNotFound + ' ', FNotifier.Messages);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Delete_AsksAndRemovesOnConfirm;
begin
  FList.Show;
  FActions.AskToDelete(ATask(2));
  Assert.AreEqual('"Task 2" will be permanently deleted. This cannot be undone.',
    FDialog.Question);
  Assert.AreEqual('', FService.Changes);
  FActions.ConfirmDelete;
  Assert.AreEqual('remove:2 ', FService.Changes);
  Assert.IsFalse(FDialog.IsShown);
  Assert.AreEqual('ok:' + STextToastDeleted + ' ', FNotifier.Messages);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TTaskControllerTests.Delete_ConfirmTwice_RemovesOnce;
begin
  FList.Show;
  FRunner.Deferred := True;
  FActions.AskToDelete(ATask(2));
  FActions.ConfirmDelete;
  FActions.ConfirmDelete;
  FRunner.Flush;
  Assert.AreEqual('remove:2 ', FService.Changes);
end;

procedure TTaskControllerTests.Delete_WhileDeleting_CannotBeCancelled;
begin
  FList.Show;
  FRunner.Deferred := True;
  FActions.AskToDelete(ATask(2));
  FActions.ConfirmDelete;
  Assert.IsTrue(FDialog.Deleting);
  FActions.CancelDelete;
  Assert.IsTrue(FDialog.IsShown);
end;

procedure TTaskControllerTests.Delete_Cancelled_DoesNothing;
begin
  FList.Show;
  FActions.AskToDelete(ATask(2));
  FActions.CancelDelete;
  FActions.ConfirmDelete;
  Assert.IsFalse(FDialog.IsShown);
  Assert.AreEqual('', FService.Changes);
end;

procedure TTaskControllerTests.Delete_Failed_ClosesTheDialogAndTells;
begin
  FList.Show;
  FService.Failure := TApiFailure.Network;
  FActions.AskToDelete(ATask(2));
  FActions.ConfirmDelete;
  Assert.IsFalse(FDialog.IsShown);
  Assert.AreEqual('error:' + STextErrorNetwork + ' ', FNotifier.Messages);
  Assert.IsFalse(FList.IsBusy(2));
end;

procedure TTaskControllerTests.Filter_OnAnotherPage_StartsAtTheFirst;
begin
  AnswerPages(3);
  FList.Show;
  FList.NextPage;
  Assert.AreEqual(2, FService.Last.PageIndex);
  FList.SetStatusFilter(Ord(tsDone));
  Assert.AreEqual(1, FService.Last.PageIndex);
end;

procedure TTaskControllerTests.Load_PageEmptied_LoadsTheLastThereIs;
begin
  AnswerPages(4);
  FList.Show;
  FList.NextPage;
  FList.NextPage;
  FList.NextPage;
  // The fourth page is gone: three are left.
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      if Query.PageIndex > 3 then
        Exit(APage([], Query.PageIndex, 3, 60));
      Result := APage([Query.PageIndex * 10], Query.PageIndex, 3, 60);
    end;
  FList.Reload;
  Assert.AreEqual(3, FService.Last.PageIndex);
  Assert.AreEqual('30 ', FView.Ids);
end;

procedure TTaskControllerTests.Load_FailedFilterChange_IsRetriedFromItsFirstPage;
begin
  AnswerPages(3);
  FList.Show;
  FList.NextPage;
  FailNextList(TApiFailure.Network);
  FList.SetStatusFilter(Ord(tsDone));
  AnswerPages(3);
  FList.Reload;
  Assert.AreEqual(1, FService.Last.PageIndex);
end;

procedure TTaskControllerTests.Paging_Failed_TheNextLoadDoesNotScroll;
begin
  AnswerPages(3);
  FList.Show;
  FailNextList(TApiFailure.Network);
  FList.NextPage;
  AnswerPages(3);
  FList.Reload;
  Assert.AreEqual(0, FView.Scrolls);
end;

procedure TTaskControllerTests.Change_InFlight_StaysBusyAfterAnotherLoad;
begin
  FList.Show;
  FList.BeginChange(1);
  FView.Busy.Clear;
  FList.Reload;
  Assert.IsTrue(FList.IsBusy(1));
  Assert.IsTrue(FView.Busy.Contains(1), 'the new frames show it busy');
end;

procedure TTaskControllerTests.Close_LeavesNoTasksOfTheLastUser;
begin
  FList.Show;
  Assert.AreNotEqual('', FView.Ids);
  FList.Close;
  Assert.AreEqual('', FView.Ids);
end;

procedure TTaskControllerTests.Close_DismissesTheQuestion;
begin
  FList.Show;
  FActions.AskToDelete(ATask(1));
  FActions.Close;
  Assert.IsFalse(FDialog.IsShown);
end;

procedure TTaskControllerTests.Change_SessionEnded_SaysNothing;
begin
  FList.Show;
  FService.Failure := TApiFailure.SessionEnded;
  FActions.Advance(ATask(1));
  FActions.AskToDelete(ATask(2));
  FActions.ConfirmDelete;
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TTaskControllerTests.Delete_SecondQuestionAndBusyTask_AreIgnored;
begin
  FList.Show;
  FList.BeginChange(1);
  FActions.AskToDelete(ATask(1));
  Assert.AreEqual(0, FDialog.Questions);
  FActions.AskToDelete(ATask(2));
  FActions.AskToDelete(ATask(3));
  Assert.AreEqual(1, FDialog.Questions);
end;

procedure TTaskControllerTests.Delete_InFlight_MarksTheTaskBusy;
begin
  FList.Show;
  FActions.AskToDelete(ATask(1));
  FRunner.Deferred := True;
  FActions.ConfirmDelete;
  Assert.IsTrue(FList.IsBusy(1));
  Assert.IsTrue(FView.Busy.Contains(1));
end;

procedure TTaskControllerTests.Focus_IsAskedBackWhenTheListIsUpToDate;
begin
  FRunner.Deferred := True;
  FList.Show;
  Assert.AreEqual(0, FView.FocusRestores);
  FRunner.Flush;
  Assert.AreEqual(1, FView.FocusRestores, 'loaded');
  FailNextList(TApiFailure.Network);
  FList.Reload;
  FRunner.Flush;
  Assert.AreEqual(2, FView.FocusRestores, 'failed');
  FList.BeginChange(1);
  FList.EndChange(1);
  Assert.AreEqual(3, FView.FocusRestores, 'change given up');
end;

procedure TTaskControllerTests.Delete_LateAnswerOfAnEndedSession_LeavesTheNextQuestion;
begin
  FList.Show;
  FActions.AskToDelete(ATask(1));
  FRunner.Deferred := True;
  FActions.ConfirmDelete;
  FActions.Close;
  FList.Close;
  // The next user signs in and asks about another task.
  FList.Show;
  FActions.Open;
  FActions.AskToDelete(ATask(2));
  FRunner.Flush;
  Assert.IsTrue(FDialog.IsShown);
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TTaskControllerTests.Change_LateAnswerOfAnEndedSession_SaysNothing;
begin
  FList.Show;
  FRunner.Deferred := True;
  FActions.Advance(ATask(1));
  FActions.Close;
  FList.Close;
  FList.Show;
  FRunner.Flush;
  Assert.AreEqual('', FNotifier.Messages);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskControllerTests);

end.
