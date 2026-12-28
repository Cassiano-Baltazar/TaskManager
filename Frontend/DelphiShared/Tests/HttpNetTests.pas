/// <summary> The real transport against a small server on this machine. </summary>
unit HttpNetTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.SyncObjs, IdHTTPServer,
  IdCustomHTTPServer, IdContext, IdSocketHandle, Models.ApiFailure, Services.Http, Services.Http.Net;

type
  [TestFixture]
  TNetHttpTransportTests = class
  private
    FServer: TIdHTTPServer;
    FPort: Integer;
    FRelease: TEvent;
    FRequests: Integer;
    FAuthorization: string;
    FContentType: string;
    FAccept: string;
    FBody: string;
    procedure Serve(Context: TIdContext; Request: TIdHTTPRequestInfo;
      Response: TIdHTTPResponseInfo);
    procedure Drip(Context: TIdContext; Response: TIdHTTPResponseInfo);
    procedure DripRaw(Context: TIdContext; const Head, Piece: string);
    procedure AcceptAuthorization(Context: TIdContext; const AuthType, AuthData: string;
      var UserName, Password: string; var Handled: Boolean);
    function Call(const Path: string; const Transport: IHttpTransport = nil;
      const Body: string = ''; const Token: string = ''): THttpResponse;
    function FailureOf(const Path: string; const Transport: IHttpTransport = nil): TFailureKind;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Execute_SendsBearerContentTypeAndUtf8;
    [Test]
    procedure Execute_AsksForJsonUnlessTheRequestSaysWhat;
    [Test]
    procedure Execute_Redirect_IsNotFollowedAndIsNotSuccess;
    [Test]
    procedure Execute_NobodyListening_IsANetworkFailure;
    [Test]
    [TestCase('success', '/huge')]
    [TestCase('server error', '/huge-error')]
    [TestCase('compressed', '/huge-gzip')]
    procedure Execute_AnswerAboveTheSizeLimit_IsANetworkFailure(const Path: string);
    [Test]
    procedure Execute_AnswerSlowerThanTheDeadline_IsANetworkFailure;
    [Test]
    [TestCase('header', '/drip-header')]
    [TestCase('chunk size line', '/drip-chunk')]
    procedure Execute_SlowerThanTheDeadlineBeforeTheBody_IsANetworkFailure(const Path: string);
    [Test]
    procedure Execute_NetworkFailure_KeepsTheExceptionAsADiagnostic;
    [Test]
    procedure Shutdown_CancelsTheCallInFlight;
    [Test]
    procedure Shutdown_CancelBeforeTheCallIsSent_IsNotLost;
    [Test]
    procedure Shutdown_AfterTheCallsEnded_ReturnsAtOnce;
    [Test]
    procedure Execute_AfterShutdown_SendsNothing;
  end;

  /// <summary> Windows answers an NTLM challenge on loopback even with the default credentials off,
  /// so this needs a server on the LAN address, which may raise a firewall prompt: opt in only.
  /// Registered by hand, without TestFixture, so that only one of the two fixtures runs. </summary>
  TLanNtlmTests = class
  private
    FServer: TIdHTTPServer;
    FChallengeAnswers: Integer;
    procedure Challenge(Context: TIdContext; Request: TIdHTTPRequestInfo;
      Response: TIdHTTPResponseInfo);
    procedure AcceptAuthorization(Context: TIdContext; const AuthType, AuthData: string;
      var UserName, Password: string; var Handled: Boolean);
  public
    [Test]
    procedure Execute_NtlmChallenge_NeverSendsTheWindowsCredentials;
  end;

  TSkippedLanNtlmTests = class
  public
    [Test]
    [Ignore('Opt in with TASKMANAGER_TEST_LAN_NTLM=1: it listens on the LAN address.')]
    procedure Execute_NtlmChallenge_NeverSendsTheWindowsCredentials;
  end;

implementation

uses
  System.Diagnostics, System.Threading, System.ZLib, IdGlobal, IdStack;

type
  /// <summary> Stops between the registration of a request and its sending. </summary>
  TGatedTransport = class(TNetHttpTransport)
  protected
    procedure BeforeSend; override;
  public
    Gate: TProc;
  end;

procedure TGatedTransport.BeforeSend;
begin
  Gate();
end;

const
  Loopback = '127.0.0.1';
  LanOptInVariable = 'TASKMANAGER_TEST_LAN_NTLM';

// A method of its own: a closure nested in another one would keep both alive.
function StartShutdown(const Transport: IHttpTransport): ITask;
begin
  Result := TTask.Run(
    procedure
    begin
      Transport.Shutdown;
    end);
end;

// A port of 0 lets the system choose a free one.
function StartServer(Server: TIdHTTPServer; const Address: string): Integer;
var
  Binding: TIdSocketHandle;
begin
  Server.DefaultPort := 0;
  Binding := Server.Bindings.Add;
  Binding.IP := Address;
  Binding.Port := 0;
  Server.Active := True;
  Result := Server.Bindings[0].Port;
end;

procedure TNetHttpTransportTests.Setup;
begin
  FRelease := TEvent.Create(nil, True, False, '');
  FRequests := 0;
  FServer := TIdHTTPServer.Create(nil);
  FServer.OnCommandGet := Serve;
  FServer.OnCommandOther := Serve;
  FServer.OnParseAuthentication := AcceptAuthorization;
  FPort := StartServer(FServer, Loopback);
end;

procedure TNetHttpTransportTests.TearDown;
begin
  FRelease.SetEvent;
  FServer.Free;
  FRelease.Free;
end;

procedure TNetHttpTransportTests.AcceptAuthorization(Context: TIdContext;
  const AuthType, AuthData: string; var UserName, Password: string; var Handled: Boolean);
begin
  Handled := True;
end;

procedure TNetHttpTransportTests.Drip(Context: TIdContext; Response: TIdHTTPResponseInfo);
var
  Step: Integer;
begin
  Response.ContentLength := 100;
  Response.WriteHeader;
  for Step := 1 to 100 do
  begin
    if FRelease.WaitFor(200) = wrSignaled then
      Exit;
    Context.Connection.IOHandler.Write('a');
  end;
end;

// Writes the head of an answer and then more of it, too slowly to ever finish in time.
procedure TNetHttpTransportTests.DripRaw(Context: TIdContext; const Head, Piece: string);
var
  Step: Integer;
begin
  Context.Connection.IOHandler.Write(Head);
  for Step := 1 to 30 do
  begin
    if FRelease.WaitFor(200) = wrSignaled then
      Break;
    Context.Connection.IOHandler.Write(Piece);
  end;
  Context.Connection.IOHandler.Write(#13#10#13#10);
  Context.Connection.Disconnect;
end;

function GzipOfZeros(Size: Integer): TStream;
const
  GzipWindowBits = 31;
var
  Compressor: TZCompressionStream;
  Plain: TBytes;
begin
  Result := TMemoryStream.Create;
  SetLength(Plain, Size);
  Compressor := TZCompressionStream.Create(Result, zcDefault, GzipWindowBits);
  try
    Compressor.WriteBuffer(Plain, Size);
  finally
    Compressor.Free;
  end;
  Result.Position := 0;
end;

procedure TNetHttpTransportTests.Serve(Context: TIdContext; Request: TIdHTTPRequestInfo;
  Response: TIdHTTPResponseInfo);
begin
  TInterlocked.Increment(FRequests);
  FAuthorization := Request.RawHeaders.Values['Authorization'];
  FContentType := Request.ContentType;
  FAccept := Request.Accept;
  if Request.PostStream <> nil then
  begin
    Request.PostStream.Position := 0;
    FBody := ReadStringFromStream(Request.PostStream, -1, IndyTextEncoding_UTF8);
  end;
  if Request.Document = '/redirect' then
    Response.Redirect('/target')
  else if Request.Document = '/huge-gzip' then
  begin
    Response.ContentEncoding := 'gzip';
    Response.ContentStream := GzipOfZeros(3 * 1024 * 1024);
  end
  else if Request.Document.StartsWith('/huge') then
  begin
    if Request.Document = '/huge-error' then
      Response.ResponseNo := 500;
    Response.ContentText := StringOfChar('a', 3 * 1024 * 1024);
  end
  else if Request.Document = '/drip-header' then
    DripRaw(Context, 'HTTP/1.1 200 OK'#13#10'Content-Length: 0'#13#10'X-Slow: ', 'a')
  else if Request.Document = '/drip-chunk' then
    DripRaw(Context, 'HTTP/1.1 200 OK'#13#10'Transfer-Encoding: chunked'#13#10#13#10'0;slow=', 'a')
  else if Request.Document = '/drip' then
    Drip(Context, Response)
  else if Request.Document = '/hang' then
    FRelease.WaitFor(8000)
  else
  begin
    Response.ContentType := 'application/json; charset=utf-8';
    Response.ContentText := '{"name":"Jos' + #$00E9 + '"}';
    Response.CharSet := 'utf-8';
  end;
end;

function TNetHttpTransportTests.Call(const Path: string; const Transport: IHttpTransport;
  const Body, Token: string): THttpResponse;
var
  Sender: IHttpTransport;
  Request: THttpRequest;
begin
  Sender := Transport;
  if Sender = nil then
    Sender := TNetHttpTransport.Create;
  Request.Method := 'POST';
  Request.Url := Format('http://%s:%d%s', [Loopback, FPort, Path]);
  Request.Body := Body;
  Request.BearerToken := Token;
  Result := Sender.Execute(Request);
end;

function TNetHttpTransportTests.FailureOf(const Path: string;
  const Transport: IHttpTransport): TFailureKind;
begin
  Result := fkNone;
  try
    Call(Path, Transport);
  except
    on E: EApiFailure do
      Result := E.Failure.Kind;
  end;
end;

procedure TNetHttpTransportTests.Execute_SendsBearerContentTypeAndUtf8;
var
  Response: THttpResponse;
begin
  Response := Call('/echo', nil, '{"password":"s' + #$00E3 + 'o"}', 'access-1');
  Assert.AreEqual(200, Response.Status);
  Assert.AreEqual('Bearer access-1', FAuthorization);
  Assert.StartsWith('application/json', FContentType);
  Assert.AreEqual('{"password":"s' + #$00E3 + 'o"}', FBody);
  Assert.AreEqual('{"name":"Jos' + #$00E9 + '"}', Response.Body);
end;

procedure TNetHttpTransportTests.Execute_AsksForJsonUnlessTheRequestSaysWhat;
var
  Request: THttpRequest;
  Transport: IHttpTransport;
begin
  Call('/echo');
  Assert.AreEqual('application/json', FAccept);
  Transport := TNetHttpTransport.Create;
  Request := Default(THttpRequest);
  Request.Method := 'GET';
  Request.Url := Format('http://%s:%d/echo', [Loopback, FPort]);
  Request.Accept := 'application/pdf, application/json';
  Transport.Execute(Request);
  Assert.AreEqual(Request.Accept, FAccept);
end;

procedure TNetHttpTransportTests.Execute_Redirect_IsNotFollowedAndIsNotSuccess;
var
  Response: THttpResponse;
begin
  Response := Call('/redirect', nil, '', 'access-1');
  Assert.AreEqual(302, Response.Status);
  Assert.IsFalse(Response.IsSuccess);
  Assert.AreEqual(1, FRequests);
end;

procedure TNetHttpTransportTests.Execute_NobodyListening_IsANetworkFailure;
var
  Request: THttpRequest;
  Transport: IHttpTransport;
  Kind: TFailureKind;
begin
  Transport := TNetHttpTransport.Create;
  Request := Default(THttpRequest);
  Request.Method := 'GET';
  Request.Url := 'http://127.0.0.1:1/';
  Kind := fkNone;
  try
    Transport.Execute(Request);
  except
    on E: EApiFailure do
      Kind := E.Failure.Kind;
  end;
  Assert.IsTrue(Kind = fkNetwork);
end;

procedure TNetHttpTransportTests.Execute_AnswerAboveTheSizeLimit_IsANetworkFailure(
  const Path: string);
begin
  Assert.IsTrue(FailureOf(Path) = fkNetwork);
end;

procedure TNetHttpTransportTests.Execute_AnswerSlowerThanTheDeadline_IsANetworkFailure;
var
  Watch: TStopwatch;
begin
  Watch := TStopwatch.StartNew;
  Assert.IsTrue(FailureOf('/drip', TNetHttpTransport.Create(1024, 1000)) = fkNetwork);
  Assert.IsTrue(Watch.ElapsedMilliseconds < 5000, Watch.ElapsedMilliseconds.ToString);
end;

procedure TNetHttpTransportTests.Shutdown_CancelsTheCallInFlight;
var
  Transport: IHttpTransport;
  Running: ITask;
  Kind: TFailureKind;
  Watch: TStopwatch;
begin
  Transport := TNetHttpTransport.Create;
  Kind := fkNone;
  Running := TTask.Run(
    procedure
    begin
      Kind := FailureOf('/hang', Transport);
    end);
  Sleep(500);
  Watch := TStopwatch.StartNew;
  Transport.Shutdown;
  Running.Wait;
  Assert.IsTrue(Watch.ElapsedMilliseconds < 2000, Watch.ElapsedMilliseconds.ToString);
  Assert.IsTrue(Kind = fkNetwork);
end;

procedure TNetHttpTransportTests.Execute_AfterShutdown_SendsNothing;
var
  Transport: IHttpTransport;
begin
  Transport := TNetHttpTransport.Create;
  Transport.Shutdown;
  Assert.IsTrue(FailureOf('/echo', Transport) = fkNetwork);
  Assert.AreEqual(0, FRequests);
end;

procedure TNetHttpTransportTests.Execute_SlowerThanTheDeadlineBeforeTheBody_IsANetworkFailure(
  const Path: string);
var
  Watch: TStopwatch;
begin
  Watch := TStopwatch.StartNew;
  Assert.IsTrue(FailureOf(Path, TNetHttpTransport.Create(1024, 1000)) = fkNetwork);
  Assert.IsTrue(Watch.ElapsedMilliseconds < 4000, Watch.ElapsedMilliseconds.ToString);
end;

procedure TNetHttpTransportTests.Execute_NetworkFailure_KeepsTheExceptionAsADiagnostic;
var
  Request: THttpRequest;
  Transport: IHttpTransport;
  Diagnostic: string;
begin
  Transport := TNetHttpTransport.Create;
  Request := Default(THttpRequest);
  Request.Method := 'GET';
  Request.Url := 'http://127.0.0.1:1/';
  Request.BearerToken := 'access-secret';
  Diagnostic := '';
  try
    Transport.Execute(Request);
  except
    on E: EApiFailure do
      Diagnostic := E.Failure.Diagnostic;
  end;
  Assert.StartsWith('ENet', Diagnostic);
  Assert.DoesNotContain(Diagnostic, 'access-secret');
end;

procedure TNetHttpTransportTests.Shutdown_CancelBeforeTheCallIsSent_IsNotLost;
var
  Transport: TGatedTransport;
  Reference: IHttpTransport;
  Closing: ITask;
  Watch: TStopwatch;
begin
  Transport := TGatedTransport.Create;
  Reference := Transport;
  Transport.Gate :=
    procedure
    begin
      Closing := StartShutdown(Transport);
      // Long enough for the first cancel to happen before the request is sent.
      Sleep(200);
    end;
  Watch := TStopwatch.StartNew;
  try
    Assert.IsTrue(FailureOf('/hang', Reference) = fkNetwork);
    Assert.IsTrue(Watch.ElapsedMilliseconds < 3000, Watch.ElapsedMilliseconds.ToString);
  finally
    Closing.Wait;
    // The gate refers back to the transport, through the task that closes it.
    Transport.Gate := nil;
  end;
end;

procedure TNetHttpTransportTests.Shutdown_AfterTheCallsEnded_ReturnsAtOnce;
var
  Transport: IHttpTransport;
  Watch: TStopwatch;
begin
  Transport := TNetHttpTransport.Create(1024, 1000);
  Call('/echo', Transport);
  FailureOf('/drip', Transport);
  Watch := TStopwatch.StartNew;
  Transport.Shutdown;
  Assert.IsTrue(Watch.ElapsedMilliseconds < 500, Watch.ElapsedMilliseconds.ToString);
end;

{ TLanNtlmTests }

procedure TLanNtlmTests.AcceptAuthorization(Context: TIdContext; const AuthType, AuthData: string;
  var UserName, Password: string; var Handled: Boolean);
begin
  Handled := True;
end;

procedure TLanNtlmTests.Challenge(Context: TIdContext; Request: TIdHTTPRequestInfo;
  Response: TIdHTTPResponseInfo);
begin
  if Request.RawHeaders.Values['Authorization'] <> '' then
    TInterlocked.Increment(FChallengeAnswers);
  Response.ResponseNo := 401;
  Response.CustomHeaders.AddValue('WWW-Authenticate', 'NTLM');
end;

procedure TLanNtlmTests.Execute_NtlmChallenge_NeverSendsTheWindowsCredentials;
var
  Request: THttpRequest;
  Transport: IHttpTransport;
  Address: string;
begin
  TIdStack.IncUsage;
  try
    Address := GStack.LocalAddress;
  finally
    TIdStack.DecUsage;
  end;
  Assert.IsFalse((Address = '') or Address.StartsWith('127.'), 'No LAN address on this machine.');
  FChallengeAnswers := 0;
  FServer := TIdHTTPServer.Create(nil);
  try
    FServer.OnCommandOther := Challenge;
    FServer.OnParseAuthentication := AcceptAuthorization;
    Request := Default(THttpRequest);
    Request.Method := 'POST';
    Request.Url := Format('http://%s:%d/ntlm', [Address, StartServer(FServer, Address)]);
    Transport := TNetHttpTransport.Create;
    Assert.AreEqual(401, Transport.Execute(Request).Status);
    Assert.AreEqual(0, FChallengeAnswers);
  finally
    FServer.Free;
  end;
end;

procedure TSkippedLanNtlmTests.Execute_NtlmChallenge_NeverSendsTheWindowsCredentials;
begin
  Assert.Fail('Never runs: the test is ignored.');
end;

initialization
  TDUnitX.RegisterTestFixture(TNetHttpTransportTests);
  if GetEnvironmentVariable(LanOptInVariable) = '1' then
    TDUnitX.RegisterTestFixture(TLanNtlmTests)
  else
    TDUnitX.RegisterTestFixture(TSkippedLanNtlmTests);

end.
