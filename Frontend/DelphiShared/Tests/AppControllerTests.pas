unit AppControllerTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Services.Session, Controllers.Login, Controllers.App, Fakes;

type
  TFakeAppView = class(TInterfacedObject, IAppView)
  public
    Screen: string;
    UserName: string;
    procedure ShowLogin;
    procedure ShowHome(const AUserName: string);
  end;

  [TestFixture]
  TAppControllerTests = class
  private
    FStore: ISessionStore;
    FAuth: TFakeAuth;
    FView: TFakeAppView;
    FViewReference: IAppView;
    FLoginView: TFakeLoginView;
    FLoginViewReference: ILoginView;
    FRunner: TFakeRunner;
    FController: IAppController;
    FLogin: ILoginController;
    procedure SignIn;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Start_ShowsTheLogin;
    [Test]
    procedure SignedIn_ShowsHomeWithTheUserName;
    [Test]
    procedure SessionSignedOut_ShowsTheLoginWithoutBanner;
    [Test]
    procedure SessionExpired_ShowsTheLoginWithTheWarning;
    [Test]
    procedure SignOut_AsksTheService;
    [Test]
    procedure SessionEndedInTheBackground_ChangesTheScreenOnlyOnTheUiThread;
  end;

implementation

uses
  UI.Texts;

procedure TFakeAppView.ShowLogin;
begin
  Screen := 'login';
end;

procedure TFakeAppView.ShowHome(const AUserName: string);
begin
  Screen := 'home';
  UserName := AUserName;
end;

procedure TAppControllerTests.Setup;
begin
  FStore := TSessionStore.Create;
  FAuth := TFakeAuth.Create;
  FRunner := TFakeRunner.Create;
  FView := TFakeAppView.Create;
  FViewReference := FView;
  FLoginView := TFakeLoginView.Create;
  FLoginViewReference := FLoginView;
  FLogin := TLoginController.Create(FAuth, TFakeSettings.Create, FRunner, False);
  FLogin.Attach(FLoginViewReference);
  FController := TAppController.Create(FStore, FAuth, FRunner, FLogin);
  FController.Attach(FViewReference);
  FController.Start;
end;

procedure TAppControllerTests.TearDown;
begin
  FController := nil;
  FLogin := nil;
  FViewReference := nil;
  FLoginViewReference := nil;
end;

// What the auth service does, followed by what the login controller reports.
procedure TAppControllerTests.SignIn;
begin
  FLoginView.Inputs[lfUserName] := 'admin';
  FLoginView.Inputs[lfPassword] := 'secret';
  FStore.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  FLogin.Submit;
end;

procedure TAppControllerTests.Start_ShowsTheLogin;
begin
  Assert.AreEqual('login', FView.Screen);
  Assert.AreEqual('', FLoginView.Banner);
end;

procedure TAppControllerTests.SignedIn_ShowsHomeWithTheUserName;
begin
  SignIn;
  Assert.AreEqual('home', FView.Screen);
  Assert.AreEqual('admin', FView.UserName);
end;

procedure TAppControllerTests.SessionSignedOut_ShowsTheLoginWithoutBanner;
begin
  SignIn;
  FStore.Finish(FStore.Current.Id, seSignedOut);
  Assert.AreEqual('login', FView.Screen);
  Assert.AreEqual('', FLoginView.Banner);
  Assert.AreEqual('', FLoginView.Password);
end;

procedure TAppControllerTests.SessionExpired_ShowsTheLoginWithTheWarning;
begin
  SignIn;
  FStore.Finish(FStore.Current.Id, seExpired);
  Assert.AreEqual('login', FView.Screen);
  Assert.AreEqual(STextLoginSessionExpired, FLoginView.Banner);
end;

procedure TAppControllerTests.SignOut_AsksTheService;
begin
  SignIn;
  FController.SignOut;
  Assert.AreEqual(1, FAuth.SignOuts);
end;

procedure TAppControllerTests.SessionEndedInTheBackground_ChangesTheScreenOnlyOnTheUiThread;
begin
  SignIn;
  FRunner.HoldPosts := True;
  FStore.Finish(FStore.Current.Id, seExpired);
  Assert.AreEqual('home', FView.Screen);
  FRunner.Flush;
  Assert.AreEqual('login', FView.Screen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAppControllerTests);

end.
