unit Services.Auth;

interface

uses
  System.SysUtils, Models.ApiFailure, Services.Api, Services.Session, Services.Settings,
  Services.Background;

type
  IAuthService = interface
    ['{4F6B2D89-0A3E-4C57-B1D4-8E9C7F5A2B61}']
    procedure Login(const UserName, Password: string);
    /// <summary> Ends the session at once; the server is told in the background. </summary>
    procedure SignOut;
  end;

  TAuthService = class(TInterfacedObject, IAuthService)
  private
    FApi: IApiClient;
    FSettings: ISettings;
    FStore: ISessionStore;
    FRunner: IBackgroundRunner;
    procedure StartSession(const ServerAddress, LoginAnswer: string);
    procedure TellServerToEnd(const Session: TSession);
  public
    constructor Create(const Api: IApiClient; const Settings: ISettings;
      const Store: ISessionStore; const Runner: IBackgroundRunner);
    procedure Login(const UserName, Password: string);
    procedure SignOut;
  end;

implementation

uses
  System.JSON, Services.Json;

constructor TAuthService.Create(const Api: IApiClient; const Settings: ISettings;
  const Store: ISessionStore; const Runner: IBackgroundRunner);
begin
  inherited Create;
  FApi := Api;
  FSettings := Settings;
  FStore := Store;
  FRunner := Runner;
end;

// The address is read once: the session belongs to the server this login is sent to.
procedure TAuthService.Login(const UserName, Password: string);
var
  ServerAddress: string;
begin
  ServerAddress := FSettings.ServerAddress;
  StartSession(ServerAddress, FApi.ExecutePublic(ServerAddress, 'POST', '/auth/login',
    JsonBody(['userName', UserName, 'password', Password])));
end;

procedure TAuthService.StartSession(const ServerAddress, LoginAnswer: string);
var
  Answer: TJSONObject;
  UserName, AccessToken, RefreshToken: string;
begin
  Answer := ParseJsonObject(LoginAnswer);
  try
    UserName := Copy(JsonText(Answer, 'user.userName'), 1, MaxDisplayTextLength);
    AccessToken := JsonText(Answer, 'token');
    RefreshToken := JsonText(Answer, 'refreshToken');
  finally
    Answer.Free;
  end;
  if (UserName = '') or (AccessToken = '') or (RefreshToken = '') then
    raise EApiFailure.Create(TApiFailure.Unexpected);
  FStore.Start(ServerAddress, UserName, AccessToken, RefreshToken);
end;

procedure TAuthService.SignOut;
var
  Session: TSession;
begin
  Session := FStore.Current;
  if FStore.Finish(Session.Id, seSignedOut) then
    TellServerToEnd(Session);
end;

// The result is ignored: without network the session ends at its own limit.
procedure TAuthService.TellServerToEnd(const Session: TSession);
var
  Api: IApiClient;
  ServerAddress, Body: string;
begin
  Api := FApi;
  ServerAddress := Session.ServerAddress;
  Body := JsonBody(['refreshToken', Session.RefreshToken]);
  FRunner.Run(
    procedure
    begin
      Api.ExecutePublic(ServerAddress, 'POST', '/auth/logout', Body);
    end, nil);
end;

end.
