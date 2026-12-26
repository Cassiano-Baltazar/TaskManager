unit AuthRules;

interface

uses
  AuthEntity;

const
  MAX_USER_NAME_LENGTH = 100;
  MAX_PASSWORD_LENGTH = 128;

// Trims the user name and raises EValidationError with every invalid field.
function ValidatedLogin(const ARequest: TLoginRequest): TLoginRequest;
procedure RequireRefreshToken(const ARefreshToken: string);

function TruncateToSecond(AValue: TDateTime): TDateTime;
function SessionEnd(ALoginUtc: TDateTime; ADurationMinutes: Integer): TDateTime;
// An access token never outlives its session.
function AccessTokenEnd(AIssuedUtc: TDateTime; ALifetimeMinutes: Integer; ASessionEndUtc: TDateTime): TDateTime;

implementation

uses
  System.SysUtils, System.DateUtils, System.Math, ApiErrors, TextUtils;

procedure CheckText(const AField, ALabel, AValue: string; AMaxLength: Integer; var AErrors: TArray<TFieldError>);
begin
  if AValue = '' then
    AErrors := AErrors + [TFieldError.Create(AField, ALabel + ' is required.')]
  else if Length(AValue) > AMaxLength then
    AErrors := AErrors + [TFieldError.Create(AField, Format('%s must be at most %d characters.', [ALabel, AMaxLength]))];
end;

function ValidatedLogin(const ARequest: TLoginRequest): TLoginRequest;
var
  LErrors: TArray<TFieldError>;
begin
  Result.UserName := TrimWhiteSpace(ARequest.UserName);
  Result.Password := ARequest.Password;

  LErrors := nil;
  CheckText('userName', 'Username', Result.UserName, MAX_USER_NAME_LENGTH, LErrors);
  CheckText('password', 'Password', Result.Password, MAX_PASSWORD_LENGTH, LErrors);
  if Length(LErrors) > 0 then
    raise EValidationError.Create(LErrors);
end;

procedure RequireRefreshToken(const ARefreshToken: string);
begin
  if ARefreshToken = '' then
    raise EValidationError.Create([TFieldError.Create('refreshToken', 'Refresh token is required.')]);
end;

function TruncateToSecond(AValue: TDateTime): TDateTime;
begin
  Result := RecodeMilliSecond(AValue, 0);
end;

function SessionEnd(ALoginUtc: TDateTime; ADurationMinutes: Integer): TDateTime;
begin
  Result := IncMinute(TruncateToSecond(ALoginUtc), ADurationMinutes);
end;

function AccessTokenEnd(AIssuedUtc: TDateTime; ALifetimeMinutes: Integer; ASessionEndUtc: TDateTime): TDateTime;
begin
  Result := Min(IncMinute(AIssuedUtc, ALifetimeMinutes), ASessionEndUtc);
end;

end.
