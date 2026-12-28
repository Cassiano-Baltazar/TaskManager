unit LoginControllerTests;

interface

uses
  DUnitX.TestFramework, Models.ApiFailure, Controllers.Login, UI.Texts, Fakes;

type
  [TestFixture]
  TLoginControllerTests = class
  private
    FAuth: TFakeAuth;
    FSettings: TFakeSettings;
    FRunner: TFakeRunner;
    FView: TFakeLoginView;
    FViewReference: ILoginView;
    FController: ILoginController;
    FSignedIn: Integer;
    procedure CreateController(RequireHttps: Boolean);
    procedure SubmitAs(const UserName, Password: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Open_Normal_IsEmptyWithoutBannerAndFocusesUserName;
    [Test]
    procedure Open_SessionExpired_ShowsTheWarningBanner;
    [Test]
    procedure Submit_Empty_ShowsBothErrorsAndDoesNotCall;
    [Test]
    procedure Submit_BlankUserName_IsRequired;
    [Test]
    procedure FieldChanged_AfterSubmit_UpdatesTheError;
    [Test]
    procedure FieldChanged_BeforeSubmit_ShowsNothing;
    [Test]
    procedure Submit_Valid_SendsTrimmedNameAndUntrimmedPassword;
    [Test]
    procedure Submit_WhileRunning_IsBusyAndIgnoresASecondOne;
    [Test]
    procedure Submit_Success_SignsInAndSavesTheAddress;
    [Test]
    procedure Submit_InvalidCredentials_ClearsThePasswordAndFocusesIt;
    [Test]
    procedure Submit_NetworkError_ShowsTheNetworkBanner;
    [Test]
    procedure Submit_ServerError_ShowsTheApiMessage;
    [Test]
    procedure Submit_ErrorWithoutMessage_ShowsTheGenericText;
    [Test]
    procedure Submit_ApiFieldErrors_ShowUnderTheFieldsWithoutBanner;
    [Test]
    procedure Submit_InvalidAddress_OpensTheSettingsAndDoesNotCall;
    [Test]
    procedure Submit_HttpAddressWhenHttpsIsRequired_IsRefused;
    [Test]
    procedure ToggleServerSettings_ShowsAndHidesThem;
    [Test]
    procedure Detach_DuringACall_LeavesTheViewAlone;
    [Test]
    procedure Submit_Success_ClearsTheCredentialsBeforeSigningInWithoutErrors;
    [Test]
    procedure Submit_HttpsRequired_ShowsTheHttpsExample;
    [Test]
    procedure Open_AfterAFailure_ClearsTheErrorsAndTheBanner;
    [Test]
    procedure Submit_Again_ClearsTheOldBannerAndErrors;
  end;

implementation

procedure TLoginControllerTests.Setup;
begin
  FAuth := TFakeAuth.Create;
  FSettings := TFakeSettings.Create;
  FRunner := TFakeRunner.Create;
  FView := TFakeLoginView.Create;
  FViewReference := FView;
  CreateController(False);
end;

procedure TLoginControllerTests.TearDown;
begin
  FRunner.Discard;
  FController := nil;
  FViewReference := nil;
end;

procedure TLoginControllerTests.CreateController(RequireHttps: Boolean);
begin
  FController := TLoginController.Create(FAuth, FSettings, FRunner, RequireHttps);
  FController.Attach(FViewReference);
  FSignedIn := 0;
  FController.OnSignedIn(
    procedure
    begin
      Inc(FSignedIn);
    end);
  FController.Open(False);
end;

procedure TLoginControllerTests.SubmitAs(const UserName, Password: string);
begin
  FView.Inputs[lfUserName] := UserName;
  FView.Inputs[lfPassword] := Password;
  FController.Submit;
end;

procedure TLoginControllerTests.Open_Normal_IsEmptyWithoutBannerAndFocusesUserName;
begin
  SubmitAs('admin', 'secret');
  FController.Open(False);
  Assert.AreEqual('', FView.UserName);
  Assert.AreEqual('', FView.Password);
  Assert.AreEqual('', FView.Banner);
  Assert.AreEqual('http://api.test:9000', FView.ServerAddress);
  Assert.IsFalse(FView.Busy);
  Assert.IsFalse(FView.SettingsVisible);
  Assert.IsTrue(FView.Focused = lfUserName);
end;

procedure TLoginControllerTests.Open_SessionExpired_ShowsTheWarningBanner;
begin
  FController.Open(True);
  Assert.AreEqual(STextLoginSessionExpired, FView.Banner);
  Assert.IsTrue(FView.BannerKind = bkWarning);
end;

procedure TLoginControllerTests.Submit_Empty_ShowsBothErrorsAndDoesNotCall;
begin
  SubmitAs('', '');
  Assert.AreEqual(STextValidationUsername, FView.Errors[lfUserName]);
  Assert.AreEqual(STextValidationPassword, FView.Errors[lfPassword]);
  Assert.IsTrue(FView.Focused = lfUserName);
  Assert.AreEqual(0, FAuth.Logins);
end;

procedure TLoginControllerTests.Submit_BlankUserName_IsRequired;
begin
  SubmitAs('   ', 'secret');
  Assert.AreEqual(STextValidationUsername, FView.Errors[lfUserName]);
  Assert.AreEqual(0, FAuth.Logins);
end;

procedure TLoginControllerTests.FieldChanged_AfterSubmit_UpdatesTheError;
begin
  SubmitAs('', 'secret');
  FView.Inputs[lfUserName] := 'a';
  FController.FieldChanged(lfUserName);
  Assert.AreEqual('', FView.Errors[lfUserName]);
  FView.Inputs[lfUserName] := '';
  FController.FieldChanged(lfUserName);
  Assert.AreEqual(STextValidationUsername, FView.Errors[lfUserName]);
end;

procedure TLoginControllerTests.FieldChanged_BeforeSubmit_ShowsNothing;
begin
  FController.FieldChanged(lfUserName);
  Assert.AreEqual('', FView.Errors[lfUserName]);
end;

procedure TLoginControllerTests.Submit_Valid_SendsTrimmedNameAndUntrimmedPassword;
begin
  SubmitAs('  admin ', ' secret ');
  Assert.AreEqual('admin', FAuth.UserName);
  Assert.AreEqual(' secret ', FAuth.Password);
end;

procedure TLoginControllerTests.Submit_WhileRunning_IsBusyAndIgnoresASecondOne;
begin
  FRunner.Deferred := True;
  SubmitAs('admin', 'secret');
  Assert.IsTrue(FView.Busy);
  FController.Submit;
  FRunner.Flush;
  Assert.AreEqual(1, FAuth.Logins);
end;

procedure TLoginControllerTests.Submit_Success_SignsInAndSavesTheAddress;
begin
  FView.Inputs[lfServerAddress] := ' http://192.168.0.10:9000/ ';
  SubmitAs('admin', 'secret');
  Assert.AreEqual(1, FSignedIn);
  Assert.AreEqual('http://192.168.0.10:9000', FSettings.ServerAddress);
end;

procedure TLoginControllerTests.Submit_InvalidCredentials_ClearsThePasswordAndFocusesIt;
begin
  FAuth.Failure := TApiFailure.Http(401, 'Invalid username or password.', nil);
  SubmitAs('admin', 'wrong');
  FController.FieldChanged(lfPassword);
  Assert.AreEqual(STextLoginInvalid, FView.Banner);
  Assert.IsTrue(FView.BannerKind = bkError);
  Assert.AreEqual('', FView.Password);
  Assert.AreEqual('', FView.Errors[lfPassword]);
  Assert.IsTrue(FView.Focused = lfPassword);
  Assert.IsFalse(FView.Busy);
  Assert.AreEqual(0, FSignedIn);
end;

procedure TLoginControllerTests.Submit_NetworkError_ShowsTheNetworkBanner;
begin
  FAuth.Failure := TApiFailure.Network;
  SubmitAs('admin', 'secret');
  Assert.AreEqual(STextErrorNetwork, FView.Banner);
  Assert.AreEqual('secret', FView.Password);
  Assert.IsTrue(FView.Focused = lfPassword);
end;

procedure TLoginControllerTests.Submit_ServerError_ShowsTheApiMessage;
begin
  FAuth.Failure := TApiFailure.Http(500, 'An unexpected error occurred. Please try again.', nil);
  SubmitAs('admin', 'secret');
  Assert.AreEqual('An unexpected error occurred. Please try again.', FView.Banner);
end;

procedure TLoginControllerTests.Submit_ErrorWithoutMessage_ShowsTheGenericText;
begin
  FAuth.Failure := TApiFailure.Http(404, '', nil);
  SubmitAs('admin', 'secret');
  Assert.AreEqual(STextErrorGeneric, FView.Banner);
  FAuth.Failure := TApiFailure.Http(401, '', nil);
  SubmitAs('admin', 'secret');
  Assert.AreEqual(STextLoginInvalid, FView.Banner);
end;

procedure TLoginControllerTests.Submit_ApiFieldErrors_ShowUnderTheFieldsWithoutBanner;
var
  Error: TFieldError;
begin
  Error.Field := 'password';
  Error.Message := 'Password must be at most 128 characters.';
  FAuth.Failure := TApiFailure.Http(400, 'Validation failed.', [Error]);
  SubmitAs('admin', 'secret');
  Assert.AreEqual(Error.Message, FView.Errors[lfPassword]);
  Assert.AreEqual('', FView.Banner);
  Assert.IsTrue(FView.Focused = lfPassword);
end;

procedure TLoginControllerTests.Submit_InvalidAddress_OpensTheSettingsAndDoesNotCall;
begin
  FView.Inputs[lfServerAddress] := '192.168.0.10';
  SubmitAs('admin', 'secret');
  Assert.AreEqual(STextValidationServerAddress, FView.Errors[lfServerAddress]);
  Assert.IsTrue(FView.SettingsVisible);
  Assert.IsTrue(FView.Focused = lfServerAddress);
  Assert.AreEqual(0, FAuth.Logins);
  Assert.AreEqual('http://api.test:9000', FSettings.ServerAddress);
end;

procedure TLoginControllerTests.Submit_HttpAddressWhenHttpsIsRequired_IsRefused;
begin
  CreateController(True);
  SubmitAs('admin', 'secret');
  Assert.IsTrue(FView.SettingsVisible);
  Assert.AreEqual(0, FAuth.Logins);
end;

procedure TLoginControllerTests.ToggleServerSettings_ShowsAndHidesThem;
begin
  FController.ToggleServerSettings;
  Assert.IsTrue(FView.SettingsVisible);
  FController.ToggleServerSettings;
  Assert.IsFalse(FView.SettingsVisible);
end;

procedure TLoginControllerTests.Detach_DuringACall_LeavesTheViewAlone;
begin
  FRunner.Deferred := True;
  FAuth.Failure := TApiFailure.Network;
  SubmitAs('admin', 'secret');
  FController.Detach;
  FRunner.Flush;
  Assert.IsTrue(FView.Busy);
  Assert.AreEqual('', FView.Banner);
end;

procedure TLoginControllerTests.Submit_Success_ClearsTheCredentialsBeforeSigningInWithoutErrors;
var
  KeptAtSignIn: string;
begin
  FView.OnCleared :=
    procedure
    begin
      FController.FieldChanged(lfUserName);
      FController.FieldChanged(lfPassword);
    end;
  FController.OnSignedIn(
    procedure
    begin
      KeptAtSignIn := FView.UserName + FView.Password;
    end);
  KeptAtSignIn := 'not signed in';
  SubmitAs('admin', 'secret');
  FView.OnCleared := nil;
  Assert.AreEqual('', KeptAtSignIn);
  Assert.AreEqual('', FView.Errors[lfUserName]);
  Assert.AreEqual('', FView.Errors[lfPassword]);
end;

procedure TLoginControllerTests.Submit_HttpsRequired_ShowsTheHttpsExample;
begin
  CreateController(True);
  SubmitAs('admin', 'secret');
  Assert.AreEqual(STextValidationServerAddressSecure, FView.Errors[lfServerAddress]);
end;

procedure TLoginControllerTests.Open_AfterAFailure_ClearsTheErrorsAndTheBanner;
begin
  SubmitAs('', '');
  FView.ShowBanner(bkError, 'old');
  FController.Open(False);
  Assert.AreEqual('', FView.Errors[lfUserName]);
  Assert.AreEqual('', FView.Errors[lfPassword]);
  Assert.AreEqual('', FView.Banner);
end;

procedure TLoginControllerTests.Submit_Again_ClearsTheOldBannerAndErrors;
begin
  FAuth.Failure := TApiFailure.Network;
  SubmitAs('admin', 'secret');
  SubmitAs('', 'secret');
  FRunner.Deferred := True;
  SubmitAs('admin', 'secret');
  Assert.AreEqual('', FView.Banner);
  Assert.AreEqual('', FView.Errors[lfUserName]);
  FRunner.Flush;
end;

initialization
  TDUnitX.RegisterTestFixture(TLoginControllerTests);

end.
