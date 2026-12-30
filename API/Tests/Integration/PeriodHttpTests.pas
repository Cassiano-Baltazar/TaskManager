unit PeriodHttpTests;

// The period filter of GET /tasks and GET /tasks/report over HTTP (contract section 4.1.1), with tasks stored right
// at the ends of the days: the datetime column keeps .997 as the last instant before midnight. Every test works on
// tasks carrying its own marker, which are removed when it ends.

interface

uses
  DUnitX.TestFramework, ApiClient;

type
  [TestFixture]
  [Category('Integration')]
  TPeriodHttpTests = class
  private
    FMarker: string;
    function Call(const APath: string): TApiResponse;
    function ListAll(const AQuery: string): TApiResponse;
    // The names of the listed tasks, without the marker, in alphabetical order and joined with commas.
    function Listed(const AQuery: string): string;
    procedure AddTask(const AName: string; const ACreated: string; const AFinished: string = '');
    // Four tasks around 10 March 2026 in Sao Paulo (03:00 UTC), for each of the two dates.
    procedure AddTasksAroundTheDay;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure List_FinishedOnADay_CutsAtTheFirstInstantOfEachDay;
    [Test]
    procedure List_CreatedOnADay_LooksAtTheCreationDate;
    [Test]
    procedure List_NoZone_CutsTheDaysAtUtcMidnight;
    [Test]
    procedure List_OneEnd_IsOpenAtTheOther;
    [Test]
    procedure List_ZoneAheadOfUtc_StartsTheDayOnTheDateBefore;
    [Test]
    procedure List_DayWithoutMidnight_StartsWhereTheClocksResume;
    [Test]
    procedure List_DayWithTwoMidnights_StartsAtTheFirst;
    [Test]
    procedure List_WholeAcceptedRange_TakesEveryDay;
    [Test]
    procedure List_FinishedPeriodOfOpenTasks_IsEmpty;
    [Test]
    procedure List_PeriodWithPagingAndSorting_CountsOnlyThePeriod;
    [Test]
    procedure List_InvalidPeriod_Returns400NamingAll;
    [Test]
    [TestCase('EndBeforeStart', '&dateFrom=2026-03-11&dateTo=2026-03-10|dateTo', '|')]
    [TestCase('ImpossibleDay', '&dateFrom=2026-02-30|dateFrom', '|')]
    [TestCase('OtherFormat', '&dateTo=10%2F03%2F2026|dateTo', '|')]
    [TestCase('HalfTyped', '&dateFrom=0002-03-10|dateFrom', '|')]
    [TestCase('UnknownZoneWithDays', '&dateFrom=2026-03-10&timeZone=Mars%2FPhobos|timeZone', '|')]
    [TestCase('UnknownZoneWithout', '&timeZone=Mars%2FPhobos|timeZone', '|')]
    [TestCase('UnknownFieldWithout', '&dateField=updated|dateField', '|')]
    procedure ListAndReport_InvalidValue_Return400(const AQuery, AField: string);
    [Test]
    procedure List_EmptyDays_AreNoPeriod;
    [Test]
    procedure Report_Period_RowsTotalsAndDatesAgree;
    [Test]
    procedure Swagger_DescribesThePeriod;
  end;

implementation

uses
  System.SysUtils, System.JSON, IntegrationContext, TestEnvironment, TestServer, PdfReading;

const
  SAO_PAULO_DAY = '&dateFrom=2026-03-10&dateTo=2026-03-10&timeZone=America%2FSao_Paulo';

procedure TPeriodHttpTests.Setup;
begin
  FMarker := NewMarker;
end;

procedure TPeriodHttpTests.TearDown;
begin
  DeleteTasksContaining(FMarker);
end;

function TPeriodHttpTests.Call(const APath: string): TApiResponse;
begin
  Result := Send('GET', Url(APath), '', AccessToken);
end;

function TPeriodHttpTests.ListAll(const AQuery: string): TApiResponse;
begin
  Result := Call('/tasks?search=' + FMarker + '&sortBy=description&sortDirection=asc' + AQuery);
end;

function TPeriodHttpTests.Listed(const AQuery: string): string;
var
  LResponse: TApiResponse;
  LJson: TJSONObject;
  LItem: TJSONValue;
  LNames: TArray<string>;
begin
  LResponse := ListAll(AQuery);
  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  LNames := nil;
  LJson := LResponse.Json;
  try
    for LItem in LJson.GetValue<TJSONArray>('data') do
      LNames := LNames + [LItem.GetValue<string>('description').Replace(FMarker + ' ', '')];
    Assert.AreEqual<Integer>(Length(LNames), LJson.GetValue<Integer>('totalResults'), 'total');
  finally
    LJson.Free;
  end;
  Result := string.Join(',', LNames);
end;

procedure TPeriodHttpTests.AddTask(const AName, ACreated, AFinished: string);
const
  TO_DO = 0;
  DONE = 2;
var
  LStatus: Integer;
begin
  LStatus := TO_DO;
  if AFinished <> '' then
    LStatus := DONE;
  InsertTestTask(FMarker + ' ' + AName, 1, LStatus, ACreated, AFinished);
end;

procedure TPeriodHttpTests.AddTasksAroundTheDay;
const
  ELSEWHERE = '2025-01-01T12:00:00';
begin
  AddTask('f-before', ELSEWHERE, '2026-03-10T02:59:59.997');
  AddTask('f-first', ELSEWHERE, '2026-03-10T03:00:00.000');
  AddTask('f-last', ELSEWHERE, '2026-03-11T02:59:59.997');
  AddTask('f-after', ELSEWHERE, '2026-03-11T03:00:00.000');
  AddTask('c-before', '2026-03-10T02:59:59.997');
  AddTask('c-first', '2026-03-10T03:00:00.000');
  AddTask('c-last', '2026-03-11T02:59:59.997');
  AddTask('c-after', '2026-03-11T03:00:00.000');
end;

procedure TPeriodHttpTests.List_FinishedOnADay_CutsAtTheFirstInstantOfEachDay;
begin
  AddTasksAroundTheDay;

  Assert.AreEqual('f-first,f-last', Listed('&dateField=finished' + SAO_PAULO_DAY));
end;

procedure TPeriodHttpTests.List_CreatedOnADay_LooksAtTheCreationDate;
begin
  AddTasksAroundTheDay;

  Assert.AreEqual('c-first,c-last', Listed('&dateField=created' + SAO_PAULO_DAY));
  Assert.AreEqual('c-first,c-last', Listed(SAO_PAULO_DAY));
end;

procedure TPeriodHttpTests.List_NoZone_CutsTheDaysAtUtcMidnight;
const
  DAY = '&dateField=finished&dateFrom=2026-03-10&dateTo=2026-03-10';
begin
  AddTask('before', '2025-01-01T12:00:00', '2026-03-09T23:59:59.997');
  AddTask('first', '2025-01-01T12:00:00', '2026-03-10T00:00:00.000');
  AddTask('last', '2025-01-01T12:00:00', '2026-03-10T23:59:59.997');
  AddTask('next', '2025-01-01T12:00:00', '2026-03-11T00:00:00.000');

  Assert.AreEqual('first,last', Listed(DAY));
  Assert.AreEqual('first,last', Listed(DAY + '&timeZone=UTC'));
end;

procedure TPeriodHttpTests.List_OneEnd_IsOpenAtTheOther;
begin
  AddTasksAroundTheDay;

  Assert.AreEqual('f-after,f-first,f-last',
    Listed('&dateField=finished&dateFrom=2026-03-10&timeZone=America%2FSao_Paulo'));
  Assert.AreEqual('f-before,f-first,f-last',
    Listed('&dateField=finished&dateTo=2026-03-10&timeZone=America%2FSao_Paulo'));
end;

// 10 March in Kolkata is from 9 March 18:30 to 10 March 18:30 UTC.
procedure TPeriodHttpTests.List_ZoneAheadOfUtc_StartsTheDayOnTheDateBefore;
begin
  AddTask('before', '2026-03-09T18:29:59.997');
  AddTask('first', '2026-03-09T18:30:00.000');
  AddTask('last', '2026-03-10T18:29:59.997');
  AddTask('next', '2026-03-10T18:30:00.000');

  Assert.AreEqual('first,last', Listed('&dateFrom=2026-03-10&dateTo=2026-03-10&timeZone=Asia%2FKolkata'));
end;

// In Cairo the clocks jump from 23:59 of 23 April 2026 (UTC+2) to 01:00 of the 24th (UTC+3).
procedure TPeriodHttpTests.List_DayWithoutMidnight_StartsWhereTheClocksResume;
begin
  AddTask('before', '2026-04-23T21:59:59.997');
  AddTask('first', '2026-04-23T22:00:00.000');

  Assert.AreEqual('first', Listed('&dateFrom=2026-04-24&timeZone=Africa%2FCairo'));
  Assert.AreEqual('before', Listed('&dateTo=2026-04-23&timeZone=Africa%2FCairo'));
end;

// In Havana the clocks go back from 01:00 (UTC-4) to 00:00 (UTC-5) on 1 November 2026: that day has 25 hours.
procedure TPeriodHttpTests.List_DayWithTwoMidnights_StartsAtTheFirst;
begin
  AddTask('before', '2026-11-01T03:59:59.997');
  AddTask('first', '2026-11-01T04:00:00.000');
  AddTask('last', '2026-11-02T04:59:59.997');
  AddTask('next', '2026-11-02T05:00:00.000');

  Assert.AreEqual('first,last', Listed('&dateFrom=2026-11-01&dateTo=2026-11-01&timeZone=America%2FHavana'));
end;

procedure TPeriodHttpTests.List_WholeAcceptedRange_TakesEveryDay;
begin
  AddTasksAroundTheDay;

  Assert.AreEqual('f-after,f-before,f-first,f-last',
    Listed('&dateField=finished&dateFrom=2000-01-01&dateTo=2099-12-31&timeZone=Asia%2FKolkata'));
end;

procedure TPeriodHttpTests.List_FinishedPeriodOfOpenTasks_IsEmpty;
begin
  AddTasksAroundTheDay;

  Assert.AreEqual('', Listed('&dateField=finished&status=0' + SAO_PAULO_DAY));
  Assert.AreEqual('', Listed('&dateField=finished&status=1' + SAO_PAULO_DAY));
end;

procedure TPeriodHttpTests.List_PeriodWithPagingAndSorting_CountsOnlyThePeriod;
var
  LResponse: TApiResponse;
begin
  AddTasksAroundTheDay;

  LResponse := Call('/tasks?search=' + FMarker + '&dateField=finished&sortBy=description&sortDirection=desc' +
    '&pageSize=1&pageIndex=2' + SAO_PAULO_DAY);

  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  Assert.AreEqual(FMarker + ' f-first', LResponse.Value('data[0].description'));
  Assert.AreEqual('2', LResponse.Value('totalResults'));
  Assert.AreEqual('2', LResponse.Value('totalPages'));
end;

procedure TPeriodHttpTests.List_InvalidPeriod_Returns400NamingAll;
const
  FIELDS: array[0..4] of string = ('status', 'dateField', 'dateFrom', 'dateTo', 'timeZone');
var
  LResponse: TApiResponse;
  I: Integer;
begin
  LResponse := ListAll('&status=9&dateField=x&dateFrom=2026-02-30&dateTo=x&timeZone=Mars%2FPhobos');

  Assert.AreEqual(400, LResponse.Status, LResponse.Body);
  for I := 0 to High(FIELDS) do
    Assert.AreEqual(FIELDS[I], LResponse.Value(Format('errors[%d].field', [I])), LResponse.Body);
end;

procedure TPeriodHttpTests.ListAndReport_InvalidValue_Return400(const AQuery, AField: string);
var
  LPath: string;
  LResponse: TApiResponse;
begin
  for LPath in TArray<string>.Create('/tasks?search=', '/tasks/report?search=') do
  begin
    LResponse := Call(LPath + FMarker + AQuery);

    Assert.AreEqual(400, LResponse.Status, LPath + LResponse.Body);
    Assert.AreEqual(AField, LResponse.Value('errors[0].field'));
  end;
end;

procedure TPeriodHttpTests.List_EmptyDays_AreNoPeriod;
begin
  AddTask('open', '2026-03-10T12:00:00');

  Assert.AreEqual('open', Listed('&dateField=finished&dateFrom=&dateTo=&timeZone='));
end;

procedure TPeriodHttpTests.Report_Period_RowsTotalsAndDatesAgree;
var
  LResponse: TApiResponse;
  LText: string;
begin
  AddTasksAroundTheDay;

  LResponse := Call('/tasks/report?search=' + FMarker + '&dateField=finished' + SAO_PAULO_DAY);

  Assert.AreEqual(200, LResponse.Status, LResponse.Body);
  LText := PdfText(LResponse.Content);
  Assert.Contains(LText, 'Sort by: Newest first  |  Finished: 10 Mar 2026  |  Search: "' + FMarker + '"');
  Assert.Contains(LText, 'Total: 2 tasks');
  Assert.Contains(LText, FMarker + ' f-first');
  Assert.Contains(LText, FMarker + ' f-last');
  Assert.Contains(LText, '10 Mar 2026, 00:00');
  Assert.Contains(LText, '10 Mar 2026, 23:59');
  Assert.IsFalse(LText.Contains(' f-before') or LText.Contains(' f-after') or LText.Contains(' c-'), LText);
end;

procedure TPeriodHttpTests.Swagger_DescribesThePeriod;
var
  LJson, LOperation: TJSONValue;
  LPath, LName, LParameters: string;
begin
  LJson := TJSONObject.ParseJSONValue(Send('GET', Server.RootUrl + '/swagger/index.json').Body);
  try
    for LPath in TArray<string>.Create('paths./tasks.get', 'paths./tasks/report.get') do
    begin
      LOperation := LJson.FindValue(LPath);
      Assert.IsNotNull(LOperation, LPath);
      LParameters := LOperation.ToJSON;
      for LName in TArray<string>.Create('dateField', 'dateFrom', 'dateTo', 'timeZone') do
        Assert.Contains(LParameters, '"name":"' + LName + '"');
    end;
  finally
    LJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPeriodHttpTests);

end.
