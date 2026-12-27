program TaskManagerFMX;

uses
  System.StartUpCopy,
  FMX.Forms,
  FMX.Types,
  Views.Main in 'Source\Views\Views.Main.pas' {MainForm},
  Views.Login in 'Source\Views\Views.Login.pas' {LoginView: TFrame},
  Views.Home in 'Source\Views\Views.Home.pas' {HomeView: TFrame},
  UI.Chip in 'Source\UI\UI.Chip.pas' {UIChip: TFrame},
  UI.Select in 'Source\UI\UI.Select.pas' {UISelect: TFrame},
  UI.StateBlock in 'Source\UI\UI.StateBlock.pas' {UIStateBlock: TFrame},
  Controllers.TaskChanges in 'Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskFilters in 'Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.BoardColumn in 'Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskBoard in 'Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.TaskScreen in 'Source\Controllers\Controllers.TaskScreen.pas',
  Models.ViewMode in 'Source\Models\Models.ViewMode.pas',
  UI.BoardCard in 'Source\UI\UI.BoardCard.pas' {UIBoardCard: TFrame},
  Views.BoardColumn in 'Source\Views\Views.BoardColumn.pas' {BoardColumnView: TFrame},
  Views.TaskBoardFocus in 'Source\Views\Views.TaskBoardFocus.pas',
  Views.TaskBoardDrag in 'Source\Views\Views.TaskBoardDrag.pas',
  Views.TaskBoard in 'Source\Views\Views.TaskBoard.pas' {TaskBoardView: TFrame},
  UI.TaskItem in 'Source\UI\UI.TaskItem.pas' {UITaskItem: TFrame},
  UI.DeleteDialog in 'Source\UI\UI.DeleteDialog.pas' {UIDeleteDialog: TFrame},
  UI.Toast in 'Source\UI\UI.Toast.pas' {UIToast: TFrame},
  Views.TaskToolbar in 'Source\Views\Views.TaskToolbar.pas' {TaskToolbarView: TFrame},
  Views.TaskListFocus in 'Source\Views\Views.TaskListFocus.pas',
  Views.TaskList in 'Source\Views\Views.TaskList.pas' {TaskListView: TFrame},
  Views.TaskEditor in 'Source\Views\Views.TaskEditor.pas' {TaskEditorView: TFrame},
  Models.TaskRules in 'Source\Models\Models.TaskRules.pas',
  Controllers.TaskEditor in 'Source\Controllers\Controllers.TaskEditor.pas',
  Models.Task in 'Source\Models\Models.Task.pas',
  Models.TaskQuery in 'Source\Models\Models.TaskQuery.pas',
  Services.Tasks in 'Source\Services\Services.Tasks.pas',
  Controllers.Messages in 'Source\Controllers\Controllers.Messages.pas',
  Controllers.Screens in 'Source\Controllers\Controllers.Screens.pas',
  Controllers.TaskList in 'Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskActions in 'Source\Controllers\Controllers.TaskActions.pas',
  UI.Icons in 'Source\UI\UI.Icons.pas',
  UI.TaskLooks in 'Source\UI\UI.TaskLooks.pas',
  UI.SystemBars in 'Source\UI\UI.SystemBars.pas',
  App.Composition in 'Source\App.Composition.pas',
  Controllers.App in 'Source\Controllers\Controllers.App.pas',
  Controllers.Login in 'Source\Controllers\Controllers.Login.pas',
  Models.ApiFailure in 'Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in 'Source\Models\Models.ServerAddress.pas',
  Services.Api in 'Source\Services\Services.Api.pas',
  Services.Auth in 'Source\Services\Services.Auth.pas',
  Services.DebugLog in 'Source\Services\Services.DebugLog.pas',
  Services.Background in 'Source\Services\Services.Background.pas',
  Services.Http in 'Source\Services\Services.Http.pas',
  Services.Http.Net in 'Source\Services\Services.Http.Net.pas',
  Services.Http.Limits in 'Source\Services\Services.Http.Limits.pas',
  Services.Json in 'Source\Services\Services.Json.pas',
  Services.Session in 'Source\Services\Services.Session.pas',
  Services.Settings in 'Source\Services\Services.Settings.pas',
  UI.Banner in 'Source\UI\UI.Banner.pas' {UIBanner: TFrame},
  UI.ActivationKey in 'Source\UI\UI.ActivationKey.pas',
  UI.Button in 'Source\UI\UI.Button.pas' {UIButton: TFrame},
  UI.Controls in 'Source\UI\UI.Controls.pas',
  UI.Input in 'Source\UI\UI.Input.pas' {UIInput: TFrame},
  UI.Texts in 'Source\UI\UI.Texts.pas',
  UI.Theme in 'Source\UI\UI.Theme.pas';

{$R *.res}

begin
{$IFDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;
{$ENDIF}
  DebugSink :=
    procedure(Text: string)
    begin
      Log.d(Text);
    end;
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
