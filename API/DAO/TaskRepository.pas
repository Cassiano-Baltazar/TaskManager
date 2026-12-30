unit TaskRepository;

// The only SQL on dbo.TASK. Dates are stored in UTC, by the clock of the database.

interface

uses
  TaskEntity, Repositories;

type
  TTaskRepository = class(TInterfacedObject, ITaskRepository)
  public
    function Count(const AQuery: TTaskQuery): Int64;
    function List(const AQuery: TTaskQuery): TArray<TTaskItem>;
    function TryFind(AId: Int64; out ATask: TTaskItem): Boolean;
    function Insert(const AData: TTaskData): TTaskItem;
    function TryUpdate(AId: Int64; const AData: TTaskData; out ATask: TTaskItem): Boolean;
    function TryChangeStatus(AId: Int64; AFrom, ATo: TTaskStatus; AFinished: TFinishedChange;
      out ATask: TTaskItem): Boolean;
    function TryDelete(AId: Int64): Boolean;
  end;

implementation

uses
  System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, Database;

const
  COLUMNS = 'ID_TASK, DESCRIPTION, PRIORITY, STATUS, CREATED, FINISHED';
  WRITTEN_COLUMNS = 'INSERTED.ID_TASK, INSERTED.DESCRIPTION, INSERTED.PRIORITY, INSERTED.STATUS, ' +
    'INSERTED.CREATED, INSERTED.FINISHED';

  // Sorting and direction come only from these lists, never from the request.
  SORT_COLUMNS: array[TTaskSortField] of string = ('CREATED', 'PRIORITY', 'DESCRIPTION');
  DIRECTIONS: array[Boolean] of string = ('ASC', 'DESC');
  DATE_COLUMNS: array[TTaskDateField] of string = ('CREATED', 'FINISHED');
  FINISHED_VALUES: array[TFinishedChange] of string = ('FINISHED', 'GETUTCDATE()', 'NULL');

function ReadTask(AQuery: TFDQuery): TTaskItem;
begin
  Result.Id := AQuery.FieldByName('ID_TASK').AsLargeInt;
  Result.Description := AQuery.FieldByName('DESCRIPTION').AsWideString;
  Result.Priority := TTaskPriority(AQuery.FieldByName('PRIORITY').AsInteger);
  Result.Status := TTaskStatus(AQuery.FieldByName('STATUS').AsInteger);
  Result.Created := AQuery.FieldByName('CREATED').AsDateTime;
  Result.IsFinished := not AQuery.FieldByName('FINISHED').IsNull;
  Result.Finished := AQuery.FieldByName('FINISHED').AsDateTime;
end;

// Opens a statement that returns at most one task.
function TryReadTask(AQuery: TFDQuery; out ATask: TTaskItem): Boolean;
begin
  AQuery.Open;
  Result := not AQuery.IsEmpty;
  if Result then
    ATask := ReadTask(AQuery);
end;

procedure SetText(AQuery: TFDQuery; const AName, AValue: string);
var
  LParam: TFDParam;
begin
  LParam := AQuery.ParamByName(AName);
  LParam.DataType := ftWideString;
  LParam.AsWideString := AValue;
end;

function WhereClause(const AQuery: TTaskQuery): string;
begin
  Result := ' WHERE 1 = 1';
  // CHARINDEX takes %, _ and [ literally.
  if AQuery.Search <> '' then
    Result := Result + ' AND CHARINDEX(:SEARCH, DESCRIPTION) > 0';
  if AQuery.HasStatus then
    Result := Result + ' AND STATUS = :STATUS';
  if AQuery.HasPriority then
    Result := Result + ' AND PRIORITY = :PRIORITY';
  // A task without the date is in no period.
  if AQuery.Period.HasFirstDay then
    Result := Result + ' AND ' + DATE_COLUMNS[AQuery.Period.Field] + ' >= :PERIOD_FROM';
  if AQuery.Period.HasLastDay then
    Result := Result + ' AND ' + DATE_COLUMNS[AQuery.Period.Field] + ' < :PERIOD_BEFORE';
end;

procedure SetFilters(ATarget: TFDQuery; const AQuery: TTaskQuery);
begin
  if AQuery.Search <> '' then
    SetText(ATarget, 'SEARCH', AQuery.Search);
  if AQuery.HasStatus then
    ATarget.ParamByName('STATUS').AsSmallInt := Ord(AQuery.Status);
  if AQuery.HasPriority then
    ATarget.ParamByName('PRIORITY').AsSmallInt := Ord(AQuery.Priority);
  if AQuery.Period.HasFirstDay then
    ATarget.ParamByName('PERIOD_FROM').AsDateTime := AQuery.Period.FromUtc;
  if AQuery.Period.HasLastDay then
    ATarget.ParamByName('PERIOD_BEFORE').AsDateTime := AQuery.Period.BeforeUtc;
end;

procedure SetTaskData(ATarget: TFDQuery; const AData: TTaskData);
begin
  SetText(ATarget, 'DESCRIPTION', AData.Description);
  ATarget.ParamByName('PRIORITY').AsSmallInt := Ord(AData.Priority);
end;

function TTaskRepository.Count(const AQuery: TTaskQuery): Int64;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'SELECT COUNT_BIG(*) FROM dbo.TASK' + WhereClause(AQuery);
    SetFilters(LQuery, AQuery);
    LQuery.Open;
    Result := LQuery.Fields[0].AsLargeInt;
  finally
    LQuery.Free;
  end;
end;

function TTaskRepository.List(const AQuery: TTaskQuery): TArray<TTaskItem>;
var
  LQuery: TFDQuery;
  LDirection: string;
begin
  Result := nil;
  LDirection := DIRECTIONS[AQuery.Descending];
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'SELECT ' + COLUMNS + ' FROM dbo.TASK' + WhereClause(AQuery) +
      ' ORDER BY ' + SORT_COLUMNS[AQuery.SortBy] + ' ' + LDirection + ', ID_TASK ' + LDirection +
      ' OFFSET :SKIP ROWS FETCH NEXT :TAKE ROWS ONLY';
    SetFilters(LQuery, AQuery);
    LQuery.ParamByName('SKIP').AsInteger := (AQuery.PageIndex - 1) * AQuery.PageSize;
    LQuery.ParamByName('TAKE').AsInteger := AQuery.PageSize;
    LQuery.Open;

    while not LQuery.Eof do
    begin
      Result := Result + [ReadTask(LQuery)];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

function TTaskRepository.TryFind(AId: Int64; out ATask: TTaskItem): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'SELECT ' + COLUMNS + ' FROM dbo.TASK WHERE ID_TASK = :ID_TASK';
    LQuery.ParamByName('ID_TASK').AsLargeInt := AId;
    Result := TryReadTask(LQuery, ATask);
  finally
    LQuery.Free;
  end;
end;

function TTaskRepository.Insert(const AData: TTaskData): TTaskItem;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'INSERT INTO dbo.TASK (DESCRIPTION, PRIORITY, STATUS, CREATED) OUTPUT ' + WRITTEN_COLUMNS +
      ' VALUES (:DESCRIPTION, :PRIORITY, :STATUS, GETUTCDATE())';
    SetTaskData(LQuery, AData);
    LQuery.ParamByName('STATUS').AsSmallInt := Ord(tsToDo);
    TryReadTask(LQuery, Result);
  finally
    LQuery.Free;
  end;
end;

function TTaskRepository.TryUpdate(AId: Int64; const AData: TTaskData; out ATask: TTaskItem): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'UPDATE dbo.TASK SET DESCRIPTION = :DESCRIPTION, PRIORITY = :PRIORITY OUTPUT ' +
      WRITTEN_COLUMNS + ' WHERE ID_TASK = :ID_TASK';
    SetTaskData(LQuery, AData);
    LQuery.ParamByName('ID_TASK').AsLargeInt := AId;
    Result := TryReadTask(LQuery, ATask);
  finally
    LQuery.Free;
  end;
end;

// One statement checks the current status and changes it, so two clients cannot both start from the same one.
function TTaskRepository.TryChangeStatus(AId: Int64; AFrom, ATo: TTaskStatus; AFinished: TFinishedChange;
  out ATask: TTaskItem): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'UPDATE dbo.TASK SET STATUS = :NEW_STATUS, FINISHED = ' + FINISHED_VALUES[AFinished] +
      ' OUTPUT ' + WRITTEN_COLUMNS + ' WHERE ID_TASK = :ID_TASK AND STATUS = :CURRENT_STATUS';
    LQuery.ParamByName('NEW_STATUS').AsSmallInt := Ord(ATo);
    LQuery.ParamByName('ID_TASK').AsLargeInt := AId;
    LQuery.ParamByName('CURRENT_STATUS').AsSmallInt := Ord(AFrom);
    Result := TryReadTask(LQuery, ATask);
  finally
    LQuery.Free;
  end;
end;

function TTaskRepository.TryDelete(AId: Int64): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'DELETE FROM dbo.TASK WHERE ID_TASK = :ID_TASK';
    LQuery.ParamByName('ID_TASK').AsLargeInt := AId;
    LQuery.ExecSQL;
    Result := LQuery.RowsAffected > 0;
  finally
    LQuery.Free;
  end;
end;

end.
