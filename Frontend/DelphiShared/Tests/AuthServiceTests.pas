unit AuthServiceTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Models.ApiFailure, Services.Http, Services.Session,
  Services.Api, Services.Auth, Services.Settings, Fakes;

type
  [TestFixture]
  TAuthServiceTests = class
  private
    FTransport: TFakeTransport;
    FStore: ISessionStore;
    FRunner: TFakeRunner;
    FAuth: IAuthService;
    FSettings: ISettings;
    procedure Answer(Status: Integer; const Body: string);
    function LoginFailure: TApiFailure;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Login_Accepted_StartsASessionWithItsTokens;
    [Test]
    procedure Login_Refused_KeepsNoSession;
    [Test]
    procedure Login_AnswerWithoutTokens_IsAnUnexpectedFailure;
    [Test]
    procedure SignOut_EndsAtOnceAndTellsTheServerInTheBackground;
    [Test]
    procedure SignOut_ServerFailure_IsIgnored;
    [Test]
    procedure SignOut_WithoutSession_SendsNothing;
    [Test]
    procedure SignOut_AddressChangedMeanwhile_TellsTheServerOfTheSession;
    [Test]
    procedure SignOut_DiscardsBothTokens;
    [Test]
    procedure Login_VeryLongUserName_IsCut;
  end;

implementation

const
  LoginAnswer = '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';

procedure TAuthServiceTests.Setup;
var
  Transport: TFakeTransport;
  Settings: ISettings;
begin
  Transport := TFakeTransport.Create;
  FTransport := Transport;
  FStore := TSessionStore.Create;
  FRunner := TFakeRunner.Create;
  Settings := TFakeSettings.Create;
  FSettings := Settings;
  FAuth := TAuthService.Create(TApiClient.Create(Transport, FStore), Settings, FStore,
    FRunner);
  Answer(200, LoginAnswer);
end;

procedure TAuthServiceTests.Answer(Status: Integer; const Body: string);
var
  Response: THttpResponse;
begin
  Response := Respond(Status, Body);
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Response;
    end;
end;

function TAuthServiceTests.LoginFailure: TApiFailure;
begin
  Result := Default(TApiFailure);
  try
    FAuth.Login('admin', 'pa"ss');
  except
    on E: EApiFailure do
      Result := E.Failure;
  end;
end;

procedure TAuthServiceTests.Login_Accepted_StartsASessionWithItsTokens;
begin
  FAuth.Login('admin', 'pa"ss');
  Assert.AreEqual('{"userName":"admin","password":"pa\"ss"}', FTransport.Last.Body);
  Assert.AreEqual('POST', FTransport.Last.Method);
  Assert.AreEqual('admin', FStore.Current.UserName);
  Assert.AreEqual('access-1', FStore.Current.AccessToken);
  Assert.AreEqual('refresh-1', FStore.Current.RefreshToken);
end;

procedure TAuthServiceTests.Login_Refused_KeepsNoSession;
begin
  Answer(401, '{"message":"Invalid username or password."}');
  Assert.AreEqual(401, LoginFailure.Status);
  Assert.IsFalse(FStore.Current.IsOpen);
end;

procedure TAuthServiceTests.Login_AnswerWithoutTokens_IsAnUnexpectedFailure;
begin
  Answer(200, '<html>a proxy page</html>');
  Assert.IsTrue(LoginFailure.Kind = fkUnexpected);
  Assert.IsFalse(FStore.Current.IsOpen);
end;

procedure TAuthServiceTests.SignOut_EndsAtOnceAndTellsTheServerInTheBackground;
begin
  FAuth.Login('admin', 'secret');
  FRunner.Deferred := True;
  FAuth.SignOut;
  Assert.IsFalse(FStore.Current.IsOpen);
  Assert.AreEqual(0, FTransport.Count('/auth/logout'));
  FRunner.Flush;
  Assert.AreEqual(1, FTransport.Count('/auth/logout'));
  Assert.AreEqual('{"refreshToken":"refresh-1"}', FTransport.Last.Body);
  Assert.AreEqual('', FTransport.Last.BearerToken);
end;

procedure TAuthServiceTests.SignOut_ServerFailure_IsIgnored;
begin
  FAuth.Login('admin', 'secret');
  Answer(500, '');
  Assert.WillNotRaise(
    procedure
    begin
      FAuth.SignOut;
    end);
  Assert.IsFalse(FStore.Current.IsOpen);
end;

procedure TAuthServiceTests.SignOut_WithoutSession_SendsNothing;
begin
  FAuth.SignOut;
  Assert.AreEqual(0, FTransport.Count(''));
end;

procedure TAuthServiceTests.SignOut_AddressChangedMeanwhile_TellsTheServerOfTheSession;
begin
  FAuth.Login('admin', 'secret');
  FRunner.Deferred := True;
  FAuth.SignOut;
  FSettings.SetServerAddress('http://other.test:9000');
  FRunner.Flush;
  Assert.AreEqual('http://api.test:9000/TaskManagerAPI/v1/auth/logout', FTransport.Last.Url);
end;

procedure TAuthServiceTests.SignOut_DiscardsBothTokens;
begin
  FAuth.Login('admin', 'secret');
  FAuth.SignOut;
  Assert.AreEqual('', FStore.Current.AccessToken);
  Assert.AreEqual('', FStore.Current.RefreshToken);
end;

procedure TAuthServiceTests.Login_VeryLongUserName_IsCut;
begin
  Answer(200, '{"token":"a","refreshToken":"r","user":{"userName":"' + StringOfChar('u', 5000) +
    '"}}');
  FAuth.Login('admin', 'secret');
  Assert.AreEqual(300, Length(FStore.Current.UserName));
end;

initialization
  TDUnitX.RegisterTestFixture(TAuthServiceTests);

end.
