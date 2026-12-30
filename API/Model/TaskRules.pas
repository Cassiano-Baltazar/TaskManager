unit TaskRules;

// Validation and status rules of the tasks (contract sections 3.4 and 5).

interface

uses
  System.SysUtils, TaskEntity, ApiErrors, TimeZones;

const
  STATUS_LABELS: array[TTaskStatus] of string = ('To do', 'Doing', 'Done');
  PRIORITY_LABELS: array[TTaskPriority] of string = ('Low', 'Medium', 'High');

procedure AddError(var AErrors: TArray<TFieldError>; const AField, AMessage: string);
// Each function appends what is wrong to AErrors and returns a value that only counts when nothing was appended.
function ReadTaskId(const AText: string; var AErrors: TArray<TFieldError>): Int64;
function ReadTaskData(const AInput: TTaskInput; var AErrors: TArray<TFieldError>): TTaskData;
function ReadTaskStatus(const AInput: TIntegerInput; var AErrors: TArray<TFieldError>): TTaskStatus;
// The search, filters, period (its days) and order of a query string, without the paging.
function ReadTaskSelection(const AParams: TTaskListParams; var AErrors: TArray<TFieldError>): TTaskQuery;
// UTC when not sent; nil when the name is not known, which is appended to AErrors.
function ReadTimeZone(const AName: string; const AZones: ITimeZones; var AErrors: TArray<TFieldError>): ITimeZone;
// The instants, in UTC, where the days of the period start and end in AZone.
procedure SetPeriodBounds(var APeriod: TTaskPeriod; const AZone: ITimeZone);
// Raises EValidationError naming every invalid parameter.
function ReadTaskQuery(const AParams: TTaskListParams; const AZones: ITimeZones): TTaskQuery;
// Raises EValidationError when there is anything in AErrors.
procedure RaiseIfInvalid(const AErrors: TArray<TFieldError>);

// A status moves one step at a time, forwards or back.
function CanChangeStatus(AFrom, ATo: TTaskStatus): Boolean;
function StatusConflictMessage(AFrom, ATo: TTaskStatus): string;
function FinishedChangeFor(AFrom, ATo: TTaskStatus): TFinishedChange;
function PageCount(ATotalResults: Int64; APageSize: Integer): Int64;

implementation

uses
  System.DateUtils, System.Math, TextUtils;

const
  ID_FIELD = 'id';
  DESCRIPTION_FIELD = 'description';
  PRIORITY_FIELD = 'priority';
  STATUS_FIELD = 'status';
  PERIOD_DATE_FIELD = 'dateField';
  FIRST_DAY_FIELD = 'dateFrom';
  LAST_DAY_FIELD = 'dateTo';
  TIME_ZONE_FIELD = 'timeZone';
  // What the datetime column holds comfortably.
  FIRST_YEAR = 2000;
  LAST_YEAR = 2099;
  MAX_DESCRIPTION_LENGTH = 100;
  MAX_SEARCH_LENGTH = 100;
  MAX_PAGE_INDEX = 1000000;
  DEFAULT_PAGE_SIZE = 20;
  MAX_PAGE_SIZE = 100;

  PRIORITY_MESSAGE = 'Priority must be 0 (Low), 1 (Medium) or 2 (High).';
  STATUS_MESSAGE = 'Status must be 0 (To do), 1 (Doing) or 2 (Done).';

  SORT_FIELD_NAMES: array[TTaskSortField] of string = ('created', 'priority', 'description');
  SORT_DIRECTION_NAMES: array[Boolean] of string = ('asc', 'desc');
  DATE_FIELD_NAMES: array[TTaskDateField] of string = ('created', 'finished');

  FIRST_DAY_MESSAGE = 'Start date must be a valid date from 2000-01-01 to 2099-12-31.';
  LAST_DAY_MESSAGE = 'End date must be a valid date from 2000-01-01 to 2099-12-31.';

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

// A day written exactly as YYYY-MM-DD.
function TryReadDay(const AText: string; out ADay: TDateTime): Boolean;
var
  LYear, LMonth, LDay: Int64;
begin
  ADay := 0;
  Result := (Length(AText) = Length('YYYY-MM-DD')) and (AText[5] = '-') and (AText[8] = '-') and
    TryReadDigits(Copy(AText, 1, 4), LYear) and TryReadDigits(Copy(AText, 6, 2), LMonth) and
    TryReadDigits(Copy(AText, 9, 2), LDay) and InRange(LYear, FIRST_YEAR, LAST_YEAR) and
    TryEncodeDate(LYear, LMonth, LDay, ADay);
end;

// True when a day was sent and it is valid.
function ReadDay(const AText, AField, AMessage: string; out ADay: TDateTime; var AErrors: TArray<TFieldError>): Boolean;
begin
  ADay := 0;
  if AText = '' then
    Exit(False);
  Result := TryReadDay(AText, ADay);
  if not Result then
    AddError(AErrors, AField, AMessage);
end;

procedure ReadPeriod(const AParams: TTaskListParams; var APeriod: TTaskPeriod; var AErrors: TArray<TFieldError>);
begin
  APeriod.Field := TTaskDateField(ReadName(AParams.DateField, DATE_FIELD_NAMES, Ord(dfCreated), PERIOD_DATE_FIELD,
    'Date field must be created or finished.', AErrors));
  APeriod.HasFirstDay := ReadDay(AParams.DateFrom, FIRST_DAY_FIELD, FIRST_DAY_MESSAGE, APeriod.FirstDay, AErrors);
  APeriod.HasLastDay := ReadDay(AParams.DateTo, LAST_DAY_FIELD, LAST_DAY_MESSAGE, APeriod.LastDay, AErrors);
  if APeriod.HasFirstDay and APeriod.HasLastDay and (APeriod.LastDay < APeriod.FirstDay) then
    AddError(AErrors, LAST_DAY_FIELD, 'End date must not be before the start date.');
end;

function ReadTimeZone(const AName: string; const AZones: ITimeZones; var AErrors: TArray<TFieldError>): ITimeZone;
var
  LName: string;
begin
  LName := AName;
  if LName = '' then
    LName := UTC_ZONE_NAME;
  if not AZones.TryFind(LName, Result) then
    AddError(AErrors, TIME_ZONE_FIELD, 'Time zone is not known.');
end;

procedure SetPeriodBounds(var APeriod: TTaskPeriod; const AZone: ITimeZone);
begin
  if APeriod.HasFirstDay then
    APeriod.FromUtc := AZone.StartOfDay(APeriod.FirstDay);
  if APeriod.HasLastDay then
    APeriod.BeforeUtc := AZone.StartOfDay(IncDay(APeriod.LastDay));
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
  ReadPeriod(AParams, Result.Period, AErrors);
  ReadOrder(AParams, Result, AErrors);
end;

function ReadTaskQuery(const AParams: TTaskListParams; const AZones: ITimeZones): TTaskQuery;
var
  LErrors: TArray<TFieldError>;
  LZone: ITimeZone;
  LHasPeriod: Boolean;
begin
  LErrors := nil;
  Result := ReadTaskSelection(AParams, LErrors);
  ReadPage(AParams, Result, LErrors);
  // The dates of the list are always UTC: the zone matters only for the days, and is looked up only when needed.
  LHasPeriod := Result.Period.HasFirstDay or Result.Period.HasLastDay;
  LZone := nil;
  if LHasPeriod or (AParams.TimeZone <> '') then
    LZone := ReadTimeZone(AParams.TimeZone, AZones, LErrors);
  RaiseIfInvalid(LErrors);
  if LHasPeriod then
    SetPeriodBounds(Result.Period, LZone);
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
