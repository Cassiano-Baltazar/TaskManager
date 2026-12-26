unit TaskHttpTests;

// Every test works on tasks carrying its own marker, which are removed when it ends.

interface

uses
  DUnitX.TestFramework, System.JSON, ApiClient;

type
  [TestFixture]
  [Category('Integration')]
  TTaskHttpTests = class
  private
    FMarker: string;
    function Call(const AMethod, APath: string; const ABody: string = ''): TApiResponse;
    function TaskBody(const ADescription: string; APriority: Integer): string;
    function CreateTask(const ADescription: string; APriority: Integer = 0): string;
    function ChangeStatus(const AId: string; AStatus: Integer): TApiResponse;
    // The descriptions of the listed page, without the marker, joined with commas.
    function Listed(const AQuery: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Create_ValidBody_Returns201WithTheContractShape;
    [Test]
    procedure Create_ReadOnlyFields_AreIgnored;
    [Test]
    procedure Create_InvalidFields_ReportsAllAtOnce;
    [Test]
    procedure Create_WithoutToken_Returns401BeforeValidating;
    [Test]
    procedure GetById_ExistingTask_ReturnsIt;
    [Test]
    [TestCase('Unknown', '9223372036854775807|404', '|')]
    [TestCase('Zero', '0|400', '|')]
    [TestCase('Negative', '-1|400', '|')]
    [TestCase('Text', 'abc|400', '|')]
    [TestCase('Fraction', '1.5|400', '|')]
    [TestCase('TooLarge', '9223372036854775808|400', '|')]
    procedure GetById_OtherIds(const AId: string; AStatus: Integer);
    [Test]
    procedure Update_ValidBody_KeepsStatusAndDates;
    [Test]
    procedure Update_InvalidBodyOfUnknownTask_Returns400;
    [Test]
    procedure Update_UnknownTask_Returns404;
    [Test]
    procedure Status_FullCycle_SetsAndClearsFinished;
    [Test]
    procedure Status_NotAllowed_Returns409WithMessage;
    [Test]
    procedure Status_InvalidOrUnknown;
    [Test]
    procedure Status_TwoAtOnce_OnlyOneApplies;
    [Test]
    procedure Delete_Task_Returns204Then404;
    [Test]
    procedure Description_AnyScript_SurvivesTheRoundTrip;
    [Test]
    procedure List_Search_TakesWildcardsLiterally;
    [Test]
    procedure List_Filters_AreCombined;
    [Test]
    procedure List_Sorting_UsesIdAsTieBreaker;
    [Test]
    procedure List_Paging_ReportsTotals;
    [Test]
    procedure List_NoResults_HasZeroTotals;
    [Test]
    procedure List_InvalidParameters_ReportsAllAtOnce;
    [Test]
    procedure List_EmptyAndUnknownParameters_AreIgnored;
    [Test]
    procedure List_LargeAnswer_IsCompressed;
    [Test]
    procedure Dates_AreStoredInUtc;
    [Test]
    procedure Update_DoneTask_KeepsStatusCreatedAndFinished;
    [Test]
    procedure List_Search_TellsEmojiApart;
    [Test]
    procedure Create_ControlCharacterInDescription_Returns400;
    [Test]
    procedure Swagger_DescribesTheTaskRoutes;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.DateUtils, System.Generics.Collections, System.Net.URLClient, IntegrationContext, TestEnvironment;

const
  RACE_ROUNDS = 10;
  ISO_UTC_PATTERN = '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$';

procedure TTaskHttpTests.Setup;
begin
  FMarker := NewMarker;
end;

procedure TTaskHttpTests.TearDown;
begin
  DeleteTasksContaining(FMarker);
end;

function TTaskHttpTests.Call(const AMethod, APath, ABody: string): TApiResponse;
begin
  Result := Send(AMethod, Url(APath), ABody, AccessToken);
end;

function TTaskHttpTests.TaskBody(const ADescription: string; APriority: Integer): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('description', ADescription);
    LBody.AddPair('priority', TJSONNumber.Create(APriority));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

function TTaskHttpTests.CreateTask(const ADescription: string; APriority: Integer): string;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('POST', '/tasks', TaskBody(FMarker + ADescription, APriority));
  Assert.AreEqual(201, LResponse.Status, LResponse.Body);
  Result := LResponse.Value('id');
end;

function TTaskHttpTests.ChangeStatus(const AId: string; AStatus: Integer): TApiResponse;
begin
  Result := Call('PATCH', '/tasks/' + AId + '/status', Format('{"status":%d}', [AStatus]));
end;

function TTaskHttpTests.Listed(const AQuery: string): string;
var
  LResponse: TApiResponse;
  LJson: TJSONObject;
  LItem: TJSONValue;
  LNames: TArray<string>;
begin
  LResponse := Call('GET', '/tasks?search=' + FMarker + AQuery);
  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  LNames := nil;
  LJson := LResponse.Json;
  try
    for LItem in LJson.GetValue<TJSONArray>('data') do
      LNames := LNames + [LItem.GetValue<string>('description').Replace(FMarker, '')];
  finally
    LJson.Free;
  end;
  Result := string.Join(',', LNames);
end;

procedure TTaskHttpTests.Create_ValidBody_Returns201WithTheContractShape;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('POST', '/tasks', TaskBody('  ' + FMarker + ' trimmed  ', 2));

  Assert.AreEqual(201, LResponse.Status, LResponse.Body);
  Assert.AreEqual(FMarker + ' trimmed', LResponse.Value('description'));
  Assert.AreEqual('2', LResponse.Value('priority'));
  Assert.AreEqual('0', LResponse.Value('status'));
  Assert.IsMatch(ISO_UTC_PATTERN, LResponse.Value('created'));
  Assert.Contains(LResponse.Body, '"finished":null');
  Assert.IsTrue(StrToInt64(LResponse.Value('id')) > 0);
end;

procedure TTaskHttpTests.Create_ReadOnlyFields_AreIgnored;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('POST', '/tasks', Format('{"id":1,"status":2,"created":"2000-01-01T00:00:00.000Z",' +
    '"finished":"2000-01-01T00:00:00.000Z","extra":true,"description":"%s","priority":1}', [FMarker]));

  Assert.AreEqual(201, LResponse.Status, LResponse.Body);
  Assert.AreEqual('0', LResponse.Value('status'));
  Assert.AreNotEqual('1', LResponse.Value('id'));
  Assert.IsFalse(LResponse.Value('created').StartsWith('2000'));
  Assert.Contains(LResponse.Body, '"finished":null');
end;

procedure TTaskHttpTests.Create_InvalidFields_ReportsAllAtOnce;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('POST', '/tasks', '{"description":"   ","priority":"1"}');

  Assert.AreEqual(400, LResponse.Status);
  Assert.AreEqual('Validation failed.', LResponse.Value('message'));
  Assert.AreEqual('Description is required.', LResponse.Value('errors[0].message'));
  Assert.AreEqual('Priority must be 0 (Low), 1 (Medium) or 2 (High).', LResponse.Value('errors[1].message'));

  LResponse := Call('POST', '/tasks', '{}');
  Assert.AreEqual('Priority is required.', LResponse.Value('errors[1].message'));
end;

procedure TTaskHttpTests.Create_WithoutToken_Returns401BeforeValidating;
begin
  Assert.AreEqual(401, Send('POST', Url('/tasks'), '{}').Status);
  Assert.AreEqual(401, Send('GET', Url('/tasks/abc')).Status);
  Assert.AreEqual(401, Send('PUT', Url('/tasks/1'), '{}').Status);
  Assert.AreEqual(401, Send('PATCH', Url('/tasks/1/status'), '{}').Status);
  Assert.AreEqual(401, Send('DELETE', Url('/tasks/1')).Status);
end;

procedure TTaskHttpTests.GetById_ExistingTask_ReturnsIt;
var
  LId: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' one', 1);

  LResponse := Call('GET', '/tasks/' + LId);

  Assert.AreEqual(200, LResponse.Status);
  Assert.AreEqual(LId, LResponse.Value('id'));
  Assert.AreEqual(FMarker + ' one', LResponse.Value('description'));
  Assert.Contains(LResponse.Body, '"finished":null');
end;

procedure TTaskHttpTests.GetById_OtherIds(const AId: string; AStatus: Integer);
var
  LResponse: TApiResponse;
begin
  LResponse := Call('GET', '/tasks/' + AId);

  Assert.AreEqual(AStatus, LResponse.Status, LResponse.Body);
  if AStatus = 404 then
    Assert.AreEqual('Task not found.', LResponse.Value('message'))
  else
    Assert.AreEqual('Id must be a positive integer.', LResponse.Value('errors[0].message'));
end;

procedure TTaskHttpTests.Update_ValidBody_KeepsStatusAndDates;
var
  LId, LCreated: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' before', 0);
  ChangeStatus(LId, 1);
  LCreated := Call('GET', '/tasks/' + LId).Value('created');

  LResponse := Call('PUT', '/tasks/' + LId, TaskBody(FMarker + ' after', 2));

  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  Assert.AreEqual(FMarker + ' after', LResponse.Value('description'));
  Assert.AreEqual('2', LResponse.Value('priority'));
  Assert.AreEqual('1', LResponse.Value('status'));
  Assert.AreEqual(LCreated, LResponse.Value('created'));
end;

procedure TTaskHttpTests.Update_InvalidBodyOfUnknownTask_Returns400;
begin
  Assert.AreEqual(400, Call('PUT', '/tasks/9223372036854775807', '{}').Status);
end;

procedure TTaskHttpTests.Update_UnknownTask_Returns404;
begin
  Assert.AreEqual(404, Call('PUT', '/tasks/9223372036854775807', TaskBody(FMarker, 0)).Status);
end;

procedure TTaskHttpTests.Status_FullCycle_SetsAndClearsFinished;
var
  LId: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' cycle');

  Assert.Contains(ChangeStatus(LId, 1).Body, '"finished":null');
  LResponse := ChangeStatus(LId, 2);
  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  Assert.AreEqual('2', LResponse.Value('status'));
  Assert.IsMatch(ISO_UTC_PATTERN, LResponse.Value('finished'));
  // Both come from the clock of the database, in UTC: ISO texts compare in time order.
  Assert.IsTrue(LResponse.Value('finished') >= LResponse.Value('created'));
  Assert.Contains(ChangeStatus(LId, 1).Body, '"finished":null');
  Assert.AreEqual('0', ChangeStatus(LId, 0).Value('status'));
end;

procedure TTaskHttpTests.Status_NotAllowed_Returns409WithMessage;
var
  LId: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' conflict');

  LResponse := ChangeStatus(LId, 2);
  Assert.AreEqual(409, LResponse.Status, LResponse.Body);
  Assert.AreEqual('Cannot change status from "To do" to "Done".', LResponse.Value('message'));
  LResponse := ChangeStatus(LId, 0);
  Assert.AreEqual(409, LResponse.Status);
  Assert.AreEqual('Task is already "To do".', LResponse.Value('message'));
  Assert.AreEqual('0', Call('GET', '/tasks/' + LId).Value('status'));
end;

procedure TTaskHttpTests.Status_InvalidOrUnknown;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('PATCH', '/tasks/1/status', '{"status":3}');
  Assert.AreEqual(400, LResponse.Status);
  Assert.AreEqual('Status must be 0 (To do), 1 (Doing) or 2 (Done).', LResponse.Value('errors[0].message'));
  Assert.AreEqual('Status is required.', Call('PATCH', '/tasks/1/status', '{"status":null}').Value('errors[0].message'));
  Assert.AreEqual(404, ChangeStatus('9223372036854775807', 1).Status);
end;

procedure TTaskHttpTests.Status_TwoAtOnce_OnlyOneApplies;
var
  LId, LUrl, LToken: string;
  LStatuses: array[0..1] of Integer;
  LThreads: array[0..1] of TThread;
  LRound, I: Integer;

  function Patch(AIndex: Integer): TThread;
  begin
    Result := TThread.CreateAnonymousThread(
      procedure
      begin
        LStatuses[AIndex] := Send('PATCH', LUrl, '{"status":1}', LToken).Status;
      end);
    Result.FreeOnTerminate := False;
  end;

begin
  LToken := AccessToken;
  for LRound := 1 to RACE_ROUNDS do
  begin
    LId := CreateTask(' race');
    LUrl := Url('/tasks/' + LId + '/status');
    for I := 0 to 1 do
      LThreads[I] := Patch(I);
    try
      for I := 0 to 1 do
        LThreads[I].Start;
      for I := 0 to 1 do
        LThreads[I].WaitFor;
    finally
      for I := 0 to 1 do
        LThreads[I].Free;
    end;
    Assert.AreEqual(200 + 409, LStatuses[0] + LStatuses[1], Format('round %d: %d and %d',
      [LRound, LStatuses[0], LStatuses[1]]));
  end;
end;

procedure TTaskHttpTests.Delete_Task_Returns204Then404;
var
  LId: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' doomed');

  LResponse := Call('DELETE', '/tasks/' + LId);
  Assert.AreEqual(204, LResponse.Status);
  Assert.AreEqual('', LResponse.Body);
  Assert.AreEqual(404, Call('DELETE', '/tasks/' + LId).Status);
  Assert.AreEqual(404, Call('GET', '/tasks/' + LId).Status);
end;

procedure TTaskHttpTests.Description_AnyScript_SurvivesTheRoundTrip;
var
  LText, LId: string;
begin
  // Accents, an emoji (a surrogate pair), Japanese and Greek; 100 UTF-16 units in all.
  LText := FMarker + ' a' + #$00E7#$00E3'o ' + #$D83D#$DE80' ' + #$65E5#$672C#$8A9E' ' + #$03A9;
  LText := LText + StringOfChar(#$00E9, 100 - Length(LText));

  LId := Call('POST', '/tasks', TaskBody(LText, 0)).Value('id');

  Assert.AreEqual(LText, Call('GET', '/tasks/' + LId).Value('description'));
  Assert.AreEqual(LText.Replace(FMarker, ''), Listed(''));
end;

procedure TTaskHttpTests.List_Search_TakesWildcardsLiterally;
begin
  CreateTask(' 100% done');
  CreateTask(' 100 done');
  CreateTask(' a_b');
  CreateTask(' axb');
  CreateTask(' [x]');
  CreateTask(' C++ a' + #$00E7#$00E3'o');

  Assert.AreEqual(' 100% done', Listed('%20100%25'));
  Assert.AreEqual(' a_b', Listed('%20a_b'));
  Assert.AreEqual(' [x]', Listed('%20%5Bx%5D'));
  Assert.AreEqual(' 100% done', Listed('%20100%25%20DONE'));
  Assert.AreEqual(' C++ a' + #$00E7#$00E3'o', Listed('%20C%2B%2B+a%C3%A7%C3%A3o'));
end;

procedure TTaskHttpTests.List_Filters_AreCombined;
var
  LId: string;
begin
  CreateTask('A', 2);
  LId := CreateTask('B', 2);
  CreateTask('C', 1);
  ChangeStatus(LId, 1);

  Assert.AreEqual('A', Listed('&status=0&priority=2'));
  Assert.AreEqual('B', Listed('&status=1'));
  Assert.AreEqual('C', Listed('&priority=1'));
end;

procedure TTaskHttpTests.List_Sorting_UsesIdAsTieBreaker;
begin
  CreateTask('b', 1);
  CreateTask('a', 2);
  CreateTask('c', 1);

  Assert.AreEqual('c,a,b', Listed(''));
  Assert.AreEqual('b,a,c', Listed('&sortDirection=asc'));
  Assert.AreEqual('a,b,c', Listed('&sortBy=description&sortDirection=asc'));
  Assert.AreEqual('b,c,a', Listed('&sortBy=priority&sortDirection=asc'));
  Assert.AreEqual('a,c,b', Listed('&sortBy=priority'));
end;

procedure TTaskHttpTests.List_Paging_ReportsTotals;
var
  LResponse: TApiResponse;
begin
  CreateTask('1');
  CreateTask('2');
  CreateTask('3');

  LResponse := Call('GET', '/tasks?search=' + FMarker + '&pageSize=2&pageIndex=2');
  Assert.AreEqual('2', LResponse.Value('pageIndex'));
  Assert.AreEqual('2', LResponse.Value('pageSize'));
  Assert.AreEqual('2', LResponse.Value('totalPages'));
  Assert.AreEqual('3', LResponse.Value('totalResults'));
  Assert.AreEqual('1', Listed('&pageSize=2&pageIndex=2'));

  LResponse := Call('GET', '/tasks?search=' + FMarker + '&pageSize=2&pageIndex=1000000');
  Assert.AreEqual(200, LResponse.Status);
  Assert.Contains(LResponse.Body, '"data":[]');
  Assert.AreEqual('3', LResponse.Value('totalResults'));
end;

procedure TTaskHttpTests.List_NoResults_HasZeroTotals;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('GET', '/tasks?search=' + FMarker);

  Assert.Contains(LResponse.Body, '"data":[]');
  Assert.AreEqual('1', LResponse.Value('pageIndex'));
  Assert.AreEqual('20', LResponse.Value('pageSize'));
  Assert.AreEqual('0', LResponse.Value('totalPages'));
  Assert.AreEqual('0', LResponse.Value('totalResults'));
end;

procedure TTaskHttpTests.List_InvalidParameters_ReportsAllAtOnce;
const
  FIELDS: array[0..6] of string = ('search', 'status', 'priority', 'sortBy', 'sortDirection', 'pageIndex', 'pageSize');
var
  LResponse: TApiResponse;
  I: Integer;
begin
  LResponse := Call('GET', '/tasks?search=' + StringOfChar('a', 101) +
    '&status=3&priority=x&sortBy=id&sortDirection=up&pageIndex=0&pageSize=101');

  Assert.AreEqual(400, LResponse.Status);
  for I := 0 to High(FIELDS) do
    Assert.AreEqual(FIELDS[I], LResponse.Value(Format('errors[%d].field', [I])));
end;

procedure TTaskHttpTests.List_EmptyAndUnknownParameters_AreIgnored;
begin
  CreateTask('only');

  Assert.AreEqual('only', Listed('&status=&priority=&sortBy=&sortDirection=&pageIndex=&pageSize=&colour=red'));
end;

// Both encodings offered, as browsers and THTTPClient do.
procedure TTaskHttpTests.List_LargeAnswer_IsCompressed;
var
  LResponse: TApiResponse;
  LUrl: string;
  I: Integer;
begin
  for I := 1 to 20 do
    CreateTask(' ' + StringOfChar('x', 60));

  LUrl := Url('/tasks?search=' + FMarker);

  LResponse := Send('GET', LUrl, '', AccessToken, [TNetHeader.Create('Accept-Encoding', 'gzip, deflate')], '',
    False);
  Assert.AreEqual('gzip', LResponse.Header('Content-Encoding'));

  LResponse := Send('GET', LUrl, '', AccessToken);
  Assert.AreEqual(200, LResponse.Status);
  Assert.AreEqual('20', LResponse.Value('totalResults'));
end;

// A server that stored its local time would be hours away, unless it runs in UTC.
procedure TTaskHttpTests.Dates_AreStoredInUtc;
const
  TOLERANCE_MINUTES = 5;

  procedure CheckIsNow(const AText, AName: string);
  var
    LNow: TDateTime;
  begin
    LNow := TTimeZone.Local.ToUniversalTime(Now);
    Assert.IsTrue(MinutesBetween(LNow, ISO8601ToDate(AText, True)) <= TOLERANCE_MINUTES,
      Format('%s is %s, UTC now is %s', [AName, AText, DateToISO8601(LNow, True)]));
  end;

var
  LId: string;
begin
  LId := CreateTask(' utc');
  CheckIsNow(Call('GET', '/tasks/' + LId).Value('created'), 'created');
  ChangeStatus(LId, 1);
  CheckIsNow(ChangeStatus(LId, 2).Value('finished'), 'finished');
end;

procedure TTaskHttpTests.Update_DoneTask_KeepsStatusCreatedAndFinished;
var
  LId, LCreated, LFinished: string;
  LResponse: TApiResponse;
begin
  LId := CreateTask(' done');
  ChangeStatus(LId, 1);
  LResponse := ChangeStatus(LId, 2);
  LCreated := LResponse.Value('created');
  LFinished := LResponse.Value('finished');

  LResponse := Call('PUT', '/tasks/' + LId, TaskBody(FMarker + ' renamed', 2));

  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  Assert.AreEqual('2', LResponse.Value('status'));
  Assert.AreEqual(LCreated, LResponse.Value('created'));
  Assert.AreEqual(LFinished, LResponse.Value('finished'));
  Assert.AreEqual(LFinished, Call('GET', '/tasks/' + LId).Value('finished'));
end;

procedure TTaskHttpTests.List_Search_TellsEmojiApart;
const
  ROCKET = #$D83D#$DE80;
  FIRE = #$D83D#$DD25;
begin
  CreateTask(' ' + ROCKET);
  CreateTask(' ' + FIRE);

  Assert.AreEqual(' ' + ROCKET, Listed('%20%F0%9F%9A%80'));
  Assert.AreEqual(' ' + FIRE, Listed('%20%F0%9F%94%A5'));
end;

procedure TTaskHttpTests.Create_ControlCharacterInDescription_Returns400;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('POST', '/tasks', Format('{"description":"%s a\u0000b","priority":0}', [FMarker]));

  Assert.AreEqual(400, LResponse.Status, LResponse.Body);
  Assert.AreEqual('Description must not contain control characters.', LResponse.Value('errors[0].message'));
end;

procedure TTaskHttpTests.Swagger_DescribesTheTaskRoutes;
var
  LResponse: TApiResponse;
  LJson, LPaths: TJSONObject;

  function HasOperation(const APath, AMethod: string): Boolean;
  var
    LPath: TJSONValue;
  begin
    LPath := LPaths.GetValue(APath);
    Result := (LPath is TJSONObject) and (TJSONObject(LPath).GetValue(AMethod) <> nil);
  end;

begin
  LResponse := Send('GET', Server.RootUrl + '/swagger/index.json');
  LJson := LResponse.Json;
  try
    LPaths := LJson.GetValue<TJSONObject>('paths');
    Assert.IsTrue(HasOperation('/tasks', 'get'), 'get list');
    Assert.IsTrue(HasOperation('/tasks', 'post'), 'post');
    Assert.IsTrue(HasOperation('/tasks/{id}', 'get'), 'get one');
    Assert.IsTrue(HasOperation('/tasks/{id}', 'put'), 'put');
    Assert.IsTrue(HasOperation('/tasks/{id}', 'delete'), 'delete');
    Assert.IsTrue(HasOperation('/tasks/{id}/status', 'patch'), 'patch');
    Assert.IsFalse(LResponse.Body.Contains('/Task/'), 'old routes');
    Assert.IsNotNull(LJson.FindValue('paths./tasks.get.responses.413'), '413');
    Assert.Contains(LJson.GetValue<string>('definitions.TaskDto.properties.finished.description'), 'null');
  finally
    LJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskHttpTests);

end.
