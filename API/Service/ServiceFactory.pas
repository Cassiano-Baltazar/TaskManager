unit ServiceFactory;

// Composition root: the one place that knows the concrete classes behind the services.

interface

uses
  AppConfig, AuthService, TaskService;

// Call once, before the server starts listening.
procedure ConfigureServices(const AConfig: TAppConfig);
function NewAuthService: IAuthService;
function NewTaskService: ITaskService;

implementation

uses
  Database, UserRepository, SessionRepository, TaskRepository, PasswordHasher, TokenService, Clock;

var
  GConfig: TAppConfig;

procedure ConfigureServices(const AConfig: TAppConfig);
begin
  GConfig := AConfig;
  ConfigureDatabase(AConfig.Database);
end;

function NewAuthService: IAuthService;
begin
  Result := TAuthService.Create(TUserRepository.Create, TSessionRepository.Create, TPbkdf2PasswordHasher.Create,
    TJwtTokenService.Create(GConfig.JwtSecret), TSystemClock.Create, GConfig.TokenMinutes, GConfig.SessionMinutes);
end;

function NewTaskService: ITaskService;
begin
  Result := TTaskService.Create(TTaskRepository.Create);
end;

end.
