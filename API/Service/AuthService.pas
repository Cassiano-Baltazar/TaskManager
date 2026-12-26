unit AuthService;

interface

uses
  AuthEntity, Repositories, Clock, PasswordHasher, TokenService;

type
  IAuthService = interface
    ['{E94C17B2-5D38-4A06-8F1B-C72A0E6D45B9}']
    function Login(const ARequest: TLoginRequest): TLoginResult;
    function Refresh(const ARefreshToken: string): TAccessToken;
    procedure Logout(const ARefreshToken: string);
  end;

  TAuthService = class(TInterfacedObject, IAuthService)
  private
    FUsers: IUserRepository;
    FSessions: ISessionRepository;
    FHasher: IPasswordHasher;
    FTokens: ITokenService;
    FClock: IClock;
    FTokenMinutes: Integer;
    FSessionMinutes: Integer;
    function Authenticate(const ARequest: TLoginRequest): TUser;
    function OpenSession(const AUser: TUser; ANowUtc: TDateTime; out ARefreshToken: string): TSession;
    function IssueAccessToken(const ASession: TSession; ANowUtc: TDateTime): TAccessToken;
  public
    constructor Create(const AUsers: IUserRepository; const ASessions: ISessionRepository;
      const AHasher: IPasswordHasher; const ATokens: ITokenService; const AClock: IClock;
      ATokenMinutes, ASessionMinutes: Integer);
    function Login(const ARequest: TLoginRequest): TLoginResult;
    function Refresh(const ARefreshToken: string): TAccessToken;
    procedure Logout(const ARefreshToken: string);
  end;

implementation

uses
  ApiErrors, AuthRules;

constructor TAuthService.Create(const AUsers: IUserRepository; const ASessions: ISessionRepository;
  const AHasher: IPasswordHasher; const ATokens: ITokenService; const AClock: IClock;
  ATokenMinutes, ASessionMinutes: Integer);
begin
  inherited Create;
  FUsers := AUsers;
  FSessions := ASessions;
  FHasher := AHasher;
  FTokens := ATokens;
  FClock := AClock;
  FTokenMinutes := ATokenMinutes;
  FSessionMinutes := ASessionMinutes;
end;

function TAuthService.Authenticate(const ARequest: TLoginRequest): TUser;
var
  LCredentials: TUserCredentials;
  LKnownUser, LPasswordMatches: Boolean;
begin
  LKnownUser := FUsers.TryFindByName(ARequest.UserName, LCredentials);
  if not LKnownUser then
    LCredentials.PasswordHash := DUMMY_PASSWORD_HASH;

  LPasswordMatches := FHasher.Verify(ARequest.Password, LCredentials.PasswordHash);
  if not (LKnownUser and LPasswordMatches) then
    raise EUnauthorized.Create(INVALID_CREDENTIALS_MESSAGE);
  Result := LCredentials.User;
end;

function TAuthService.OpenSession(const AUser: TUser; ANowUtc: TDateTime; out ARefreshToken: string): TSession;
begin
  Result.User := AUser;
  Result.ExpiresAt := SessionEnd(ANowUtc, FSessionMinutes);
  ARefreshToken := FTokens.NewRefreshToken;
  FSessions.DeleteExpired(ANowUtc);
  FSessions.Insert(FTokens.HashRefreshToken(ARefreshToken), Result);
end;

function TAuthService.IssueAccessToken(const ASession: TSession; ANowUtc: TDateTime): TAccessToken;
var
  LIssuedAt: TDateTime;
begin
  LIssuedAt := TruncateToSecond(ANowUtc);
  Result.ExpiresAt := AccessTokenEnd(LIssuedAt, FTokenMinutes, ASession.ExpiresAt);
  Result.SessionExpiresAt := ASession.ExpiresAt;
  Result.Token := FTokens.CreateAccessToken(ASession.User, LIssuedAt, Result.ExpiresAt);
end;

function TAuthService.Login(const ARequest: TLoginRequest): TLoginResult;
var
  LNow: TDateTime;
begin
  Result.User := Authenticate(ValidatedLogin(ARequest));
  LNow := FClock.UtcNow;
  Result.Access := IssueAccessToken(OpenSession(Result.User, LNow, Result.RefreshToken), LNow);
end;

function TAuthService.Refresh(const ARefreshToken: string): TAccessToken;
var
  LSession: TSession;
  LNow: TDateTime;
begin
  RequireRefreshToken(ARefreshToken);
  LNow := FClock.UtcNow;
  if not FSessions.TryFind(FTokens.HashRefreshToken(ARefreshToken), LSession) or (LSession.ExpiresAt <= LNow) then
    raise EUnauthorized.Create;
  Result := IssueAccessToken(LSession, LNow);
end;

procedure TAuthService.Logout(const ARefreshToken: string);
begin
  RequireRefreshToken(ARefreshToken);
  FSessions.Delete(FTokens.HashRefreshToken(ARefreshToken));
end;

end.
