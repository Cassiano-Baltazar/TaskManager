/// <summary> The signed-in screen: the app bar with the view switch, design system sections
/// 3.10 and 3.11, the task list or the board, and what comes over them. The layout is in the
/// .fmx; its colours and texts are samples: ApplyTheme gives the real ones. </summary>
unit Views.Home;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, UI.Button, UI.DeleteDialog,
  UI.Toast, Views.TaskList, Views.TaskBoard, Views.TaskEditor, Views.Report, Models.ViewMode,
  Controllers.TaskReport,
  Controllers.TaskList, Controllers.TaskBoard, Controllers.TaskScreen, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.Messages;

type
  THomeView = class(TFrame, ITaskScreenView)
    Background: TRectangle;
    AppBar: TRectangle;
    TitleText: TText;
    ListSegment: TUIButton;
    BoardSegment: TUIButton;
    UserNameText: TText;
    SignOutButton: TUIButton;
    SignOutIconButton: TUIButton;
    TaskList: TTaskListView;
    Board: TTaskBoardView;
    ReportScreen: TReportView;
    Editor: TTaskEditorView;
    Dialog: TUIDeleteDialog;
    Toast: TUIToast;
    procedure SignOutClick(Sender: TObject);
    procedure SegmentClick(Sender: TObject);
  private
    FActions: ITaskActionsController;
    FEditorController: ITaskEditorController;
    FScreen: ITaskScreenController;
    FReport: ITaskReportController;
    FViewMode: TTaskViewMode;
    FOnSignOut: TNotifyEvent;
    FKeyboardHeight: Single;
    procedure PlaceToast;
    procedure ToastFocusLost(Sender: TObject);
    procedure CancelDeleteClick(Sender: TObject);
    procedure ConfirmDeleteClick(Sender: TObject);
    procedure OverlayShownChanged(Sender: TObject);
    procedure ApplyTheme;
    procedure FollowWidth;
    procedure PlaceSegments;
    procedure RestoreViewFocus;
    procedure ReportClick(Sender: TObject);
    procedure FocusReportButton;
    { ITaskScreenView }
    procedure ShowViewMode(Mode: TTaskViewMode);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The screen of a user who has just signed in; it must be visible. </summary>
    procedure ShowUser(const UserName: string);
    procedure Attach(const List: ITaskListController; const Actions: ITaskActionsController;
      const EditorController: ITaskEditorController);
    /// <summary> After Attach. </summary>
    procedure AttachBoard(const Screen: ITaskScreenController;
      const BoardController: ITaskBoardController);
    procedure AttachReport(const Controller: ITaskReportController);
    function ReportView: IReportView;
    function ListView: ITaskListView;
    function BoardView: ITaskBoardView;
    function ScreenView: ITaskScreenView;
    function DeleteView: IDeleteView;
    function EditorView: ITaskEditorView;
    function Notifier: INotifier;
    procedure KeyboardChanged(KeyboardHeight: Single);
    /// <summary> The back button and Escape: closes what is on top of the list; false when
    /// there was nothing. </summary>
    function HandleBack: Boolean;
    function IsDragging: Boolean;
    procedure CancelDrag;
    property OnSignOut: TNotifyEvent read FOnSignOut write FOnSignOut;
  end;

implementation

{$R *.fmx}

uses
  System.Math, UI.Theme, UI.Texts, UI.Controls, UI.Icons;

type
  // The bar under the scrim is disabled, so that the keys do not reach it, but not greyed.
  TControlAccess = class(TControl);

constructor THomeView.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide its buttons from the Tab key.
  AppBar.TabOrder := 0;
  TControlAccess(AppBar).DisabledOpacity := 1;
  Dialog.OnCancel := CancelDeleteClick;
  Dialog.OnConfirm := ConfirmDeleteClick;
  Dialog.OnShownChanged := OverlayShownChanged;
  Editor.OnShownChanged := OverlayShownChanged;
  ReportScreen.OnShownChanged := OverlayShownChanged;
  TaskList.Toolbar.OnReport := ReportClick;
  Board.Toolbar.OnReport := ReportClick;
  Toast.OnFocusLost := ToastFocusLost;
  ApplyTheme;
  FollowWidth;
end;

procedure THomeView.ApplyTheme;
begin
  Background.Fill.Color := ColorBackground;
  AppBar.Fill.Color := ColorSurface;
  AppBar.Stroke.Color := ColorBorder;
  TitleText.Text := STextAppTitle;
  TitleText.TextSettings.Font.Size := FontSizeTitle;
  TitleText.TextSettings.FontColor := ColorText;
  SetBold(TitleText);
  UserNameText.TextSettings.Font.Size := FontSizeLabel;
  UserNameText.TextSettings.FontColor := ColorTextMuted;
  SignOutButton.Setup(btSecondary, STextAppBarSignOut);
  SignOutIconButton.SetupIcon(IconLogout, STextAppBarSignOut);
  ListSegment.SetupSegment(STextViewList, True);
  BoardSegment.SetupSegment(STextViewBoard, False);
  ListSegment.Selected := True;
  PlaceSegments;
end;

// Right after the title, at the same place on every width.
procedure THomeView.PlaceSegments;
begin
  TitleText.Width := TextWidth(TitleText);
  ListSegment.SetBounds(AppBar.Padding.Left + TitleText.Width + Space2,
    (HeightAppBar - HeightControl) / 2, WidthSegment, HeightControl);
  BoardSegment.SetBounds(ListSegment.Position.X + WidthSegment, ListSegment.Position.Y,
    WidthSegment, HeightControl);
end;

procedure THomeView.Resize;
begin
  inherited;
  FollowWidth;
  PlaceToast;
end;

// The breakpoint: the name and a text button on the desktop, an icon on the phone.
procedure THomeView.FollowWidth;
var
  IsDesktop: Boolean;
begin
  if (csLoading in ComponentState) or (SignOutIconButton = nil) then
    Exit;
  IsDesktop := Width >= BreakpointDesktop;
  // Aligned right, they are ordered by where they are, and a name that was hidden is still
  // where a wider screen had it: far left puts it back before the button.
  if IsDesktop then
    UserNameText.Position.X := 0;
  SignOutButton.Visible := IsDesktop;
  UserNameText.Visible := IsDesktop;
  SignOutIconButton.Visible := not IsDesktop;
end;

procedure THomeView.ShowUser(const UserName: string);
begin
  UserNameText.Text := UserName;
  // What was told to the last user is not for this one.
  Toast.Dismiss;
  TaskList.StartSession;
  Board.StartSession;
end;

procedure THomeView.Attach(const List: ITaskListController;
  const Actions: ITaskActionsController; const EditorController: ITaskEditorController);
begin
  FActions := Actions;
  FEditorController := EditorController;
  TaskList.Attach(List, Actions, EditorController);
  Editor.Attach(EditorController);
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
  if not ParentedVisible then
    Exit;
  if FViewMode = vmBoard then
    Board.Toolbar.FocusReport
  else
    TaskList.Toolbar.FocusReport;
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
end;

procedure THomeView.SegmentClick(Sender: TObject);
begin
  if Sender = BoardSegment then
    FScreen.Select(vmBoard)
  else
    FScreen.Select(vmList);
end;

function THomeView.DeleteView: IDeleteView;
begin
  Result := Dialog;
end;

function THomeView.EditorView: ITaskEditorView;
begin
  Result := Editor;
end;

function THomeView.Notifier: INotifier;
begin
  Result := Toast;
end;

procedure THomeView.KeyboardChanged(KeyboardHeight: Single);
begin
  FKeyboardHeight := KeyboardHeight;
  TaskList.KeyboardChanged(KeyboardHeight);
  Board.KeyboardChanged(KeyboardHeight);
  Editor.KeyboardChanged(KeyboardHeight);
  ReportScreen.KeyboardChanged(KeyboardHeight);
  PlaceToast;
end;

// Above what covers the bottom: the bar of the phone and the keyboard. The bar of the list stays
// behind the keyboard; the one of the editor goes up with it.
procedure THomeView.PlaceToast;
var
  Bar: Single;
begin
  if (csLoading in ComponentState) or (Toast = nil) or (Editor = nil) then
    Exit;
  Bar := IfThen(Width >= BreakpointDesktop, 0, HeightBottomBar);
  if ReportScreen.Visible then
    Toast.BottomInset := FKeyboardHeight
  else if Editor.Visible then
    Toast.BottomInset := FKeyboardHeight + Bar
  else
    Toast.BottomInset := Max(FKeyboardHeight, Bar);
  if Toast.Visible then
    Toast.Arrange;
end;

// Back to where it was when the pointer closed the toast; if not, where the list wants it.
procedure THomeView.ToastFocusLost(Sender: TObject);
var
  Previous: TControl;
begin
  Previous := Toast.FocusReturn;
  if (Previous <> nil) and Previous.ParentedVisible and Previous.AbsoluteEnabled then
    Previous.SetFocus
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

function THomeView.IsDragging: Boolean;
begin
  Result := Board.IsDragging;
end;

procedure THomeView.CancelDrag;
begin
  Board.CancelDrag;
end;

// The order of what lies on top: the dialog, the editor, a calendar, the report, the filter
// panel.
function THomeView.HandleBack: Boolean;
begin
  if Dialog.Visible then
  begin
    FActions.CancelDelete;
    Exit(True);
  end;
  if Editor.HandleBack then
    Exit(True);
  if ReportScreen.Visible then
  begin
    if not ReportScreen.CloseCalendar then
      FReport.Escape;
    Exit(True);
  end;
  if FViewMode = vmBoard then
    Result := Board.CloseCalendar or Board.CloseFilters
  else
    Result := TaskList.CloseCalendar or TaskList.CloseFilters;
end;

procedure THomeView.CancelDeleteClick(Sender: TObject);
begin
  FActions.CancelDelete;
end;

procedure THomeView.ConfirmDeleteClick(Sender: TObject);
begin
  FActions.ConfirmDelete;
end;

// What is covered cannot be reached by the keys either.
procedure THomeView.OverlayShownChanged(Sender: TObject);
var
  Covered: Boolean;
begin
  Covered := Dialog.Visible or Editor.Visible or ReportScreen.Visible;
  AppBar.Enabled := not Covered;
  TaskList.Enabled := not Covered;
  Board.Enabled := not Covered;
  PlaceToast;
  if Covered then
    Exit;
  if Sender = ReportScreen then
    FocusReportButton
  else
    RestoreViewFocus;
end;

procedure THomeView.SignOutClick(Sender: TObject);
begin
  if Assigned(FOnSignOut) then
    FOnSignOut(Self);
end;

end.
