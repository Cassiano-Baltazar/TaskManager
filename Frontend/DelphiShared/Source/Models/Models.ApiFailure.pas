unit Models.ApiFailure;

interface

uses
  System.SysUtils;

const
  HttpBadRequest = 400;
  HttpUnauthorized = 401;
  HttpNotFound = 404;
  HttpConflict = 409;

type
  TFailureKind = (fkNone, fkNetwork, fkHttp, fkSessionEnded, fkUnexpected);

  TFieldError = record
    Field: string;
    Message: string;
  end;

  /// <summary> Why a call failed. The default value means that it did not. </summary>
  TApiFailure = record
    Kind: TFailureKind;
    Status: Integer;
    /// <summary> The message of the API, ready to be shown; empty when it sent none. </summary>
    Message: string;
    FieldErrors: TArray<TFieldError>;
    /// <summary> Class and message of an unexpected exception, for the debug log only. </summary>
    Diagnostic: string;
    class function Network: TApiFailure; static;
    class function SessionEnded: TApiFailure; static;
    class function Unexpected: TApiFailure; static;
    class function Http(Status: Integer; const Message: string;
      const FieldErrors: TArray<TFieldError>): TApiFailure; static;
    function FieldMessage(const Field: string): string;
  end;

  EApiFailure = class(Exception)
  private
    FFailure: TApiFailure;
  public
    constructor Create(const AFailure: TApiFailure);
    property Failure: TApiFailure read FFailure;
  end;

implementation

function FailureOfKind(Kind: TFailureKind): TApiFailure;
begin
  Result := Default(TApiFailure);
  Result.Kind := Kind;
end;

class function TApiFailure.Network: TApiFailure;
begin
  Result := FailureOfKind(fkNetwork);
end;

class function TApiFailure.SessionEnded: TApiFailure;
begin
  Result := FailureOfKind(fkSessionEnded);
end;

class function TApiFailure.Unexpected: TApiFailure;
begin
  Result := FailureOfKind(fkUnexpected);
end;

class function TApiFailure.Http(Status: Integer; const Message: string;
  const FieldErrors: TArray<TFieldError>): TApiFailure;
begin
  Result := FailureOfKind(fkHttp);
  Result.Status := Status;
  Result.Message := Message;
  Result.FieldErrors := FieldErrors;
end;

function TApiFailure.FieldMessage(const Field: string): string;
var
  Error: TFieldError;
begin
  for Error in FieldErrors do
    if Error.Field = Field then
      Exit(Error.Message);
  Result := '';
end;

constructor EApiFailure.Create(const AFailure: TApiFailure);
begin
  inherited Create(AFailure.Message);
  FFailure := AFailure;
end;

end.
