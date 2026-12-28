unit HttpJson;

// Reading and writing the JSON of the contract over Horse.

interface

uses
  System.JSON, Horse, ApiErrors, TaskEntity;

procedure SendJson(ARes: THorseResponse; AJson: TJSONObject; AStatus: THTTPStatus = THTTPStatus.OK);
procedure SendError(ARes: THorseResponse; AStatus: THTTPStatus; const AMessage: string;
  const AFieldErrors: TArray<TFieldError> = nil);

function StatusForError(AError: EApiError): THTTPStatus;

// Raises EInvalidBody unless the request carried a JSON object. The object belongs to the request.
function RequireJsonObject(AReq: THorseRequest): TJSONObject;
// Types are strict: anything but a JSON string counts as missing.
function JsonText(AObject: TJSONObject; const AName: string): string;
function JsonInteger(AObject: TJSONObject; const AName: string): TIntegerInput;

implementation

uses
  System.SysUtils;

// Takes ownership of AJson.
procedure SendJson(ARes: THorseResponse; AJson: TJSONObject; AStatus: THTTPStatus);
begin
  try
    ARes.RawWebResponse.ContentType := 'application/json; charset=utf-8';
    ARes.Send(AJson.ToJSON).Status(AStatus);
  finally
    AJson.Free;
  end;
end;

function FieldErrorsToJson(const AFieldErrors: TArray<TFieldError>): TJSONArray;
var
  LError: TFieldError;
begin
  Result := TJSONArray.Create;
  for LError in AFieldErrors do
    Result.Add(TJSONObject.Create.AddPair('field', LError.Field).AddPair('message', LError.Message));
end;

procedure SendError(ARes: THorseResponse; AStatus: THTTPStatus; const AMessage: string;
  const AFieldErrors: TArray<TFieldError>);
var
  LJson: TJSONObject;
begin
  if AStatus = THTTPStatus.Unauthorized then
    ARes.AddHeader('WWW-Authenticate', 'Bearer');

  LJson := TJSONObject.Create;
  LJson.AddPair('success', TJSONBool.Create(False));
  LJson.AddPair('message', AMessage);
  LJson.AddPair('errors', FieldErrorsToJson(AFieldErrors));
  SendJson(ARes, LJson, AStatus);
end;

function StatusForError(AError: EApiError): THTTPStatus;
begin
  if (AError is EValidationError) or (AError is EInvalidBody) then
    Result := THTTPStatus.BadRequest
  else if AError is EUnauthorized then
    Result := THTTPStatus.Unauthorized
  else if AError is ENotFound then
    Result := THTTPStatus.NotFound
  else if AError is EConflict then
    Result := THTTPStatus.Conflict
  else if AError is EUnprocessable then
    Result := THTTPStatus.UnprocessableEntity
  else
    Result := THTTPStatus.InternalServerError;
end;

function RequireJsonObject(AReq: THorseRequest): TJSONObject;
var
  LBody: TObject;
begin
  LBody := AReq.Body<TObject>;
  if not (LBody is TJSONObject) then
    raise EInvalidBody.Create;
  Result := TJSONObject(LBody);
end;

function JsonText(AObject: TJSONObject; const AName: string): string;
var
  LValue: TJSONValue;
begin
  LValue := AObject.Values[AName];
  // TJSONNumber descends from TJSONString in the RTL.
  if (LValue is TJSONString) and not (LValue is TJSONNumber) then
    Result := LValue.Value
  else
    Result := '';
end;

function JsonInteger(AObject: TJSONObject; const AName: string): TIntegerInput;
var
  LValue: TJSONValue;
begin
  Result := Default(TIntegerInput);
  LValue := AObject.Values[AName];
  if (LValue = nil) or (LValue is TJSONNull) then
    Result.State := isMissing
  // The text of the number as received, so 1.0 and 1e0 are not taken for integers.
  else if (LValue is TJSONNumber) and TryStrToInt64(LValue.Value, Result.Value) then
    Result.State := isPresent
  else
  begin
    Result.State := isNotAnInteger;
    Result.Value := 0;
  end;
end;

end.
