program TaskManagerVCLTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Fakes in '..\..\FrontendShared\Tests\Fakes.pas',
  TaskFakes in '..\..\FrontendShared\Tests\TaskFakes.pas',
  DrawingTests in 'DrawingTests.pas',
  ListOnlySettingsTests in 'ListOnlySettingsTests.pas',
  LoginViewTests in 'LoginViewTests.pas',
  TaskViewTests in 'TaskViewTests.pas',
  MainFormTests in 'MainFormTests.pas',
  App.ListOnlySettings in '..\Source\App.ListOnlySettings.pas',
  UI.WrapLabel in '..\Source\UI\UI.WrapLabel.pas',
  UI.IconPath in '..\Source\UI\UI.IconPath.pas',
  UI.Drawing in '..\Source\UI\UI.Drawing.pas',
  UI.Controls in '..\Source\UI\UI.Controls.pas',
  UI.Button in '..\Source\UI\UI.Button.pas',
  UI.Surface in '..\Source\UI\UI.Surface.pas',
  UI.Input in '..\Source\UI\UI.Input.pas' {UIInput: TFrame},
  UI.Banner in '..\Source\UI\UI.Banner.pas' {UIBanner: TFrame},
  UI.Toast in '..\Source\UI\UI.Toast.pas' {UIToast: TFrame},
  UI.StateBlock in '..\Source\UI\UI.StateBlock.pas' {UIStateBlock: TFrame},
  UI.Select in '..\Source\UI\UI.Select.pas' {UISelect: TFrame},
  UI.TaskRow in '..\Source\UI\UI.TaskRow.pas' {UITaskRow: TFrame},
  Views.TaskListFocus in '..\Source\Views\Views.TaskListFocus.pas',
  Views.TaskToolbar in '..\Source\Views\Views.TaskToolbar.pas' {TaskToolbarView: TFrame},
  UI.DeleteDialog in '..\Source\UI\UI.DeleteDialog.pas' {UIDeleteDialog: TFrame},
  Views.TaskEditor in '..\Source\Views\Views.TaskEditor.pas' {TaskEditorView: TFrame},
  Views.Login in '..\Source\Views\Views.Login.pas' {LoginView: TFrame},
  Views.TaskList in '..\Source\Views\Views.TaskList.pas' {TaskListView: TFrame},
  Views.Home in '..\Source\Views\Views.Home.pas' {HomeView: TFrame},
  Views.Main in '..\Source\Views\Views.Main.pas' {MainForm},
  App.Composition in '..\..\FrontendShared\Source\App.Composition.pas',
  Controllers.App in '..\..\FrontendShared\Source\Controllers\Controllers.App.pas',
  Controllers.Login in '..\..\FrontendShared\Source\Controllers\Controllers.Login.pas',
  Controllers.Screens in '..\..\FrontendShared\Source\Controllers\Controllers.Screens.pas',
  Controllers.Messages in '..\..\FrontendShared\Source\Controllers\Controllers.Messages.pas',
  Controllers.TaskActions in '..\..\FrontendShared\Source\Controllers\Controllers.TaskActions.pas',
  Controllers.TaskBoard in '..\..\FrontendShared\Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.BoardColumn in '..\..\FrontendShared\Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskChanges in '..\..\FrontendShared\Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskEditor in '..\..\FrontendShared\Source\Controllers\Controllers.TaskEditor.pas',
  Controllers.TaskFilters in '..\..\FrontendShared\Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.TaskList in '..\..\FrontendShared\Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskScreen in '..\..\FrontendShared\Source\Controllers\Controllers.TaskScreen.pas',
  Models.ApiFailure in '..\..\FrontendShared\Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in '..\..\FrontendShared\Source\Models\Models.ServerAddress.pas',
  Models.Task in '..\..\FrontendShared\Source\Models\Models.Task.pas',
  Models.TaskQuery in '..\..\FrontendShared\Source\Models\Models.TaskQuery.pas',
  Models.TaskRules in '..\..\FrontendShared\Source\Models\Models.TaskRules.pas',
  Models.ViewMode in '..\..\FrontendShared\Source\Models\Models.ViewMode.pas',
  Services.Api in '..\..\FrontendShared\Source\Services\Services.Api.pas',
  Services.Auth in '..\..\FrontendShared\Source\Services\Services.Auth.pas',
  Services.Background in '..\..\FrontendShared\Source\Services\Services.Background.pas',
  Services.DebugLog in '..\..\FrontendShared\Source\Services\Services.DebugLog.pas',
  Services.Http in '..\..\FrontendShared\Source\Services\Services.Http.pas',
  Services.Http.Limits in '..\..\FrontendShared\Source\Services\Services.Http.Limits.pas',
  Services.Http.Net in '..\..\FrontendShared\Source\Services\Services.Http.Net.pas',
  Services.Json in '..\..\FrontendShared\Source\Services\Services.Json.pas',
  Services.Session in '..\..\FrontendShared\Source\Services\Services.Session.pas',
  Services.Settings in '..\..\FrontendShared\Source\Services\Services.Settings.pas',
  Services.Tasks in '..\..\FrontendShared\Source\Services\Services.Tasks.pas',
  UI.ActivationKey in '..\..\FrontendShared\Source\UI\UI.ActivationKey.pas',
  UI.Icons in '..\..\FrontendShared\Source\UI\UI.Icons.pas',
  UI.TaskLooks in '..\..\FrontendShared\Source\UI\UI.TaskLooks.pas',
  UI.Texts in '..\..\FrontendShared\Source\UI\UI.Texts.pas',
  UI.Theme in '..\..\FrontendShared\Source\UI\UI.Theme.pas';

{$R *.res}

var
  Runner: ITestRunner;
  Results: IRunResults;

begin
  ReportMemoryLeaksOnShutdown := True;
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.FailsOnNoAsserts := True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Results := Runner.Execute;
    if not Results.AllPassed then
      ExitCode := EXIT_ERRORS;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := EXIT_ERRORS;
    end;
  end;
end.
