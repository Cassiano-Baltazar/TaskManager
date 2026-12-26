unit AuthControl;

interface

uses
  ControlApi, GBSwagger.Path.Attributes, AuthDto;

type
  [SwagPath('auth', 'Auth')]
  TAuthControl = class(TControlApi)
  public
    [SwagPOST('login', 'Sign in', True)]
    [SwagParamBody('body', TLoginBody)]
    [SwagResponse(200, TLoginDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Login;

    [SwagPOST('refresh', 'Renew the access token of an open session', True)]
    [SwagParamBody('body', TRefreshTokenBody)]
    [SwagResponse(200, TTokenDto)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Refresh;

    [SwagPOST('logout', 'End a session', True)]
    [SwagParamBody('body', TRefreshTokenBody)]
    [SwagResponse(204)]
    [SwagResponse(400, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure Logout;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, Horse, HttpJson, AuthEntity, ServiceFactory;

function IsoUtc(AUtc: TDateTime): string;
begin
  Result := DateToISO8601(AUtc, True);
end;

function TokenToJson(const AAccess: TAccessToken): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('token', AAccess.Token);
  Result.AddPair('expiresAt', IsoUtc(AAccess.ExpiresAt));
  Result.AddPair('sessionExpiresAt', IsoUtc(AAccess.SessionExpiresAt));
end;

function LoginToJson(const ALogin: TLoginResult): TJSONObject;
var
  LUser: TJSONObject;
begin
  LUser := TJSONObject.Create;
  LUser.AddPair('id', TJSONNumber.Create(ALogin.User.Id));
  LUser.AddPair('userName', ALogin.User.UserName);

  Result := TokenToJson(ALogin.Access);
  Result.AddPair('refreshToken', ALogin.RefreshToken);
  Result.AddPair('user', LUser);
end;

procedure TAuthControl.Login;
var
  LBody: TJSONObject;
  LRequest: TLoginRequest;
begin
  LBody := RequireJsonObject(FRequest);
  LRequest.UserName := JsonText(LBody, 'userName');
  LRequest.Password := JsonText(LBody, 'password');
  SendJson(FResponse, LoginToJson(NewAuthService.Login(LRequest)));
end;

procedure TAuthControl.Refresh;
var
  LRefreshToken: string;
begin
  LRefreshToken := JsonText(RequireJsonObject(FRequest), 'refreshToken');
  SendJson(FResponse, TokenToJson(NewAuthService.Refresh(LRefreshToken)));
end;

procedure TAuthControl.Logout;
var
  LRefreshToken: string;
begin
  LRefreshToken := JsonText(RequireJsonObject(FRequest), 'refreshToken');
  NewAuthService.Logout(LRefreshToken);
  FResponse.Status(THTTPStatus.NoContent);
end;

end.
