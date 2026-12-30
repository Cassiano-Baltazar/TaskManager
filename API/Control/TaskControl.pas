unit TaskControl;

interface

uses
  ControlApi, GBSwagger.Path.Attributes, AuthDto, TaskDto, TaskEntity, TaskReportEntity;

type
  [SwagPath('tasks', 'Tasks')]
  TTaskControl = class(TControlApi)
  private
    function QueryText(const AName: string): string;
    function IdText: string;
    function ReadBody: TTaskInput;
    function ReadListParams: TTaskListParams;
    function TokenUserName: string;
    procedure SendReport(const AReport: TTaskReportFile);
  public
    [SwagGET('List tasks')]
    [SwagParamQuery('search', 'Text contained in the description, up to 100 characters')]
    [SwagParamQuery('status', '0 To do, 1 Doing, 2 Done', False, True)]
    [SwagParamQuery('priority', '0 Low, 1 Medium, 2 High', False, True)]
    [SwagParamQuery('sortBy', 'created (default), priority or description')]
    [SwagParamQuery('dateField', 'Date of the period: created (default) or finished')]
    [SwagParamQuery('dateFrom', 'First day of the period, YYYY-MM-DD')]
    [SwagParamQuery('dateTo', 'Last day of the period, included, YYYY-MM-DD')]
    [SwagParamQuery('timeZone', 'Time zone of those days: a name of GET /time-zones; UTC (default)')]
    [SwagParamQuery('sortDirection', 'desc (default) or asc')]
    [SwagParamQuery('pageIndex', 'From 1 (default)', False, True)]
    [SwagParamQuery('pageSize', '1 to 100, default 20', False, True)]
    [SwagResponse(200, TTaskPageDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure GetList;

    [SwagGET('report', 'Tasks as a PDF report', False, 'Answers 200 with a PDF file (application/pdf), not JSON; ' +
      'errors are JSON. Every task that matches, up to 1000, without paging.')]
    [SwagParamQuery('search', 'Text contained in the description, up to 100 characters')]
    [SwagParamQuery('status', '0 To do, 1 Doing, 2 Done', False, True)]
    [SwagParamQuery('priority', '0 Low, 1 Medium, 2 High', False, True)]
    [SwagParamQuery('sortBy', 'created (default), priority or description')]
    [SwagParamQuery('sortDirection', 'desc (default) or asc')]
    [SwagParamQuery('dateField', 'Date of the period: created (default) or finished')]
    [SwagParamQuery('dateFrom', 'First day of the period, YYYY-MM-DD')]
    [SwagParamQuery('dateTo', 'Last day of the period, included, YYYY-MM-DD')]
    [SwagParamQuery('timeZone', 'Zone of those days and of the dates printed: a name of GET /time-zones; UTC (default)')]
    [SwagResponse(200)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(422, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure GetReport;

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

const
  PDF_CONTENT_TYPE = 'application/pdf';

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

function TTaskControl.ReadListParams: TTaskListParams;
begin
  Result.Search := QueryText('search');
  Result.Status := QueryText('status');
  Result.Priority := QueryText('priority');
  Result.SortBy := QueryText('sortBy');
  Result.SortDirection := QueryText('sortDirection');
  Result.PageIndex := QueryText('pageIndex');
  Result.PageSize := QueryText('pageSize');
  Result.DateField := QueryText('dateField');
  Result.DateFrom := QueryText('dateFrom');
  Result.DateTo := QueryText('dateTo');
  Result.TimeZone := QueryText('timeZone');
end;

// horse-jwt keeps the claims of the validated token as the session of the request.
function TTaskControl.TokenUserName: string;
begin
  Result := FRequest.Session<TJSONObject>.GetValue<string>('name', '');
end;

procedure TTaskControl.SendReport(const AReport: TTaskReportFile);
begin
  FResponse.RawWebResponse.ContentType := PDF_CONTENT_TYPE;
  FResponse
    .AddHeader('Content-Disposition', Format('inline; filename="%s"', [AReport.FileName]))
    .AddHeader('Cache-Control', 'no-store')
    .Send(AReport.Content);
end;

procedure TTaskControl.GetList;
begin
  SendJson(FResponse, PageToJson(NewTaskService.List(ReadListParams)));
end;

procedure TTaskControl.GetReport;
begin
  SendReport(NewTaskReportService.Generate(ReadListParams, TokenUserName));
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
