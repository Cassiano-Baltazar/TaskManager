/// <summary> The signed-in screen: the app bar with the view switch, design system sections 3.10
/// and 3.11, the task list or the board, and what comes over them: the Report screen, the
/// editor and the delete question. </summary>
unit Views.Home;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, UI.Button, UI.Surface,
  UI.Toast, UI.DeleteDialog, Views.TaskList, Views.TaskBoard, Views.TaskEditor, Views.Report,
  Models.ViewMode, Controllers.TaskList, Controllers.TaskBoard, Controllers.TaskScreen,
  Controllers.TaskActions, Controllers.TaskEditor, Controllers.TaskReport, Controllers.Messages;

type
  THomeView = class(TFrame, ITaskScreenView)
    AppBar: TPanel;
    TitleText: TLabel;
    ListSegment: TButton;
    BoardSegment: TButton;
    UserNameText: TLabel;
    SignOutButton: TButton;
    TaskList: TTaskListView;
    Board: TTaskBoardView;
    Scrim: TPanel;
    Editor: TTaskEditorView;
    DeleteDialog: TUIDeleteDialog;
    ReportScreen: TReportView;
    Toast: TUIToast;
    procedure SignOutClick(Sender: TObject);
    procedure AppBarResize(Sender: TObject);
    procedure SegmentClick(Sender: TObject);
  private
    FActions: ITaskActionsController;
    FEditorController: ITaskEditorController;
    FScreen: ITaskScreenController;
    FReport: ITaskReportController;
    FViewMode: TTaskViewMode;
    FOnSignOut: TNotifyEvent;
    procedure ApplyTheme;
    procedure PlaceBarParts;
    procedure PlaceToast;
    procedure ToastFocusLost(Sender: TObject);
    procedure OverlayShownChanged(Sender: TObject);
    procedure PlaceOverlays;
    procedure RestoreViewFocus;
    procedure ReportClick(Sender: TObject);
    procedure FocusReportButton;
    { ITaskScreenView }
    procedure ShowViewMode(Mode: TTaskViewMode);
  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Attach(const List: ITaskListController; const Actions: ITaskActionsController;
      const EditorController: ITaskEditorController);
    /// <summary> After Attach. </summary>
    procedure AttachBoard(const Screen: ITaskScreenController;
      const BoardController: ITaskBoardController);
    procedure AttachReport(const Controller: ITaskReportController);
    function ReportView: IReportView;
    procedure ShowUser(const UserName: string);
    function ListView: ITaskListView;
    function BoardView: ITaskBoardView;
    function ScreenView: ITaskScreenView;
    function Notifier: INotifier;
    function DeleteQuestion: IDeleteView;
    function EditorView: ITaskEditorView;
    /// <summary> The Escape key: cancels a drag, or what is over the screen, if anything is.
    /// </summary>
    procedure CancelOverlay;
    /// <summary> The window is left: a card being dragged returns. </summary>
    procedure CancelDrag;
    property OnSignOut: TNotifyEvent read FOnSignOut write FOnSignOut;
  end;

implementation

{$R *.dfm}

uses
  Vcl.Graphics, UI.Theme, UI.Texts, UI.Drawing, UI.Controls;

constructor THomeView.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
  Toast.OnFocusLost := ToastFocusLost;
  Editor.OnShownChanged := OverlayShownChanged;
  DeleteDialog.OnShownChanged := OverlayShownChanged;
  ReportScreen.OnShownChanged := OverlayShownChanged;
  TaskList.Toolbar.OnReport := ReportClick;
  Board.Toolbar.OnReport := ReportClick;
end;

procedure THomeView.ApplyTheme;
begin
  Color := ToColor(ColorBackground);
  AppBar.SetupBar(ColorSurface, ColorBorder);
  Scrim.SetupScrim(ColorScrim);
  TitleText.Caption := STextAppTitle;
  TitleText.Font.Height := -ScaleValue(FontSizeTitle);
  TitleText.Font.Style := [fsBold];
  TitleText.Font.Color := ToColor(ColorText);
  UserNameText.Font.Height := -ScaleValue(FontSizeLabel);
  UserNameText.Font.Color := ToColor(ColorTextMuted);
  SignOutButton.Setup(btSecondary, STextAppBarSignOut);
  ListSegment.SetupSegment(STextViewList, True);
  BoardSegment.SetupSegment(STextViewBoard, False);
  ListSegment.Selected := True;
end;

procedure THomeView.Attach(const List: ITaskListController;
  const Actions: ITaskActionsController; const EditorController: ITaskEditorController);
begin
  FActions := Actions;
  FEditorController := EditorController;
  TaskList.Attach(List, Actions, EditorController);
  Editor.Attach(EditorController);
  DeleteDialog.Attach(Actions);
end;

procedure THomeView.AttachBoard(const Screen: ITaskScreenController;
  const BoardController: ITaskBoardController);
begin
  FScreen := Screen;
  Board.Attach(BoardController, FActions, FEditorController);
end;

procedure THomeView.AttachReport(const Controller: ITaskReportController);
begin
  FReport := Controller;
  ReportScreen.Attach(Controller);
end;

function THomeView.ReportView: IReportView;
begin
  Result := ReportScreen;
end;

procedure THomeView.ReportClick(Sender: TObject);
begin
  FReport.Show;
end;

procedure THomeView.FocusReportButton;
begin
  if FViewMode = vmBoard then
    FocusIfPossible(Board.Toolbar.ReportButton)
  else
    FocusIfPossible(TaskList.Toolbar.ReportButton);
end;

procedure THomeView.ShowUser(const UserName: string);
begin
  UserNameText.Caption := UserName;
  PlaceBarParts;
  // What was told to the last user is not for this one.
  Toast.Dismiss;
  PlaceOverlays;
  TaskList.StartSession;
  Board.StartSession;
end;

function THomeView.ListView: ITaskListView;
begin
  Result := TaskList;
end;

function THomeView.BoardView: ITaskBoardView;
begin
  Result := Board;
end;

function THomeView.ScreenView: ITaskScreenView;
begin
  Result := Self;
end;

procedure THomeView.ShowViewMode(Mode: TTaskViewMode);
begin
  // The view left behind forgets its focus, so that it stays on the segment pressed.
  if Mode <> FViewMode then
    if Mode = vmBoard then
      TaskList.Leave
    else
      Board.Leave;
  FViewMode := Mode;
  ListSegment.Selected := Mode = vmList;
  BoardSegment.Selected := Mode = vmBoard;
  TaskList.Visible := Mode = vmList;
  Board.Visible := Mode = vmBoard;
  // The view that was hidden while the window changed has not been arranged.
  if Mode = vmBoard then
    Board.Arrange;
end;

procedure THomeView.SegmentClick(Sender: TObject);
begin
  if Sender = BoardSegment then
    FScreen.Select(vmBoard)
  else
    FScreen.Select(vmList);
end;

function THomeView.Notifier: INotifier;
begin
  Result := Toast;
end;

function THomeView.DeleteQuestion: IDeleteView;
begin
  Result := DeleteDialog;
end;

function THomeView.EditorView: ITaskEditorView;
begin
  Result := Editor;
end;

// What is covered is disabled, so that neither the keys nor the pointer reach it; its parts keep
// their look, as they are not disabled themselves.
procedure THomeView.OverlayShownChanged(Sender: TObject);
var
  Covered: Boolean;
begin
  Covered := Editor.Visible or DeleteDialog.Visible or ReportScreen.Visible;
  if Covered then
    Board.CancelDrag;
  // The Report screen is one of its own: nothing shows through around it.
  Scrim.Visible := Editor.Visible or DeleteDialog.Visible;
  AppBar.Enabled := not Covered;
  TaskList.Enabled := not Covered;
  Board.Enabled := not Covered;
  if Covered then
    Exit;
  if Sender = ReportScreen then
    FocusReportButton
  else
    RestoreViewFocus;
end;

procedure THomeView.RestoreViewFocus;
begin
  if FViewMode = vmBoard then
    Board.RestoreFocus
  else
    TaskList.RestoreFocus;
end;

procedure THomeView.CancelDrag;
begin
  Board.CancelDrag;
end;

procedure THomeView.CancelOverlay;
begin
  if Board.IsDragging then
    CancelDrag
  else if DeleteDialog.Visible then
    DeleteDialog.Cancel
  else if Editor.Visible then
    Editor.Cancel
  else if ReportScreen.Visible then
    FReport.Escape;
end;

// A screen that was hidden while the window changed has not placed them.
procedure THomeView.PlaceOverlays;
begin
  if (csLoading in ComponentState) or (DeleteDialog = nil) then
    Exit;
  Scrim.SetBounds(0, 0, ClientWidth, ClientHeight);
  ReportScreen.SetBounds(0, 0, ClientWidth, ClientHeight);
  ReportScreen.Arrange;
  Editor.Arrange;
  if DeleteDialog.Visible then
    DeleteDialog.Arrange;
end;

// Back to where it was before the toast was closed; if not, to what is on top.
procedure THomeView.ToastFocusLost(Sender: TObject);
begin
  if (Toast.FocusReturn <> nil) and Toast.FocusReturn.CanFocus then
    FocusIfPossible(Toast.FocusReturn)
  else if DeleteDialog.Visible then
    FocusIfPossible(DeleteDialog.CancelButton)
  else if Editor.Visible then
    FocusIfPossible(Editor.CancelButton)
  else if ReportScreen.Visible then
    FocusIfPossible(ReportScreen.GenerateButton)
  else
    RestoreViewFocus;
end;

procedure THomeView.Resize;
begin
  inherited;
  PlaceOverlays;
  PlaceToast;
end;

procedure THomeView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  PlaceOverlays;
  PlaceToast;
end;

procedure THomeView.AppBarResize(Sender: TObject);
begin
  PlaceBarParts;
end;

// Name and Sign out stay at the right. Anchors and resize events are lost on a screen that is
// hidden while the window changes, so this also runs when the screen is shown.
procedure THomeView.PlaceBarParts;
var
  Right, Top: Integer;
begin
  if csLoading in ComponentState then
    Exit;
  // The view switch stands right after the title.
  TitleText.Width := WidthOfText(TitleText.Caption, TitleText.Font);
  Top := (ScaleValue(HeightAppBar) - ScaleValue(HeightControl)) div 2;
  ListSegment.SetBounds(TitleText.BoundsRect.Right + ScaleValue(Space2), Top,
    ScaleValue(WidthSegment), ScaleValue(HeightControl));
  BoardSegment.SetBounds(ListSegment.BoundsRect.Right, Top, ScaleValue(WidthSegment),
    ScaleValue(HeightControl));
  Right := AppBar.Width - ScaleValue(Space4);
  SignOutButton.Left := Right - SignOutButton.Width;
  UserNameText.Left := SignOutButton.Left - ScaleValue(Space3) - UserNameText.Width;
end;

procedure THomeView.PlaceToast;
begin
  if (csLoading in ComponentState) or (Toast = nil) then
    Exit;
  if Toast.Visible then
    Toast.Arrange;
end;

procedure THomeView.SignOutClick(Sender: TObject);
begin
  if Assigned(FOnSignOut) then
    FOnSignOut(Self);
end;

end.
