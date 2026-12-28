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
  Controllers.TaskChanges in '..\FrontendShared\Source\Controllers\Controllers.TaskChanges.pas',
  Controllers.TaskFilters in '..\FrontendShared\Source\Controllers\Controllers.TaskFilters.pas',
  Controllers.BoardColumn in '..\FrontendShared\Source\Controllers\Controllers.BoardColumn.pas',
  Controllers.TaskBoard in '..\FrontendShared\Source\Controllers\Controllers.TaskBoard.pas',
  Controllers.TaskScreen in '..\FrontendShared\Source\Controllers\Controllers.TaskScreen.pas',
  Models.ViewMode in '..\FrontendShared\Source\Models\Models.ViewMode.pas',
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
  Models.TaskRules in '..\FrontendShared\Source\Models\Models.TaskRules.pas',
  Controllers.TaskEditor in '..\FrontendShared\Source\Controllers\Controllers.TaskEditor.pas',
  Models.Task in '..\FrontendShared\Source\Models\Models.Task.pas',
  Models.TaskQuery in '..\FrontendShared\Source\Models\Models.TaskQuery.pas',
  Services.Tasks in '..\FrontendShared\Source\Services\Services.Tasks.pas',
  Controllers.Messages in '..\FrontendShared\Source\Controllers\Controllers.Messages.pas',
  Controllers.Screens in '..\FrontendShared\Source\Controllers\Controllers.Screens.pas',
  Controllers.TaskList in '..\FrontendShared\Source\Controllers\Controllers.TaskList.pas',
  Controllers.TaskActions in '..\FrontendShared\Source\Controllers\Controllers.TaskActions.pas',
  UI.Icons in '..\FrontendShared\Source\UI\UI.Icons.pas',
  UI.TaskLooks in '..\FrontendShared\Source\UI\UI.TaskLooks.pas',
  UI.SystemBars in 'Source\UI\UI.SystemBars.pas',
  App.Composition in '..\FrontendShared\Source\App.Composition.pas',
  Controllers.App in '..\FrontendShared\Source\Controllers\Controllers.App.pas',
  Controllers.Login in '..\FrontendShared\Source\Controllers\Controllers.Login.pas',
  Models.ApiFailure in '..\FrontendShared\Source\Models\Models.ApiFailure.pas',
  Models.ServerAddress in '..\FrontendShared\Source\Models\Models.ServerAddress.pas',
  Services.Api in '..\FrontendShared\Source\Services\Services.Api.pas',
  Services.Auth in '..\FrontendShared\Source\Services\Services.Auth.pas',
  Services.DebugLog in '..\FrontendShared\Source\Services\Services.DebugLog.pas',
  Services.Background in '..\FrontendShared\Source\Services\Services.Background.pas',
  Services.Http in '..\FrontendShared\Source\Services\Services.Http.pas',
  Services.Http.Net in '..\FrontendShared\Source\Services\Services.Http.Net.pas',
  Services.Http.Limits in '..\FrontendShared\Source\Services\Services.Http.Limits.pas',
  Services.Json in '..\FrontendShared\Source\Services\Services.Json.pas',
  Services.Session in '..\FrontendShared\Source\Services\Services.Session.pas',
  Services.Settings in '..\FrontendShared\Source\Services\Services.Settings.pas',
  UI.Banner in 'Source\UI\UI.Banner.pas' {UIBanner: TFrame},
  UI.ActivationKey in '..\FrontendShared\Source\UI\UI.ActivationKey.pas',
  UI.Button in 'Source\UI\UI.Button.pas' {UIButton: TFrame},
  UI.Controls in 'Source\UI\UI.Controls.pas',
  UI.Input in 'Source\UI\UI.Input.pas' {UIInput: TFrame},
  UI.Texts in '..\FrontendShared\Source\UI\UI.Texts.pas',
  UI.Theme in '..\FrontendShared\Source\UI\UI.Theme.pas';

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
