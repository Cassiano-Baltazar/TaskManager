program TaskManagerAPIIntegrationTests;

// Tests over HTTP against TaskManagerAPIHost (build it first) and a real database.
// Exit code: 0 all passed, 1 failures, 2 skipped because no database was given.

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  FireDAC.ConsoleUI.Wait,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  TestEnvironment in 'Integration\TestEnvironment.pas',
  TestServer in 'Integration\TestServer.pas',
  ApiClient in 'Integration\ApiClient.pas',
  IntegrationContext in 'Integration\IntegrationContext.pas',
  AuthHttpTests in 'Integration\AuthHttpTests.pas',
  TaskHttpTests in 'Integration\TaskHttpTests.pas',
  ReportHttpTests in 'Integration\ReportHttpTests.pas',
  PeriodHttpTests in 'Integration\PeriodHttpTests.pas',
  PdfReading in 'PdfReading.pas',
  ServerLimits in '..\Config\ServerLimits.pas',
  AppConfig in '..\Config\AppConfig.pas',
  WinCrypto in '..\Security\WinCrypto.pas',
  PasswordHasher in '..\Security\PasswordHasher.pas',
  Database in '..\DAO\Database.pas';

const
  EXIT_SKIPPED = 2;

procedure RunTests;
var
  LRunner: ITestRunner;
  LResults: IRunResults;
begin
  TDUnitX.CheckCommandLine;
  LRunner := TDUnitX.CreateRunner;
  LRunner.UseRTTI := True;
  LRunner.FailsOnNoAsserts := True;
  LRunner.AddLogger(TDUnitXConsoleLogger.Create(True));
  LResults := LRunner.Execute;
  if not LResults.AllPassed then
    ExitCode := EXIT_ERRORS;
end;

procedure Run;
var
  LDatabase: TDatabaseSettings;
  LServerProblem: string;
begin
  if not TryReadTestDatabase(LDatabase) then
  begin
    Writeln('SKIPPED: no integration test ran. Set ', DB_SERVER_VARIABLE, ' to a SQL Server with the TaskManager ',
      'database (see Sqlserver\Montreal_Test.sql).');
    ExitCode := EXIT_SKIPPED;
    Exit;
  end;

  try
    OpenContext(LDatabase);
    RunTests;
  finally
    LServerProblem := CloseContext;
  end;
  if LServerProblem <> '' then
  begin
    Writeln(LServerProblem);
    ExitCode := EXIT_ERRORS;
  end;
end;

begin
  ReportMemoryLeaksOnShutdown := True;
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := EXIT_ERRORS;
    end;
  end;
end.
