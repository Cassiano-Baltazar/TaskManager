unit ServiceFactory;

// Composition root: the one place that knows the concrete classes behind the services.

interface

uses
  AppConfig, AuthService, TaskService, TaskReportService, TimeZones;

// Call once, before the server starts listening.
procedure ConfigureServices(const AConfig: TAppConfig);
function NewAuthService: IAuthService;
function NewTaskService: ITaskService;
function NewTaskReportService: ITaskReportService;
// One per request: it reads the zones of Windows once.
function NewTimeZones: ITimeZones;

implementation

uses
  Database, UserRepository, SessionRepository, TaskRepository, PasswordHasher, TokenService, Clock,
  TaskReportPdf;

var
  GConfig: TAppConfig;

procedure ConfigureServices(const AConfig: TAppConfig);
begin
  GConfig := AConfig;
  ConfigureDatabase(AConfig.Database);
  PrepareReportRendering;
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

function NewTimeZones: ITimeZones;
begin
  Result := TWindowsTimeZones.Create;
end;

function NewTaskReportService: ITaskReportService;
begin
  Result := TTaskReportService.Create(TTaskRepository.Create, NewTimeZones, TMormotTaskReportRenderer.Create,
    TSystemClock.Create);
end;

end.
