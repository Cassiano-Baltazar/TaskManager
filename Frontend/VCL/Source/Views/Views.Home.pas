/// <summary> The signed-in screen: the app bar, design system section 3.10, the task list and what
/// comes over it. </summary>
unit Views.Home;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, UI.Button, UI.Surface,
  UI.Toast, UI.DeleteDialog, Views.TaskList, Views.TaskEditor, Controllers.TaskList,
  Controllers.TaskActions, Controllers.TaskEditor, Controllers.Messages;

type
  THomeView = class(TFrame)
    AppBar: TPanel;
    TitleText: TLabel;
    UserNameText: TLabel;
    SignOutButton: TButton;
    TaskList: TTaskListView;
    Scrim: TPanel;
    Editor: TTaskEditorView;
    DeleteDialog: TUIDeleteDialog;
    Toast: TUIToast;
    procedure SignOutClick(Sender: TObject);
    procedure AppBarResize(Sender: TObject);
  private
    FOnSignOut: TNotifyEvent;
    procedure ApplyTheme;
    procedure PlaceBarParts;
    procedure PlaceToast;
    procedure ToastFocusLost(Sender: TObject);
    procedure OverlayShownChanged(Sender: TObject);
    procedure PlaceOverlays;
  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Attach(const List: ITaskListController; const Actions: ITaskActionsController;
      const EditorController: ITaskEditorController);
    procedure ShowUser(const UserName: string);
    function ListView: ITaskListView;
    function Notifier: INotifier;
    function DeleteQuestion: IDeleteView;
    function EditorView: ITaskEditorView;
    /// <summary> The Escape key: cancels what is over the list, if anything is. </summary>
    procedure CancelOverlay;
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
end;

procedure THomeView.Attach(const List: ITaskListController;
  const Actions: ITaskActionsController; const EditorController: ITaskEditorController);
begin
  TaskList.Attach(List, Actions, EditorController);
  Editor.Attach(EditorController);
  DeleteDialog.Attach(Actions);
end;

procedure THomeView.ShowUser(const UserName: string);
begin
  UserNameText.Caption := UserName;
  PlaceBarParts;
  // What was told to the last user is not for this one.
  Toast.Dismiss;
  PlaceOverlays;
  TaskList.StartSession;
end;

function THomeView.ListView: ITaskListView;
begin
  Result := TaskList;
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
  Covered := Editor.Visible or DeleteDialog.Visible;
  Scrim.Visible := Covered;
  AppBar.Enabled := not Covered;
  TaskList.Enabled := not Covered;
  if not Covered then
    TaskList.RestoreFocus;
end;

procedure THomeView.CancelOverlay;
begin
  if DeleteDialog.Visible then
    DeleteDialog.Cancel
  else if Editor.Visible then
    Editor.Cancel;
end;

// A screen that was hidden while the window changed has not placed them.
procedure THomeView.PlaceOverlays;
begin
  if (csLoading in ComponentState) or (DeleteDialog = nil) then
    Exit;
  Scrim.SetBounds(0, 0, ClientWidth, ClientHeight);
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
  else
    TaskList.RestoreFocus;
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
  Right: Integer;
begin
  if csLoading in ComponentState then
    Exit;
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
