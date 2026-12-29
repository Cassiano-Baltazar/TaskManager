unit Services.Api;

interface

uses
  System.SysUtils, System.SyncObjs, Models.ApiFailure, Services.Http, Services.Session;

type
  IApiClient = interface
    ['{9A2E6C14-7B50-4D83-9F27-3C5A1E8D4B06}']
    /// <summary> A call of the session, to its server. The body of a successful answer; any
    /// other outcome raises EApiFailure. </summary>
    function Execute(const Method, Path, Body: string): string;
    /// <summary> Like Execute, for a GET whose successful answer is a file. </summary>
    function Download(const Path: string): TBytes;
    /// <summary> A call of /auth: no token and no renewal, sent to the given server. </summary>
    function ExecutePublic(const ServerAddress, Method, Path, Body: string): string;
  end;

  /// <summary> One renewal of the access token, shared by every call that needs it. </summary>
  IPendingRefresh = interface
    ['{E7C31A05-4F92-4B6D-8D1C-5A0E9B2F7C38}']
    function SessionId: Integer;
    procedure Succeed(const Token: string);
    procedure Fail(const Failure: TApiFailure);
    procedure Release;
    function WaitForToken: string;
  end;

  /// <summary> The one place that adds the token and renews it (contract 2.5). </summary>
  TApiClient = class(TInterfacedObject, IApiClient)
  private
    FTransport: IHttpTransport;
    FStore: ISessionStore;
    FLock: TCriticalSection;
    FPending: IPendingRefresh;
    function SendWithRenewal(const Method, Path, Body, Accept: string): THttpResponse;
    function SendInSession(SessionId: Integer; const Request: THttpRequest): THttpResponse;
    procedure EnsureCurrent(SessionId: Integer);
    function RenewedToken(const Used: TSession): string;
    function JoinRefresh(const Used: TSession; out Pending: IPendingRefresh;
      out Latest: TSession): Boolean;
    procedure PerformRefresh(const Pending: IPendingRefresh; const Session: TSession);
    function RequestNewToken(const Session: TSession): string;
    procedure HandleRefreshFailure(SessionId: Integer; const Failure: TApiFailure);
    procedure ExpireSession(SessionId: Integer);
  public
    constructor Create(const Transport: IHttpTransport; const Store: ISessionStore);
    destructor Destroy; override;
    function Execute(const Method, Path, Body: string): string;
    function Download(const Path: string): TBytes;
    function ExecutePublic(const ServerAddress, Method, Path, Body: string): string;
  end;

implementation

uses
  System.JSON, Services.Json, Services.DebugLog;

const
  ApiBasePath = '/TaskManagerAPI/v1';
  RefreshPath = '/auth/refresh';
  // A report is a PDF, and its refusal is JSON.
  DownloadAccept = 'application/pdf, application/json';

type
  TPendingRefresh = class(TInterfacedObject, IPendingRefresh)
  private
    FSessionId: Integer;
    FDone: TEvent;
    FToken: string;
    FFailure: TApiFailure;
  public
    constructor Create(SessionId: Integer);
    destructor Destroy; override;
    function SessionId: Integer;
    procedure Succeed(const Token: string);
    procedure Fail(const Failure: TApiFailure);
    procedure Release;
    function WaitForToken: string;
  end;

{ TPendingRefresh }

constructor TPendingRefresh.Create(SessionId: Integer);
begin
  inherited Create;
  FSessionId := SessionId;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TPendingRefresh.Destroy;
begin
  FDone.Free;
  inherited;
end;

function TPendingRefresh.SessionId: Integer;
begin
  Result := FSessionId;
end;

procedure TPendingRefresh.Succeed(const Token: string);
begin
  FToken := Token;
end;

procedure TPendingRefresh.Fail(const Failure: TApiFailure);
begin
  FFailure := Failure;
end;

procedure TPendingRefresh.Release;
begin
  FDone.SetEvent;
end;

// The wait ends: the transport bounds every call by timeouts and, on Windows, by a deadline.
function TPendingRefresh.WaitForToken: string;
begin
  FDone.WaitFor(INFINITE);
  if FFailure.Kind <> fkNone then
    raise EApiFailure.Create(FFailure);
  Result := FToken;
end;

{ TApiClient }

constructor TApiClient.Create(const Transport: IHttpTransport; const Store: ISessionStore);
begin
  inherited Create;
  FTransport := Transport;
  FStore := Store;
  FLock := TCriticalSection.Create;
end;

destructor TApiClient.Destroy;
begin
  FLock.Free;
  inherited;
end;

function NewRequest(const ServerAddress, Method, Path, Body, Token: string): THttpRequest;
begin
  Result := Default(THttpRequest);
  Result.Method := Method;
  Result.Url := ServerAddress + ApiBasePath + Path;
  Result.Body := Body;
  Result.BearerToken := Token;
end;

procedure RequireSuccess(const Response: THttpResponse);
begin
  if not Response.IsSuccess then
    raise EApiFailure.Create(ParseHttpFailure(Response.Status, Response.Body));
end;

function SuccessBody(const Response: THttpResponse): string;
begin
  RequireSuccess(Response);
  Result := Response.Body;
end;

// No token and no renewal: the /auth endpoints never start one.
function TApiClient.ExecutePublic(const ServerAddress, Method, Path, Body: string): string;
begin
  Result := SuccessBody(FTransport.Execute(NewRequest(ServerAddress, Method, Path, Body, '')));
end;

function TApiClient.Execute(const Method, Path, Body: string): string;
begin
  Result := SuccessBody(SendWithRenewal(Method, Path, Body, ''));
end;

function TApiClient.Download(const Path: string): TBytes;
var
  Response: THttpResponse;
begin
  Response := SendWithRenewal('GET', Path, '', DownloadAccept);
  RequireSuccess(Response);
  Result := Response.Content;
end;

// The answer of the session, whatever its status, after at most one renewal of the token.
function TApiClient.SendWithRenewal(const Method, Path, Body, Accept: string): THttpResponse;
var
  Used: TSession;
  Request: THttpRequest;
begin
  Used := FStore.Current;
  EnsureCurrent(Used.Id);
  Request := NewRequest(Used.ServerAddress, Method, Path, Body, Used.AccessToken);
  Request.Accept := Accept;
  Result := SendInSession(Used.Id, Request);
  if Result.Status = HttpUnauthorized then
  begin
    Request.BearerToken := RenewedToken(Used);
    // The session can end while the renewal is awaited; then nothing is repeated.
    EnsureCurrent(Used.Id);
    Result := SendInSession(Used.Id, Request);
    // A second 401 ends the session; it never starts another renewal.
    if Result.Status = HttpUnauthorized then
      ExpireSession(Used.Id);
  end;
end;

function TApiClient.SendInSession(SessionId: Integer; const Request: THttpRequest): THttpResponse;
begin
  try
    Result := FTransport.Execute(Request);
  except
    on Exception do
    begin
      EnsureCurrent(SessionId);
      raise;
    end;
  end;
  EnsureCurrent(SessionId);
end;

procedure TApiClient.EnsureCurrent(SessionId: Integer);
begin
  if not FStore.IsCurrent(SessionId) then
    raise EApiFailure.Create(TApiFailure.SessionEnded);
end;

procedure TApiClient.ExpireSession(SessionId: Integer);
begin
  FStore.Finish(SessionId, seExpired);
  raise EApiFailure.Create(TApiFailure.SessionEnded);
end;

function TApiClient.RenewedToken(const Used: TSession): string;
var
  Pending: IPendingRefresh;
  Latest: TSession;
begin
  if JoinRefresh(Used, Pending, Latest) then
    PerformRefresh(Pending, Latest);
  if Pending = nil then
    Exit(Latest.AccessToken);
  Result := Pending.WaitForToken;
end;

// True when the caller has to perform the renewal it joined. No renewal is joined when the
// session already has a newer token than the one that was refused.
function TApiClient.JoinRefresh(const Used: TSession; out Pending: IPendingRefresh;
  out Latest: TSession): Boolean;
begin
  Result := False;
  FLock.Enter;
  try
    Latest := FStore.Current;
    EnsureCurrent(Used.Id);
    if Latest.AccessToken <> Used.AccessToken then
      Exit;
    Result := (FPending = nil) or (FPending.SessionId <> Used.Id);
    if Result then
      FPending := TPendingRefresh.Create(Used.Id);
    Pending := FPending;
  finally
    FLock.Leave;
  end;
end;

procedure TApiClient.PerformRefresh(const Pending: IPendingRefresh; const Session: TSession);
begin
  try
    try
      Pending.Succeed(RequestNewToken(Session));
    except
      on E: EApiFailure do
        Pending.Fail(E.Failure);
      on E: Exception do
        Pending.Fail(UnexpectedFailure(E));
    end;
  finally
    FLock.Enter;
    try
      if FPending = Pending then
        FPending := nil;
    finally
      FLock.Leave;
    end;
    Pending.Release;
  end;
end;

function TApiClient.RequestNewToken(const Session: TSession): string;
var
  Answer: TJSONObject;
begin
  try
    Answer := ParseJsonObject(ExecutePublic(Session.ServerAddress, 'POST', RefreshPath,
      JsonBody(['refreshToken', Session.RefreshToken])));
  except
    on E: EApiFailure do
    begin
      HandleRefreshFailure(Session.Id, E.Failure);
      raise;
    end;
  end;
  try
    Result := JsonText(Answer, 'token');
  finally
    Answer.Free;
  end;
  if Result = '' then
    raise EApiFailure.Create(TApiFailure.Unexpected);
  if not FStore.Renew(Session.Id, Result) then
    raise EApiFailure.Create(TApiFailure.SessionEnded);
end;

// Only a refused renewal ends the session; any other failure keeps it for the next action.
procedure TApiClient.HandleRefreshFailure(SessionId: Integer; const Failure: TApiFailure);
begin
  EnsureCurrent(SessionId);
  if (Failure.Status = HttpUnauthorized) or (Failure.Status = HttpBadRequest) then
    ExpireSession(SessionId);
end;

end.
