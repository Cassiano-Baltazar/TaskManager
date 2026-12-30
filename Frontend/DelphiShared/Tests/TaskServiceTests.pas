unit TaskServiceTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Models.ApiFailure, Models.Task, Models.TaskQuery,
  Services.Api, Services.Tasks, Services.Session, Services.Http,
  Services.TimeZone, Fakes;

type
  [TestFixture]
  TTaskServiceTests = class
  private
    FTransport: TFakeTransport;
    FService: ITaskService;
    procedure Answer(Status: Integer; const Body: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    [TestCase('a full page', '20,False')]
    [TestCase('one too many', '21,True')]
    procedure List_MoreTasksThanAsked_IsUnexpected(Count: Integer; Refused: Boolean);
    [Test]
    procedure List_AsksTheTasksOfTheSession_AndReadsThePage;
    [Test]
    procedure List_AnswerThatIsNotAPage_IsUnexpected;
    [Test]
    procedure List_TaskWithAnUnknownStatus_IsUnexpected;
    [Test]
    procedure ChangeStatus_SendsTheNumber;
    [Test]
    procedure Remove_SendsDelete;
    [Test]
    procedure Get_AsksOneTask;
    [Test]
    [TestCase('priority', '"priority":1|"priority":9', '|')]
    [TestCase('created', '2026-12-26T17:30:00.000Z|yesterday', '|')]
    [TestCase('no created', '"created":|"made":', '|')]
    [TestCase('finished', '2026-12-27T09:15:42.123Z|soon', '|')]
    [TestCase('no description', '"description":"Write"|"description":""', '|')]
    procedure Get_TaskThatDoesNotFollowTheContract_IsUnexpected(const Part, Wrong: string);
    [Test]
    [TestCase('pageIndex', '"pageIndex":1|"pageIndex":-1', '|')]
    [TestCase('totalPages', '"totalPages":1|"totalPages":-1', '|')]
    [TestCase('totalResults', '"totalResults":1|"totalResults":4294967296', '|')]
    procedure List_CountOutOfRange_IsUnexpected(const Part, Wrong: string);
    [Test]
    procedure ChangeAnswer_ThatCannotBeRead_IsStillASuccess;
    [Test]
    [TestCase('newest', '0,created,desc')]
    [TestCase('oldest', '1,created,asc')]
    [TestCase('high first', '2,priority,desc')]
    [TestCase('low first', '3,priority,asc')]
    [TestCase('description', '4,description,asc')]
    procedure Query_Sorting_IsTheOneOfTheContract(Sort: Integer;
      const Field, Direction: string);
    [Test]
    procedure AddAndUpdate_SendTheDraft;
    [Test]
    procedure Query_EncodesWhatTheSearchHolds;
    [Test]
    procedure NextStatus_IsOneStep;
  end;

implementation

uses
  System.DateUtils;

const
  Task = '{"id":42,"description":"Write","priority":1,"status":2,' +
    '"created":"2026-12-26T17:30:00.000Z","finished":"2026-12-27T09:15:42.123Z"}';

procedure TTaskServiceTests.Setup;
var
  Store: ISessionStore;
begin
  FTransport := TFakeTransport.Create;
  Store := TSessionStore.Create;
  Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  FService := TTaskService.Create(TApiClient.Create(FTransport, Store),
    TListTimeZone.Create(TFakeDeviceZone.Create));
end;

procedure TTaskServiceTests.TearDown;
begin
  FTransport.Handler := nil;
  FService := nil;
end;

procedure TTaskServiceTests.Answer(Status: Integer; const Body: string);
var
  Code: Integer;
  Text: string;
begin
  Code := Status;
  Text := Body;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Respond(Code, Text);
    end;
end;

procedure TTaskServiceTests.List_AsksTheTasksOfTheSession_AndReadsThePage;
var
  Page: TTaskPage;
begin
  Answer(200, '{"data":[' + Task + ',{"id":1,"description":"Read","priority":0,"status":0,' +
    '"created":"2026-12-26T10:00:00.000Z","finished":null}],' +
    '"pageIndex":2,"pageSize":20,"totalPages":3,"totalResults":41}');
  Page := FService.List(TTaskQuery.Initial);
  Assert.AreEqual('http://api.test:9000/TaskManagerAPI/v1/tasks?sortBy=created' +
    '&sortDirection=desc&pageIndex=1&pageSize=20', FTransport.Last.Url);
  Assert.AreEqual('access-1', FTransport.Last.BearerToken);
  Assert.AreEqual(2, Integer(Length(Page.Items)));
  Assert.AreEqual(Int64(42), Page.Items[0].Id);
  Assert.IsTrue(Page.Items[0].Status = tsDone);
  Assert.IsTrue(Page.Items[0].Priority = tpMedium);
  Assert.AreEqual('2026-12-26T17:30:00.000Z', DateToISO8601(Page.Items[0].Created));
  Assert.IsTrue(Page.Items[0].IsFinished);
  Assert.IsFalse(Page.Items[1].IsFinished);
  Assert.AreEqual(2, Page.PageIndex);
  Assert.AreEqual(3, Page.TotalPages);
  Assert.AreEqual(41, Page.TotalResults);
end;

procedure TTaskServiceTests.List_AnswerThatIsNotAPage_IsUnexpected;
begin
  Answer(200, '<html>');
  Assert.WillRaise(
    procedure
    begin
      FService.List(TTaskQuery.Initial);
    end, EApiFailure);
end;

procedure TTaskServiceTests.List_TaskWithAnUnknownStatus_IsUnexpected;
begin
  Answer(200, '{"data":[' + Task.Replace('"status":2', '"status":9') +
    '],"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}');
  Assert.WillRaise(
    procedure
    begin
      FService.List(TTaskQuery.Initial);
    end, EApiFailure);
end;

procedure TTaskServiceTests.ChangeStatus_SendsTheNumber;
begin
  Answer(200, Task);
  FService.ChangeStatus(42, tsDone);
  Assert.AreEqual('PATCH', FTransport.Last.Method);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/tasks/42/status'));
  Assert.AreEqual('{"status":2}', FTransport.Last.Body);
end;

procedure TTaskServiceTests.Get_AsksOneTask;
begin
  Answer(200, Task);
  Assert.AreEqual(Int64(42), FService.Get(42).Id);
  Assert.AreEqual('GET', FTransport.Last.Method);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/tasks/42'));
end;

procedure TTaskServiceTests.AddAndUpdate_SendTheDraft;
var
  Draft: TTaskDraft;
begin
  Draft.Description := 'Write "a"';
  Draft.Priority := tpHigh;
  Answer(201, Task);
  FService.Add(Draft);
  Assert.AreEqual('POST', FTransport.Last.Method);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/tasks'));
  Assert.AreEqual('{"description":"Write \"a\"","priority":2}', FTransport.Last.Body);
  Answer(200, Task);
  FService.Update(42, Draft);
  Assert.AreEqual('PUT', FTransport.Last.Method);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/tasks/42'));
  Assert.AreEqual('{"description":"Write \"a\"","priority":2}', FTransport.Last.Body);
end;

procedure TTaskServiceTests.Get_TaskThatDoesNotFollowTheContract_IsUnexpected(const Part,
  Wrong: string);
begin
  Assert.IsTrue(Task.Contains(Part), 'the case changes nothing');
  Answer(200, Task.Replace(Part, Wrong));
  Assert.WillRaise(
    procedure
    begin
      FService.Get(42);
    end, EApiFailure);
end;

procedure TTaskServiceTests.List_CountOutOfRange_IsUnexpected(const Part, Wrong: string);
const
  Page = '{"data":[],"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}';
begin
  Assert.IsTrue(Page.Contains(Part), 'the case changes nothing');
  Answer(200, Page.Replace(Part, Wrong));
  Assert.WillRaise(
    procedure
    begin
      FService.List(TTaskQuery.Initial);
    end, EApiFailure);
end;

procedure TTaskServiceTests.List_MoreTasksThanAsked_IsUnexpected(Count: Integer;
  Refused: Boolean);
const
  Task = ',{"id":%d,"description":"a","priority":0,"status":0,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}';
var
  Tasks: string;
  Index: Integer;
  Refusal: Boolean;
begin
  Tasks := '';
  for Index := 1 to Count do
    Tasks := Tasks + Format(Task, [Index]);
  Answer(200, Format('{"data":[%s],"pageIndex":1,"pageSize":20,"totalPages":1,' +
    '"totalResults":%d}', [Tasks.Substring(1), Count]));
  Refusal := False;
  try
    FService.List(TTaskQuery.Initial);
  except
    on EApiFailure do
      Refusal := True;
  end;
  Assert.AreEqual(Refused, Refusal);
end;

procedure TTaskServiceTests.ChangeAnswer_ThatCannotBeRead_IsStillASuccess;
var
  Draft: TTaskDraft;
begin
  Answer(200, '<html>');
  Draft := Default(TTaskDraft);
  FService.ChangeStatus(42, tsDone);
  FService.Add(Draft);
  FService.Update(42, Draft);
  Assert.AreEqual('PUT', FTransport.Last.Method);
end;

procedure TTaskServiceTests.Query_Sorting_IsTheOneOfTheContract(Sort: Integer;
  const Field, Direction: string);
var
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Query.Sort := TSortOption(Sort);
  Assert.StartsWith('?sortBy=' + Field + '&sortDirection=' + Direction + '&',
    Query.ToQueryString);
end;

procedure TTaskServiceTests.Remove_SendsDelete;
begin
  Answer(204, '');
  FService.Remove(42);
  Assert.AreEqual('DELETE', FTransport.Last.Method);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/tasks/42'));
end;

procedure TTaskServiceTests.Query_EncodesWhatTheSearchHolds;
var
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Query.Search := 'a+b &=#%' + #$00E9;
  Query.Status := Ord(tsDoing);
  Query.Priority := Ord(tpHigh);
  Query.Sort := soPriorityLow;
  Assert.AreEqual('?sortBy=priority&sortDirection=asc&pageIndex=1&pageSize=20' +
    '&search=a%2Bb%20%26%3D%23%25%C3%A9&status=1&priority=2', Query.ToQueryString);
end;

procedure TTaskServiceTests.NextStatus_IsOneStep;
begin
  Assert.IsTrue(NextStatus(tsTodo) = tsDoing);
  Assert.IsTrue(NextStatus(tsDoing) = tsDone);
  Assert.IsTrue(NextStatus(tsDone) = tsDoing);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskServiceTests);

end.
