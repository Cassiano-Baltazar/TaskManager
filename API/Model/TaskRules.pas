unit TaskRules;

// Validation and status rules of the tasks (contract sections 3.4 and 5).

interface

uses
  System.SysUtils, TaskEntity, ApiErrors;

const
  STATUS_LABELS: array[TTaskStatus] of string = ('To do', 'Doing', 'Done');
  PRIORITY_LABELS: array[TTaskPriority] of string = ('Low', 'Medium', 'High');

procedure AddError(var AErrors: TArray<TFieldError>; const AField, AMessage: string);
// Each function appends what is wrong to AErrors and returns a value that only counts when nothing was appended.
function ReadTaskId(const AText: string; var AErrors: TArray<TFieldError>): Int64;
function ReadTaskData(const AInput: TTaskInput; var AErrors: TArray<TFieldError>): TTaskData;
function ReadTaskStatus(const AInput: TIntegerInput; var AErrors: TArray<TFieldError>): TTaskStatus;
// The search, filters and order of a query string, without the paging.
function ReadTaskSelection(const AParams: TTaskListParams; var AErrors: TArray<TFieldError>): TTaskQuery;
// Raises EValidationError naming every invalid parameter.
function ReadTaskQuery(const AParams: TTaskListParams): TTaskQuery;
// Raises EValidationError when there is anything in AErrors.
procedure RaiseIfInvalid(const AErrors: TArray<TFieldError>);

// A status moves one step at a time, forwards or back.
function CanChangeStatus(AFrom, ATo: TTaskStatus): Boolean;
function StatusConflictMessage(AFrom, ATo: TTaskStatus): string;
function FinishedChangeFor(AFrom, ATo: TTaskStatus): TFinishedChange;
function PageCount(ATotalResults: Int64; APageSize: Integer): Int64;

implementation

uses
  TextUtils;

const
  ID_FIELD = 'id';
  DESCRIPTION_FIELD = 'description';
  PRIORITY_FIELD = 'priority';
  STATUS_FIELD = 'status';
  MAX_DESCRIPTION_LENGTH = 100;
  MAX_SEARCH_LENGTH = 100;
  MAX_PAGE_INDEX = 1000000;
  DEFAULT_PAGE_SIZE = 20;
  MAX_PAGE_SIZE = 100;

  PRIORITY_MESSAGE = 'Priority must be 0 (Low), 1 (Medium) or 2 (High).';
  STATUS_MESSAGE = 'Status must be 0 (To do), 1 (Doing) or 2 (Done).';

  SORT_FIELD_NAMES: array[TTaskSortField] of string = ('created', 'priority', 'description');
  SORT_DIRECTION_NAMES: array[Boolean] of string = ('asc', 'desc');

procedure AddError(var AErrors: TArray<TFieldError>; const AField, AMessage: string);
begin
  AErrors := AErrors + [TFieldError.Create(AField, AMessage)];
end;

// Digits only: the RTL conversions also take signs, spaces and hexadecimal.
function TryReadDigits(const AText: string; out AValue: Int64): Boolean;
var
  LCharacter: Char;
begin
  AValue := 0;
  for LCharacter in AText do
    if (LCharacter < '0') or (LCharacter > '9') then
      Exit(False);
  Result := TryStrToInt64(AText, AValue);
end;

function ReadTaskId(const AText: string; var AErrors: TArray<TFieldError>): Int64;
begin
  if not TryReadDigits(AText, Result) or (Result = 0) then
    AddError(AErrors, ID_FIELD, 'Id must be a positive integer.');
end;

function ReadDescription(const AText: string; var AErrors: TArray<TFieldError>): string;
begin
  Result := TrimWhiteSpace(AText);
  if Result = '' then
    AddError(AErrors, DESCRIPTION_FIELD, 'Description is required.')
  // The database driver cuts a text at a NUL, and none of the others belongs in a one-line description.
  else if HasControlCharacter(Result) then
    AddError(AErrors, DESCRIPTION_FIELD, 'Description must not contain control characters.')
  else if Length(Result) > MAX_DESCRIPTION_LENGTH then
    AddError(AErrors, DESCRIPTION_FIELD, 'Description must be at most 100 characters.');
end;

// The number of an enumeration value in a body; -1 when an error was appended.
function ReadOrdinal(const AInput: TIntegerInput; AHighest: Integer; const AField, ARequiredMessage,
  ARangeMessage: string; var AErrors: TArray<TFieldError>): Integer;
begin
  Result := -1;
  if AInput.State = isMissing then
    AddError(AErrors, AField, ARequiredMessage)
  else if (AInput.State = isNotAnInteger) or (AInput.Value < 0) or (AInput.Value > AHighest) then
    AddError(AErrors, AField, ARangeMessage)
  else
    Result := AInput.Value;
end;

function ReadTaskData(const AInput: TTaskInput; var AErrors: TArray<TFieldError>): TTaskData;
var
  LPriority: Integer;
begin
  Result := Default(TTaskData);
  Result.Description := ReadDescription(AInput.Description, AErrors);
  LPriority := ReadOrdinal(AInput.Priority, Ord(High(TTaskPriority)), PRIORITY_FIELD, 'Priority is required.',
    PRIORITY_MESSAGE, AErrors);
  if LPriority >= 0 then
    Result.Priority := TTaskPriority(LPriority);
end;

function ReadTaskStatus(const AInput: TIntegerInput; var AErrors: TArray<TFieldError>): TTaskStatus;
var
  LStatus: Integer;
begin
  Result := tsToDo;
  LStatus := ReadOrdinal(AInput, Ord(High(TTaskStatus)), STATUS_FIELD, 'Status is required.', STATUS_MESSAGE,
    AErrors);
  if LStatus >= 0 then
    Result := TTaskStatus(LStatus);
end;

// A whole number of the query string; ADefault when the parameter was not sent.
function ReadNumber(const AText: string; ADefault, AMinimum, AMaximum: Integer; const AField, AMessage: string;
  var AErrors: TArray<TFieldError>): Integer;
var
  LValue: Int64;
begin
  if AText = '' then
    Exit(ADefault);
  if not TryReadDigits(AText, LValue) or (LValue < AMinimum) or (LValue > AMaximum) then
  begin
    AddError(AErrors, AField, AMessage);
    Exit(ADefault);
  end;
  Result := LValue;
end;

// The position of a text of the query string among the accepted ones, case included.
function ReadName(const AText: string; const ANames: array of string; ADefault: Integer; const AField,
  AMessage: string; var AErrors: TArray<TFieldError>): Integer;
var
  I: Integer;
begin
  if AText = '' then
    Exit(ADefault);
  for I := 0 to High(ANames) do
    if AText = ANames[I] then
      Exit(I);
  AddError(AErrors, AField, AMessage);
  Result := ADefault;
end;

procedure ReadFilters(const AParams: TTaskListParams; var AQuery: TTaskQuery; var AErrors: TArray<TFieldError>);
begin
  AQuery.Search := TrimWhiteSpace(AParams.Search);
  if Length(AQuery.Search) > MAX_SEARCH_LENGTH then
    AddError(AErrors, 'search', 'Search must be at most 100 characters.');

  AQuery.HasStatus := AParams.Status <> '';
  AQuery.Status := TTaskStatus(ReadNumber(AParams.Status, 0, 0, Ord(High(TTaskStatus)), STATUS_FIELD,
    STATUS_MESSAGE, AErrors));
  AQuery.HasPriority := AParams.Priority <> '';
  AQuery.Priority := TTaskPriority(ReadNumber(AParams.Priority, 0, 0, Ord(High(TTaskPriority)), PRIORITY_FIELD,
    PRIORITY_MESSAGE, AErrors));
end;

procedure ReadOrder(const AParams: TTaskListParams; var AQuery: TTaskQuery;
  var AErrors: TArray<TFieldError>);
begin
  AQuery.SortBy := TTaskSortField(ReadName(AParams.SortBy, SORT_FIELD_NAMES, Ord(sfCreated), 'sortBy',
    'Sort field must be created, priority or description.', AErrors));
  AQuery.Descending := Boolean(ReadName(AParams.SortDirection, SORT_DIRECTION_NAMES, Ord(True), 'sortDirection',
    'Sort direction must be asc or desc.', AErrors));
end;

procedure ReadPage(const AParams: TTaskListParams; var AQuery: TTaskQuery; var AErrors: TArray<TFieldError>);
begin
  AQuery.PageIndex := ReadNumber(AParams.PageIndex, 1, 1, MAX_PAGE_INDEX, 'pageIndex',
    'Page index must be between 1 and 1000000.', AErrors);
  AQuery.PageSize := ReadNumber(AParams.PageSize, DEFAULT_PAGE_SIZE, 1, MAX_PAGE_SIZE, 'pageSize',
    'Page size must be between 1 and 100.', AErrors);
end;

function ReadTaskSelection(const AParams: TTaskListParams; var AErrors: TArray<TFieldError>): TTaskQuery;
begin
  Result := Default(TTaskQuery);
  ReadFilters(AParams, Result, AErrors);
  ReadOrder(AParams, Result, AErrors);
end;

function ReadTaskQuery(const AParams: TTaskListParams): TTaskQuery;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  Result := ReadTaskSelection(AParams, LErrors);
  ReadPage(AParams, Result, LErrors);
  RaiseIfInvalid(LErrors);
end;

procedure RaiseIfInvalid(const AErrors: TArray<TFieldError>);
begin
  if Length(AErrors) > 0 then
    raise EValidationError.Create(AErrors);
end;

function CanChangeStatus(AFrom, ATo: TTaskStatus): Boolean;
begin
  Result := Abs(Ord(ATo) - Ord(AFrom)) = 1;
end;

function StatusConflictMessage(AFrom, ATo: TTaskStatus): string;
begin
  if AFrom = ATo then
    Result := Format('Task is already "%s".', [STATUS_LABELS[AFrom]])
  else
    Result := Format('Cannot change status from "%s" to "%s".', [STATUS_LABELS[AFrom], STATUS_LABELS[ATo]]);
end;

function FinishedChangeFor(AFrom, ATo: TTaskStatus): TFinishedChange;
begin
  if ATo = tsDone then
    Result := fcSet
  else if AFrom = tsDone then
    Result := fcClear
  else
    Result := fcKeep;
end;

function PageCount(ATotalResults: Int64; APageSize: Integer): Int64;
begin
  Result := (ATotalResults + APageSize - 1) div APageSize;
end;

end.
