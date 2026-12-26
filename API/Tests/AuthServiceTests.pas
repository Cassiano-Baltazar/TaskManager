unit AuthServiceTests;

interface

uses
  DUnitX.TestFramework, Fakes, AuthService, AuthEntity, TokenService;

type
  [TestFixture]
  TAuthServiceTests = class
  private
    FClock: TFakeClock;
    FHasher: TFakePasswordHasher;
    FUsers: TFakeUserRepository;
    FSessions: TFakeSessionRepository;
    FTokens: ITokenService;
    FService: IAuthService;
    procedure CreateService(ATokenMinutes, ASessionMinutes: Integer);
    function Login(const AUserName, APassword: string): TLoginResult;
    function ClaimsOf(const AToken: string): string;
    procedure ExpectUnauthorized(const AProc: TTestLocalMethod; const AMessage: string);
    procedure ExpectValidation(const AProc: TTestLocalMethod; const AExpected: string);
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Login_WithValidCredentials_ReturnsTokensAndUser;
    [Test]
    procedure Login_WithValidCredentials_StoresOnlyTheTokenHash;
    [Test]
    procedure Login_TrimsUserName_ButNotPassword;
    [Test]
    procedure Login_WithWrongPassword_Returns401;
    [Test]
    procedure Login_WithUnknownUser_VerifiesTheDummyHashAndReturns401;
    [Test]
    procedure Login_WithMissingFields_ReportsBoth;
    [Test]
    procedure Login_WithBlankUserName_IsRequired;
    [Test]
    procedure Login_WithLongFields_ReportsBothLimits;
    [Test]
    procedure Login_WithFieldsAtTheLimit_IsAccepted;
    [Test]
    procedure Login_ShortSession_CapsTheTokenExpiry;
    [Test]
    procedure Login_DeletesExpiredSessionsOfEveryUser;
    [Test]
    procedure Login_Twice_KeepsBothSessions;
    [Test]
    procedure Refresh_ValidToken_ReturnsNewAccessTokenWithoutExtendingTheSession;
    [Test]
    procedure Refresh_NearTheEndOfTheSession_CapsTheTokenExpiry;
    [Test]
    procedure Refresh_ExpiredSession_Returns401;
    [Test]
    procedure Refresh_UnknownToken_Returns401;
    [Test]
    procedure Refresh_MissingToken_IsAValidationError;
    [Test]
    procedure Logout_EndsOnlyThatSession_AndIsIdempotent;
    [Test]
    procedure Logout_MissingToken_IsAValidationError;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, System.NetEncoding, System.Hash, ApiErrors, PasswordHasher;

const
  SECRET = 'unit-test-secret-0123456789-abcdefgh';
  TOKEN_MINUTES = 60;
  SESSION_MINUTES = 480;

function LoginTime: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 26, 17, 30, 0, 750);
end;

function WholeLoginTime: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 26, 17, 30, 0, 0);
end;

procedure TAuthServiceTests.Setup;
begin
  CreateService(TOKEN_MINUTES, SESSION_MINUTES);
end;

procedure TAuthServiceTests.CreateService(ATokenMinutes, ASessionMinutes: Integer);
begin
  FClock := TFakeClock.Create(LoginTime);
  FHasher := TFakePasswordHasher.Create;
  FUsers := TFakeUserRepository.Create;
  FSessions := TFakeSessionRepository.Create;
  FTokens := TJwtTokenService.Create(SECRET);
  FService := TAuthService.Create(FUsers, FSessions, FHasher, FTokens, FClock, ATokenMinutes, ASessionMinutes);
  FUsers.Add(1, 'admin', 'hashed:right');
end;

function TAuthServiceTests.Login(const AUserName, APassword: string): TLoginResult;
var
  LRequest: TLoginRequest;
begin
  LRequest.UserName := AUserName;
  LRequest.Password := APassword;
  Result := FService.Login(LRequest);
end;

function TAuthServiceTests.ClaimsOf(const AToken: string): string;
begin
  Result := TNetEncoding.Base64URL.Decode(AToken.Split(['.'])[1]);
end;

procedure TAuthServiceTests.ExpectUnauthorized(const AProc: TTestLocalMethod; const AMessage: string);
begin
  try
    AProc();
    Assert.Fail('Expected a 401');
  except
    on E: EUnauthorized do
      Assert.AreEqual(AMessage, E.Message);
  end;
end;

procedure TAuthServiceTests.ExpectValidation(const AProc: TTestLocalMethod; const AExpected: string);
var
  LError: TFieldError;
  LActual: string;
begin
  try
    AProc();
    Assert.Fail('Expected a validation error');
  except
    on E: EValidationError do
    begin
      LActual := '';
      for LError in E.FieldErrors do
        LActual := LActual + LError.Field + ': ' + LError.Message + '|';
      Assert.AreEqual(AExpected, LActual);
    end;
  end;
end;

procedure TAuthServiceTests.Login_WithValidCredentials_ReturnsTokensAndUser;
var
  LResult: TLoginResult;
  LClaims: string;
begin
  LResult := Login('admin', 'right');

  Assert.AreEqual<Int64>(1, LResult.User.Id);
  Assert.AreEqual('admin', LResult.User.UserName);
  Assert.AreEqual<Integer>(43, Length(LResult.RefreshToken));
  Assert.AreEqual<TDateTime>(IncMinute(WholeLoginTime, TOKEN_MINUTES), LResult.Access.ExpiresAt);
  Assert.AreEqual<TDateTime>(IncMinute(WholeLoginTime, SESSION_MINUTES), LResult.Access.SessionExpiresAt);
  LClaims := ClaimsOf(LResult.Access.Token);
  Assert.Contains(LClaims, '"sub":"1"');
  Assert.Contains(LClaims, '"name":"admin"');
  Assert.Contains(LClaims, '"iat":' + DateTimeToUnix(WholeLoginTime, True).ToString);
  Assert.Contains(LClaims, '"exp":' + DateTimeToUnix(IncMinute(WholeLoginTime, TOKEN_MINUTES), True).ToString);
end;

procedure TAuthServiceTests.Login_WithValidCredentials_StoresOnlyTheTokenHash;
var
  LResult: TLoginResult;
  LSession: TSession;
begin
  LResult := Login('admin', 'right');

  Assert.IsFalse(FSessions.Sessions.ContainsKey(LResult.RefreshToken));
  Assert.IsTrue(FSessions.TryFind(THashSHA2.GetHashString(LResult.RefreshToken), LSession));
  Assert.AreEqual<Int64>(1, LSession.User.Id);
  Assert.AreEqual<TDateTime>(LResult.Access.SessionExpiresAt, LSession.ExpiresAt);
end;

procedure TAuthServiceTests.Login_TrimsUserName_ButNotPassword;
begin
  Assert.AreEqual('admin', Login('  admin  ', 'right').User.UserName);
  Assert.AreEqual('admin', Login(#$00A0'admin'#$00A0, 'right').User.UserName);
  ExpectUnauthorized(
    procedure
    begin
      Login('admin', ' right ');
    end, 'Invalid username or password.');
end;

procedure TAuthServiceTests.Login_WithWrongPassword_Returns401;
begin
  ExpectUnauthorized(
    procedure
    begin
      Login('admin', 'wrong');
    end, 'Invalid username or password.');
  Assert.AreEqual<Integer>(0, FSessions.Sessions.Count);
end;

procedure TAuthServiceTests.Login_WithUnknownUser_VerifiesTheDummyHashAndReturns401;
begin
  ExpectUnauthorized(
    procedure
    begin
      Login('nobody', 'right');
    end, 'Invalid username or password.');
  Assert.AreEqual<Integer>(1, FHasher.VerifyCount);
  Assert.AreEqual(DUMMY_PASSWORD_HASH, FHasher.LastStoredHash);
end;

procedure TAuthServiceTests.Login_WithMissingFields_ReportsBoth;
begin
  ExpectValidation(
    procedure
    begin
      Login('', '');
    end, 'userName: Username is required.|password: Password is required.|');
end;

procedure TAuthServiceTests.Login_WithBlankUserName_IsRequired;
begin
  ExpectValidation(
    procedure
    begin
      Login('   ', 'right');
    end, 'userName: Username is required.|');
end;

procedure TAuthServiceTests.Login_WithLongFields_ReportsBothLimits;
begin
  ExpectValidation(
    procedure
    begin
      Login(StringOfChar('a', 101), StringOfChar('b', 129));
    end, 'userName: Username must be at most 100 characters.|password: Password must be at most 128 characters.|');
end;

procedure TAuthServiceTests.Login_WithFieldsAtTheLimit_IsAccepted;
begin
  FUsers.Add(2, StringOfChar('a', 100), 'hashed:' + StringOfChar('b', 128));
  Assert.AreEqual<Int64>(2, Login(StringOfChar('a', 100), StringOfChar('b', 128)).User.Id);
end;

procedure TAuthServiceTests.Login_ShortSession_CapsTheTokenExpiry;
var
  LResult: TLoginResult;
begin
  CreateService(TOKEN_MINUTES, 30);

  LResult := Login('admin', 'right');

  Assert.AreEqual<TDateTime>(IncMinute(WholeLoginTime, 30), LResult.Access.ExpiresAt);
  Assert.AreEqual<TDateTime>(LResult.Access.SessionExpiresAt, LResult.Access.ExpiresAt);
end;

procedure TAuthServiceTests.Login_DeletesExpiredSessionsOfEveryUser;
var
  LSession: TSession;
begin
  LSession := Default(TSession);
  LSession.User.Id := 99;
  LSession.ExpiresAt := IncSecond(LoginTime, -1);
  FSessions.Insert('old', LSession);

  Login('admin', 'right');

  Assert.IsFalse(FSessions.Sessions.ContainsKey('old'));
  Assert.AreEqual<Integer>(1, FSessions.Sessions.Count);
end;

procedure TAuthServiceTests.Login_Twice_KeepsBothSessions;
begin
  Assert.AreNotEqual(Login('admin', 'right').RefreshToken, Login('admin', 'right').RefreshToken);
  Assert.AreEqual<Integer>(2, FSessions.Sessions.Count);
end;

procedure TAuthServiceTests.Refresh_ValidToken_ReturnsNewAccessTokenWithoutExtendingTheSession;
var
  LLogin: TLoginResult;
  LAccess: TAccessToken;
begin
  LLogin := Login('admin', 'right');
  FClock.Now := IncMinute(LoginTime, 90);

  LAccess := FService.Refresh(LLogin.RefreshToken);

  Assert.AreEqual<TDateTime>(IncMinute(WholeLoginTime, 150), LAccess.ExpiresAt);
  Assert.AreEqual<TDateTime>(LLogin.Access.SessionExpiresAt, LAccess.SessionExpiresAt);
  Assert.Contains(ClaimsOf(LAccess.Token), '"name":"admin"');
  Assert.AreEqual<Integer>(1, FSessions.Sessions.Count);
end;

procedure TAuthServiceTests.Refresh_NearTheEndOfTheSession_CapsTheTokenExpiry;
var
  LLogin: TLoginResult;
  LAccess: TAccessToken;
begin
  LLogin := Login('admin', 'right');
  FClock.Now := IncMinute(LoginTime, 450);

  LAccess := FService.Refresh(LLogin.RefreshToken);

  Assert.AreEqual<TDateTime>(LLogin.Access.SessionExpiresAt, LAccess.ExpiresAt);
end;

procedure TAuthServiceTests.Refresh_ExpiredSession_Returns401;
var
  LToken: string;
begin
  LToken := Login('admin', 'right').RefreshToken;
  FClock.Now := IncMinute(WholeLoginTime, SESSION_MINUTES);

  ExpectUnauthorized(
    procedure
    begin
      FService.Refresh(LToken);
    end, 'Authentication required. Please sign in.');
end;

procedure TAuthServiceTests.Refresh_UnknownToken_Returns401;
begin
  ExpectUnauthorized(
    procedure
    begin
      FService.Refresh('not-a-real-token');
    end, 'Authentication required. Please sign in.');
end;

procedure TAuthServiceTests.Refresh_MissingToken_IsAValidationError;
begin
  ExpectValidation(
    procedure
    begin
      FService.Refresh('');
    end, 'refreshToken: Refresh token is required.|');
end;

procedure TAuthServiceTests.Logout_EndsOnlyThatSession_AndIsIdempotent;
var
  LFirst, LSecond: string;
begin
  LFirst := Login('admin', 'right').RefreshToken;
  LSecond := Login('admin', 'right').RefreshToken;

  FService.Logout(LFirst);
  FService.Logout(LFirst);
  FService.Logout('never-existed');

  Assert.AreEqual<Integer>(1, FSessions.Sessions.Count);
  Assert.IsNotEmpty(FService.Refresh(LSecond).Token);
  ExpectUnauthorized(
    procedure
    begin
      FService.Refresh(LFirst);
    end, 'Authentication required. Please sign in.');
end;

procedure TAuthServiceTests.Logout_MissingToken_IsAValidationError;
begin
  ExpectValidation(
    procedure
    begin
      FService.Logout('');
    end, 'refreshToken: Refresh token is required.|');
end;

initialization
  TDUnitX.RegisterTestFixture(TAuthServiceTests);

end.
