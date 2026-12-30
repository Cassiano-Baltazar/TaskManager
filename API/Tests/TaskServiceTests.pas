unit TaskServiceTests;

interface

uses
  System.SysUtils, DUnitX.TestFramework, TaskEntity, Repositories, TaskService, Fakes;

type
  [TestFixture]
  TTaskServiceTests = class
  private
    FFake: TFakeTaskRepository;
    FRepository: ITaskRepository;
    FService: ITaskService;
    function StoredTask(AStatus: TTaskStatus): string;
    procedure CheckConflict(const AId: string; AStatus: Integer; const AMessage: string);
    procedure CheckNotFound(const ACall: TProc);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure List_ReturnsThePageAndItsTotals;
    [Test]
    procedure List_NoTasks_HasZeroTotals;
    [Test]
    procedure List_InvalidParameter_DoesNotReachTheRepository;
    [Test]
    procedure List_Period_ReachesTheRepositoryInUtc;
    [Test]
    procedure Get_ExistingTask_ReturnsIt;
    [Test]
    procedure UnknownTask_IsNotFound;
    [Test]
    procedure Add_ValidInput_StoresTheTrimmedTask;
    [Test]
    procedure Add_InvalidInput_StoresNothing;
    [Test]
    procedure Update_BadIdAndBody_ReportsAllBeforeLookingForTheTask;
    [Test]
    procedure Update_ValidInput_KeepsTheStatus;
    [Test]
    procedure ChangeStatus_Allowed_SetsAndClearsTheFinishTime;
    [Test]
    procedure ChangeStatus_NotAllowed_IsAConflict;
    [Test]
    procedure ChangeStatus_ChangedByAnotherMeanwhile_IsAConflict;
    [Test]
    procedure ChangeStatus_RefusedThreeTimes_SaysSomeoneElseIsChangingIt;
    [Test]
    procedure ChangeStatus_RefusedTwice_AppliesOnTheThirdTry;
    [Test]
    procedure Delete_Twice_IsNotFoundTheSecondTime;
  end;

implementation

uses
  ApiErrors, TaskRulesTests;

const
  UNKNOWN_ID = '99';

procedure TTaskServiceTests.Setup;
begin
  FFake := TFakeTaskRepository.Create;
  FRepository := FFake;
  FService := TTaskService.Create(FRepository, TFakeTimeZones.Create);
end;

procedure TTaskServiceTests.TearDown;
begin
  FService := nil;
  FRepository := nil;
end;

function TTaskServiceTests.StoredTask(AStatus: TTaskStatus): string;
begin
  Result := FFake.Store('a task', AStatus).ToString;
end;

procedure TTaskServiceTests.CheckConflict(const AId: string; AStatus: Integer; const AMessage: string);
begin
  try
    FService.ChangeStatus(AId, IntegerInput(AStatus));
    Assert.Fail('expected: ' + AMessage);
  except
    on E: EConflict do
      Assert.AreEqual(AMessage, E.Message);
  end;
end;

procedure TTaskServiceTests.CheckNotFound(const ACall: TProc);
begin
  try
    ACall();
    Assert.Fail('expected not found');
  except
    on E: ENotFound do
      Assert.AreEqual('Task not found.', E.Message);
  end;
end;

procedure TTaskServiceTests.List_ReturnsThePageAndItsTotals;
var
  LParams: TTaskListParams;
  LPage: TTaskPage;
begin
  StoredTask(tsToDo);
  StoredTask(tsToDo);
  StoredTask(tsToDo);
  LParams := Default(TTaskListParams);
  LParams.PageSize := '2';
  LParams.PageIndex := '2';

  LPage := FService.List(LParams);

  Assert.AreEqual<Integer>(2, LPage.PageIndex);
  Assert.AreEqual<Integer>(2, LPage.PageSize);
  Assert.AreEqual<Int64>(2, LPage.TotalPages);
  Assert.AreEqual<Int64>(3, LPage.TotalResults);
  Assert.AreEqual<Integer>(1, Length(LPage.Items));
end;

procedure TTaskServiceTests.List_NoTasks_HasZeroTotals;
var
  LPage: TTaskPage;
begin
  LPage := FService.List(Default(TTaskListParams));

  Assert.AreEqual<Int64>(0, LPage.TotalPages);
  Assert.AreEqual<Int64>(0, LPage.TotalResults);
  Assert.AreEqual<Integer>(1, LPage.PageIndex);
  Assert.AreEqual<Integer>(20, LPage.PageSize);
end;

procedure TTaskServiceTests.List_InvalidParameter_DoesNotReachTheRepository;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.Status := '9';

  Assert.WillRaise(
    procedure
    begin
      FService.List(LParams);
    end, EValidationError);
  Assert.AreEqual<Integer>(0, FFake.Calls);
end;

procedure TTaskServiceTests.List_Period_ReachesTheRepositoryInUtc;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.DateFrom := '2026-12-10';
  LParams.TimeZone := 'America/Sao_Paulo';

  FService.List(LParams);

  Assert.IsTrue(FFake.LastQuery.Period.HasFirstDay);
  Assert.AreEqual('2026-12-10 03:00', FormatDateTime('yyyy-mm-dd hh:nn', FFake.LastQuery.Period.FromUtc));
end;

procedure TTaskServiceTests.Get_ExistingTask_ReturnsIt;
var
  LId: string;
begin
  LId := StoredTask(tsDoing);
  Assert.AreEqual(LId, FService.Get(LId).Id.ToString);
end;

procedure TTaskServiceTests.UnknownTask_IsNotFound;
begin
  CheckNotFound(
    procedure
    begin
      FService.Get(UNKNOWN_ID);
    end);
  CheckNotFound(
    procedure
    begin
      FService.Update(UNKNOWN_ID, TaskInput('a', IntegerInput(0)));
    end);
  CheckNotFound(
    procedure
    begin
      FService.ChangeStatus(UNKNOWN_ID, IntegerInput(1));
    end);
  CheckNotFound(
    procedure
    begin
      FService.Delete(UNKNOWN_ID);
    end);
end;

procedure TTaskServiceTests.Add_ValidInput_StoresTheTrimmedTask;
var
  LTask: TTaskItem;
begin
  LTask := FService.Add(TaskInput('  new  ', IntegerInput(1)));

  Assert.AreEqual('new', LTask.Description);
  Assert.AreEqual<TTaskPriority>(tpMedium, LTask.Priority);
  Assert.AreEqual<TTaskStatus>(tsToDo, LTask.Status);
  Assert.AreEqual<Integer>(1, FFake.Tasks.Count);
end;

procedure TTaskServiceTests.Add_InvalidInput_StoresNothing;
begin
  Assert.WillRaise(
    procedure
    begin
      FService.Add(TaskInput('', IntegerInput(1)));
    end, EValidationError);
  Assert.AreEqual<Integer>(0, FFake.Tasks.Count);
end;

procedure TTaskServiceTests.Update_BadIdAndBody_ReportsAllBeforeLookingForTheTask;
begin
  try
    FService.Update('x', TaskInput('', IntegerState(isMissing)));
    Assert.Fail('accepted');
  except
    on E: EValidationError do
      Assert.AreEqual<Integer>(3, Length(E.FieldErrors));
  end;
  Assert.AreEqual<Integer>(0, FFake.Calls);
end;

procedure TTaskServiceTests.Update_ValidInput_KeepsTheStatus;
var
  LTask: TTaskItem;
begin
  LTask := FService.Update(StoredTask(tsDone), TaskInput('changed', IntegerInput(2)));

  Assert.AreEqual('changed', LTask.Description);
  Assert.AreEqual<TTaskStatus>(tsDone, LTask.Status);
end;

procedure TTaskServiceTests.ChangeStatus_Allowed_SetsAndClearsTheFinishTime;
var
  LId: string;
begin
  LId := StoredTask(tsDoing);

  Assert.IsTrue(FService.ChangeStatus(LId, IntegerInput(2)).IsFinished);
  Assert.IsFalse(FService.ChangeStatus(LId, IntegerInput(1)).IsFinished);
  Assert.AreEqual<TTaskStatus>(tsToDo, FService.ChangeStatus(LId, IntegerInput(0)).Status);
end;

procedure TTaskServiceTests.ChangeStatus_NotAllowed_IsAConflict;
var
  LId: string;
begin
  LId := StoredTask(tsToDo);

  CheckConflict(LId, 2, 'Cannot change status from "To do" to "Done".');
  CheckConflict(LId, 0, 'Task is already "To do".');
end;

procedure TTaskServiceTests.ChangeStatus_ChangedByAnotherMeanwhile_IsAConflict;
var
  LId: string;
begin
  LId := StoredTask(tsToDo);
  FFake.StatusSetByAnotherBeforeTheNextChange(tsDoing);

  CheckConflict(LId, 1, 'Task is already "Doing".');
end;

procedure TTaskServiceTests.ChangeStatus_RefusedThreeTimes_SaysSomeoneElseIsChangingIt;
var
  LId: string;
begin
  LId := StoredTask(tsToDo);
  FFake.Refusals := 3;

  CheckConflict(LId, 1, 'The task is being changed by someone else. Please try again.');
end;

procedure TTaskServiceTests.ChangeStatus_RefusedTwice_AppliesOnTheThirdTry;
var
  LId: string;
begin
  LId := StoredTask(tsToDo);
  FFake.Refusals := 2;

  Assert.AreEqual<TTaskStatus>(tsDoing, FService.ChangeStatus(LId, IntegerInput(1)).Status);
end;

procedure TTaskServiceTests.Delete_Twice_IsNotFoundTheSecondTime;
var
  LId: string;
begin
  LId := StoredTask(tsToDo);

  FService.Delete(LId);
  Assert.AreEqual<Integer>(0, FFake.Tasks.Count);
  CheckNotFound(
    procedure
    begin
      FService.Delete(LId);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskServiceTests);

end.
