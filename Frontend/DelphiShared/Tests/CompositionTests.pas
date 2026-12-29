unit CompositionTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.SyncObjs, System.Diagnostics, App.Composition,
  Controllers.Login, Controllers.App, Services.Http, Services.Session, Services.Background,
  Models.ApiFailure, Models.Task, Controllers.TaskList, Controllers.TaskEditor,
  Controllers.Messages, Controllers.TaskBoard, Controllers.TaskScreen, Models.ViewMode, Fakes,
  AppControllerTests, TaskFakes, TaskBoardTests, ReportTests, Services.PdfFile,
  Controllers.TaskReport;

type
  [TestFixture]
  TAppCompositionTests = class
  public
    [Test]
    procedure Destroy_EndsTheSessionAndCancelsBeforeWaiting;
    [Test]
    procedure Destroy_AnswersStillOnTheWay_ReachNoView;
    [Test]
    procedure Destroy_DraggedMovePending_HoldsNoBoardView;
    [Test]
    procedure Create_DeletesTheOldReports;
    [Test]
    procedure Destroy_ReportStillOnTheWay_OpensNothing;
  end;

implementation

// A call that only ends when the transport is shut down, as a hung server would leave it.
type
  THungTransport = class(TInterfacedObject, IHttpTransport)
  private
    FCancelled: TEvent;
    FStore: ISessionStore;
  public
    SessionOpenAtShutdown: Boolean;
    CallEnded: Boolean;
    constructor Create(const Store: ISessionStore);
    destructor Destroy; override;
    function Execute(const Request: THttpRequest): THttpResponse;
    procedure Shutdown;
  end;

constructor THungTransport.Create(const Store: ISessionStore);
begin
  inherited Create;
  FStore := Store;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor THungTransport.Destroy;
begin
  FCancelled.Free;
  inherited;
end;

function THungTransport.Execute(const Request: THttpRequest): THttpResponse;
begin
  FCancelled.WaitFor(5000);
  // Ends a little after the cancel, so that closing has something to wait for.
  Sleep(100);
  CallEnded := True;
  raise EApiFailure.Create(TApiFailure.Network);
end;

procedure THungTransport.Shutdown;
begin
  SessionOpenAtShutdown := FStore.Current.IsOpen;
  FCancelled.SetEvent;
end;

procedure TAppCompositionTests.Destroy_EndsTheSessionAndCancelsBeforeWaiting;
var
  Store: ISessionStore;
  Transport: THungTransport;
  TransportReference: IHttpTransport;
  AppView: IAppView;
  View: TFakeLoginView;
  LoginView: ILoginView;
  Views: TAppViews;
  Services: TAppServices;
  Composition: TAppComposition;
  Watch: TStopwatch;
begin
  Store := TSessionStore.Create;
  Transport := THungTransport.Create(Store);
  TransportReference := Transport;
  AppView := TFakeAppView.Create;
  View := TFakeLoginView.Create;
  LoginView := View;
  Views.App := AppView;
  Views.Login := LoginView;
  Views.TaskList := TFakeTaskListView.Create;
  Views.DeleteQuestion := TFakeDeleteView.Create;
  Views.Notifier := TFakeNotifier.Create;
  Services.Transport := TransportReference;
  Services.Settings := TFakeSettings.Create;
  Services.Store := Store;
  Services.Runner := TBackgroundRunner.Create;
  Services.ReportFiles := TFakeReportFiles.Create;
  Services.DeviceZone := TFakeDeviceZone.Create;
  Composition := TAppComposition.Create(Views, Services);
  Composition.App.Start;
  View.Inputs[lfUserName] := 'admin';
  View.Inputs[lfPassword] := 'secret';
  Composition.Login.Submit;
  Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  Watch := TStopwatch.StartNew;
  Composition.Free;
  Assert.IsTrue(Transport.CallEnded, 'closing did not wait for the call');
  Assert.IsTrue(Watch.ElapsedMilliseconds < 3000, Watch.ElapsedMilliseconds.ToString);
  Assert.IsFalse(Store.Current.IsOpen);
  Assert.IsFalse(Transport.SessionOpenAtShutdown);
end;

// A list load, a status change and a save are answered, well, while the app closes.
procedure TAppCompositionTests.Destroy_AnswersStillOnTheWay_ReachNoView;
var
  Transport: TFakeTransport;
  Views: TAppViews;
  Services: TAppServices;
  Composition: TAppComposition;
  Runner: TFakeRunner;
  List: TFakeTaskListView;
  Editor: TFakeEditorView;
  Notifier: TFakeNotifier;
  NotifierReference: INotifier;
  ListReference: ITaskListView;
  EditorReference: ITaskEditorView;
  Draft: TTaskDraft;
begin
  Transport := TFakeTransport.Create;
  Transport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Respond(200, '{"data":[{"id":5,"description":"Buy milk","priority":1,' +
        '"status":0,"created":"2026-12-26T12:00:00.000Z","finished":null}],' +
        '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}');
    end;
  Runner := TFakeRunner.Create;
  List := TFakeTaskListView.Create;
  ListReference := List;
  Editor := TFakeEditorView.Create;
  EditorReference := Editor;
  Notifier := TFakeNotifier.Create;
  NotifierReference := Notifier;
  Views.App := TFakeAppView.Create;
  Views.Login := TFakeLoginView.Create;
  Views.TaskList := ListReference;
  Views.Board := TFakeBoardView.Create;
  Views.TaskScreen := TFakeScreenView.Create;
  Views.DeleteQuestion := TFakeDeleteView.Create;
  Views.Editor := EditorReference;
  Views.Notifier := NotifierReference;
  Services.Transport := Transport;
  Services.Settings := TFakeSettings.Create;
  Services.Store := TSessionStore.Create;
  Services.Runner := Runner;
  Services.ReportFiles := TFakeReportFiles.Create;
  Services.DeviceZone := TFakeDeviceZone.Create;
  Composition := TAppComposition.Create(Views, Services);
  Services.Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  Runner.HoldAnswers := True;
  Composition.TaskScreen.Open;
  Composition.TaskActions.Advance(ATask(5));
  Composition.TaskEditor.OpenNew;
  Draft.Description := 'Call Ana';
  Draft.Priority := tpLow;
  Composition.TaskEditor.Change(Draft);
  Composition.TaskEditor.Save;
  List.Ids := '';
  Editor.IsShown := True;
  Runner.HoldAnswers := False;
  Composition.Free;
  Transport.Handler := nil;
  Assert.AreEqual('', List.Ids, 'the list');
  Assert.AreEqual('', Notifier.Messages, 'the notifier');
  Assert.IsTrue(Editor.IsShown, 'the editor');
end;

// The pending answer is let go on a background thread, after the form and its frames are gone:
// nothing it holds may be a view.
procedure TAppCompositionTests.Destroy_DraggedMovePending_HoldsNoBoardView;
var
  Transport: TFakeTransport;
  Views: TAppViews;
  Services: TAppServices;
  Composition: TAppComposition;
  Runner: TFakeRunner;
  Board: TFakeBoardView;
  BoardReference: ITaskBoardView;
begin
  Transport := TFakeTransport.Create;
  Transport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Method = 'PATCH' then
        Exit(Respond(500, '{"success":false,"message":"Broken."}'));
      if Request.Url.Contains('status=0') then
        Result := Respond(200, '{"data":[{"id":5,"description":"Buy milk","priority":1,' +
          '"status":0,"created":"2026-12-26T12:00:00.000Z","finished":null}],' +
          '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}')
      else
        Result := Respond(200,
          '{"data":[],"pageIndex":1,"pageSize":20,"totalPages":0,"totalResults":0}');
    end;
  Runner := TFakeRunner.Create;
  Board := TFakeBoardView.Create;
  BoardReference := Board;
  Views.App := TFakeAppView.Create;
  Views.Login := TFakeLoginView.Create;
  Views.TaskList := TFakeTaskListView.Create;
  Views.Board := BoardReference;
  Views.TaskScreen := TFakeScreenView.Create;
  Views.DeleteQuestion := TFakeDeleteView.Create;
  Views.Editor := TFakeEditorView.Create;
  Views.Notifier := TFakeNotifier.Create;
  Services.Transport := Transport;
  Services.Settings := TFakeSettings.Create;
  Services.Store := TSessionStore.Create;
  Services.Runner := Runner;
  Services.ReportFiles := TFakeReportFiles.Create;
  Services.DeviceZone := TFakeDeviceZone.Create;
  Composition := TAppComposition.Create(Views, Services);
  Services.Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  Composition.TaskScreen.Open;
  Composition.TaskScreen.Select(vmBoard);
  Runner.HoldAnswers := True;
  Runner.LeavesAnswersQueued := True;
  Assert.IsTrue(Composition.Board.StartDrag(5));
  Assert.IsTrue(Composition.Board.EndDrag(True, tsDoing));
  Composition.Free;
  Views.Board := nil;
  Assert.AreEqual(1, Board.RefCount, 'only the test holds the view');
  Board.Log := '';
  Runner.Flush;
  Assert.AreEqual('', Board.Log);
  Transport.Handler := nil;
end;

function ReportViews(const Report: IReportView): TAppViews;
begin
  Result.App := TFakeAppView.Create;
  Result.Login := TFakeLoginView.Create;
  Result.TaskList := TFakeTaskListView.Create;
  Result.Board := TFakeBoardView.Create;
  Result.TaskScreen := TFakeScreenView.Create;
  Result.DeleteQuestion := TFakeDeleteView.Create;
  Result.Editor := TFakeEditorView.Create;
  Result.Notifier := TFakeNotifier.Create;
  Result.Report := Report;
end;

function ReportServices(const Runner: IBackgroundRunner;
  const Files: IReportFiles): TAppServices;
var
  Transport: TFakeTransport;
begin
  Transport := TFakeTransport.Create;
  Transport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/time-zones') then
        Exit(Respond(200, '{"data":[{"name":"UTC","offset":"+00:00"}]}'));
      Result := Respond(200, '%PDF-1.7 sample');
    end;
  Result.Transport := Transport;
  Result.Settings := TFakeSettings.Create;
  Result.Store := TSessionStore.Create;
  Result.Runner := Runner;
  Result.ReportFiles := Files;
  Result.DeviceZone := TFakeDeviceZone.Create;
end;

procedure TAppCompositionTests.Create_DeletesTheOldReports;
var
  Files: TFakeReportFiles;
  FilesReference: IReportFiles;
begin
  Files := TFakeReportFiles.Create;
  FilesReference := Files;
  TAppComposition.Create(ReportViews(nil),
    ReportServices(TFakeRunner.Create, FilesReference)).Free;
  Assert.AreEqual(1, Files.CleanUps);
end;

// The PDF is saved, and only its answer waits while the app closes.
procedure TAppCompositionTests.Destroy_ReportStillOnTheWay_OpensNothing;
var
  Runner: TFakeRunner;
  Files: TFakeReportFiles;
  FilesReference: IReportFiles;
  View: IReportView;
  Services: TAppServices;
  Composition: TAppComposition;
begin
  Runner := TFakeRunner.Create;
  Files := TFakeReportFiles.Create;
  FilesReference := Files;
  View := TFakeReportView.Create;
  Services := ReportServices(Runner, FilesReference);
  Composition := TAppComposition.Create(ReportViews(View), Services);
  Services.Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  Composition.Report.Show;
  Runner.HoldAnswers := True;
  Composition.Report.Generate;
  Runner.HoldAnswers := False;
  Composition.Free;
  Assert.AreEqual<Integer>(1, Length(Files.Saved));
  Assert.AreEqual<Integer>(0, Length(Files.Opened));
end;

initialization
  TDUnitX.RegisterTestFixture(TAppCompositionTests);

end.
