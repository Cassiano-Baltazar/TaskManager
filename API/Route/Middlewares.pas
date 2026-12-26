unit Middlewares;

interface

uses
  Horse;

function CorsMiddleware(const AAllowedOrigins: TArray<string>): THorseCallback;
// horse-jwt also takes the token from a cookie or the query string; this keeps it to the header.
procedure RequireBearerHeader(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc);
function JwtMiddleware(const ASecret: string): THorseCallback;
function ErrorHandler: THorseCallback;
// Answers 400 to control characters or invalid UTF-8 in the request line. Must run before the logger.
procedure RequireValidUrl(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc);
// Answers 413 to a request that declares a larger body.
function BodyLimit(AMaxBytes: Int64): THorseCallback;
function JsonBodyParser: THorseCallback;
// Horse.Compression picks "deflate" whenever it is offered, and THTTPClient on Windows cannot read its zlib
// form, so a client that also takes gzip gets gzip. Must run before Compression.
function PreferGzip: THorseCallback;
// Method, path, status and time only: bodies and headers carry passwords and tokens.
procedure RegisterRequestLogger(const ADirectory: string);

implementation

uses
  System.SysUtils, System.StrUtils, Horse.JWT, Horse.HandleException, Horse.Jhonson, Horse.Logger,
  Horse.Logger.Provider.LogFile, CorsPolicy, UrlPolicy, HttpJson, ApiErrors, ErrorLog;

const
  // Plain text, the path last: the logger escapes nothing. The raw path stays percent-encoded and the address is
  // the one of the socket, so a caller can forge neither lines nor its IP.
  LOG_FORMAT = '${time_short} ${request_remote_ip} ${request_method} ${response_status} ${execution_time}ms ' +
    '${request_raw_path_info}';

procedure AddCorsHeaders(AReq: THorseRequest; ARes: THorseResponse; const AAllowedOrigins: TArray<string>);
var
  LOrigin: string;
begin
  ARes.AddHeader('Vary', 'Origin');
  LOrigin := AReq.Headers['Origin'];
  if not IsOriginAllowed(LOrigin, AAllowedOrigins) then
    Exit;

  ARes.AddHeader('Access-Control-Allow-Origin', LOrigin);
  ARes.AddHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  ARes.AddHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
  ARes.AddHeader('Access-Control-Allow-Credentials', 'false');
end;

function CorsMiddleware(const AAllowedOrigins: TArray<string>): THorseCallback;
begin
  Result :=
    procedure(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc)
    begin
      AddCorsHeaders(AReq, ARes, AAllowedOrigins);
      if AReq.RawWebRequest.Method = 'OPTIONS' then
      begin
        ARes.Status(THTTPStatus.NoContent);
        raise EHorseCallbackInterrupted.Create;
      end;
      ANext();
    end;
end;

procedure RejectUnauthenticated(ARes: THorseResponse);
begin
  SendError(ARes, THTTPStatus.Unauthorized, AUTHENTICATION_REQUIRED_MESSAGE);
end;

procedure RequireBearerHeader(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc);
begin
  if not StartsText('Bearer ', AReq.Headers['Authorization']) then
  begin
    RejectUnauthenticated(ARes);
    raise EHorseCallbackInterrupted.Create;
  end;
  ANext();
end;

function JwtMiddleware(const ASecret: string): THorseCallback;
begin
  Result := HorseJWT(ASecret,
    THorseJWTConfig.New
      .IsRequiredExpirationTime(True)
      .IsRequiredSubject(True)
      .OnResponse(
        procedure(const ARes: THorseResponse; const AMessage: string; const AStatus: THTTPStatus)
        begin
          RejectUnauthenticated(ARes);
        end));
end;

function ErrorHandler: THorseCallback;
begin
  Result := HandleException(
    procedure(const E: Exception; const AReq: THorseRequest; const ARes: THorseResponse; var ASendException: Boolean)
    var
      LApiError: EApiError;
    begin
      ASendException := False;
      if E is EEncodingError then // the body is not valid UTF-8
        SendError(ARes, THTTPStatus.BadRequest, INVALID_BODY_MESSAGE)
      else if E is EApiError then
      begin
        LApiError := EApiError(E);
        SendError(ARes, StatusForError(LApiError), LApiError.Message, LApiError.FieldErrors);
      end
      else
      begin
        LogError(AReq.RawWebRequest.Method + ' ' + AReq.RawWebRequest.RawPathInfo, E.ClassName + ': ' + E.Message);
        SendError(ARes, THTTPStatus.InternalServerError, UNEXPECTED_ERROR_MESSAGE);
      end;
    end);
end;

procedure RequireValidUrl(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc);
begin
  if not IsValidUrl(AReq.RawWebRequest.Method, AReq.RawWebRequest.RawPathInfo, AReq.RawWebRequest.Query) then
  begin
    SendError(ARes, THTTPStatus.BadRequest, INVALID_URL_MESSAGE);
    raise EHorseCallbackInterrupted.Create;
  end;
  ANext();
end;

function BodyLimit(AMaxBytes: Int64): THorseCallback;
begin
  Result :=
    procedure(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc)
    begin
      if AReq.RawWebRequest.ContentLength > AMaxBytes then
      begin
        SendError(ARes, THTTPStatus.PayloadTooLarge, BODY_TOO_LARGE_MESSAGE);
        raise EHorseCallbackInterrupted.Create;
      end;
      ANext();
    end;
end;

function JsonBodyParser: THorseCallback;
begin
  Result := Jhonson('UTF-8',
    procedure(ARes: THorseResponse; const AError: string)
    begin
      SendError(ARes, THTTPStatus.BadRequest, INVALID_BODY_MESSAGE);
    end);
end;

function PreferGzip: THorseCallback;
begin
  Result :=
    procedure(AReq: THorseRequest; ARes: THorseResponse; ANext: TProc)
    begin
      if ContainsText(AReq.Headers['Accept-Encoding'], 'gzip') then
        AReq.Headers.Dictionary.AddOrSetValue('Accept-Encoding', 'gzip');
      ANext();
    end;
end;

procedure RegisterRequestLogger(const ADirectory: string);
begin
  THorseLoggerManager.RegisterProvider(THorseLoggerProviderLogFile.New(
    THorseLoggerLogFileConfig.New.SetLogFormat(LOG_FORMAT).SetDir(ADirectory)));
  THorse.Use(THorseLoggerManager.HorseCallback);
end;

end.
