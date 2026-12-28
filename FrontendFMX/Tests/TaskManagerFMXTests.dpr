program TaskManagerFMXTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  System.Types,
  System.Devices,
  FMX.Forms,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Fakes in '..\..\FrontendShared\Tests\Fakes.pas',
  ApiClientTests in '..\..\FrontendShared\Tests\ApiClientTests.pas',
  ApiFailureTests in '..\..\FrontendShared\Tests\ApiFailureTests.pas',
  AuthServiceTests in '..\..\FrontendShared\Tests\AuthServiceTests.pas',
  LoginControllerTests in '..\..\FrontendShared\Tests\LoginControllerTests.pas',
  AppControllerTests in '..\..\FrontendShared\Tests\AppControllerTests.pas',
  SettingsTests in '..\..\FrontendShared\Tests\SettingsTests.pas',
  BackgroundTests in '..\..\FrontendShared\Tests\BackgroundTests.pas',
  HttpNetTests in '..\..\FrontendShared\Tests\HttpNetTests.pas',
  CompositionTests in '..\..\FrontendShared\Tests\CompositionTests.pas',
  ViewTests in 'ViewTests.pas',
  UI.Banner in '..\Source\UI\UI.Banner.pas' {UIBanner: TFrame},
  UI.ActivationKey in '..\..\FrontendShared\Source\UI\UI.ActivationKey.pas',
  UI.Button in '..\Source\UI\UI.Button.pas' {UIButton: TFrame},
  UI.Input in '..\Source\UI\UI.Input.pas' {UIInput: TFrame},
  Views.Login in '..\Source\Views\Views.Login.pas' {LoginView: TFrame},
  Views.Home in '..\Source\Views\Views.Home.pas' {HomeView: TFrame},
  Views.Main in '..\Source\Views\Views.Main.pas' {MainForm},
  LimitsTests in '..\..\FrontendShared\Tests\LimitsTests.pas',
  Views.TaskEditor in '..\Source\Views\Views.TaskEditor.pas' {TaskEditorView: TFrame},
  TaskEditorTests in '..\..\FrontendShared\Tests\TaskEditorTests.pas',
  Models.TaskRules in '..\..\FrontendShared\Source\Models\Models.TaskRules.pas',
  Controllers.TaskEditor in '..\..\FrontendShared\Source\Controllers\Controllers.TaskEditor.pas',
  TaskViewTests in 'TaskViewTests.pas',
  MainFormTests in 'MainFormTests.pas',
  TaskFakes in '..\..\FrontendShared\Tests\TaskFakes.pas',
  TaskServiceTests in '..\..\FrontendShared\Tests\TaskServiceTests.pas',
  TaskControllerTests in '..\..\FrontendShared\Tests\TaskControllerTests.pas',
  TaskBoardTests in '..\..\FrontendShared\Tests\TaskBoardTests.pas',
  BoardViewTests in 'BoardViewTests.pas',
  Models.ViewMode in '..\..\FrontendShared\Source\Models\Models.ViewMode.pas',
  Controllers.TaskChanges in '..\..\FrontendShared\Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskFilters in '..\..\FrontendShared\Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.BoardColumn in '..\..\FrontendShared\Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskBoard in '..\..\FrontendShared\Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.TaskScreen in '..\..\FrontendShared\Source\Controllers\Controllers.TaskScreen.pas',
  UI.Chip in '..\Source\UI\UI.Chip.pas' {UIChip: TFrame},
  UI.Select in '..\Source\UI\UI.Select.pas' {UISelect: TFrame},
  UI.StateBlock in '..\Source\UI\UI.StateBlock.pas' {UIStateBlock: TFrame},
  UI.BoardCard in '..\Source\UI\UI.BoardCard.pas' {UIBoardCard: TFrame},
  Views.BoardColumn in '..\Source\Views\Views.BoardColumn.pas' {BoardColumnView: TFrame},
  Views.TaskBoardFocus in '..\Source\Views\Views.TaskBoardFocus.pas',
  Views.TaskBoardDrag in '..\Source\Views\Views.TaskBoardDrag.pas',
  Views.TaskBoard in '..\Source\Views\Views.TaskBoard.pas' {TaskBoardView: TFrame},
  UI.TaskItem in '..\Source\UI\UI.TaskItem.pas' {UITaskItem: TFrame},
  UI.DeleteDialog in '..\Source\UI\UI.DeleteDialog.pas' {UIDeleteDialog: TFrame},
  UI.Toast in '..\Source\UI\UI.Toast.pas' {UIToast: TFrame},
  Views.TaskToolbar in '..\Source\Views\Views.TaskToolbar.pas' {TaskToolbarView: TFrame},
  Views.TaskListFocus in '..\Source\Views\Views.TaskListFocus.pas',
  Views.TaskList in '..\Source\Views\Views.TaskList.pas' {TaskListView: TFrame},
  Models.Task in '..\..\FrontendShared\Source\Models\Models.Task.pas',
  Models.TaskQuery in '..\..\FrontendShared\Source\Models\Models.TaskQuery.pas',
  Services.Tasks in '..\..\FrontendShared\Source\Services\Services.Tasks.pas',
  Controllers.Messages in '..\..\FrontendShared\Source\Controllers\Controllers.Messages.pas',
  Controllers.Screens in '..\..\FrontendShared\Source\Controllers\Controllers.Screens.pas',
  Controllers.TaskList in '..\..\FrontendShared\Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskActions in '..\..\FrontendShared\Source\Controllers\Controllers.TaskActions.pas',
  UI.Icons in '..\..\FrontendShared\Source\UI\UI.Icons.pas',
  UI.TaskLooks in '..\..\FrontendShared\Source\UI\UI.TaskLooks.pas',
  UI.SystemBars in '..\Source\UI\UI.SystemBars.pas',
  UI.Theme in '..\..\FrontendShared\Source\UI\UI.Theme.pas',
  UI.Controls in '..\Source\UI\UI.Controls.pas',
  App.Composition in '..\..\FrontendShared\Source\App.Composition.pas',
  Services.Http.Net in '..\..\FrontendShared\Source\Services\Services.Http.Net.pas',
  Services.Http.Limits in '..\..\FrontendShared\Source\Services\Services.Http.Limits.pas',
  Services.DebugLog in '..\..\FrontendShared\Source\Services\Services.DebugLog.pas',
  Models.ApiFailure in '..\..\FrontendShared\Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in '..\..\FrontendShared\Source\Models\Models.ServerAddress.pas',
  Services.Http in '..\..\FrontendShared\Source\Services\Services.Http.pas',
  Services.Json in '..\..\FrontendShared\Source\Services\Services.Json.pas',
  Services.Session in '..\..\FrontendShared\Source\Services\Services.Session.pas',
  Services.Settings in '..\..\FrontendShared\Source\Services\Services.Settings.pas',
  Services.Background in '..\..\FrontendShared\Source\Services\Services.Background.pas',
  Services.Api in '..\..\FrontendShared\Source\Services\Services.Api.pas',
  Services.Auth in '..\..\FrontendShared\Source\Services\Services.Auth.pas',
  Controllers.Login in '..\..\FrontendShared\Source\Controllers\Controllers.Login.pas',
  Controllers.App in '..\..\FrontendShared\Source\Controllers\Controllers.App.pas',
  UI.Texts in '..\..\FrontendShared\Source\UI\UI.Texts.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
  ScreenAtStart: TSizeF;

// TDeviceInfo.SelectDevices of the RTL leaks when the screen size changes while the process
// creates several forms, which only the tests do. The leak report is left as it is.
procedure ExplainKnownLeak;
begin
  // It is nil until the first form is loaded.
  if (TDeviceInfo.ThisDevice <> nil) and (TDeviceInfo.ThisDevice.ID = '') then
    Writeln(Format('known RTL leak of TDeviceInfo: screen %gx%g at the start, %gx%g at the end',
      [ScreenAtStart.cx, ScreenAtStart.cy, Screen.Size.cx, Screen.Size.cy]));
end;

begin
  ReportMemoryLeaksOnShutdown := True;
  ScreenAtStart := Screen.Size;
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.FailsOnNoAsserts := True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Results := Runner.Execute;
    ExplainKnownLeak;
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
