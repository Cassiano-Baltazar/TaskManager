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
  Fakes in '..\..\DelphiShared\Tests\Fakes.pas',
  ApiClientTests in '..\..\DelphiShared\Tests\ApiClientTests.pas',
  ApiFailureTests in '..\..\DelphiShared\Tests\ApiFailureTests.pas',
  AuthServiceTests in '..\..\DelphiShared\Tests\AuthServiceTests.pas',
  LoginControllerTests in '..\..\DelphiShared\Tests\LoginControllerTests.pas',
  AppControllerTests in '..\..\DelphiShared\Tests\AppControllerTests.pas',
  SettingsTests in '..\..\DelphiShared\Tests\SettingsTests.pas',
  BackgroundTests in '..\..\DelphiShared\Tests\BackgroundTests.pas',
  HttpNetTests in '..\..\DelphiShared\Tests\HttpNetTests.pas',
  CompositionTests in '..\..\DelphiShared\Tests\CompositionTests.pas',
  ViewTests in 'ViewTests.pas',
  UI.Banner in '..\Source\UI\UI.Banner.pas' {UIBanner: TFrame},
  UI.ActivationKey in '..\..\DelphiShared\Source\UI\UI.ActivationKey.pas',
  UI.Button in '..\Source\UI\UI.Button.pas' {UIButton: TFrame},
  UI.Input in '..\Source\UI\UI.Input.pas' {UIInput: TFrame},
  UI.DateTyping in '..\Source\UI\UI.DateTyping.pas',
  UI.DateField in '..\Source\UI\UI.DateField.pas' {UIDateField: TFrame},
  Views.PeriodFilter in '..\Source\Views\Views.PeriodFilter.pas' {PeriodFilterView: TFrame},
  Views.Login in '..\Source\Views\Views.Login.pas' {LoginView: TFrame},
  Views.Home in '..\Source\Views\Views.Home.pas' {HomeView: TFrame},
  Views.Main in '..\Source\Views\Views.Main.pas' {MainForm},
  LimitsTests in '..\..\DelphiShared\Tests\LimitsTests.pas',
  Views.TaskEditor in '..\Source\Views\Views.TaskEditor.pas' {TaskEditorView: TFrame},
  TaskEditorTests in '..\..\DelphiShared\Tests\TaskEditorTests.pas',
  Models.TaskRules in '..\..\DelphiShared\Source\Models\Models.TaskRules.pas',
  Controllers.TaskEditor in '..\..\DelphiShared\Source\Controllers\Controllers.TaskEditor.pas',
  TaskViewTests in 'TaskViewTests.pas',
  PeriodViewTests in 'PeriodViewTests.pas',
  DateFieldTests in 'DateFieldTests.pas',
  MainFormTests in 'MainFormTests.pas',
  TaskFakes in '..\..\DelphiShared\Tests\TaskFakes.pas',
  TaskServiceTests in '..\..\DelphiShared\Tests\TaskServiceTests.pas',
  TaskControllerTests in '..\..\DelphiShared\Tests\TaskControllerTests.pas',
  TaskBoardTests in '..\..\DelphiShared\Tests\TaskBoardTests.pas',
  PeriodTests in '..\..\DelphiShared\Tests\PeriodTests.pas',
  BoardViewTests in 'BoardViewTests.pas',
  Models.ViewMode in '..\..\DelphiShared\Source\Models\Models.ViewMode.pas',
  Controllers.TaskChanges in '..\..\DelphiShared\Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskFilters in '..\..\DelphiShared\Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.BoardColumn in '..\..\DelphiShared\Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskBoard in '..\..\DelphiShared\Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.TaskScreen in '..\..\DelphiShared\Source\Controllers\Controllers.TaskScreen.pas',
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
  Models.Task in '..\..\DelphiShared\Source\Models\Models.Task.pas',
  Models.Period in '..\..\DelphiShared\Source\Models\Models.Period.pas',
  Models.TaskQuery in '..\..\DelphiShared\Source\Models\Models.TaskQuery.pas',
  Services.Tasks in '..\..\DelphiShared\Source\Services\Services.Tasks.pas',
  Controllers.Messages in '..\..\DelphiShared\Source\Controllers\Controllers.Messages.pas',
  Controllers.Screens in '..\..\DelphiShared\Source\Controllers\Controllers.Screens.pas',
  Controllers.TaskList in '..\..\DelphiShared\Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskActions in '..\..\DelphiShared\Source\Controllers\Controllers.TaskActions.pas',
  UI.Icons in '..\..\DelphiShared\Source\UI\UI.Icons.pas',
  UI.TaskLooks in '..\..\DelphiShared\Source\UI\UI.TaskLooks.pas',
  UI.SystemBars in '..\Source\UI\UI.SystemBars.pas',
  UI.Theme in '..\..\DelphiShared\Source\UI\UI.Theme.pas',
  UI.Controls in '..\Source\UI\UI.Controls.pas',
  App.Composition in '..\..\DelphiShared\Source\App.Composition.pas',
  Services.Http.Net in '..\..\DelphiShared\Source\Services\Services.Http.Net.pas',
  Services.Http.Limits in '..\..\DelphiShared\Source\Services\Services.Http.Limits.pas',
  Services.DebugLog in '..\..\DelphiShared\Source\Services\Services.DebugLog.pas',
  Models.ApiFailure in '..\..\DelphiShared\Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in '..\..\DelphiShared\Source\Models\Models.ServerAddress.pas',
  Services.Http in '..\..\DelphiShared\Source\Services\Services.Http.pas',
  Services.Json in '..\..\DelphiShared\Source\Services\Services.Json.pas',
  Services.Session in '..\..\DelphiShared\Source\Services\Services.Session.pas',
  Services.Settings in '..\..\DelphiShared\Source\Services\Services.Settings.pas',
  Services.Background in '..\..\DelphiShared\Source\Services\Services.Background.pas',
  Services.Api in '..\..\DelphiShared\Source\Services\Services.Api.pas',
  Services.Auth in '..\..\DelphiShared\Source\Services\Services.Auth.pas',
  Controllers.Login in '..\..\DelphiShared\Source\Controllers\Controllers.Login.pas',
  Controllers.App in '..\..\DelphiShared\Source\Controllers\Controllers.App.pas',
  Services.Reports in '..\..\DelphiShared\Source\Services\Services.Reports.pas',
  Services.PdfFile in '..\..\DelphiShared\Source\Services\Services.PdfFile.pas',
  Services.TimeZone in '..\..\DelphiShared\Source\Services\Services.TimeZone.pas',
  Controllers.ReportZones in '..\..\DelphiShared\Source\Controllers\Controllers.ReportZones.pas',
  Controllers.TaskReport in '..\..\DelphiShared\Source\Controllers\Controllers.TaskReport.pas',
  Views.Report in '..\Source\Views\Views.Report.pas' {ReportView: TFrame},
  ReportTests in '..\..\DelphiShared\Tests\ReportTests.pas',
  ReportViewTests in 'ReportViewTests.pas',
  UI.Texts in '..\..\DelphiShared\Source\UI\UI.Texts.pas';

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
