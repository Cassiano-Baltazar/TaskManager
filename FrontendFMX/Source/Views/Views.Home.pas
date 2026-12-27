/// <summary> The signed-in screen: the app bar, design system section 3.10, the task list and what
/// comes over it. The layout is in the .fmx; its colours and texts are samples: ApplyTheme gives
/// the real ones. </summary>
unit Views.Home;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, UI.Button, UI.DeleteDialog,
  UI.Toast, Views.TaskList, Views.TaskEditor, Controllers.TaskList, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.Messages;

type
  THomeView = class(TFrame)
    Background: TRectangle;
    AppBar: TRectangle;
    TitleText: TText;
    UserNameText: TText;
    SignOutButton: TUIButton;
    SignOutIconButton: TUIButton;
    TaskList: TTaskListView;
    Editor: TTaskEditorView;
    Dialog: TUIDeleteDialog;
    Toast: TUIToast;
    procedure SignOutClick(Sender: TObject);
  private
    FActions: ITaskActionsController;
    FOnSignOut: TNotifyEvent;
    FKeyboardHeight: Single;
    procedure PlaceToast;
    procedure ToastFocusLost(Sender: TObject);
    procedure CancelDeleteClick(Sender: TObject);
    procedure ConfirmDeleteClick(Sender: TObject);
    procedure OverlayShownChanged(Sender: TObject);
    procedure ApplyTheme;
    procedure FollowWidth;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The screen of a user who has just signed in; it must be visible. </summary>
    procedure ShowUser(const UserName: string);
    procedure Attach(const List: ITaskListController; const Actions: ITaskActionsController;
      const EditorController: ITaskEditorController);
    function ListView: ITaskListView;
    function DeleteView: IDeleteView;
    function EditorView: ITaskEditorView;
    function Notifier: INotifier;
    procedure KeyboardChanged(KeyboardHeight: Single);
    /// <summary> The back button and Escape: closes what is on top of the list; false when
    /// there was nothing. </summary>
    function HandleBack: Boolean;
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
end;

procedure THomeView.Attach(const List: ITaskListController;
  const Actions: ITaskActionsController; const EditorController: ITaskEditorController);
begin
  FActions := Actions;
  TaskList.Attach(List, Actions, EditorController);
  Editor.Attach(EditorController);
end;

function THomeView.ListView: ITaskListView;
begin
  Result := TaskList;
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
  Editor.KeyboardChanged(KeyboardHeight);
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
  if Editor.Visible then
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
    TaskList.RestoreFocus;
end;

// The order of what lies on top: the dialog, the editor, the filter panel.
function THomeView.HandleBack: Boolean;
begin
  if Dialog.Visible then
  begin
    FActions.CancelDelete;
    Exit(True);
  end;
  Result := Editor.HandleBack or TaskList.CloseFilters;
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
  Covered := Dialog.Visible or Editor.Visible;
  AppBar.Enabled := not Covered;
  TaskList.Enabled := not Covered;
  PlaceToast;
  if not Covered then
    TaskList.RestoreFocus;
end;

procedure THomeView.SignOutClick(Sender: TObject);
begin
  if Assigned(FOnSignOut) then
    FOnSignOut(Self);
end;

end.
