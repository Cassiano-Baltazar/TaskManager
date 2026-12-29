unit ApiErrors;

interface

uses
  System.SysUtils;

const
  AUTHENTICATION_REQUIRED_MESSAGE = 'Authentication required. Please sign in.';
  INVALID_CREDENTIALS_MESSAGE = 'Invalid username or password.';
  INVALID_BODY_MESSAGE = 'Request body must be a valid JSON object.';
  UNEXPECTED_ERROR_MESSAGE = 'An unexpected error occurred. Please try again.';
  BODY_TOO_LARGE_MESSAGE = 'Request body is too large.';
  INVALID_URL_MESSAGE = 'Request URL is not valid.';

type
  TFieldError = record
    Field: string;
    Message: string;
    constructor Create(const AField, AMessage: string);
  end;

  // An error whose message is meant for the client.
  EApiError = class(Exception)
  private
    FFieldErrors: TArray<TFieldError>;
  public
    constructor Create(const AMessage: string; const AFieldErrors: TArray<TFieldError> = nil);
    property FieldErrors: TArray<TFieldError> read FFieldErrors;
  end;

  EValidationError = class(EApiError)
  public
    constructor Create(const AFieldErrors: TArray<TFieldError>);
  end;

  EInvalidBody = class(EApiError)
  public
    constructor Create;
  end;

  EUnauthorized = class(EApiError)
  public
    constructor Create(const AMessage: string = AUTHENTICATION_REQUIRED_MESSAGE);
  end;

  ENotFound = class(EApiError);

  EConflict = class(EApiError);

  // A valid request whose result cannot be produced.
  EUnprocessable = class(EApiError);

implementation

constructor TFieldError.Create(const AField, AMessage: string);
begin
  Field := AField;
  Message := AMessage;
end;

constructor EApiError.Create(const AMessage: string; const AFieldErrors: TArray<TFieldError>);
begin
  inherited Create(AMessage);
  FFieldErrors := AFieldErrors;
end;

constructor EValidationError.Create(const AFieldErrors: TArray<TFieldError>);
begin
  inherited Create('Validation failed.', AFieldErrors);
end;

constructor EInvalidBody.Create;
begin
  inherited Create(INVALID_BODY_MESSAGE);
end;

constructor EUnauthorized.Create(const AMessage: string);
begin
  inherited Create(AMessage);
end;

end.
