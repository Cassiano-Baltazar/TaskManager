program TaskManagerAPITests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Fakes in 'Fakes.pas',
  PasswordHasherTests in 'PasswordHasherTests.pas',
  AuthServiceTests in 'AuthServiceTests.pas',
  AppConfigTests in 'AppConfigTests.pas',
  CorsPolicyTests in 'CorsPolicyTests.pas',
  HttpJsonTests in 'HttpJsonTests.pas',
  ErrorLogTests in 'ErrorLogTests.pas',
  TaskRulesTests in 'TaskRulesTests.pas',
  TaskPeriodTests in 'TaskPeriodTests.pas',
  UrlPolicyTests in 'UrlPolicyTests.pas',
  UrlPolicy in '..\Route\UrlPolicy.pas',
  TaskServiceTests in 'TaskServiceTests.pas',
  TaskEntity in '..\Entity\TaskEntity.pas',
  TaskRules in '..\Model\TaskRules.pas',
  TaskService in '..\Service\TaskService.pas',
  ErrorLog in '..\Utils\ErrorLog.pas',
  TextUtils in '..\Utils\TextUtils.pas',
  ApiErrors in '..\Model\ApiErrors.pas',
  AuthRules in '..\Model\AuthRules.pas',
  Repositories in '..\Model\Repositories.pas',
  AuthEntity in '..\Entity\AuthEntity.pas',
  Clock in '..\Utils\Clock.pas',
  WinCrypto in '..\Security\WinCrypto.pas',
  PasswordHasher in '..\Security\PasswordHasher.pas',
  TokenService in '..\Security\TokenService.pas',
  AuthService in '..\Service\AuthService.pas',
  AppConfig in '..\Config\AppConfig.pas',
  CorsPolicy in '..\Route\CorsPolicy.pas',
  HttpJson in '..\Control\HttpJson.pas',
  PdfReading in 'PdfReading.pas',
  TextWrapTests in 'TextWrapTests.pas',
  TimeZonesTests in 'TimeZonesTests.pas',
  TaskReportRulesTests in 'TaskReportRulesTests.pas',
  TaskReportServiceTests in 'TaskReportServiceTests.pas',
  TaskReportLayoutTests in 'TaskReportLayoutTests.pas',
  TaskReportPdfTests in 'TaskReportPdfTests.pas',
  TaskReportEntity in '..\Entity\TaskReportEntity.pas',
  TaskReportRules in '..\Model\TaskReportRules.pas',
  TaskReportService in '..\Service\TaskReportService.pas',
  TimeZones in '..\Utils\TimeZones.pas',
  TextWrap in '..\Report\TextWrap.pas',
  GlyphFallback in '..\Report\GlyphFallback.pas',
  GlyphFallbackTests in 'GlyphFallbackTests.pas',
  TaskReportLayout in '..\Report\TaskReportLayout.pas',
  TaskReportPdf in '..\Report\TaskReportPdf.pas';

var
  LRunner: ITestRunner;
  LResults: IRunResults;
begin
  ReportMemoryLeaksOnShutdown := True;
  try
    TDUnitX.CheckCommandLine;
    LRunner := TDUnitX.CreateRunner;
    LRunner.UseRTTI := True;
    LRunner.FailsOnNoAsserts := True;
    LRunner.AddLogger(TDUnitXConsoleLogger.Create(True));
    LResults := LRunner.Execute;
    if not LResults.AllPassed then
      ExitCode := EXIT_ERRORS;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := EXIT_ERRORS;
    end;
  end;
end.
