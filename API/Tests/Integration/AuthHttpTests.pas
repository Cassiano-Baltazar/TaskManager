unit AuthHttpTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Integration')]
  TAuthHttpTests = class
  public
    [Test]
    procedure Login_ValidUser_ReturnsBothTokensAndTheUser;
    [Test]
    procedure Login_WrongPassword_Returns401WithChallenge;
    [Test]
    procedure RefreshAndLogout_SessionLifeCycle;
    [Test]
    procedure Login_MissingFields_ReportsBoth;
    [Test]
    [TestCase('NotJson', '{oops|application/json', '|')]
    [TestCase('Array', '[1]|application/json', '|')]
    [TestCase('Null', 'null|application/json', '|')]
    [TestCase('TextContent', '{}|text/plain', '|')]
    procedure Login_BadBody_Returns400(const ABody, AContentType: string);
    [Test]
    procedure Protected_WithoutToken_Returns401WithChallenge;
    [Test]
    procedure Protected_TokenInQueryString_Returns401;
    [Test]
    procedure Protected_TamperedToken_Returns401;
    [Test]
    procedure Protected_ValidToken_Returns200;
    [Test]
    procedure Preflight_ListedOrigin_Returns204WithCorsHeaders;
    [Test]
    procedure ErrorAnswer_ListedOrigin_HasCorsHeaders;
    [Test]
    procedure Body_TooLarge_Returns413InContractFormat;
    [Test]
    procedure Login_ManyAtOnce_AllSucceed;
    [Test]
    procedure RequestLog_KeepsThePathEncodedAndHasNoSecrets;
    [Test]
    procedure RequestLine_WithControlCharacters_Returns400AndIsNotLogged;
    [Test]
    procedure Url_InvalidUtf8_Returns400NamingTheUrl;
    [Test]
    procedure Body_InvalidUtf8_Returns400NamingTheBody;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.Net.URLClient, System.Generics.Collections,
  ApiClient, IntegrationContext, TestServer, TestEnvironment;

const
  // More than the 32 connections WebBroker would take by default.
  PARALLEL_LOGINS = 40;
  OVERSIZE = 2 * 1024 * 1024;

function RefreshBody(const AToken: string): string;
begin
  Result := Format('{"refreshToken":"%s"}', [AToken]);
end;

function FromOrigin: TNetHeaders;
begin
  Result := [TNetHeader.Create('Origin', ALLOWED_ORIGIN)];
end;

procedure TAuthHttpTests.Login_ValidUser_ReturnsBothTokensAndTheUser;
var
  LLogin: TJSONObject;
begin
  LLogin := SignIn;
  try
    Assert.AreEqual<Integer>(43, Length(LLogin.GetValue<string>('refreshToken')));
    Assert.EndsWith('Z', LLogin.GetValue<string>('expiresAt'));
    Assert.EndsWith('Z', LLogin.GetValue<string>('sessionExpiresAt'));
    Assert.AreEqual(UserName, LLogin.GetValue<string>('user.userName'));
  finally
    LLogin.Free;
  end;
end;

procedure TAuthHttpTests.Login_WrongPassword_Returns401WithChallenge;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('POST', Url('/auth/login'), LoginBody(UserName, 'wrong'));

  Assert.AreEqual(401, LResponse.Status);
  Assert.AreEqual('Bearer', LResponse.Header('WWW-Authenticate'));
  Assert.AreEqual('Invalid username or password.', LResponse.Value('message'));
end;

procedure TAuthHttpTests.RefreshAndLogout_SessionLifeCycle;
var
  LLogin: TJSONObject;
  LToken: string;
begin
  LLogin := SignIn;
  try
    LToken := LLogin.GetValue<string>('refreshToken');
  finally
    LLogin.Free;
  end;

  Assert.AreEqual(200, Send('POST', Url('/auth/refresh'), RefreshBody(LToken)).Status);
  Assert.AreEqual(204, Send('POST', Url('/auth/logout'), RefreshBody(LToken)).Status);
  Assert.AreEqual(401, Send('POST', Url('/auth/refresh'), RefreshBody(LToken)).Status);
  Assert.AreEqual(204, Send('POST', Url('/auth/logout'), RefreshBody(LToken)).Status);
end;

procedure TAuthHttpTests.Login_MissingFields_ReportsBoth;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('POST', Url('/auth/login'), '{}');

  Assert.AreEqual(400, LResponse.Status);
  Assert.AreEqual('userName', LResponse.Value('errors[0].field'));
  Assert.AreEqual('password', LResponse.Value('errors[1].field'));
end;

procedure TAuthHttpTests.Login_BadBody_Returns400(const ABody, AContentType: string);
var
  LResponse: TApiResponse;
begin
  LResponse := Send('POST', Url('/auth/login'), ABody, '', nil, AContentType);

  Assert.AreEqual(400, LResponse.Status);
  Assert.AreEqual('Request body must be a valid JSON object.', LResponse.Value('message'));
end;

procedure TAuthHttpTests.Protected_WithoutToken_Returns401WithChallenge;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('GET', Url('/tasks'));

  Assert.AreEqual(401, LResponse.Status);
  Assert.AreEqual('Bearer', LResponse.Header('WWW-Authenticate'));
  Assert.AreEqual('Authentication required. Please sign in.', LResponse.Value('message'));
end;

procedure TAuthHttpTests.Protected_TokenInQueryString_Returns401;
begin
  Assert.AreEqual(401, Send('GET', Url('/tasks?token=' + AccessToken)).Status);
end;

procedure TAuthHttpTests.Protected_TamperedToken_Returns401;
var
  LToken: string;
begin
  LToken := AccessToken;
  if LToken.EndsWith('A') then
    LToken := Copy(LToken, 1, Length(LToken) - 2) + 'BB'
  else
    LToken := Copy(LToken, 1, Length(LToken) - 2) + 'AA';

  Assert.AreEqual(401, Send('GET', Url('/tasks'), '', LToken).Status);
end;

procedure TAuthHttpTests.Protected_ValidToken_Returns200;
begin
  Assert.AreEqual(200, Send('GET', Url('/tasks'), '', AccessToken).Status);
end;

procedure TAuthHttpTests.Preflight_ListedOrigin_Returns204WithCorsHeaders;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('OPTIONS', Url('/tasks/1/status'), '', '', FromOrigin);

  Assert.AreEqual(204, LResponse.Status);
  Assert.AreEqual(ALLOWED_ORIGIN, LResponse.Header('Access-Control-Allow-Origin'));
  Assert.Contains(LResponse.Header('Access-Control-Allow-Methods'), 'PATCH');
  Assert.AreEqual('Authorization, Content-Type', LResponse.Header('Access-Control-Allow-Headers'));
  Assert.AreEqual('Origin', LResponse.Header('Vary'));
end;

procedure TAuthHttpTests.ErrorAnswer_ListedOrigin_HasCorsHeaders;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('GET', Url('/tasks'), '', '', FromOrigin);

  Assert.AreEqual(401, LResponse.Status);
  Assert.AreEqual(ALLOWED_ORIGIN, LResponse.Header('Access-Control-Allow-Origin'));
end;

procedure TAuthHttpTests.Body_TooLarge_Returns413InContractFormat;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('POST', Url('/auth/login'), LoginBody(UserName, StringOfChar('a', OVERSIZE)), '', FromOrigin);

  Assert.AreEqual(413, LResponse.Status);
  Assert.AreEqual('Request body is too large.', LResponse.Value('message'));
  Assert.AreEqual('false', LResponse.Value('success'));
  Assert.AreEqual(ALLOWED_ORIGIN, LResponse.Header('Access-Control-Allow-Origin'));
end;

// The statuses of PARALLEL_LOGINS logins sent at the same time.
function LoginBurst: TArray<Integer>;
var
  LThreads: TObjectList<TThread>;
  LStatuses: TArray<Integer>;
  I: Integer;

  function LoginThread(AIndex: Integer): TThread;
  var
    LUrl, LBody: string;
  begin
    LUrl := Url('/auth/login');
    LBody := LoginBody(UserName, TEST_PASSWORD);
    Result := TThread.CreateAnonymousThread(
      procedure
      begin
        LStatuses[AIndex] := Send('POST', LUrl, LBody).Status;
      end);
    Result.FreeOnTerminate := False;
  end;

begin
  SetLength(LStatuses, PARALLEL_LOGINS);
  LThreads := TObjectList<TThread>.Create;
  try
    for I := 0 to PARALLEL_LOGINS - 1 do
      LThreads.Add(LoginThread(I));
    for I := 0 to PARALLEL_LOGINS - 1 do
      LThreads[I].Start;
    for I := 0 to PARALLEL_LOGINS - 1 do
      LThreads[I].WaitFor;
  finally
    LThreads.Free;
  end;
  Result := LStatuses;
end;

procedure TAuthHttpTests.Login_ManyAtOnce_AllSucceed;
var
  LStatuses: TArray<Integer>;
  I, LSucceeded: Integer;
  LFailures: string;
begin
  // Opening database connections is slow on a cold server, which is not what this test is about.
  LoginBurst;
  LStatuses := LoginBurst;

  LSucceeded := 0;
  LFailures := '';
  for I := 0 to PARALLEL_LOGINS - 1 do
    if LStatuses[I] = 200 then
      Inc(LSucceeded)
    else
      LFailures := LFailures + ' ' + LStatuses[I].ToString;
  Assert.AreEqual(PARALLEL_LOGINS, LSucceeded, 'statuses of the others (0 = no answer):' + LFailures);
end;

function ReadShared(const AFileName: string): string;
var
  LStream: TFileStream;
  LReader: TStreamReader;
begin
  LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    LReader := TStreamReader.Create(LStream, TEncoding.UTF8);
    try
      Result := LReader.ReadToEnd;
    finally
      LReader.Free;
    end;
  finally
    LStream.Free;
  end;
end;

function ReadAccessLog: string;
var
  LFileName: string;
begin
  Result := '';
  if TDirectory.Exists(Server.LogDirectory) then
    for LFileName in TDirectory.GetFiles(Server.LogDirectory, '*.log') do
      if not ExtractFileName(LFileName).StartsWith('error_') then
        Result := Result + ReadShared(LFileName);
end;

procedure TAuthHttpTests.RequestLog_KeepsThePathEncodedAndHasNoSecrets;
var
  LMarker, LLog, LToken: string;
  I: Integer;
begin
  LMarker := NewMarker;
  LToken := AccessToken;
  Send('GET', Url('/' + LMarker + '%0A%0Dforged%22line'), '', LToken);

  // The logger writes from its own thread.
  for I := 1 to 100 do
  begin
    LLog := ReadAccessLog;
    if LLog.Contains(LMarker) then
      Break;
    Sleep(100);
  end;

  Assert.Contains(LLog, LMarker + '%0A%0Dforged%22line');
  Assert.IsFalse(LLog.Contains(TEST_PASSWORD), 'password in the log');
  Assert.IsFalse(LLog.Contains(LToken), 'token in the log');
end;

function RequestBytes(const ARequestLine: string; const AHeaders: string = ''; const ABody: TBytes = nil): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes(ARequestLine + #13#10'Host: localhost'#13#10'Connection: close'#13#10 + AHeaders +
    #13#10) + ABody;
end;

procedure TAuthHttpTests.RequestLine_WithControlCharacters_Returns400AndIsNotLogged;

  procedure Check(const ARequestLine: string);
  var
    LResponse: TApiResponse;
  begin
    LResponse := SendBytes(Server.Port, RequestBytes(ARequestLine));
    Assert.AreEqual(400, LResponse.Status, LResponse.Body);
    Assert.AreEqual('Request URL is not valid.', LResponse.Value('message'));
    Assert.Contains(LResponse.Body, '"errors":[]');
  end;

var
  LMarker, LLog: string;
  I: Integer;
begin
  LMarker := NewMarker;
  Check('GET /TaskManagerAPI/v1/health'#13 + LMarker + ' HTTP/1.1');
  Check('GET /TaskManagerAPI/v1/health'#27 + LMarker + ' HTTP/1.1');
  Check('GE'#27'T /TaskManagerAPI/v1/' + LMarker + ' HTTP/1.1');

  // A later request shows that the logger has written what came before it.
  Send('GET', Url('/' + LMarker + '-after'));
  for I := 1 to 100 do
  begin
    LLog := ReadAccessLog;
    if LLog.Contains(LMarker + '-after') then
      Break;
    Sleep(100);
  end;
  Assert.Contains(LLog, LMarker + '-after');
  Assert.IsFalse(LLog.Contains(#27), 'ESC in the log');
  Assert.IsFalse(LLog.Contains(#13 + LMarker), 'CR in the log');
end;

procedure TAuthHttpTests.Url_InvalidUtf8_Returns400NamingTheUrl;

  procedure Check(const APath: string);
  var
    LResponse: TApiResponse;
  begin
    LResponse := SendBytes(Server.Port, RequestBytes('GET /TaskManagerAPI/v1' + APath + ' HTTP/1.1',
      'Authorization: Bearer ' + AccessToken + #13#10));
    Assert.AreEqual(400, LResponse.Status, APath + ' ' + LResponse.Body);
    Assert.AreEqual('Request URL is not valid.', LResponse.Value('message'), APath);
  end;

begin
  Check('/tasks?search=%FF');
  Check('/tasks/%FF');
end;

procedure TAuthHttpTests.Body_InvalidUtf8_Returns400NamingTheBody;
var
  LResponse: TApiResponse;
begin
  LResponse := SendBytes(Server.Port, RequestBytes('POST /TaskManagerAPI/v1/auth/login HTTP/1.1',
    'Content-Type: application/json'#13#10'Content-Length: 3'#13#10, [Ord('{'), $FF, Ord('}')]));

  Assert.AreEqual(400, LResponse.Status);
  Assert.AreEqual('Request body must be a valid JSON object.', LResponse.Value('message'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAuthHttpTests);

end.
