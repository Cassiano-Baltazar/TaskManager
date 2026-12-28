unit ReportHttpTests;

// GET /tasks/report and GET /time-zones over HTTP. Every test works on tasks carrying its own marker, which are
// removed when it ends.

interface

uses
  DUnitX.TestFramework, System.Net.URLClient, ApiClient;

type
  [TestFixture]
  [Category('Integration')]
  TReportHttpTests = class
  private
    FMarker: string;
    function Call(const APath: string; const AHeaders: TNetHeaders = nil): TApiResponse;
    function Report(const AQuery: string = ''): TApiResponse;
    function ReportText(const AQuery: string = ''): string;
    procedure CheckIsPdf(const AResponse: TApiResponse);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Report_Matches_ReturnsAPdfWithItsHeaders;
    [Test]
    procedure Report_GzipAccepted_ReachesTheClientIntact;
    [Test]
    procedure Report_HasTheUserOfTheTokenAndTheTasksInTheZone;
    [Test]
    procedure Report_FiltersAndOrder_AreThoseOfTheList;
    [Test]
    procedure Report_NothingMatches_SaysSo;
    [Test]
    procedure Report_EmptyZoneAndPagingParameters_AreIgnored;
    [Test]
    procedure Report_InvalidParameters_Returns400NamingAll;
    [Test]
    procedure Report_AboveTheLimit_Returns422AndAtTheLimitAPdf;
    [Test]
    procedure Report_ManyAtOnce_AllSucceed;
    [Test]
    procedure ReportAndZones_WithoutToken_Return401;
    [Test]
    procedure Report_OtherMethods_Return405;
    [Test]
    procedure Report_AllowedOrigin_HasTheCorsHeader;
    [Test]
    procedure TimeZones_ListsNamesAndOffsetsSorted;
    [Test]
    procedure Swagger_DescribesReportAndTimeZones;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.SyncObjs, IntegrationContext,
  TestEnvironment, TestServer, PdfReading;

const
  TOO_LARGE_MESSAGE = 'The report is limited to 1000 tasks. Use the search or the filters to narrow it down, ' +
    'and try again.';

procedure TReportHttpTests.Setup;
begin
  FMarker := NewMarker;
end;

procedure TReportHttpTests.TearDown;
begin
  DeleteTasksContaining(FMarker);
end;

function TReportHttpTests.Call(const APath: string; const AHeaders: TNetHeaders): TApiResponse;
begin
  Result := Send('GET', Url(APath), '', AccessToken, AHeaders);
end;

// Only the tasks of this test.
function TReportHttpTests.Report(const AQuery: string): TApiResponse;
begin
  Result := Call('/tasks/report?search=' + FMarker + AQuery);
end;

procedure TReportHttpTests.CheckIsPdf(const AResponse: TApiResponse);
begin
  Assert.AreEqual(200, AResponse.Status, AResponse.Body);
  Assert.AreEqual('application/pdf', AResponse.Header('Content-Type'));
  Assert.IsTrue(IsWholePdf(AResponse.Content), 'not a whole PDF');
end;

function TReportHttpTests.ReportText(const AQuery: string): string;
var
  LResponse: TApiResponse;
begin
  LResponse := Report(AQuery);
  CheckIsPdf(LResponse);
  Result := PdfText(LResponse.Content);
end;

procedure TReportHttpTests.Report_Matches_ReturnsAPdfWithItsHeaders;
var
  LResponse: TApiResponse;
begin
  InsertTestTask(FMarker + ' one', 1, 0);

  LResponse := Report;

  CheckIsPdf(LResponse);
  Assert.IsMatch('^inline; filename="tasks-\d{8}-\d{4}\.pdf"$', LResponse.Header('Content-Disposition'));
  Assert.AreEqual('no-store', LResponse.Header('Cache-Control'));
  Assert.AreEqual(IntToStr(Length(LResponse.Content)), LResponse.Header('Content-Length'));
end;

procedure TReportHttpTests.Report_GzipAccepted_ReachesTheClientIntact;
var
  LResponse: TApiResponse;
begin
  InsertTestTask(FMarker + ' one', 1, 0);

  LResponse := Call('/tasks/report?search=' + FMarker, [TNetHeader.Create('Accept-Encoding', 'gzip, deflate')]);

  CheckIsPdf(LResponse);
end;

procedure TReportHttpTests.Report_HasTheUserOfTheTokenAndTheTasksInTheZone;
var
  LText: string;
begin
  InsertTestTask(FMarker + ' dated', 2, 0, '2026-01-10T01:30:00');

  LText := ReportText('&timeZone=America%2FSao_Paulo');

  Assert.Contains(LText, ' by ' + UserName + '  |  Time zone: America/Sao_Paulo');
  Assert.Contains(LText, FMarker + ' dated');
  Assert.Contains(LText, '9 Jan 2026, 22:30');
  Assert.Contains(LText, 'Total: 1 task');
end;

procedure TReportHttpTests.Report_FiltersAndOrder_AreThoseOfTheList;
var
  LText: string;
begin
  InsertTestTask(FMarker + ' bbb', 2, 0);
  InsertTestTask(FMarker + ' aaa', 2, 0);
  InsertTestTask(FMarker + ' low', 0, 0);
  InsertTestTask(FMarker + ' doing', 2, 1);

  LText := ReportText('&status=0&priority=2&sortBy=description&sortDirection=asc');

  Assert.Contains(LText, 'Total: 2 tasks');
  Assert.Contains(LText, 'Status: To do  |  Priority: High  |  Sort by: Description: A to Z');
  Assert.IsTrue(Pos(FMarker + ' aaa', LText) < Pos(FMarker + ' bbb', LText));
  Assert.IsFalse(LText.Contains(FMarker + ' low') or LText.Contains(FMarker + ' doing'));
end;

procedure TReportHttpTests.Report_NothingMatches_SaysSo;
var
  LText: string;
begin
  LText := ReportText;

  Assert.Contains(LText, 'No tasks match these filters.');
  Assert.Contains(LText, 'Total: 0 tasks');
  Assert.Contains(LText, 'Page 1 of 1');
end;

procedure TReportHttpTests.Report_EmptyZoneAndPagingParameters_AreIgnored;
begin
  Assert.Contains(ReportText('&timeZone=&pageIndex=abc&pageSize=5000&colour=red'), 'Time zone: UTC');
end;

procedure TReportHttpTests.Report_InvalidParameters_Returns400NamingAll;
var
  LResponse: TApiResponse;
begin
  LResponse := Report('&status=3&priority=x&sortBy=id&sortDirection=up&timeZone=Mars%2FPhobos');

  Assert.AreEqual(400, LResponse.Status, LResponse.Body);
  Assert.StartsWith('application/json', LResponse.Header('Content-Type'));
  Assert.AreEqual('status', LResponse.Value('errors[0].field'));
  Assert.AreEqual('sortDirection', LResponse.Value('errors[3].field'));
  Assert.AreEqual('timeZone', LResponse.Value('errors[4].field'));
  Assert.AreEqual('Time zone is not known.', LResponse.Value('errors[4].message'));
end;

procedure TReportHttpTests.Report_AboveTheLimit_Returns422AndAtTheLimitAPdf;
var
  LResponse: TApiResponse;
begin
  InsertTestTasks(FMarker, 1001);

  LResponse := Report;
  Assert.AreEqual(422, LResponse.Status, LResponse.Body);
  Assert.StartsWith('application/json', LResponse.Header('Content-Type'));
  Assert.AreEqual(TOO_LARGE_MESSAGE, LResponse.Value('message'));
  Assert.Contains(LResponse.Body, '"errors":[]');

  DeleteTestTask(FMarker + ' bulk 1001');
  LResponse := Report('&timeZone=Europe%2FLisbon');

  CheckIsPdf(LResponse);
  Assert.Contains(PdfText(LResponse.Content), 'Total: 1000 tasks');
end;

procedure TReportHttpTests.Report_ManyAtOnce_AllSucceed;
const
  REQUESTS = 16;
var
  LThreads: array[0..REQUESTS - 1] of TThread;
  LUrl, LToken: string;
  LGood, I: Integer;
begin
  InsertTestTasks(FMarker, 100);
  LUrl := Url('/tasks/report?timeZone=Asia%2FKolkata&search=' + FMarker);
  LToken := AccessToken;
  LGood := 0;
  for I := 0 to High(LThreads) do
  begin
    LThreads[I] := TThread.CreateAnonymousThread(
      procedure
      var
        LResponse: TApiResponse;
      begin
        LResponse := Send('GET', LUrl, '', LToken);
        if (LResponse.Status = 200) and IsWholePdf(LResponse.Content) then
          TInterlocked.Increment(LGood);
      end);
    LThreads[I].FreeOnTerminate := False;
    LThreads[I].Start;
  end;
  for I := 0 to High(LThreads) do
  begin
    LThreads[I].WaitFor;
    LThreads[I].Free;
  end;

  Assert.AreEqual(REQUESTS, LGood);
end;

procedure TReportHttpTests.ReportAndZones_WithoutToken_Return401;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('GET', Url('/tasks/report?timeZone=Mars'));
  Assert.AreEqual(401, LResponse.Status);
  Assert.AreEqual('Bearer', LResponse.Header('WWW-Authenticate'));
  Assert.AreEqual(401, Send('GET', Url('/time-zones')).Status);
  Assert.AreEqual(401, Send('GET', Url('/tasks/report?token=' + AccessToken)).Status);
end;

procedure TReportHttpTests.Report_OtherMethods_Return405;
begin
  Assert.AreEqual(405, Send('PUT', Url('/tasks/report'), '{}', AccessToken).Status);
  Assert.AreEqual(405, Send('DELETE', Url('/tasks/report'), '', AccessToken).Status);
end;

procedure TReportHttpTests.Report_AllowedOrigin_HasTheCorsHeader;
var
  LResponse: TApiResponse;
begin
  LResponse := Call('/tasks/report?search=' + FMarker, [TNetHeader.Create('Origin', ALLOWED_ORIGIN)]);

  Assert.AreEqual(ALLOWED_ORIGIN, LResponse.Header('Access-Control-Allow-Origin'));
  Assert.AreEqual('', LResponse.Header('Access-Control-Expose-Headers'));
end;

procedure TReportHttpTests.TimeZones_ListsNamesAndOffsetsSorted;
var
  LResponse: TApiResponse;
  LJson: TJSONObject;
  LItem: TJSONValue;
  LPrevious, LName: string;
  LCount: Integer;
begin
  LResponse := Call('/time-zones');
  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  Assert.Contains(LResponse.Body, '"name":"UTC","offset":"+00:00"');
  Assert.Contains(LResponse.Body, '"offset":"-03:00"');

  LPrevious := '';
  LCount := 0;
  LJson := LResponse.Json;
  try
    for LItem in LJson.GetValue<TJSONArray>('data') do
    begin
      LName := LItem.GetValue<string>('name');
      Assert.IsTrue(CompareStr(LPrevious, LName) < 0, LName);
      Assert.IsMatch('^[+-]\d\d:\d\d$', LItem.GetValue<string>('offset'));
      LPrevious := LName;
      Inc(LCount);
    end;
  finally
    LJson.Free;
  end;
  Assert.IsTrue(LCount > 400, LCount.ToString);
end;

procedure TReportHttpTests.Swagger_DescribesReportAndTimeZones;
var
  LResponse: TApiResponse;
  LJson: TJSONObject;
begin
  LResponse := Send('GET', Server.RootUrl + '/swagger/index.json');
  LJson := LResponse.Json;
  try
    Assert.IsNotNull(LJson.FindValue('paths./tasks/report.get.responses.422'), 'report 422');
    Assert.IsNotNull(LJson.FindValue('paths./tasks/report.get.responses.200'), 'report 200');
    Assert.IsNotNull(LJson.FindValue('paths./time-zones.get.responses.200'), 'time zones');
    Assert.Contains(LResponse.Body, 'application/pdf');
  finally
    LJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TReportHttpTests);

end.
