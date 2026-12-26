unit TaskControl;

interface

uses
  ControlApi, GBSwagger.Path.Attributes, AuthDto, TaskDto, TaskEntity;

type
  [SwagPath('tasks', 'Tasks')]
  TTaskControl = class(TControlApi)
  private
    function QueryText(const AName: string): string;
    function IdText: string;
    function ReadBody: TTaskInput;
  public
    [SwagGET('List tasks')]
    [SwagParamQuery('search', 'Text contained in the description, up to 100 characters')]
    [SwagParamQuery('status', '0 To do, 1 Doing, 2 Done', False, True)]
    [SwagParamQuery('priority', '0 Low, 1 Medium, 2 High', False, True)]
    [SwagParamQuery('sortBy', 'created (default), priority or description')]
    [SwagParamQuery('sortDirection', 'desc (default) or asc')]
    [SwagParamQuery('pageIndex', 'From 1 (default)', False, True)]
    [SwagParamQuery('pageSize', '1 to 100, default 20', False, True)]
    [SwagResponse(200, TTaskPageDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure GetList;

    [SwagGET('{id}', 'Get a task')]
    [SwagParamPath('id', 'Task id', True)]
    [SwagResponse(200, TTaskDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(404, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure GetById;

    [SwagPOST('Create a task; its status is To do')]
    [SwagParamBody('body', TTaskBody)]
    [SwagResponse(201, TTaskDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Add;

    [SwagPUT('{id}', 'Change the description and priority of a task')]
    [SwagParamPath('id', 'Task id', True)]
    [SwagParamBody('body', TTaskBody)]
    [SwagResponse(200, TTaskDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(404, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Update;

    [SwagPATCH('{id}/status', 'Move a task one status forwards or back')]
    [SwagParamPath('id', 'Task id', True)]
    [SwagParamBody('body', TTaskStatusBody)]
    [SwagResponse(200, TTaskDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(404, TErrorDto)]
    [SwagResponse(409, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure ChangeStatus;

    [SwagDELETE('{id}', 'Delete a task')]
    [SwagParamPath('id', 'Task id', True)]
    [SwagResponse(204)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(404, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Remove;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, Horse, HttpJson, ServiceFactory;

function TaskToJson(const ATask: TTaskItem): TJSONObject;
var
  LFinished: TJSONValue;
begin
  if ATask.IsFinished then
    LFinished := TJSONString.Create(DateToISO8601(ATask.Finished, True))
  else
    LFinished := TJSONNull.Create;

  Result := TJSONObject.Create;
  Result.AddPair('id', TJSONNumber.Create(ATask.Id));
  Result.AddPair('description', ATask.Description);
  Result.AddPair('priority', TJSONNumber.Create(Ord(ATask.Priority)));
  Result.AddPair('status', TJSONNumber.Create(Ord(ATask.Status)));
  Result.AddPair('created', DateToISO8601(ATask.Created, True));
  Result.AddPair('finished', LFinished);
end;

function PageToJson(const APage: TTaskPage): TJSONObject;
var
  LData: TJSONArray;
  LTask: TTaskItem;
begin
  LData := TJSONArray.Create;
  for LTask in APage.Items do
    LData.AddElement(TaskToJson(LTask));

  Result := TJSONObject.Create;
  Result.AddPair('data', LData);
  Result.AddPair('pageIndex', TJSONNumber.Create(APage.PageIndex));
  Result.AddPair('pageSize', TJSONNumber.Create(APage.PageSize));
  Result.AddPair('totalPages', TJSONNumber.Create(APage.TotalPages));
  Result.AddPair('totalResults', TJSONNumber.Create(APage.TotalResults));
end;

function TTaskControl.QueryText(const AName: string): string;
begin
  if FRequest.Query.ContainsKey(AName) then
    Result := FRequest.Query[AName]
  else
    Result := '';
end;

function TTaskControl.IdText: string;
begin
  Result := FRequest.Params['id'];
end;

function TTaskControl.ReadBody: TTaskInput;
var
  LBody: TJSONObject;
begin
  LBody := RequireJsonObject(FRequest);
  Result.Description := JsonText(LBody, 'description');
  Result.Priority := JsonInteger(LBody, 'priority');
end;

procedure TTaskControl.GetList;
var
  LParams: TTaskListParams;
begin
  LParams.Search := QueryText('search');
  LParams.Status := QueryText('status');
  LParams.Priority := QueryText('priority');
  LParams.SortBy := QueryText('sortBy');
  LParams.SortDirection := QueryText('sortDirection');
  LParams.PageIndex := QueryText('pageIndex');
  LParams.PageSize := QueryText('pageSize');
  SendJson(FResponse, PageToJson(NewTaskService.List(LParams)));
end;

procedure TTaskControl.GetById;
begin
  SendJson(FResponse, TaskToJson(NewTaskService.Get(IdText)));
end;

procedure TTaskControl.Add;
var
  LInput: TTaskInput;
begin
  LInput := ReadBody;
  SendJson(FResponse, TaskToJson(NewTaskService.Add(LInput)), THTTPStatus.Created);
end;

procedure TTaskControl.Update;
var
  LInput: TTaskInput;
begin
  LInput := ReadBody;
  SendJson(FResponse, TaskToJson(NewTaskService.Update(IdText, LInput)));
end;

procedure TTaskControl.ChangeStatus;
var
  LStatus: TIntegerInput;
begin
  LStatus := JsonInteger(RequireJsonObject(FRequest), 'status');
  SendJson(FResponse, TaskToJson(NewTaskService.ChangeStatus(IdText, LStatus)));
end;

procedure TTaskControl.Remove;
begin
  NewTaskService.Delete(IdText);
  FResponse.Status(THTTPStatus.NoContent);
end;

end.
