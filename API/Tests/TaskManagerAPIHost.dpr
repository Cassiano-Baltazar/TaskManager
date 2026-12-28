program TaskManagerAPIHost;

// Runs the real API without a window, for integration tests:
//   TaskManagerAPIHost <ini file> [stop file]
// It listens until the stop file appears, or until the process is ended.

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  Horse,
  FireDAC.ConsoleUI.Wait,
  Clock in '..\Utils\Clock.pas',
  ErrorLog in '..\Utils\ErrorLog.pas',
  TextUtils in '..\Utils\TextUtils.pas',
  TimeZones in '..\Utils\TimeZones.pas',
  AppConfig in '..\Config\AppConfig.pas',
  ServerLimits in '..\Config\ServerLimits.pas',
  WinCrypto in '..\Security\WinCrypto.pas',
  PasswordHasher in '..\Security\PasswordHasher.pas',
  TokenService in '..\Security\TokenService.pas',
  AuthEntity in '..\Entity\AuthEntity.pas',
  AuthDto in '..\Entity\AuthDto.pas',
  TaskEntity in '..\Entity\TaskEntity.pas',
  TaskDto in '..\Entity\TaskDto.pas',
  TimeZoneDto in '..\Entity\TimeZoneDto.pas',
  TaskReportEntity in '..\Entity\TaskReportEntity.pas',
  ApiErrors in '..\Model\ApiErrors.pas',
  AuthRules in '..\Model\AuthRules.pas',
  Repositories in '..\Model\Repositories.pas',
  TaskRules in '..\Model\TaskRules.pas',
  TaskReportRules in '..\Model\TaskReportRules.pas',
  Database in '..\DAO\Database.pas',
  UserRepository in '..\DAO\UserRepository.pas',
  SessionRepository in '..\DAO\SessionRepository.pas',
  TaskRepository in '..\DAO\TaskRepository.pas',
  AuthService in '..\Service\AuthService.pas',
  ServiceFactory in '..\Service\ServiceFactory.pas',
  TaskService in '..\Service\TaskService.pas',
  TextWrap in '..\Report\TextWrap.pas',
  GlyphFallback in '..\Report\GlyphFallback.pas',
  TaskReportLayout in '..\Report\TaskReportLayout.pas',
  TaskReportPdf in '..\Report\TaskReportPdf.pas',
  TaskReportService in '..\Service\TaskReportService.pas',
  ControlApi in '..\Control\ControlApi.pas',
  HttpJson in '..\Control\HttpJson.pas',
  AuthControl in '..\Control\AuthControl.pas',
  HealthControl in '..\Control\HealthControl.pas',
  TaskControl in '..\Control\TaskControl.pas',
  TimeZoneControl in '..\Control\TimeZoneControl.pas',
  CorsPolicy in '..\Route\CorsPolicy.pas',
  UrlPolicy in '..\Route\UrlPolicy.pas',
  Middlewares in '..\Route\Middlewares.pas',
  TaskManagerRoute in '..\Route\TaskManagerRoute.pas';

procedure StopWhenFileAppears(const AFileName: string);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      while not FileExists(AFileName) do
        Sleep(200);
      THorse.StopListen;
    end).Start;
end;

procedure Run;
var
  LConfig: TAppConfig;
begin
  LConfig := LoadAppConfig(ExpandFileName(ParamStr(1)));
  RegisterApi(LConfig, ExtractFilePath(ParamStr(0)) + 'Log');
  if ParamCount > 1 then
    StopWhenFileAppears(ParamStr(2));
  Writeln('Listening on port ', LConfig.ApiPort);
  Flush(Output);
  THorse.Listen(LConfig.ApiPort);
end;

begin
  ReportMemoryLeaksOnShutdown := True;
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
