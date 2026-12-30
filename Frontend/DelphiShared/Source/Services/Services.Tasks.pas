/// <summary> The task endpoints of the API (contract 4). </summary>
unit Services.Tasks;

interface

uses
  Models.Task, Models.TaskQuery, Services.Api, Services.TimeZone;

type
  ITaskService = interface
    ['{5D8A1F63-2C47-4B9E-A0D5-7E31B6C49F82}']
    function List(const Query: TTaskQuery): TTaskPage;
    function Get(Id: Int64): TTaskItem;
    // The list is read again after a change, so what the API answers to one is not read.
    procedure Add(const Draft: TTaskDraft);
    procedure Update(Id: Int64; const Draft: TTaskDraft);
    procedure ChangeStatus(Id: Int64; Status: TTaskStatus);
    procedure Remove(Id: Int64);
  end;

  TTaskService = class(TInterfacedObject, ITaskService)
  private
    FApi: IApiClient;
    FZone: IListTimeZone;
    function ListAnswer(const Query: TTaskQuery): string;
    function ListInZone(const Query: TTaskQuery; const Zone: string): string;
    procedure Send(const Method, Path: string; const Draft: TTaskDraft);
  public
    constructor Create(const Api: IApiClient; const Zone: IListTimeZone);
    function List(const Query: TTaskQuery): TTaskPage;
    function Get(Id: Int64): TTaskItem;
    procedure Add(const Draft: TTaskDraft);
    procedure Update(Id: Int64; const Draft: TTaskDraft);
    procedure ChangeStatus(Id: Int64; Status: TTaskStatus);
    procedure Remove(Id: Int64);
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, Models.ApiFailure, Services.Json;

const
  TasksPath = '/tasks';

function TaskPath(Id: Int64): string;
begin
  Result := Format('%s/%d', [TasksPath, Id]);
end;

procedure RefuseAnswer;
begin
  raise EApiFailure.Create(TApiFailure.Unexpected);
end;

function IntegerMember(Source: TJSONValue; const Name: string): Int64;
begin
  if (Source = nil) or not Source.TryGetValue<Int64>(Name, Result) then
    RefuseAnswer;
end;

function EnumMember(Source: TJSONValue; const Name: string; Highest: Integer): Integer;
var
  Value: Int64;
begin
  Value := IntegerMember(Source, Name);
  if (Value < 0) or (Value > Highest) then
    RefuseAnswer;
  Result := Value;
end;

function CountMember(Source: TJSONValue; const Name: string): Integer;
var
  Value: Int64;
begin
  Value := IntegerMember(Source, Name);
  if (Value < 0) or (Value > MaxInt) then
    RefuseAnswer;
  Result := Value;
end;

function RequiredText(Source: TJSONValue; const Name: string): string;
begin
  Result := JsonText(Source, Name);
  if Result = '' then
    RefuseAnswer;
end;

// Zero when the member is null, which only "finished" can be.
function DateMember(Source: TJSONValue; const Name: string): TDateTime;
var
  Text: string;
begin
  Text := JsonText(Source, Name);
  if Text = '' then
    Exit(0);
  if not TryISO8601ToDate(Text, Result, True) then
    RefuseAnswer;
end;

function ParseTask(Source: TJSONValue): TTaskItem;
begin
  Result.Id := IntegerMember(Source, 'id');
  Result.Description := Copy(RequiredText(Source, 'description'), 1, MaxDisplayTextLength);
  Result.Priority := TTaskPriority(EnumMember(Source, 'priority', Ord(High(TTaskPriority))));
  Result.Status := TTaskStatus(EnumMember(Source, 'status', Ord(High(TTaskStatus))));
  RequiredText(Source, 'created');
  Result.Created := DateMember(Source, 'created');
  Result.Finished := DateMember(Source, 'finished');
end;

function ParsePage(Source: TJSONObject; MaxItems: Integer): TTaskPage;
var
  Data: TJSONArray;
  Item: TJSONValue;
begin
  // More than was asked for would hold the screen while it is laid out.
  if (Source = nil) or not Source.TryGetValue<TJSONArray>('data', Data) or
    (Data.Count > MaxItems) then
    RefuseAnswer;
  Result.Items := nil;
  for Item in Data do
    Result.Items := Result.Items + [ParseTask(Item)];
  Result.PageIndex := CountMember(Source, 'pageIndex');
  Result.TotalPages := CountMember(Source, 'totalPages');
  Result.TotalResults := CountMember(Source, 'totalResults');
end;

// The API names the zone in its refusal when it does not know it (contract 4.1.1).
function IsUnknownZone(const Failure: TApiFailure): Boolean;
begin
  Result := (Failure.Status = HttpBadRequest) and (Failure.FieldMessage('timeZone') <> '');
end;

constructor TTaskService.Create(const Api: IApiClient; const Zone: IListTimeZone);
begin
  inherited Create;
  FApi := Api;
  FZone := Zone;
end;

function TTaskService.ListInZone(const Query: TTaskQuery; const Zone: string): string;
begin
  Result := FApi.Execute('GET', TasksPath + Query.ToQueryString + '&timeZone=' +
    EncodedQueryValue(Zone), '');
end;

// Only a period has days, and so a zone. A refused zone is repeated once, in UTC.
function TTaskService.ListAnswer(const Query: TTaskQuery): string;
var
  Zone: string;
begin
  if not Query.Period.HasDate then
    Exit(FApi.Execute('GET', TasksPath + Query.ToQueryString, ''));
  Zone := FZone.Name;
  try
    Result := ListInZone(Query, Zone);
  except
    on E: EApiFailure do
    begin
      if (Zone = UtcZone) or not IsUnknownZone(E.Failure) then
        raise;
      FZone.FallBackToUtc;
      Result := ListInZone(Query, UtcZone);
    end;
  end;
end;

function TTaskService.List(const Query: TTaskQuery): TTaskPage;
var
  Answer: TJSONObject;
begin
  Answer := ParseJsonObject(ListAnswer(Query));
  try
    Result := ParsePage(Answer, Query.PageSize);
  finally
    Answer.Free;
  end;
end;

function TTaskService.Get(Id: Int64): TTaskItem;
var
  Answer: TJSONObject;
begin
  Answer := ParseJsonObject(FApi.Execute('GET', TaskPath(Id), ''));
  try
    Result := ParseTask(Answer);
  finally
    Answer.Free;
  end;
end;

procedure TTaskService.Send(const Method, Path: string; const Draft: TTaskDraft);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('description', Draft.Description);
    Body.AddPair('priority', TJSONNumber.Create(Ord(Draft.Priority)));
    FApi.Execute(Method, Path, Body.ToJSON);
  finally
    Body.Free;
  end;
end;

procedure TTaskService.Add(const Draft: TTaskDraft);
begin
  Send('POST', TasksPath, Draft);
end;

procedure TTaskService.Update(Id: Int64; const Draft: TTaskDraft);
begin
  Send('PUT', TaskPath(Id), Draft);
end;

procedure TTaskService.ChangeStatus(Id: Int64; Status: TTaskStatus);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('status', TJSONNumber.Create(Ord(Status)));
    FApi.Execute('PATCH', TaskPath(Id) + '/status', Body.ToJSON);
  finally
    Body.Free;
  end;
end;

procedure TTaskService.Remove(Id: Int64);
begin
  FApi.Execute('DELETE', TaskPath(Id), '');
end;

end.
