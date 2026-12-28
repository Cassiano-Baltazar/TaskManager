unit ApiClient;

interface

uses
  System.SysUtils, System.JSON, System.Net.HttpClient, System.Net.URLClient;

const
  JSON_CONTENT_TYPE = 'application/json';

type
  TApiResponse = record
    Status: Integer;
    Body: string; // empty when the answer is not text
    Content: TBytes;
    Headers: TNetHeaders;
    function Header(const AName: string): string;
    // The caller frees the object; raises when the body is not one.
    function Json: TJSONObject;
    // A value of the body by its JSON path, such as errors[0].field; empty when absent.
    function Value(const APath: string): string;
  end;

// ABody is sent as UTF-8; empty means no body and no content type. Without ADecompress the answer is left as sent.
function Send(const AMethod, AUrl: string; const ABody: string = ''; const AToken: string = '';
  const AHeaders: TNetHeaders = nil; const AContentType: string = JSON_CONTENT_TYPE;
  ADecompress: Boolean = True): TApiResponse;
// The bytes as they are, for what an HTTP client refuses to send. Returns the status and the body.
function SendBytes(APort: Integer; const ARequest: TBytes): TApiResponse;

implementation

uses
  System.Classes, IdTCPClient, IdGlobal;

function TApiResponse.Header(const AName: string): string;
var
  LHeader: TNetHeader;
begin
  for LHeader in Headers do
    if SameText(LHeader.Name, AName) then
      Exit(LHeader.Value);
  Result := '';
end;

function TApiResponse.Json: TJSONObject;
var
  LValue: TJSONValue;
begin
  LValue := TJSONObject.ParseJSONValue(Body);
  if not (LValue is TJSONObject) then
  begin
    LValue.Free;
    raise Exception.CreateFmt('Not a JSON object (status %d): %s', [Status, Body]);
  end;
  Result := TJSONObject(LValue);
end;

function TApiResponse.Value(const APath: string): string;
var
  LJson: TJSONObject;
  LValue: TJSONValue;
begin
  LJson := Json;
  try
    LValue := LJson.FindValue(APath);
    if LValue = nil then
      Result := ''
    else if LValue is TJSONString then
      Result := LValue.Value
    else
      Result := LValue.ToJSON;
  finally
    LJson.Free;
  end;
end;

function SendBytes(APort: Integer; const ARequest: TBytes): TApiResponse;
const
  TIMEOUT_MS = 10000;
var
  LClient: TIdTCPClient;
  LAnswer: string;
begin
  LClient := TIdTCPClient.Create(nil);
  try
    LClient.Host := '127.0.0.1';
    LClient.Port := APort;
    LClient.ConnectTimeout := TIMEOUT_MS;
    LClient.ReadTimeout := TIMEOUT_MS;
    LClient.Connect;
    LClient.IOHandler.Write(TIdBytes(ARequest));
    // The requests ask for "Connection: close", so the answer ends with the connection.
    LAnswer := LClient.IOHandler.AllData(IndyTextEncoding_UTF8);
  finally
    LClient.Free;
  end;
  Result := Default(TApiResponse);
  Result.Status := StrToIntDef(Copy(LAnswer, Pos(' ', LAnswer) + 1, 3), 0);
  Result.Body := Copy(LAnswer, Pos(#13#10#13#10, LAnswer) + 4, MaxInt);
end;

function StreamBytes(AStream: TStream): TBytes;
begin
  SetLength(Result, AStream.Size);
  if Result <> nil then
  begin
    AStream.Position := 0;
    AStream.ReadBuffer(Result[0], Length(Result));
    AStream.Position := 0;
  end;
end;

function Send(const AMethod, AUrl, ABody, AToken: string; const AHeaders: TNetHeaders;
  const AContentType: string; ADecompress: Boolean): TApiResponse;
var
  LClient: THTTPClient;
  LRequest: IHTTPRequest;
  LResponse: IHTTPResponse;
  LSource: TStringStream;
  LHeader: TNetHeader;
begin
  LSource := TStringStream.Create(ABody, TEncoding.UTF8);
  LClient := THTTPClient.Create;
  try
    if ADecompress then
      LClient.AutomaticDecompression := [THTTPCompressionMethod.Any];
    LRequest := LClient.GetRequest(AMethod, AUrl);
    if ABody <> '' then
    begin
      LRequest.SetHeaderValue('Content-Type', AContentType);
      LRequest.SourceStream := LSource;
    end;
    if AToken <> '' then
      LRequest.SetHeaderValue('Authorization', 'Bearer ' + AToken);
    for LHeader in AHeaders do
      LRequest.SetHeaderValue(LHeader.Name, LHeader.Value);

    LResponse := LClient.Execute(LRequest);
    Result.Status := LResponse.StatusCode;
    Result.Headers := LResponse.Headers;
    Result.Content := StreamBytes(LResponse.ContentStream);
    // Compressed bytes and a PDF are not text.
    if ADecompress and not SameText(Result.Header('Content-Type'), 'application/pdf') then
      Result.Body := LResponse.ContentAsString(TEncoding.UTF8)
    else
      Result.Body := '';
  finally
    LClient.Free;
    LSource.Free;
  end;
end;

end.
