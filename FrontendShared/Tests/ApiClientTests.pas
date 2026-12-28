unit ApiClientTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Models.ApiFailure, Services.Http, Services.Session,
  Services.Api, Fakes;

type
  [TestFixture]
  TApiClientTests = class
  private
    FTransport: TFakeTransport;
    FStore: ISessionStore;
    FApi: IApiClient;
    FRefreshStatus: Integer;
    FListStatus: Integer;
    FExpired: Integer;
    procedure UseStandardServer;
    function FailureOf: TApiFailure;
    procedure StartOtherSession;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Execute_InSession_SendsBearerToTheVersionedUrl;
    [Test]
    [TestCase('login', '/auth/login')]
    [TestCase('refresh', '/auth/refresh')]
    [TestCase('logout', '/auth/logout')]
    procedure Execute_AuthPathWith401_SendsNoTokenAndNeverRefreshes(const Path: string);
    [Test]
    procedure Execute_WithoutSession_SendsNothing;
    [Test]
    procedure Execute_401_RefreshesAndRepeatsOnce;
    [Test]
    procedure Execute_Parallel401s_ShareOneRefresh;
    [Test]
    procedure Execute_401WithNewerTokenAlready_RepeatsWithoutRefresh;
    [Test]
    [TestCase('unauthorized', '401')]
    [TestCase('bad request', '400')]
    procedure Execute_RefreshRefused_EndsTheSession(Status: Integer);
    [Test]
    procedure Execute_RefreshFails500_KeepsTheSessionAndFailsWithIt;
    [Test]
    procedure Execute_RefreshNetworkError_KeepsTheSessionAndRefreshesNextTime;
    [Test]
    procedure Execute_Second401_EndsTheSessionWithoutAnotherRefresh;
    [Test]
    [TestCase('success', '200')]
    [TestCase('unauthorized', '401')]
    [TestCase('server error', '500')]
    procedure Execute_AnswerAfterAnotherLogin_IsIgnored(Status: Integer);
    [Test]
    procedure Execute_AnswerAfterSignOut_IsIgnored;
    [Test]
    [TestCase('success', '200')]
    [TestCase('refused', '401')]
    [TestCase('server error', '500')]
    procedure Execute_LateRefreshOfAnEndedSession_TouchesNothing(Status: Integer);
    [Test]
    procedure Execute_OtherError_IsRaisedWithoutRefresh;
    [Test]
    procedure Execute_401_RefreshesAndRepeatsOnTheServerOfTheSession;
    [Test]
    procedure Execute_SessionEndedRightAfterTheRefresh_IsNotRepeated;
    [Test]
    procedure Execute_NewSessionWhileARefreshPends_StartsItsOwn;
    [Test]
    procedure Execute_UnexpectedErrorInTheRefresh_ReachesEveryWaiter;
    [Test]
    procedure Execute_RefreshAnswerWithoutToken_IsRefused;
  end;

implementation

uses
  System.Classes, System.SyncObjs, System.Threading;

type
  /// <summary> The session ends between the renewal and the repeat of the request. </summary>
  TEndedOnRenewStore = class(TInterfacedObject, ISessionStore)
  private
    FInner: ISessionStore;
  public
    constructor Create;
    function Current: TSession;
    procedure Start(const ServerAddress, UserName, AccessToken, RefreshToken: string);
    function Renew(Id: Integer; const AccessToken: string): Boolean;
    function Finish(Id: Integer; Reason: TSessionEnd): Boolean;
    function IsCurrent(Id: Integer): Boolean;
    procedure OnEnded(const Listener: TProc<TSessionEnd>);
  end;

constructor TEndedOnRenewStore.Create;
begin
  inherited Create;
  FInner := TSessionStore.Create;
end;

function TEndedOnRenewStore.Current: TSession;
begin
  Result := FInner.Current;
end;

procedure TEndedOnRenewStore.Start(const ServerAddress, UserName, AccessToken, RefreshToken: string);
begin
  FInner.Start(ServerAddress, UserName, AccessToken, RefreshToken);
end;

function TEndedOnRenewStore.Renew(Id: Integer; const AccessToken: string): Boolean;
begin
  Result := FInner.Renew(Id, AccessToken);
  FInner.Finish(Id, seSignedOut);
end;

function TEndedOnRenewStore.Finish(Id: Integer; Reason: TSessionEnd): Boolean;
begin
  Result := FInner.Finish(Id, Reason);
end;

function TEndedOnRenewStore.IsCurrent(Id: Integer): Boolean;
begin
  Result := FInner.IsCurrent(Id);
end;

procedure TEndedOnRenewStore.OnEnded(const Listener: TProc<TSessionEnd>);
begin
  FInner.OnEnded(Listener);
end;

const
  RefreshBody = '{"token":"access-2"}';

procedure TApiClientTests.Setup;
var
  Transport: TFakeTransport;
begin
  Transport := TFakeTransport.Create;
  FTransport := Transport;
  FStore := TSessionStore.Create;
  FApi := TApiClient.Create(Transport, FStore);
  FExpired := 0;
  FStore.OnEnded(
    procedure(Reason: TSessionEnd)
    begin
      if Reason = seExpired then
        Inc(FExpired);
    end);
  FStore.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  FRefreshStatus := 200;
  FListStatus := 200;
  UseStandardServer;
end;

// The list refuses the first token; the renewed one gets FListStatus.
procedure TApiClientTests.UseStandardServer;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/auth/refresh') then
        Exit(Respond(FRefreshStatus, RefreshBody));
      if Request.BearerToken = 'access-1' then
        Exit(Respond(401));
      Result := Respond(FListStatus, 'list');
    end;
end;

function TApiClientTests.FailureOf: TApiFailure;
begin
  Result := Default(TApiFailure);
  try
    FApi.Execute('GET', '/tasks', '');
  except
    on E: EApiFailure do
      Result := E.Failure;
  end;
end;

procedure TApiClientTests.StartOtherSession;
begin
  FStore.Finish(FStore.Current.Id, seSignedOut);
  FStore.Start('http://api.test:9000', 'user1', 'other-access', 'other-refresh');
end;

procedure TApiClientTests.Execute_InSession_SendsBearerToTheVersionedUrl;
begin
  FStore.Renew(FStore.Current.Id, 'access-2');
  Assert.AreEqual('list', FApi.Execute('GET', '/tasks', ''));
  Assert.AreEqual('access-2', FTransport.Last.BearerToken);
  Assert.AreEqual('http://api.test:9000/TaskManagerAPI/v1/tasks', FTransport.Last.Url);
end;

procedure TApiClientTests.Execute_AuthPathWith401_SendsNoTokenAndNeverRefreshes(const Path: string);
var
  Status: Integer;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Respond(401);
    end;
  Status := 0;
  try
    FApi.ExecutePublic('http://api.test:9000', 'POST', Path, '');
  except
    on E: EApiFailure do
      Status := E.Failure.Status;
  end;
  Assert.AreEqual(401, Status);
  Assert.AreEqual('', FTransport.Last.BearerToken);
  Assert.AreEqual(1, FTransport.Count(''));
  Assert.IsTrue(FStore.Current.IsOpen);
end;

procedure TApiClientTests.Execute_WithoutSession_SendsNothing;
begin
  FStore.Finish(FStore.Current.Id, seSignedOut);
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.AreEqual(0, FTransport.Count(''));
end;

procedure TApiClientTests.Execute_401_RefreshesAndRepeatsOnce;
begin
  Assert.AreEqual('list', FApi.Execute('GET', '/tasks', ''));
  Assert.AreEqual(2, FTransport.Count('/tasks'));
  Assert.AreEqual(1, FTransport.Count('/auth/refresh'));
  Assert.AreEqual('access-2', FStore.Current.AccessToken);
end;

procedure TApiClientTests.Execute_Parallel401s_ShareOneRefresh;
const
  Callers = 4;
var
  Refused: TCountdownEvent;
  Tasks: TArray<ITask>;
  Index, Succeeded: Integer;
begin
  Succeeded := 0;
  Refused := TCountdownEvent.Create(Callers);
  try
    FTransport.Handler :=
      function(Request: THttpRequest): THttpResponse
      begin
        if Request.Url.EndsWith('/auth/refresh') then
        begin
          TThread.Sleep(200);
          Exit(Respond(200, RefreshBody));
        end;
        if Request.BearerToken <> 'access-1' then
          Exit(Respond(200, 'list'));
        // Every caller gets its 401 only after all of them have sent the old token.
        Refused.Signal;
        Refused.WaitFor(5000);
        Result := Respond(401);
      end;
    SetLength(Tasks, Callers);
    for Index := 0 to High(Tasks) do
      Tasks[Index] := TTask.Run(
        procedure
        begin
          if FApi.Execute('GET', '/tasks', '') = 'list' then
            TInterlocked.Increment(Succeeded);
        end);
    TTask.WaitForAll(Tasks);
  finally
    Refused.Free;
  end;
  Assert.AreEqual(Callers, Succeeded);
  Assert.AreEqual(1, FTransport.Count('/auth/refresh'));
  Assert.AreEqual(Callers * 2, FTransport.Count('/tasks'));
end;

procedure TApiClientTests.Execute_401WithNewerTokenAlready_RepeatsWithoutRefresh;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.BearerToken = 'access-1' then
      begin
        FStore.Renew(FStore.Current.Id, 'access-2');
        Exit(Respond(401));
      end;
      Result := Respond(200, 'list');
    end;
  Assert.AreEqual('list', FApi.Execute('GET', '/tasks', ''));
  Assert.AreEqual(0, FTransport.Count('/auth/refresh'));
end;

procedure TApiClientTests.Execute_RefreshRefused_EndsTheSession(Status: Integer);
begin
  FRefreshStatus := Status;
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.IsFalse(FStore.Current.IsOpen);
  Assert.AreEqual(1, FExpired);
  Assert.AreEqual(1, FTransport.Count('/tasks'));
end;

procedure TApiClientTests.Execute_RefreshFails500_KeepsTheSessionAndFailsWithIt;
begin
  FRefreshStatus := 500;
  Assert.AreEqual(500, FailureOf.Status);
  Assert.AreEqual('access-1', FStore.Current.AccessToken);
  Assert.AreEqual('refresh-1', FStore.Current.RefreshToken);
end;

procedure TApiClientTests.Execute_RefreshNetworkError_KeepsTheSessionAndRefreshesNextTime;
var
  Offline: Boolean;
begin
  Offline := True;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/auth/refresh') then
      begin
        if Offline then
          raise EApiFailure.Create(TApiFailure.Network);
        Exit(Respond(200, RefreshBody));
      end;
      if Request.BearerToken = 'access-1' then
        Exit(Respond(401));
      Result := Respond(200, 'list');
    end;
  Assert.IsTrue(FailureOf.Kind = fkNetwork);
  Assert.IsTrue(FStore.Current.IsOpen);
  Offline := False;
  Assert.AreEqual('list', FApi.Execute('GET', '/tasks', ''));
  Assert.AreEqual(2, FTransport.Count('/auth/refresh'));
end;

procedure TApiClientTests.Execute_Second401_EndsTheSessionWithoutAnotherRefresh;
begin
  FListStatus := 401;
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.AreEqual(1, FTransport.Count('/auth/refresh'));
  Assert.AreEqual(1, FExpired);
  Assert.IsFalse(FStore.Current.IsOpen);
end;

procedure TApiClientTests.Execute_AnswerAfterAnotherLogin_IsIgnored(Status: Integer);
var
  Answer: Integer;
begin
  Answer := Status;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      StartOtherSession;
      Result := Respond(Answer, 'list');
    end;
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.AreEqual(1, FTransport.Count(''));
  Assert.AreEqual('other-access', FStore.Current.AccessToken);
  Assert.AreEqual(0, FExpired);
end;

procedure TApiClientTests.Execute_AnswerAfterSignOut_IsIgnored;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      FStore.Finish(FStore.Current.Id, seSignedOut);
      raise EApiFailure.Create(TApiFailure.Network);
    end;
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.AreEqual(0, FExpired);
end;

procedure TApiClientTests.Execute_LateRefreshOfAnEndedSession_TouchesNothing(Status: Integer);
var
  Answer: Integer;
begin
  Answer := Status;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if not Request.Url.EndsWith('/auth/refresh') then
        Exit(Respond(401));
      StartOtherSession;
      Result := Respond(Answer, RefreshBody);
    end;
  Assert.IsTrue(FailureOf.Kind = fkSessionEnded);
  Assert.AreEqual(1, FTransport.Count('/tasks'), 'never repeated with the token of the next user');
  Assert.AreEqual('other-access', FStore.Current.AccessToken);
  Assert.AreEqual(0, FExpired);
end;

procedure TApiClientTests.Execute_OtherError_IsRaisedWithoutRefresh;
begin
  FStore.Renew(FStore.Current.Id, 'access-2');
  FListStatus := 409;
  Assert.AreEqual(409, FailureOf.Status);
  Assert.AreEqual(0, FTransport.Count('/auth/refresh'));
end;

procedure TApiClientTests.Execute_401_RefreshesAndRepeatsOnTheServerOfTheSession;
begin
  FStore.Finish(FStore.Current.Id, seSignedOut);
  FStore.Start('http://issuer.test:9000', 'admin', 'access-1', 'refresh-1');
  FApi.Execute('GET', '/tasks', '');
  Assert.AreEqual(1, FTransport.Count('http://issuer.test:9000/TaskManagerAPI/v1/auth/refresh'));
  Assert.AreEqual('http://issuer.test:9000/TaskManagerAPI/v1/tasks', FTransport.Last.Url);
end;

procedure TApiClientTests.Execute_SessionEndedRightAfterTheRefresh_IsNotRepeated;
var
  Store: ISessionStore;
  Transport: TFakeTransport;
  Api: IApiClient;
begin
  Store := TEndedOnRenewStore.Create;
  Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  Transport := TFakeTransport.Create;
  Api := TApiClient.Create(Transport, Store);
  Transport.Handler := FTransport.Handler;
  Assert.WillRaise(
    procedure
    begin
      Api.Execute('GET', '/tasks', '');
    end, EApiFailure);
  Assert.AreEqual(1, Transport.Count('/tasks'));
end;

procedure TApiClientTests.Execute_NewSessionWhileARefreshPends_StartsItsOwn;
var
  Joined: Boolean;
begin
  Joined := False;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    var
      Second: ITask;
    begin
      if Request.Url.EndsWith('/auth/refresh') and Request.Body.Contains('refresh-1') then
      begin
        StartOtherSession;
        Second := TTask.Run(
          procedure
          begin
            FApi.Execute('GET', '/tasks', '');
          end);
        Joined := not Second.Wait(3000);
        Exit(Respond(200, RefreshBody));
      end;
      if Request.Url.EndsWith('/auth/refresh') then
        Exit(Respond(200, '{"token":"other-access-2"}'));
      if (Request.BearerToken = 'access-1') or (Request.BearerToken = 'other-access') then
        Exit(Respond(401));
      Result := Respond(200, 'list');
    end;
  FailureOf;
  Assert.IsFalse(Joined);
  Assert.AreEqual(2, FTransport.Count('/auth/refresh'));
  Assert.AreEqual('other-access-2', FStore.Current.AccessToken);
end;

procedure TApiClientTests.Execute_UnexpectedErrorInTheRefresh_ReachesEveryWaiter;
var
  Tasks: array[0..2] of ITask;
  Index, Unexpected: Integer;
begin
  Unexpected := 0;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/auth/refresh') then
      begin
        TThread.Sleep(200);
        raise EInvalidOpException.Create('broken');
      end;
      Result := Respond(401);
    end;
  for Index := 0 to High(Tasks) do
    Tasks[Index] := TTask.Run(
      procedure
      begin
        if FailureOf.Kind = fkUnexpected then
          TInterlocked.Increment(Unexpected);
      end);
  Assert.IsTrue(TTask.WaitForAll(Tasks, 5000));
  Assert.AreEqual(Length(Tasks), Unexpected);
end;

procedure TApiClientTests.Execute_RefreshAnswerWithoutToken_IsRefused;
begin
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if Request.Url.EndsWith('/auth/refresh') then
        Exit(Respond(200, '{"token":""}'));
      Result := Respond(401);
    end;
  Assert.IsTrue(FailureOf.Kind = fkUnexpected);
  Assert.AreEqual('access-1', FStore.Current.AccessToken);
  Assert.AreEqual(1, FTransport.Count('/tasks'));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiClientTests);

end.
