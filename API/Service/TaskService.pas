unit TaskService;

// Use cases of the task endpoints. The order of the checks is the one of the contract: input, existence, status.

interface

uses
  TaskEntity, Repositories, TimeZones;

type
  ITaskService = interface
    ['{5F0C2A91-7B4E-4D36-A1C8-93E5B7D2604F}']
    function List(const AParams: TTaskListParams): TTaskPage;
    function Get(const AIdText: string): TTaskItem;
    function Add(const AInput: TTaskInput): TTaskItem;
    function Update(const AIdText: string; const AInput: TTaskInput): TTaskItem;
    function ChangeStatus(const AIdText: string; const AStatus: TIntegerInput): TTaskItem;
    procedure Delete(const AIdText: string);
  end;

  TTaskService = class(TInterfacedObject, ITaskService)
  private
    FTasks: ITaskRepository;
    FZones: ITimeZones;
    function Find(AId: Int64): TTaskItem;
    function ApplyStatus(AId: Int64; ANewStatus: TTaskStatus): TTaskItem;
  public
    constructor Create(const ATasks: ITaskRepository; const AZones: ITimeZones);
    function List(const AParams: TTaskListParams): TTaskPage;
    function Get(const AIdText: string): TTaskItem;
    function Add(const AInput: TTaskInput): TTaskItem;
    function Update(const AIdText: string; const AInput: TTaskInput): TTaskItem;
    function ChangeStatus(const AIdText: string; const AStatus: TIntegerInput): TTaskItem;
    procedure Delete(const AIdText: string);
  end;

implementation

uses
  ApiErrors, TaskRules;

const
  TASK_NOT_FOUND_MESSAGE = 'Task not found.';
  // Other clients can move the status between the read and the change; each time the answer is worked out again.
  STATUS_CHANGE_ATTEMPTS = 3;

function ReadId(const AIdText: string): Int64;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  Result := ReadTaskId(AIdText, LErrors);
  RaiseIfInvalid(LErrors);
end;

constructor TTaskService.Create(const ATasks: ITaskRepository; const AZones: ITimeZones);
begin
  inherited Create;
  FTasks := ATasks;
  FZones := AZones;
end;

function TTaskService.Find(AId: Int64): TTaskItem;
begin
  if not FTasks.TryFind(AId, Result) then
    raise ENotFound.Create(TASK_NOT_FOUND_MESSAGE);
end;

function TTaskService.List(const AParams: TTaskListParams): TTaskPage;
var
  LQuery: TTaskQuery;
begin
  LQuery := ReadTaskQuery(AParams, FZones);
  Result.PageIndex := LQuery.PageIndex;
  Result.PageSize := LQuery.PageSize;
  Result.TotalResults := FTasks.Count(LQuery);
  Result.TotalPages := PageCount(Result.TotalResults, LQuery.PageSize);
  Result.Items := FTasks.List(LQuery);
end;

function TTaskService.Get(const AIdText: string): TTaskItem;
begin
  Result := Find(ReadId(AIdText));
end;

function TTaskService.Add(const AInput: TTaskInput): TTaskItem;
var
  LErrors: TArray<TFieldError>;
  LData: TTaskData;
begin
  LErrors := nil;
  LData := ReadTaskData(AInput, LErrors);
  RaiseIfInvalid(LErrors);
  Result := FTasks.Insert(LData);
end;

function TTaskService.Update(const AIdText: string; const AInput: TTaskInput): TTaskItem;
var
  LErrors: TArray<TFieldError>;
  LData: TTaskData;
  LId: Int64;
begin
  LErrors := nil;
  LId := ReadTaskId(AIdText, LErrors);
  LData := ReadTaskData(AInput, LErrors);
  RaiseIfInvalid(LErrors);
  if not FTasks.TryUpdate(LId, LData, Result) then
    raise ENotFound.Create(TASK_NOT_FOUND_MESSAGE);
end;

function TTaskService.ChangeStatus(const AIdText: string; const AStatus: TIntegerInput): TTaskItem;
var
  LErrors: TArray<TFieldError>;
  LNewStatus: TTaskStatus;
  LId: Int64;
begin
  LErrors := nil;
  LId := ReadTaskId(AIdText, LErrors);
  LNewStatus := ReadTaskStatus(AStatus, LErrors);
  RaiseIfInvalid(LErrors);
  Result := ApplyStatus(LId, LNewStatus);
end;

function TTaskService.ApplyStatus(AId: Int64; ANewStatus: TTaskStatus): TTaskItem;
var
  LCurrent: TTaskStatus;
  LAttempt: Integer;
begin
  for LAttempt := 1 to STATUS_CHANGE_ATTEMPTS do
  begin
    LCurrent := Find(AId).Status;
    if not CanChangeStatus(LCurrent, ANewStatus) then
      raise EConflict.Create(StatusConflictMessage(LCurrent, ANewStatus));
    if FTasks.TryChangeStatus(AId, LCurrent, ANewStatus, FinishedChangeFor(LCurrent, ANewStatus), Result) then
      Exit;
  end;
  raise EConflict.Create('The task is being changed by someone else. Please try again.');
end;

procedure TTaskService.Delete(const AIdText: string);
begin
  if not FTasks.TryDelete(ReadId(AIdText)) then
    raise ENotFound.Create(TASK_NOT_FOUND_MESSAGE);
end;

end.
