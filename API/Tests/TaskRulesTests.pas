unit TaskRulesTests;

interface

uses
  DUnitX.TestFramework, TaskEntity, ApiErrors;

type
  [TestFixture]
  TTaskRulesTests = class
  private
    procedure CheckOnlyError(const AErrors: TArray<TFieldError>; const AField, AMessage: string);
  public
    [Test]
    [TestCase('One', '1')]
    [TestCase('LargestInt64', '9223372036854775807')]
    procedure ReadTaskId_PositiveInteger_IsAccepted(const AText: string);
    [Test]
    [TestCase('Zero', '0')]
    [TestCase('Negative', '-1')]
    [TestCase('PlusSign', '+1')]
    [TestCase('Text', 'abc')]
    [TestCase('Fraction', '1.5')]
    [TestCase('Hexadecimal', '$1')]
    [TestCase('Empty', '')]
    [TestCase('TooLarge', '9223372036854775808')]
    procedure ReadTaskId_Other_IsRefused(const AText: string);
    [Test]
    procedure ReadTaskData_ValidBody_TrimsTheDescription;
    [Test]
    procedure ReadTaskData_BlankDescription_IsRequired;
    [Test]
    procedure ReadTaskData_DescriptionLength_CountsUtf16Units;
    [Test]
    procedure ReadTaskData_ControlCharacters_AreRefused;
    [Test]
    procedure ReadTaskData_DescriptionTrim_TakesWhiteSpaceAsJavaScriptDoes;
    [Test]
    procedure ReadTaskData_Priority_HasItsMessages;
    [Test]
    procedure ReadTaskData_EverythingWrong_ReportsEachField;
    [Test]
    procedure ReadTaskStatus_HasItsMessages;
    [Test]
    procedure ReadTaskQuery_Nothing_UsesTheDefaults;
    [Test]
    procedure ReadTaskQuery_AllParameters_AreRead;
    [Test]
    [TestCase('StatusRange', 'status|3|Status must be 0 (To do), 1 (Doing) or 2 (Done).', '|')]
    [TestCase('StatusSpace', 'status| 1|Status must be 0 (To do), 1 (Doing) or 2 (Done).', '|')]
    [TestCase('PriorityHex', 'priority|$1|Priority must be 0 (Low), 1 (Medium) or 2 (High).', '|')]
    [TestCase('SortByUnknown', 'sortBy|id|Sort field must be created, priority or description.', '|')]
    [TestCase('SortByCase', 'sortBy|Created|Sort field must be created, priority or description.', '|')]
    [TestCase('Direction', 'sortDirection|up|Sort direction must be asc or desc.', '|')]
    [TestCase('PageZero', 'pageIndex|0|Page index must be between 1 and 1000000.', '|')]
    [TestCase('PageTooFar', 'pageIndex|1000001|Page index must be between 1 and 1000000.', '|')]
    [TestCase('SizeZero', 'pageSize|0|Page size must be between 1 and 100.', '|')]
    [TestCase('SizeTooLarge', 'pageSize|101|Page size must be between 1 and 100.', '|')]
    [TestCase('SizeRepeated', 'pageSize|1,2|Page size must be between 1 and 100.', '|')]
    procedure ReadTaskQuery_InvalidValue_IsRefused(const AName, AValue, AMessage: string);
    [Test]
    procedure ReadTaskQuery_Search_IsTrimmedAndLimited;
    [Test]
    procedure ReadTaskQuery_SeveralInvalid_AreAllReported;
    [Test]
    [TestCase('ToDoToDo', '0,0,False')]
    [TestCase('ToDoDoing', '0,1,True')]
    [TestCase('ToDoDone', '0,2,False')]
    [TestCase('DoingToDo', '1,0,True')]
    [TestCase('DoingDoing', '1,1,False')]
    [TestCase('DoingDone', '1,2,True')]
    [TestCase('DoneToDo', '2,0,False')]
    [TestCase('DoneDoing', '2,1,True')]
    [TestCase('DoneDone', '2,2,False')]
    procedure CanChangeStatus_OnlyToANeighbour(AFrom, ATo: Integer; AExpected: Boolean);
    [Test]
    procedure StatusConflictMessage_NamesTheStatuses;
    [Test]
    procedure FinishedChangeFor_OnlyDoneHasAFinishTime;
    [Test]
    [TestCase('None', '0,20,0')]
    [TestCase('One', '1,20,1')]
    [TestCase('Full', '40,20,2')]
    [TestCase('Partial', '41,20,3')]
    procedure PageCount_RoundsUp(ATotal, ASize, AExpected: Integer);
  end;

// Values for the tests of the service too.
function IntegerInput(AValue: Int64): TIntegerInput;
function IntegerState(AState: TIntegerState): TIntegerInput;
function TaskInput(const ADescription: string; const APriority: TIntegerInput): TTaskInput;

implementation

uses
  System.SysUtils, TaskRules, TimeZones, Fakes;

// Held by an interface reference: passed straight to a const parameter, the object would never be freed.
function FakeZones: ITimeZones;
begin
  Result := TFakeTimeZones.Create;
end;

function IntegerInput(AValue: Int64): TIntegerInput;
begin
  Result.State := isPresent;
  Result.Value := AValue;
end;

function IntegerState(AState: TIntegerState): TIntegerInput;
begin
  Result.State := AState;
  Result.Value := 0;
end;

function TaskInput(const ADescription: string; const APriority: TIntegerInput): TTaskInput;
begin
  Result.Description := ADescription;
  Result.Priority := APriority;
end;

procedure TTaskRulesTests.CheckOnlyError(const AErrors: TArray<TFieldError>; const AField, AMessage: string);
begin
  Assert.AreEqual<Integer>(1, Length(AErrors), AField);
  Assert.AreEqual(AField, AErrors[0].Field);
  Assert.AreEqual(AMessage, AErrors[0].Message);
end;

procedure TTaskRulesTests.ReadTaskId_PositiveInteger_IsAccepted(const AText: string);
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  Assert.AreEqual(AText, ReadTaskId(AText, LErrors).ToString);
  Assert.AreEqual<Integer>(0, Length(LErrors));
end;

procedure TTaskRulesTests.ReadTaskId_Other_IsRefused(const AText: string);
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  ReadTaskId(AText, LErrors);
  CheckOnlyError(LErrors, 'id', 'Id must be a positive integer.');
end;

procedure TTaskRulesTests.ReadTaskData_ValidBody_TrimsTheDescription;
var
  LErrors: TArray<TFieldError>;
  LData: TTaskData;
begin
  LErrors := nil;
  LData := ReadTaskData(TaskInput('  Write  it ', IntegerInput(2)), LErrors);

  Assert.AreEqual<Integer>(0, Length(LErrors));
  Assert.AreEqual('Write  it', LData.Description);
  Assert.AreEqual<TTaskPriority>(tpHigh, LData.Priority);
end;

procedure TTaskRulesTests.ReadTaskData_BlankDescription_IsRequired;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  ReadTaskData(TaskInput('   ', IntegerInput(0)), LErrors);
  CheckOnlyError(LErrors, 'description', 'Description is required.');
end;

procedure TTaskRulesTests.ReadTaskData_DescriptionLength_CountsUtf16Units;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  ReadTaskData(TaskInput(' ' + StringOfChar('a', 100) + ' ', IntegerInput(0)), LErrors);
  Assert.AreEqual<Integer>(0, Length(LErrors));

  // An emoji takes two units, so 99 letters and one of them are too many.
  ReadTaskData(TaskInput(StringOfChar('a', 99) + #$D83D#$DE80, IntegerInput(0)), LErrors);
  CheckOnlyError(LErrors, 'description', 'Description must be at most 100 characters.');
end;

procedure TTaskRulesTests.ReadTaskData_ControlCharacters_AreRefused;

  procedure Check(const ADescription: string);
  var
    LErrors: TArray<TFieldError>;
  begin
    LErrors := nil;
    ReadTaskData(TaskInput(ADescription, IntegerInput(0)), LErrors);
    CheckOnlyError(LErrors, 'description', 'Description must not contain control characters.');
  end;

begin
  Check('a' + #0 + 'b');
  Check('a' + #0);
  Check(#0);
  Check(#1 + 'a');
  Check('a' + #10 + 'b');
  Check('a' + #31 + 'b');
end;

procedure TTaskRulesTests.ReadTaskData_DescriptionTrim_TakesWhiteSpaceAsJavaScriptDoes;
const
  // What String.prototype.trim removes.
  SPACES: string = #9#10#11#12#13#32#$00A0#$1680#$2000#$200A#$2028#$2029#$202F#$205F#$3000#$FEFF;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  Assert.AreEqual('a' + #$00A0 + 'b', ReadTaskData(TaskInput(SPACES + 'a' + #$00A0 + 'b' + SPACES,
    IntegerInput(0)), LErrors).Description);
  Assert.AreEqual<Integer>(0, Length(LErrors));

  ReadTaskData(TaskInput(SPACES, IntegerInput(0)), LErrors);
  CheckOnlyError(LErrors, 'description', 'Description is required.');
end;

procedure TTaskRulesTests.ReadTaskData_Priority_HasItsMessages;
const
  RANGE_MESSAGE = 'Priority must be 0 (Low), 1 (Medium) or 2 (High).';

  procedure Check(const APriority: TIntegerInput; const AMessage: string);
  var
    LErrors: TArray<TFieldError>;
  begin
    LErrors := nil;
    ReadTaskData(TaskInput('a', APriority), LErrors);
    CheckOnlyError(LErrors, 'priority', AMessage);
  end;

begin
  Check(IntegerState(isMissing), 'Priority is required.');
  Check(IntegerState(isNotAnInteger), RANGE_MESSAGE);
  Check(IntegerInput(3), RANGE_MESSAGE);
  Check(IntegerInput(-1), RANGE_MESSAGE);
  Check(IntegerInput(Int64(1) shl 32), RANGE_MESSAGE);
end;

procedure TTaskRulesTests.ReadTaskData_EverythingWrong_ReportsEachField;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  ReadTaskData(TaskInput('', IntegerState(isMissing)), LErrors);

  Assert.AreEqual<Integer>(2, Length(LErrors));
  Assert.AreEqual('description', LErrors[0].Field);
  Assert.AreEqual('priority', LErrors[1].Field);
end;

procedure TTaskRulesTests.ReadTaskStatus_HasItsMessages;
const
  RANGE_MESSAGE = 'Status must be 0 (To do), 1 (Doing) or 2 (Done).';

  procedure Check(const AStatus: TIntegerInput; const AMessage: string);
  var
    LErrors: TArray<TFieldError>;
  begin
    LErrors := nil;
    ReadTaskStatus(AStatus, LErrors);
    CheckOnlyError(LErrors, 'status', AMessage);
  end;

var
  LErrors: TArray<TFieldError>;
begin
  Check(IntegerState(isMissing), 'Status is required.');
  Check(IntegerState(isNotAnInteger), RANGE_MESSAGE);
  Check(IntegerInput(3), RANGE_MESSAGE);

  LErrors := nil;
  Assert.AreEqual<TTaskStatus>(tsDone, ReadTaskStatus(IntegerInput(2), LErrors));
  Assert.AreEqual<Integer>(0, Length(LErrors));
end;

procedure TTaskRulesTests.ReadTaskQuery_Nothing_UsesTheDefaults;
var
  LQuery: TTaskQuery;
begin
  LQuery := ReadTaskQuery(Default(TTaskListParams), FakeZones);

  Assert.AreEqual('', LQuery.Search);
  Assert.IsFalse(LQuery.HasStatus);
  Assert.IsFalse(LQuery.HasPriority);
  Assert.AreEqual<TTaskSortField>(sfCreated, LQuery.SortBy);
  Assert.IsTrue(LQuery.Descending);
  Assert.AreEqual<Integer>(1, LQuery.PageIndex);
  Assert.AreEqual<Integer>(20, LQuery.PageSize);
end;

procedure TTaskRulesTests.ReadTaskQuery_AllParameters_AreRead;
var
  LParams: TTaskListParams;
  LQuery: TTaskQuery;
begin
  LParams.Search := 'readme';
  LParams.Status := '1';
  LParams.Priority := '2';
  LParams.SortBy := 'description';
  LParams.SortDirection := 'asc';
  LParams.PageIndex := '1000000';
  LParams.PageSize := '100';

  LQuery := ReadTaskQuery(LParams, FakeZones);

  Assert.AreEqual('readme', LQuery.Search);
  Assert.IsTrue(LQuery.HasStatus and LQuery.HasPriority);
  Assert.AreEqual<TTaskStatus>(tsDoing, LQuery.Status);
  Assert.AreEqual<TTaskPriority>(tpHigh, LQuery.Priority);
  Assert.AreEqual<TTaskSortField>(sfDescription, LQuery.SortBy);
  Assert.IsFalse(LQuery.Descending);
  Assert.AreEqual<Integer>(1000000, LQuery.PageIndex);
  Assert.AreEqual<Integer>(100, LQuery.PageSize);
end;

procedure TTaskRulesTests.ReadTaskQuery_InvalidValue_IsRefused(const AName, AValue, AMessage: string);
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  if AName = 'status' then
    LParams.Status := AValue
  else if AName = 'priority' then
    LParams.Priority := AValue
  else if AName = 'sortBy' then
    LParams.SortBy := AValue
  else if AName = 'sortDirection' then
    LParams.SortDirection := AValue
  else if AName = 'pageIndex' then
    LParams.PageIndex := AValue
  else
    LParams.PageSize := AValue;

  try
    ReadTaskQuery(LParams, FakeZones);
    Assert.Fail('accepted ' + AName + '=' + AValue);
  except
    on E: EValidationError do
      CheckOnlyError(E.FieldErrors, AName, AMessage);
  end;
end;

procedure TTaskRulesTests.ReadTaskQuery_Search_IsTrimmedAndLimited;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.Search := '  ' + StringOfChar('a', 100) + '  ';
  Assert.AreEqual(StringOfChar('a', 100), ReadTaskQuery(LParams, FakeZones).Search);

  LParams.Search := #$00A0;
  Assert.AreEqual('', ReadTaskQuery(LParams, FakeZones).Search);

  LParams.Search := StringOfChar('a', 101);
  Assert.WillRaise(
    procedure
    begin
      ReadTaskQuery(LParams, FakeZones);
    end, EValidationError);
end;

procedure TTaskRulesTests.ReadTaskQuery_SeveralInvalid_AreAllReported;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.Search := StringOfChar('a', 101);
  LParams.Status := 'x';
  LParams.Priority := 'x';
  LParams.SortBy := 'x';
  LParams.SortDirection := 'x';
  LParams.PageIndex := 'x';
  LParams.PageSize := 'x';

  try
    ReadTaskQuery(LParams, FakeZones);
    Assert.Fail('accepted');
  except
    on E: EValidationError do
    begin
      Assert.AreEqual<Integer>(7, Length(E.FieldErrors));
      Assert.AreEqual('search', E.FieldErrors[0].Field);
      Assert.AreEqual('Search must be at most 100 characters.', E.FieldErrors[0].Message);
      Assert.AreEqual('pageSize', E.FieldErrors[6].Field);
    end;
  end;
end;

procedure TTaskRulesTests.CanChangeStatus_OnlyToANeighbour(AFrom, ATo: Integer; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, CanChangeStatus(TTaskStatus(AFrom), TTaskStatus(ATo)));
end;

procedure TTaskRulesTests.StatusConflictMessage_NamesTheStatuses;
begin
  Assert.AreEqual('Cannot change status from "To do" to "Done".', StatusConflictMessage(tsToDo, tsDone));
  Assert.AreEqual('Cannot change status from "Done" to "To do".', StatusConflictMessage(tsDone, tsToDo));
  Assert.AreEqual('Task is already "Doing".', StatusConflictMessage(tsDoing, tsDoing));
end;

procedure TTaskRulesTests.FinishedChangeFor_OnlyDoneHasAFinishTime;
begin
  Assert.AreEqual<TFinishedChange>(fcSet, FinishedChangeFor(tsDoing, tsDone));
  Assert.AreEqual<TFinishedChange>(fcClear, FinishedChangeFor(tsDone, tsDoing));
  Assert.AreEqual<TFinishedChange>(fcKeep, FinishedChangeFor(tsToDo, tsDoing));
  Assert.AreEqual<TFinishedChange>(fcKeep, FinishedChangeFor(tsDoing, tsToDo));
end;

procedure TTaskRulesTests.PageCount_RoundsUp(ATotal, ASize, AExpected: Integer);
begin
  Assert.AreEqual<Int64>(AExpected, PageCount(ATotal, ASize));
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskRulesTests);

end.
