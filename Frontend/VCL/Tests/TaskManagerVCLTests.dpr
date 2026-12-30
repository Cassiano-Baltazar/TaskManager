program TaskManagerVCLTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Fakes in '..\..\DelphiShared\Tests\Fakes.pas',
  TaskFakes in '..\..\DelphiShared\Tests\TaskFakes.pas',
  DrawingTests in 'DrawingTests.pas',
  LoginViewTests in 'LoginViewTests.pas',
  TaskViewTests in 'TaskViewTests.pas',
  MainFormTests in 'MainFormTests.pas',
  BoardViewTests in 'BoardViewTests.pas',
  ReportViewTests in 'ReportViewTests.pas',
  PeriodViewTests in 'PeriodViewTests.pas',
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
  UI.DatePicker in '..\Source\UI\UI.DatePicker.pas',
  UI.PeriodFields in '..\Source\UI\UI.PeriodFields.pas' {UIPeriodFields: TFrame},
  Views.TaskListFocus in '..\Source\Views\Views.TaskListFocus.pas',
  Views.TaskToolbar in '..\Source\Views\Views.TaskToolbar.pas' {TaskToolbarView: TFrame},
  UI.DeleteDialog in '..\Source\UI\UI.DeleteDialog.pas' {UIDeleteDialog: TFrame},
  Views.TaskEditor in '..\Source\Views\Views.TaskEditor.pas' {TaskEditorView: TFrame},
  Views.Login in '..\Source\Views\Views.Login.pas' {LoginView: TFrame},
  Views.TaskList in '..\Source\Views\Views.TaskList.pas' {TaskListView: TFrame},
  UI.BoardCard in '..\Source\UI\UI.BoardCard.pas' {UIBoardCard: TFrame},
  Views.BoardColumn in '..\Source\Views\Views.BoardColumn.pas' {BoardColumnView: TFrame},
  Views.TaskBoardFocus in '..\Source\Views\Views.TaskBoardFocus.pas',
  Views.TaskBoardDrag in '..\Source\Views\Views.TaskBoardDrag.pas',
  Views.TaskBoard in '..\Source\Views\Views.TaskBoard.pas' {TaskBoardView: TFrame},
  Views.Report in '..\Source\Views\Views.Report.pas' {ReportView: TFrame},
  Views.Home in '..\Source\Views\Views.Home.pas' {HomeView: TFrame},
  Views.Main in '..\Source\Views\Views.Main.pas' {MainForm},
  App.Composition in '..\..\DelphiShared\Source\App.Composition.pas',
  Controllers.App in '..\..\DelphiShared\Source\Controllers\Controllers.App.pas',
  Controllers.Login in '..\..\DelphiShared\Source\Controllers\Controllers.Login.pas',
  Controllers.Screens in '..\..\DelphiShared\Source\Controllers\Controllers.Screens.pas',
  Controllers.Messages in '..\..\DelphiShared\Source\Controllers\Controllers.Messages.pas',
  Controllers.TaskActions in '..\..\DelphiShared\Source\Controllers\Controllers.TaskActions.pas',
  Controllers.TaskBoard in '..\..\DelphiShared\Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.BoardColumn in '..\..\DelphiShared\Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskChanges in '..\..\DelphiShared\Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskEditor in '..\..\DelphiShared\Source\Controllers\Controllers.TaskEditor.pas',
  Controllers.TaskFilters in '..\..\DelphiShared\Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.TaskList in '..\..\DelphiShared\Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskScreen in '..\..\DelphiShared\Source\Controllers\Controllers.TaskScreen.pas',
  Models.ApiFailure in '..\..\DelphiShared\Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in '..\..\DelphiShared\Source\Models\Models.ServerAddress.pas',
  Models.Task in '..\..\DelphiShared\Source\Models\Models.Task.pas',
  Models.Period in '..\..\DelphiShared\Source\Models\Models.Period.pas',
  Models.TaskQuery in '..\..\DelphiShared\Source\Models\Models.TaskQuery.pas',
  Models.TaskRules in '..\..\DelphiShared\Source\Models\Models.TaskRules.pas',
  Models.ViewMode in '..\..\DelphiShared\Source\Models\Models.ViewMode.pas',
  Services.Api in '..\..\DelphiShared\Source\Services\Services.Api.pas',
  Services.Auth in '..\..\DelphiShared\Source\Services\Services.Auth.pas',
  Services.Background in '..\..\DelphiShared\Source\Services\Services.Background.pas',
  Services.DebugLog in '..\..\DelphiShared\Source\Services\Services.DebugLog.pas',
  Services.Http in '..\..\DelphiShared\Source\Services\Services.Http.pas',
  Services.Http.Limits in '..\..\DelphiShared\Source\Services\Services.Http.Limits.pas',
  Services.Http.Net in '..\..\DelphiShared\Source\Services\Services.Http.Net.pas',
  Services.Json in '..\..\DelphiShared\Source\Services\Services.Json.pas',
  Services.Session in '..\..\DelphiShared\Source\Services\Services.Session.pas',
  Services.Settings in '..\..\DelphiShared\Source\Services\Services.Settings.pas',
  Services.Tasks in '..\..\DelphiShared\Source\Services\Services.Tasks.pas',
  UI.ActivationKey in '..\..\DelphiShared\Source\UI\UI.ActivationKey.pas',
  UI.Icons in '..\..\DelphiShared\Source\UI\UI.Icons.pas',
  UI.TaskLooks in '..\..\DelphiShared\Source\UI\UI.TaskLooks.pas',
  Services.Reports in '..\..\DelphiShared\Source\Services\Services.Reports.pas',
  Services.PdfFile in '..\..\DelphiShared\Source\Services\Services.PdfFile.pas',
  Services.TimeZone in '..\..\DelphiShared\Source\Services\Services.TimeZone.pas',
  Controllers.ReportZones in '..\..\DelphiShared\Source\Controllers\Controllers.ReportZones.pas',
  Controllers.TaskReport in '..\..\DelphiShared\Source\Controllers\Controllers.TaskReport.pas',
  UI.Texts in '..\..\DelphiShared\Source\UI\UI.Texts.pas',
  UI.Theme in '..\..\DelphiShared\Source\UI\UI.Theme.pas';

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
