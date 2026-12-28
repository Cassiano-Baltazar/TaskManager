unit Services.Http.Net;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, System.Net.HttpClient,
  Services.Http;

type
  TNetHttpTransport = class(TInterfacedObject, IHttpTransport)
  private
    FMaxResponseBytes: Int64;
    FDeadlineMs: Integer;
    FInFlight: TList<IHTTPRequest>;
    FShutDown: Boolean;
    procedure Configure(Client: THTTPClient; const Request: THttpRequest);
    function Send(Client: THTTPClient; const Request: THttpRequest): THttpResponse;
    function Receive(Client: THTTPClient; const Message: IHTTPRequest): THttpResponse;
    function CancelInFlight: Boolean;
    procedure Register(const Message: IHTTPRequest);
    procedure Unregister(const Message: IHTTPRequest);
  protected
    /// <summary> Between the registration of a request and its sending; the tests step in. </summary>
    procedure BeforeSend; virtual;
  public
    constructor Create; overload;
    constructor Create(MaxResponseBytes: Int64; DeadlineMs: Integer); overload;
    destructor Destroy; override;
    function Execute(const Request: THttpRequest): THttpResponse;
    procedure Shutdown;
  end;

implementation

uses
  System.Diagnostics, System.Net.URLClient, System.NetConsts, Models.ApiFailure,
  Services.Http.Limits, Services.DebugLog;

const
  JsonContent = 'application/json';
  ConnectionTimeoutMs = 10000;
  TransferTimeoutMs = 20000;
  DefaultMaxResponseBytes = 2 * 1024 * 1024;
  DefaultDeadlineMs = 30000;
  ShutdownLimitMs = 2000;

constructor TNetHttpTransport.Create;
begin
  Create(DefaultMaxResponseBytes, DefaultDeadlineMs);
end;

constructor TNetHttpTransport.Create(MaxResponseBytes: Int64; DeadlineMs: Integer);
begin
  inherited Create;
  FMaxResponseBytes := MaxResponseBytes;
  FDeadlineMs := DeadlineMs;
  FInFlight := TList<IHTTPRequest>.Create;
end;

destructor TNetHttpTransport.Destroy;
begin
  FInFlight.Free;
  inherited;
end;

procedure TNetHttpTransport.BeforeSend;
begin
end;

// One client per call: calls run on several threads.
function TNetHttpTransport.Execute(const Request: THttpRequest): THttpResponse;
var
  Client: THTTPClient;
begin
  Client := THTTPClient.Create;
  try
    try
      Configure(Client, Request);
      Result := Send(Client, Request);
    except
      on E: ENetException do
        raise EApiFailure.Create(NetworkFailure(E));
{$IFDEF ANDROID}
      // A connection broken while the answer is read arrives as a Java exception.
      on E: EJNIException do
        raise EApiFailure.Create(NetworkFailure(E));
{$ENDIF}
    end;
  finally
    Client.Free;
  end;
end;

procedure TNetHttpTransport.Configure(Client: THTTPClient; const Request: THttpRequest);
begin
  Client.ConnectionTimeout := ConnectionTimeoutMs;
  Client.SendTimeout := TransferTimeoutMs;
  Client.ResponseTimeout := TransferTimeoutMs;
  // A redirect must never carry a token or a password to another address.
  Client.HandleRedirects := False;
  // A server must never get the Windows credentials of the user by asking for them.
  Client.UseDefaultCredentials := False;
  Client.AllowCookies := False;
  // Windows inflates while it receives, so the size limit counts what takes memory. The Android
  // client ignores this property, and nothing is inflated after the answer left the stream.
  Client.AutomaticDecompression := [THTTPCompressionMethod.Deflate, THTTPCompressionMethod.GZip];
  if Request.Accept <> '' then
    Client.Accept := Request.Accept
  else
    Client.Accept := JsonContent;
  if Request.Body <> '' then
    Client.ContentType := JsonContent;
  if Request.BearerToken <> '' then
    Client.CustomHeaders['Authorization'] := 'Bearer ' + Request.BearerToken;
end;

function TNetHttpTransport.Send(Client: THTTPClient;
  const Request: THttpRequest): THttpResponse;
var
  Message: IHTTPRequest;
  Content: TStringStream;
begin
  Content := TStringStream.Create(Request.Body, TEncoding.UTF8);
  try
    Message := Client.GetRequest(Request.Method, Request.Url);
    if Request.Body <> '' then
      Message.SourceStream := Content;
    Register(Message);
    try
      BeforeSend;
      Result := Receive(Client, Message);
    finally
      Unregister(Message);
    end;
  finally
    Content.Free;
  end;
end;

function TNetHttpTransport.Receive(Client: THTTPClient;
  const Message: IHTTPRequest): THttpResponse;
var
  Response: IHTTPResponse;
  Answer: TLimitedStream;
  Deadline: TCallDeadline;
begin
  Answer := TLimitedStream.Create(FMaxResponseBytes, FDeadlineMs);
  try
    Deadline := TCallDeadline.Create(
      procedure
      begin
        Message.Cancel;
      end, FDeadlineMs);
    try
      Response := Client.Execute(Message, Answer);
    finally
      Deadline.Free;
    end;
    if Message.IsCancelled then
      raise EApiFailure.Create(TApiFailure.Network);
    Result.Status := Response.StatusCode;
    // Not ContentAsString: on Android it inflates a compressed answer past the size limit.
    Result.Content := Answer.ReceivedBytes;
    // The response refers to the stream, so it goes first.
    Response := nil;
  finally
    Answer.Free;
  end;
end;

procedure TNetHttpTransport.Register(const Message: IHTTPRequest);
begin
  TMonitor.Enter(Self);
  try
    if FShutDown then
      raise EApiFailure.Create(TApiFailure.Network);
    FInFlight.Add(Message);
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TNetHttpTransport.Unregister(const Message: IHTTPRequest);
begin
  TMonitor.Enter(Self);
  try
    FInFlight.Remove(Message);
  finally
    TMonitor.Exit(Self);
  end;
end;

// The send forgets a cancel that came before it, so the cancel is repeated until the calls have
// left. Windows closes the request at once. The Android client only notes the cancel, so there a
// call still ends by its own timeouts.
procedure TNetHttpTransport.Shutdown;
var
  Watch: TStopwatch;
begin
  Watch := TStopwatch.StartNew;
  while CancelInFlight and (Watch.ElapsedMilliseconds < ShutdownLimitMs) do
    Sleep(CancelRetryMs);
end;

// The lock is released between attempts, for the calls to leave the list.
function TNetHttpTransport.CancelInFlight: Boolean;
var
  Message: IHTTPRequest;
begin
  TMonitor.Enter(Self);
  try
    FShutDown := True;
    for Message in FInFlight do
      Message.Cancel;
    Result := FInFlight.Count > 0;
  finally
    TMonitor.Exit(Self);
  end;
end;

end.
