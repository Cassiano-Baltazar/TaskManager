unit Controllers.App;

interface

uses
  System.SysUtils, Services.Session, Services.Auth, Services.Background, Controllers.Login,
  Controllers.Screens;

type
  IAppView = interface
    ['{7C2F9A63-5E18-4B04-8C6A-9D3B1F0E2A75}']
    procedure ShowLogin;
    procedure ShowHome(const UserName: string);
  end;

  /// <summary> Which screen is shown: it follows the session. </summary>
  IAppController = interface
    ['{D05E8B14-2A7C-4F39-B6E1-4C8A9F3D7E02}']
    procedure Attach(const View: IAppView);
    procedure Detach;
    /// <summary> The screen is opened on sign in and closed on every return to the login. </summary>
    procedure Follow(const Screen: ISignedInScreen);
    procedure Start;
    procedure SignOut;
  end;

  TAppController = class(TInterfacedObject, IAppController)
  private
    FStore: ISessionStore;
    FAuth: IAuthService;
    FRunner: IBackgroundRunner;
    FLogin: ILoginController;
    FView: IAppView;
    FScreens: TArray<ISignedInScreen>;
    procedure CloseScreens;
    procedure ShowLogin(SessionExpired: Boolean);
    procedure SignedIn;
    procedure SessionEnded(Reason: TSessionEnd);
  public
    constructor Create(const Store: ISessionStore; const Auth: IAuthService;
      const Runner: IBackgroundRunner; const Login: ILoginController);
    destructor Destroy; override;
    procedure Attach(const View: IAppView);
    procedure Detach;
    procedure Follow(const Screen: ISignedInScreen);
    procedure Start;
    procedure SignOut;
  end;

implementation

constructor TAppController.Create(const Store: ISessionStore; const Auth: IAuthService;
  const Runner: IBackgroundRunner; const Login: ILoginController);
begin
  inherited Create;
  FStore := Store;
  FAuth := Auth;
  FRunner := Runner;
  FLogin := Login;
  FLogin.OnSignedIn(
    procedure
    begin
      SignedIn;
    end);
  // A session can end on a background thread; the screen changes on the UI thread.
  FStore.OnEnded(
    procedure(Reason: TSessionEnd)
    var
      KeepAlive: IAppController;
    begin
      KeepAlive := Self;
      FRunner.Post(
        procedure
        begin
          if KeepAlive <> nil then
            SessionEnded(Reason);
        end);
    end);
end;

destructor TAppController.Destroy;
begin
  FStore.OnEnded(nil);
  FLogin.OnSignedIn(nil);
  inherited;
end;

procedure TAppController.Attach(const View: IAppView);
begin
  FView := View;
end;

procedure TAppController.Detach;
begin
  FView := nil;
end;

procedure TAppController.Follow(const Screen: ISignedInScreen);
begin
  FScreens := FScreens + [Screen];
end;

procedure TAppController.CloseScreens;
var
  Screen: ISignedInScreen;
begin
  for Screen in FScreens do
    Screen.Close;
end;

procedure TAppController.Start;
begin
  ShowLogin(False);
end;

procedure TAppController.ShowLogin(SessionExpired: Boolean);
begin
  CloseScreens;
  FView.ShowLogin;
  FLogin.Open(SessionExpired);
end;

procedure TAppController.SignedIn;
var
  Screen: ISignedInScreen;
begin
  if (FView = nil) or not FStore.Current.IsOpen then
    Exit;
  FView.ShowHome(FStore.Current.UserName);
  for Screen in FScreens do
    Screen.Open;
end;

procedure TAppController.SessionEnded(Reason: TSessionEnd);
begin
  if (FView <> nil) and not FStore.Current.IsOpen then
    ShowLogin(Reason = seExpired);
end;

procedure TAppController.SignOut;
begin
  FAuth.SignOut;
end;

end.
