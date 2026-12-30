/// <summary> The report logic shared by the Delphi clients: query, zones, download, files and the
/// controller of the Report screen. </summary>
unit ReportTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.IOUtils, System.Classes, Models.ApiFailure,
  Models.TaskQuery, Models.Period, Services.Http, Services.Session, Services.Api, Services.Reports,
  Services.PdfFile, Services.TimeZone, Controllers.TaskFilters, Controllers.TaskReport,
  Controllers.ReportZones,
  Fakes, TaskFakes;

type
  TFakeReportService = class(TInterfacedObject, IReportService)
  public
    Zones: TArray<TTimeZoneOption>;
    ZoneFailure: TApiFailure;
    Failure: TApiFailure;
    ZoneCalls: Integer;
    Downloads: Integer;
    Query: TTaskQuery;
    Zone: string;
    constructor Create;
    function TimeZones: TArray<TTimeZoneOption>;
    function Download(const AQuery: TTaskQuery; const TimeZone: string): TBytes;
  end;

  TFakeReportView = class(TInterfacedObject, IReportView)
  public
    IsShown: Boolean;
    Presented: Integer;
    SearchText: string;
    Query: TTaskQuery;
    Period: TPeriodState;
    Zones: TArray<string>;
    SelectedZone: Integer;
    ZonesEnabled: Boolean;
    ZoneNote: string;
    Generating: Boolean;
    Banner: string;
    Errors: array[TReportField] of string;
    /// <summary> "generate" or the number of the field. </summary>
    Focused: string;
    GeneratingWhenPresented: Boolean;
    procedure Present(const ASearchText: string; const AQuery: TTaskQuery);
    procedure ShowPeriod(const State: TPeriodState);
    procedure ShowTimeZones(const Captions: TArray<string>; Selected: Integer; Enabled: Boolean);
    procedure ShowZoneNote(const Text: string);
    procedure ShowGenerating(Value: Boolean);
    procedure ShowBanner(const Text: string);
    procedure ShowFieldError(Field: TReportField; const Text: string);
    procedure FocusField(Field: TReportField);
    procedure FocusGenerate;
    procedure Dismiss;
  end;

  [TestFixture]
  TReportQueryTests = class
  public
    [Test]
    procedure SelectionQueryString_HasSortingAndFiltersButNoPaging;
    [Test]
    procedure Start_CopiesTheQueryAtItsFirstPage_AndKeepsTheTypedText;
    [Test]
    procedure OptionCaptions_FollowTheOrderOfTheContract;
  end;

  [TestFixture]
  TReportServiceTests = class
  private
    FTransport: TFakeTransport;
    FStore: ISessionStore;
    FService: IReportService;
    FAnswer: THttpResponse;
    function FailureOfDownload: TApiFailure;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Download_AsksForTheSelectionInTheZone;
    [Test]
    procedure Download_AnswerThatIsNoPdf_IsRefused;
    [Test]
    procedure Download_Refused422_CarriesTheMessageOfTheApi;
    [Test]
    procedure Download_401_RenewsTheTokenAndRepeats;
    [Test]
    procedure TimeZones_ReadsNamesAndOffsets;
    [Test]
    [TestCase('not json', 'oops')]
    [TestCase('no data', '{}')]
    [TestCase('empty', '{"data":[]}')]
    [TestCase('nameless', '{"data":[{"offset":"+00:00"}]}')]
    procedure TimeZones_AnswerNotUnderstood_IsRefused(const Body: string);
  end;

  [TestFixture]
  TReportFilesTests = class
  private
    FFolder: string;
    FFiles: IReportFiles;
    function OldFile(const Name: string; AgeInHours: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Save_WritesTheBytesToANewPdfEachTime;
    [Test]
    procedure Save_DeletesTheReportsOlderThanADay;
    [Test]
    procedure DeleteOld_LeavesOtherFilesAndThoseInUse;
    [Test]
    procedure DeleteOld_WithoutTheFolder_DoesNothing;
    [Test]
    procedure DeleteOld_FileThatCannotBeRead_DoesNotKeepTheRest;
    [Test]
    procedure DefaultFolder_IsOfTheAppUnderTheTemporaryFolder;
    [Test]
    procedure ShellOpened_OnlyNoAssociation_MeansNoViewer;
  end;

  [TestFixture]
  TDeviceTimeZoneTests = class
  public
    [Test]
    procedure Name_OnThisMachine_IsKnown;
    [Test]
    procedure Name_WithoutTheLibrary_IsEmpty;
  end;

  [TestFixture]
  TTaskReportControllerTests = class
  private
    FService: TFakeReportService;
    FServiceRef: IReportService;
    FFiles: TFakeReportFiles;
    FFilesRef: IReportFiles;
    FDevice: TFakeDeviceZone;
    FDeviceRef: IDeviceTimeZone;
    FRunner: TFakeRunner;
    FRunnerHold: IInterface;
    FNotifier: TFakeNotifier;
    FNotifierRef: IInterface;
    FView: TFakeReportView;
    FViewRef: IReportView;
    FScreen: ITaskFilters;
    FController: ITaskReportController;
    procedure ShowAndGenerate;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Show_StartsFromTheTaskScreen_WithTheTextStillBeingTyped;
    [Test]
    procedure Changes_LeaveTheTaskScreenAlone;
    [Test]
    procedure Show_Again_StartsAnewFromTheTaskScreen;
    [Test]
    procedure Zones_ListTheOffsetsAndSelectTheMachineZone;
    [Test]
    procedure Zones_WhileLoading_ShowTheMachineZoneDisabled;
    [Test]
    [TestCase('not in the list', 'Mars/Olympus')]
    [TestCase('unknown', '')]
    procedure Zones_MachineZoneMissing_SelectsUtcAndSaysSo(const Machine: string);
    [Test]
    procedure Zones_Failed_OfferTheMachineZoneAndUtc_AndAreAskedAgain;
    [Test]
    procedure Zones_Loaded_AreNotAskedAgain;
    [Test]
    procedure Zones_ChosenByTheUser_AreSentAndTheNoteGoes;
    [Test]
    procedure Generate_SendsTheSelection_SavesAndOpensThePdf;
    [Test]
    procedure Generate_Twice_AsksOnce;
    [Test]
    procedure Generate_WhileRunning_ShowsIt;
    [Test]
    procedure Cancel_LateAnswer_IsNeitherSavedNorOpened;
    [Test]
    procedure Back_WhileGenerating_DropsTheAnswer;
    [Test]
    procedure SignOut_DropsTheAnswerAndLeaves;
    [Test]
    procedure Detach_DropsTheAnswer;
    [Test]
    procedure CancelAfterSaving_DeletesTheFileUnopened;
    [Test]
    procedure Generate_NoViewer_SaysSoAndKeepsNoFile;
    [Test]
    procedure Generate_TooMany_ShowsTheApiMessage_UntilAnOptionChanges;
    [Test]
    procedure Generate_FieldError_GoesUnderItsFieldWithTheFocus;
    [Test]
    procedure Generate_NetworkFailure_CanBeTriedAgain;
    [Test]
    procedure Generate_SaveFails_ShowsTheGenericMessage;
    [Test]
    procedure Generate_SessionEnded_SaysNothing;
    [Test]
    procedure Escape_WhileGenerating_CancelsAndStays;
    [Test]
    procedure Escape_WhenReady_Leaves;
    [Test]
    procedure Show_AfterBackWhileGenerating_EndsTheGeneratingBeforeTheFocus;
    [Test]
    procedure Close_WhileTheZonesAreAsked_AsksThemAgainNextTime;
    [Test]
    procedure Generate_FieldErrors_FocusTheFirstInvalidField;
    [Test]
    [TestCase('unknown first', 'pageSize,status')]
    [TestCase('unknown last', 'status,pageSize')]
    procedure Generate_UnknownFieldAmongKnown_GoesToTheBanner(const First, Second: string);
    [Test]
    procedure Zones_AnswerOfAnEndedSession_IsDropped;
    [Test]
    procedure Generate_ViewerDoesNotStart_SaysSoAndKeepsNoFile;
  end;

implementation

uses
  System.DateUtils, UI.Texts, UI.TaskLooks;

const
  PdfBody = '%PDF-1.7 sample';
  Sep = '|';

function Offered(const Name, Offset: string): TTimeZoneOption;
begin
  Result.Name := Name;
  Result.Offset := Offset;
end;

{ TFakeReportService }

constructor TFakeReportService.Create;
begin
  inherited;
  Zones := [Offered('America/Sao_Paulo', '-03:00'), Offered('Europe/Paris', ''),
    Offered('UTC', '+00:00')];
end;

function TFakeReportService.TimeZones: TArray<TTimeZoneOption>;
begin
  Inc(ZoneCalls);
  if ZoneFailure.Kind <> fkNone then
    raise EApiFailure.Create(ZoneFailure);
  Result := Zones;
end;

function TFakeReportService.Download(const AQuery: TTaskQuery;
  const TimeZone: string): TBytes;
begin
  Inc(Downloads);
  Query := AQuery;
  Zone := TimeZone;
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
  Result := TEncoding.ASCII.GetBytes(PdfBody);
end;

{ TFakeReportView }

procedure TFakeReportView.Present(const ASearchText: string; const AQuery: TTaskQuery);
var
  Field: TReportField;
begin
  Inc(Presented);
  IsShown := True;
  GeneratingWhenPresented := Generating;
  SearchText := ASearchText;
  Query := AQuery;
  Banner := '';
  Focused := '';
  for Field := Low(TReportField) to High(TReportField) do
    Errors[Field] := '';
end;

procedure TFakeReportView.ShowPeriod(const State: TPeriodState);
begin
  Period := State;
end;

procedure TFakeReportView.ShowTimeZones(const Captions: TArray<string>; Selected: Integer;
  Enabled: Boolean);
begin
  Zones := Captions;
  SelectedZone := Selected;
  ZonesEnabled := Enabled;
end;

procedure TFakeReportView.ShowZoneNote(const Text: string);
begin
  ZoneNote := Text;
end;

procedure TFakeReportView.ShowGenerating(Value: Boolean);
begin
  Generating := Value;
end;

procedure TFakeReportView.ShowBanner(const Text: string);
begin
  Banner := Text;
end;

procedure TFakeReportView.ShowFieldError(Field: TReportField; const Text: string);
begin
  Errors[Field] := Text;
end;

procedure TFakeReportView.FocusField(Field: TReportField);
begin
  Focused := IntToStr(Ord(Field));
end;

procedure TFakeReportView.FocusGenerate;
begin
  Focused := 'generate';
end;

procedure TFakeReportView.Dismiss;
begin
  IsShown := False;
end;

{ TReportQueryTests }

procedure TReportQueryTests.SelectionQueryString_HasSortingAndFiltersButNoPaging;
var
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Assert.AreEqual('?sortBy=created&sortDirection=desc', Query.SelectionQueryString);
  Query.Search := 'a+b c';
  Query.Status := 2;
  Query.Priority := 0;
  Query.Sort := soPriorityHigh;
  Query.PageIndex := 3;
  Assert.AreEqual('?sortBy=priority&sortDirection=desc&search=a%2Bb%20c&status=2&priority=0',
    Query.SelectionQueryString);
end;

procedure TReportQueryTests.Start_CopiesTheQueryAtItsFirstPage_AndKeepsTheTypedText;
var
  Filters: ITaskFilters;
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Query.Search := ' milk ';
  Query.Status := 1;
  Query.Priority := 2;
  Query.Sort := soDescription;
  Query.PageIndex := 4;
  Query.PageSize := 100;
  Filters := TTaskFilters.Create;
  Filters.Start(Query);
  Assert.AreEqual(' milk ', Filters.SearchText);
  Assert.AreEqual('milk', Filters.Query.Search);
  Assert.AreEqual(1, Filters.Query.Status);
  Assert.AreEqual(2, Filters.Query.Priority);
  Assert.IsTrue(Filters.Query.Sort = soDescription);
  Assert.AreEqual(1, Filters.Query.PageIndex);
  Assert.AreEqual(DefaultPageSize, Filters.Query.PageSize);
end;

{ TReportServiceTests }

procedure TReportServiceTests.Setup;
begin
  FTransport := TFakeTransport.Create;
  FStore := TSessionStore.Create;
  FStore.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  FService := TReportService.Create(TApiClient.Create(FTransport, FStore));
  FAnswer := Respond(200, PdfBody);
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := FAnswer;
    end;
end;

function TReportServiceTests.FailureOfDownload: TApiFailure;
begin
  Result := Default(TApiFailure);
  try
    FService.Download(TTaskQuery.Initial, 'UTC');
  except
    on E: EApiFailure do
      Result := E.Failure;
  end;
end;

procedure TReportServiceTests.Download_AsksForTheSelectionInTheZone;
var
  Content: TBytes;
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Query.Status := 2;
  Content := FService.Download(Query, 'America/Sao_Paulo');
  Assert.AreEqual('http://api.test:9000/TaskManagerAPI/v1/tasks/report?sortBy=created' +
    '&sortDirection=desc&status=2&timeZone=America%2FSao_Paulo', FTransport.Last.Url);
  Assert.AreEqual('GET', FTransport.Last.Method);
  Assert.AreEqual('application/pdf, application/json', FTransport.Last.Accept);
  Assert.AreEqual('access-1', FTransport.Last.BearerToken);
  Assert.AreEqual(PdfBody, TEncoding.ASCII.GetString(Content));
end;

procedure TReportServiceTests.Download_AnswerThatIsNoPdf_IsRefused;
begin
  FAnswer := Respond(200, '<html>a proxy</html>');
  Assert.IsTrue(FailureOfDownload.Kind = fkUnexpected);
  FAnswer := Respond(200, '%PD');
  Assert.IsTrue(FailureOfDownload.Kind = fkUnexpected);
end;

procedure TReportServiceTests.Download_Refused422_CarriesTheMessageOfTheApi;
var
  Failure: TApiFailure;
begin
  FAnswer := Respond(422, '{"success":false,"message":"Too many.","errors":[]}');
  Failure := FailureOfDownload;
  Assert.AreEqual(422, Failure.Status);
  Assert.AreEqual('Too many.', Failure.Message);
end;

procedure TReportServiceTests.Download_401_RenewsTheTokenAndRepeats;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/auth/refresh') then
        Exit(Respond(200, '{"token":"access-2"}'));
      if Request.BearerToken = 'access-1' then
        Exit(Respond(401, ''));
      Result := Respond(200, PdfBody);
    end;
  Assert.IsTrue(Length(FService.Download(TTaskQuery.Initial, 'UTC')) > 0);
  Assert.AreEqual('access-2', FTransport.Last.BearerToken);
end;

procedure TReportServiceTests.TimeZones_ReadsNamesAndOffsets;
var
  Zones: TArray<TTimeZoneOption>;
begin
  FAnswer := Respond(200, '{"data":[{"name":"America/Sao_Paulo","offset":"-03:00"},' +
    '{"name":"UTC"}]}');
  Zones := FService.TimeZones;
  Assert.AreEqual<Integer>(2, Length(Zones));
  Assert.AreEqual('America/Sao_Paulo', Zones[0].Name);
  Assert.AreEqual('-03:00', Zones[0].Offset);
  Assert.AreEqual('', Zones[1].Offset);
  Assert.IsTrue(FTransport.Last.Url.EndsWith('/v1/time-zones'));
end;

procedure TReportServiceTests.TimeZones_AnswerNotUnderstood_IsRefused(const Body: string);
begin
  FAnswer := Respond(200, Body);
  Assert.WillRaise(
    procedure
    begin
      FService.TimeZones;
    end, EApiFailure);
end;

{ TReportFilesTests }

procedure TReportFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'TaskManagerTests-' + TPath.GetGUIDFileName);
  FFiles := TReportFiles.Create(FFolder);
end;

procedure TReportFilesTests.TearDown;
begin
  FFiles := nil;
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
end;

function TReportFilesTests.OldFile(const Name: string; AgeInHours: Integer): string;
begin
  TDirectory.CreateDirectory(FFolder);
  Result := TPath.Combine(FFolder, Name);
  TFile.WriteAllText(Result, 'x');
  TFile.SetLastWriteTime(Result, IncHour(Now, -AgeInHours));
end;

procedure TReportFilesTests.Save_WritesTheBytesToANewPdfEachTime;
var
  First, Second: string;
  Content: TBytes;
begin
  Content := TEncoding.ASCII.GetBytes(PdfBody);
  First := FFiles.Save(Content);
  Second := FFiles.Save(Content);
  Assert.AreNotEqual(First, Second);
  Assert.AreEqual(FFolder, TPath.GetDirectoryName(First));
  Assert.IsTrue(TPath.GetFileName(First).StartsWith('tasks-'));
  Assert.AreEqual('.pdf', TPath.GetExtension(First));
  Assert.AreEqual(PdfBody, TFile.ReadAllText(Second));
end;

procedure TReportFilesTests.Save_DeletesTheReportsOlderThanADay;
var
  Old, Recent: string;
begin
  Old := OldFile('tasks-old.pdf', 25);
  Recent := OldFile('tasks-recent.pdf', 23);
  FFiles.Save(TEncoding.ASCII.GetBytes(PdfBody));
  Assert.IsFalse(TFile.Exists(Old), 'old');
  Assert.IsTrue(TFile.Exists(Recent), 'recent');
end;

procedure TReportFilesTests.DeleteOld_LeavesOtherFilesAndThoseInUse;
var
  Other, InUse, Old: string;
  Held: TFileStream;
begin
  Other := OldFile('notes.pdf', 48);
  InUse := OldFile('tasks-open.pdf', 48);
  Old := OldFile('tasks-old.pdf', 48);
  Held := TFileStream.Create(InUse, fmOpenRead or fmShareDenyWrite);
  try
    FFiles.DeleteOld;
    Assert.IsTrue(TFile.Exists(Other), 'not a report');
    Assert.IsTrue(TFile.Exists(InUse), 'in use');
    Assert.IsFalse(TFile.Exists(Old), 'old');
  finally
    Held.Free;
  end;
end;

procedure TReportFilesTests.DeleteOld_WithoutTheFolder_DoesNothing;
begin
  FFiles.DeleteOld;
  Assert.IsFalse(TDirectory.Exists(FFolder));
end;

// Past 260 characters the file is listed but its date cannot be read. It comes first by name.
procedure TReportFilesTests.DeleteOld_FileThatCannotBeRead_DoesNotKeepTheRest;
const
  WholeLengthPrefix = '\\?\';
var
  Old, Unreadable: string;
begin
  Old := OldFile('tasks-old.pdf', 48);
  Unreadable := WholeLengthPrefix + TPath.Combine(FFolder,
    'tasks-0' + StringOfChar('a', 230) + '.pdf');
  TFileStream.Create(Unreadable, fmCreate).Free;
  try
    FFiles.DeleteOld;
    Assert.IsFalse(TFile.Exists(Old), 'old');
  finally
    Assert.IsTrue(System.SysUtils.DeleteFile(Unreadable), 'the long file stayed');
  end;
end;

procedure TReportFilesTests.DefaultFolder_IsOfTheAppUnderTheTemporaryFolder;
begin
  Assert.AreEqual(TPath.Combine(TPath.GetTempPath, 'TaskManager'), TReportFiles.DefaultFolder);
end;

// No shell is called: the codes are those ShellExecute answers with.
procedure TReportFilesTests.ShellOpened_OnlyNoAssociation_MeansNoViewer;
const
  Success = 33;
  FileNotFound = 2;
  IncompleteAssociation = 27;
  NoAssociation = 31;
begin
  Assert.IsTrue(TReportFiles.ShellOpened(Success));
  Assert.IsFalse(TReportFiles.ShellOpened(NoAssociation));
  Assert.IsFalse(TReportFiles.ShellOpened(IncompleteAssociation));
  Assert.WillRaise(
    procedure
    begin
      TReportFiles.ShellOpened(FileNotFound);
    end, EReportNotOpened);
end;

{ TDeviceTimeZoneTests }

procedure TDeviceTimeZoneTests.Name_OnThisMachine_IsKnown;
var
  Zone: IDeviceTimeZone;
begin
  Zone := TDeviceTimeZone.Create;
  Assert.IsTrue(Zone.Name.Contains('/') or (Zone.Name = 'UTC'), '"' + Zone.Name + '"');
end;

procedure TDeviceTimeZoneTests.Name_WithoutTheLibrary_IsEmpty;
var
  Zone: IDeviceTimeZone;
begin
  Zone := TDeviceTimeZone.Create('no-such-library.dll');
  Assert.AreEqual('', Zone.Name);
end;

{ TTaskReportControllerTests }

procedure TTaskReportControllerTests.Setup;
var
  Services: TReportServices;
  Query: TTaskQuery;
begin
  FService := TFakeReportService.Create;
  FServiceRef := FService;
  FFiles := TFakeReportFiles.Create;
  FFilesRef := FFiles;
  FDevice := TFakeDeviceZone.Create;
  FDeviceRef := FDevice;
  FRunner := TFakeRunner.Create;
  FRunnerHold := FRunner;
  FNotifier := TFakeNotifier.Create;
  FNotifierRef := FNotifier;
  FView := TFakeReportView.Create;
  FViewRef := FView;
  FScreen := TTaskFilters.Create;
  Query := TTaskQuery.Initial;
  Query.Status := 1;
  Query.Sort := soOldest;
  Query.Search := 'mi';
  FScreen.Start(Query);
  Services.Reports := FServiceRef;
  Services.Files := FFilesRef;
  Services.DeviceZone := FDeviceRef;
  FController := TTaskReportController.Create(Services, FRunner, FNotifier, FScreen);
  FController.Attach(FView);
end;

procedure TTaskReportControllerTests.TearDown;
begin
  FRunner.Discard;
  FController.Detach;
  FController := nil;
  FScreen := nil;
  FViewRef := nil;
  FNotifierRef := nil;
  FRunnerHold := nil;
  FDeviceRef := nil;
  FFilesRef := nil;
  FServiceRef := nil;
end;

procedure TTaskReportControllerTests.ShowAndGenerate;
begin
  FController.Show;
  FController.Generate;
end;

procedure TTaskReportControllerTests.Show_StartsFromTheTaskScreen_WithTheTextStillBeingTyped;
begin
  FScreen.TypeSearch('milk');
  FController.Show;
  Assert.IsTrue(FController.IsShown and FView.IsShown);
  Assert.AreEqual('milk', FView.SearchText);
  Assert.AreEqual(1, FView.Query.Status);
  Assert.IsTrue(FView.Query.Sort = soOldest);
  FController.Generate;
  Assert.AreEqual('milk', FService.Query.Search);
end;

procedure TTaskReportControllerTests.Changes_LeaveTheTaskScreenAlone;
begin
  FController.Show;
  FController.TypeSearch('bread');
  FController.SetStatusFilter(2);
  FController.SetPriorityFilter(0);
  FController.SetSort(soDescription);
  Assert.AreEqual('mi', FScreen.SearchText);
  Assert.AreEqual(1, FScreen.Query.Status);
  Assert.AreEqual(NoFilter, FScreen.Query.Priority);
  Assert.IsTrue(FScreen.Query.Sort = soOldest);
  FController.Generate;
  Assert.AreEqual('?sortBy=description&sortDirection=asc&search=bread&status=2&priority=0',
    FService.Query.SelectionQueryString);
end;

procedure TTaskReportControllerTests.Show_Again_StartsAnewFromTheTaskScreen;
begin
  FController.Show;
  FController.SetStatusFilter(2);
  FController.SelectTimeZone(1);
  FController.Back;
  FController.Show;
  Assert.AreEqual(1, FView.Query.Status);
  Assert.AreEqual(0, FView.SelectedZone);
end;

procedure TTaskReportControllerTests.Zones_ListTheOffsetsAndSelectTheMachineZone;
begin
  FController.Show;
  Assert.AreEqual('America/Sao_Paulo (UTC-03:00)' + Sep + 'Europe/Paris' + Sep +
    'UTC (UTC+00:00)', string.Join(Sep, FView.Zones));
  Assert.AreEqual(0, FView.SelectedZone);
  Assert.IsTrue(FView.ZonesEnabled);
  Assert.AreEqual('', FView.ZoneNote);
end;

procedure TTaskReportControllerTests.Zones_WhileLoading_ShowTheMachineZoneDisabled;
begin
  FRunner.Deferred := True;
  FController.Show;
  Assert.AreEqual('America/Sao_Paulo', string.Join(Sep, FView.Zones));
  Assert.IsFalse(FView.ZonesEnabled);
  FRunner.Flush;
  Assert.IsTrue(FView.ZonesEnabled);
  Assert.AreEqual<Integer>(3, Length(FView.Zones));
end;

procedure TTaskReportControllerTests.Zones_MachineZoneMissing_SelectsUtcAndSaysSo(
  const Machine: string);
begin
  FDevice.Zone := Machine;
  FController.Show;
  Assert.AreEqual(2, FView.SelectedZone);
  Assert.AreEqual(STextReportZoneNotFound, FView.ZoneNote);
  FController.Generate;
  Assert.AreEqual('UTC', FService.Zone);
end;

procedure TTaskReportControllerTests.Zones_Failed_OfferTheMachineZoneAndUtc_AndAreAskedAgain;
begin
  FService.ZoneFailure := TApiFailure.Network;
  FController.Show;
  Assert.AreEqual('America/Sao_Paulo' + Sep + 'UTC', string.Join(Sep, FView.Zones));
  Assert.IsTrue(FView.ZonesEnabled);
  Assert.AreEqual(0, FView.SelectedZone);
  Assert.AreEqual('', FView.Banner);
  FService.ZoneFailure := Default(TApiFailure);
  FController.Back;
  FController.Show;
  Assert.AreEqual(2, FService.ZoneCalls);
  Assert.AreEqual<Integer>(3, Length(FView.Zones));
end;

procedure TTaskReportControllerTests.Zones_Loaded_AreNotAskedAgain;
begin
  FController.Show;
  FController.Back;
  FController.Show;
  Assert.AreEqual(1, FService.ZoneCalls);
  FController.Close;
  FController.Show;
  Assert.AreEqual(2, FService.ZoneCalls);
end;

procedure TTaskReportControllerTests.Zones_ChosenByTheUser_AreSentAndTheNoteGoes;
begin
  FDevice.Zone := '';
  FController.Show;
  FController.SelectTimeZone(1);
  Assert.AreEqual('', FView.ZoneNote);
  FController.Generate;
  Assert.AreEqual('Europe/Paris', FService.Zone);
end;

procedure TTaskReportControllerTests.Generate_SendsTheSelection_SavesAndOpensThePdf;
begin
  ShowAndGenerate;
  Assert.AreEqual('America/Sao_Paulo', FService.Zone);
  Assert.AreEqual(PdfBody, TEncoding.ASCII.GetString(FFiles.Content));
  Assert.AreEqual('report-1.pdf', string.Join(Sep, FFiles.Opened));
  Assert.AreEqual('ok:' + STextToastReport, FNotifier.Messages.Trim);
  Assert.IsFalse(FView.Generating);
  Assert.AreEqual('generate', FView.Focused);
  Assert.IsTrue(FController.IsShown);
end;

procedure TTaskReportControllerTests.Generate_Twice_AsksOnce;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Generate;
  FRunner.Flush;
  Assert.AreEqual(1, FService.Downloads);
end;

procedure TTaskReportControllerTests.Generate_WhileRunning_ShowsIt;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  Assert.IsTrue(FView.Generating);
  Assert.AreEqual('generate', FView.Focused);
  FRunner.Flush;
  Assert.IsFalse(FView.Generating);
end;

procedure TTaskReportControllerTests.Cancel_LateAnswer_IsNeitherSavedNorOpened;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Cancel;
  Assert.IsFalse(FView.Generating);
  Assert.AreEqual('generate', FView.Focused);
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('', FView.Banner);
end;

procedure TTaskReportControllerTests.Back_WhileGenerating_DropsTheAnswer;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Back;
  Assert.IsFalse(FView.IsShown);
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
end;

procedure TTaskReportControllerTests.SignOut_DropsTheAnswerAndLeaves;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Close;
  Assert.IsFalse(FView.IsShown);
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
end;

procedure TTaskReportControllerTests.Detach_DropsTheAnswer;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Detach;
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
end;

// The work was done before the cancel, and only its answer was still on the way.
procedure TTaskReportControllerTests.CancelAfterSaving_DeletesTheFileUnopened;
begin
  FController.Show;
  FRunner.HoldAnswers := True;
  FController.Generate;
  FController.Cancel;
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
  Assert.AreEqual('report-1.pdf', string.Join(Sep, FFiles.Deleted));
end;

procedure TTaskReportControllerTests.Generate_NoViewer_SaysSoAndKeepsNoFile;
begin
  FFiles.NoViewer := True;
  ShowAndGenerate;
  Assert.AreEqual(STextReportNoViewer, FView.Banner);
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('report-1.pdf', string.Join(Sep, FFiles.Deleted));
  Assert.AreEqual('generate', FView.Focused);
end;

procedure TTaskReportControllerTests.Generate_TooMany_ShowsTheApiMessage_UntilAnOptionChanges;
begin
  FService.Failure := TApiFailure.Http(422, 'Too many.', nil);
  ShowAndGenerate;
  Assert.AreEqual('Too many.', FView.Banner);
  Assert.AreEqual('generate', FView.Focused);
  FController.SetSort(soOldest);
  Assert.AreEqual('Too many.', FView.Banner, 'nothing changed');
  FController.SetPriorityFilter(2);
  Assert.AreEqual('', FView.Banner);
end;

procedure TTaskReportControllerTests.Generate_FieldError_GoesUnderItsFieldWithTheFocus;
var
  Error: TFieldError;
begin
  Error.Field := 'timeZone';
  Error.Message := 'Time zone is not known.';
  FService.Failure := TApiFailure.Http(400, 'Validation failed.', [Error]);
  ShowAndGenerate;
  Assert.AreEqual(Error.Message, FView.Errors[rfTimeZone]);
  Assert.AreEqual(IntToStr(Ord(rfTimeZone)), FView.Focused);
  Assert.AreEqual('', FView.Banner);
  FController.SelectTimeZone(1);
  Assert.AreEqual('', FView.Errors[rfTimeZone]);
end;

procedure TTaskReportControllerTests.Generate_NetworkFailure_CanBeTriedAgain;
begin
  FService.Failure := TApiFailure.Network;
  ShowAndGenerate;
  Assert.AreEqual(STextErrorNetwork, FView.Banner);
  FService.Failure := Default(TApiFailure);
  FController.Generate;
  Assert.AreEqual('', FView.Banner);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TTaskReportControllerTests.Generate_SaveFails_ShowsTheGenericMessage;
begin
  FFiles.SaveFails := True;
  ShowAndGenerate;
  Assert.AreEqual(STextErrorGeneric, FView.Banner);
  Assert.IsFalse(FView.Generating);
end;

procedure TTaskReportControllerTests.Generate_SessionEnded_SaysNothing;
begin
  FService.Failure := TApiFailure.SessionEnded;
  ShowAndGenerate;
  Assert.AreEqual('', FView.Banner);
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TTaskReportControllerTests.Escape_WhileGenerating_CancelsAndStays;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Escape;
  Assert.IsTrue(FController.IsShown);
  Assert.IsFalse(FView.Generating);
end;

procedure TTaskReportControllerTests.Escape_WhenReady_Leaves;
begin
  FController.Show;
  FController.Escape;
  Assert.IsFalse(FController.IsShown);
  Assert.IsFalse(FView.IsShown);
end;

// Present focuses a field, which one still disabled would refuse.
procedure TTaskReportControllerTests.Show_AfterBackWhileGenerating_EndsTheGeneratingBeforeTheFocus;
begin
  FRunner.Deferred := True;
  ShowAndGenerate;
  FController.Back;
  FController.Show;
  Assert.IsFalse(FView.GeneratingWhenPresented);
end;

procedure TTaskReportControllerTests.Close_WhileTheZonesAreAsked_AsksThemAgainNextTime;
begin
  FRunner.Deferred := True;
  FController.Show;
  FController.Close;
  FController.Show;
  FRunner.Flush;
  Assert.AreEqual(2, FService.ZoneCalls);
  Assert.IsTrue(FView.ZonesEnabled);
  Assert.AreEqual<Integer>(3, Length(FView.Zones));
end;

function FieldError(const Field: string): TFieldError;
begin
  Result.Field := Field;
  Result.Message := Field + ' is wrong.';
end;

procedure TTaskReportControllerTests.Generate_FieldErrors_FocusTheFirstInvalidField;
begin
  FService.Failure := TApiFailure.Http(400, 'Validation failed.',
    [FieldError('priority'), FieldError('timeZone')]);
  ShowAndGenerate;
  Assert.AreEqual('priority is wrong.', FView.Errors[rfPriority]);
  Assert.AreEqual('timeZone is wrong.', FView.Errors[rfTimeZone]);
  Assert.AreEqual(IntToStr(Ord(rfPriority)), FView.Focused);
end;

procedure TTaskReportControllerTests.Generate_UnknownFieldAmongKnown_GoesToTheBanner(
  const First, Second: string);
var
  Field: TReportField;
begin
  FService.Failure := TApiFailure.Http(400, 'Validation failed.',
    [FieldError(First), FieldError(Second)]);
  ShowAndGenerate;
  Assert.IsTrue(FView.Banner <> '');
  for Field := Low(TReportField) to High(TReportField) do
    Assert.AreEqual('', FView.Errors[Field]);
  Assert.AreEqual('generate', FView.Focused);
end;

procedure TTaskReportControllerTests.Zones_AnswerOfAnEndedSession_IsDropped;
var
  Zones: TReportZones;
  Session: Integer;
begin
  Zones := TReportZones.Create;
  try
    Assert.IsTrue(Zones.StartLoading);
    Session := Zones.Session;
    Zones.Forget;
    Assert.IsFalse(Zones.Loaded(Session, FService.Zones));
    Assert.IsTrue(Zones.StartLoading, 'the list of the ended session was kept');
  finally
    Zones.Free;
  end;
end;

procedure TTaskReportControllerTests.Generate_ViewerDoesNotStart_SaysSoAndKeepsNoFile;
begin
  FFiles.OpenFails := True;
  ShowAndGenerate;
  Assert.AreEqual(STextErrorGeneric, FView.Banner);
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('report-1.pdf', string.Join(Sep, FFiles.Deleted));
end;

// A select sends the index of the option as its value.
procedure TReportQueryTests.OptionCaptions_FollowTheOrderOfTheContract;
begin
  Assert.AreEqual(string.Join(Sep, [STextListAll, STextStatusTodo, STextStatusDoing,
    STextStatusDone]), string.Join(Sep, StatusFilterCaptions));
  Assert.AreEqual(string.Join(Sep, [STextListAll, STextPriorityLow, STextPriorityMedium,
    STextPriorityHigh]), string.Join(Sep, PriorityFilterCaptions));
  Assert.AreEqual(string.Join(Sep, [STextSortNewest, STextSortOldest, STextSortPriorityHigh,
    STextSortPriorityLow, STextSortDescription]), string.Join(Sep, SortCaptions));
end;

initialization
  TDUnitX.RegisterTestFixture(TReportQueryTests);
  TDUnitX.RegisterTestFixture(TReportServiceTests);
  TDUnitX.RegisterTestFixture(TReportFilesTests);
  TDUnitX.RegisterTestFixture(TDeviceTimeZoneTests);
  TDUnitX.RegisterTestFixture(TTaskReportControllerTests);

end.
