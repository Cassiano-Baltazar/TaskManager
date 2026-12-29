/// <summary> The only window: it holds the screens and shows the one the controller asks for. </summary>
unit Views.Main;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Forms, FMX.Types, Controllers.App,
  Views.Login, Views.Home, App.Composition, FMX.Controls;

type
  TMainForm = class(TForm, IAppView)
    HomeView: THomeView;
    LoginView: TLoginView;
    procedure FormShown(Sender: TObject);
    procedure SafeAreaChanged(Sender: TObject; const AInsets: TRectF);
    procedure FormClosed(Sender: TObject; var Action: TCloseAction);
    procedure KeyboardShown(Sender: TObject; KeyboardVisible: Boolean; const Bounds: TRect);
    procedure KeyboardHidden(Sender: TObject; KeyboardVisible: Boolean; const Bounds: TRect);
    procedure FormDeactivated(Sender: TObject);
    procedure KeyPressed(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
    procedure KeyReleased(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
  private
    FApp: TAppComposition;
    FStarted: Boolean;
    FEscapePressed: Boolean;
    FIsEscapeHeld: Boolean;
    procedure ApplyTheme;
    procedure SignOutClick(Sender: TObject);
    { IAppView }
    procedure ShowLogin;
    procedure ShowHome(const UserName: string);
  protected
    /// <summary> A test stands in for what reaches outside the app. </summary>
    function CreateServices: TAppServices; virtual;
    function KeyboardIsVisible: Boolean; virtual;
    /// <summary> What the back button does when there is nothing to close. </summary>
    procedure LeaveApp; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    /// <summary> Another button lets the capture go, so a drag cannot go on. </summary>
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; AFormX, AFormY: Single;
      DoClick: Boolean = True); override;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.fmx}

uses
  FMX.Platform, FMX.VirtualKeyboard, UI.Theme, UI.Texts, UI.SystemBars, UI.ActivationKey,
  UI.Controls;

constructor TMainForm.Create(AOwner: TComponent);
var
  Views: TAppViews;
begin
  inherited;
  ApplyTheme;
  HomeView.OnSignOut := SignOutClick;
  Views.App := Self;
  Views.Login := LoginView;
  Views.TaskList := HomeView.ListView;
  Views.Board := HomeView.BoardView;
  Views.TaskScreen := HomeView.ScreenView;
  Views.DeleteQuestion := HomeView.DeleteView;
  Views.Editor := HomeView.EditorView;
  Views.Notifier := HomeView.Notifier;
  Views.Report := HomeView.ReportView;
  FApp := TAppComposition.Create(Views, CreateServices);
  LoginView.Attach(FApp.Login);
  HomeView.Attach(FApp.TaskList, FApp.TaskActions, FApp.TaskEditor);
  HomeView.AttachBoard(FApp.TaskScreen, FApp.Board);
  HomeView.AttachReport(FApp.Report);
end;

function TMainForm.CreateServices: TAppServices;
begin
  Result := TAppServices.ForTheDevice;
end;

procedure TMainForm.ApplyTheme;
begin
  Caption := STextAppTitle;
  ClientWidth := WidthWindow;
  ClientHeight := HeightWindow;
  Fill.Color := ColorBackground;
end;

// The controllers let go of the views before the views are destroyed.
destructor TMainForm.Destroy;
begin
  FApp.Free;
  inherited;
end;

// The window goes away at once, even if the app still waits for a call to end.
procedure TMainForm.FormClosed(Sender: TObject; var Action: TCloseAction);
begin
  Hide;
end;

procedure TMainForm.FormShown(Sender: TObject);
begin
  if FStarted then
    Exit;
  FStarted := True;
  AdaptSystemWindow(Self);
  FApp.App.Start;
end;

// The screens stay clear of the system bars and cutouts when the app draws behind them. The
// insets are zero where the system already keeps the window clear.
procedure TMainForm.SafeAreaChanged(Sender: TObject; const AInsets: TRectF);
begin
  Padding.Rect := AInsets;
end;

procedure TMainForm.KeyboardShown(Sender: TObject; KeyboardVisible: Boolean;
  const Bounds: TRect);
begin
  LoginView.KeyboardChanged(Bounds.Height);
  HomeView.KeyboardChanged(Bounds.Height);
end;

procedure TMainForm.KeyboardHidden(Sender: TObject; KeyboardVisible: Boolean;
  const Bounds: TRect);
begin
  LoginView.KeyboardChanged(0);
  HomeView.KeyboardChanged(0);
end;

function TMainForm.KeyboardIsVisible: Boolean;
var
  Keyboard: IFMXVirtualKeyboardService;
begin
  Result := TPlatformServices.Current.SupportsPlatformService(IFMXVirtualKeyboardService,
    Keyboard) and (TVirtualKeyboardState.Visible in Keyboard.VirtualKeyboardState);
end;

procedure TMainForm.LeaveApp;
begin
  MoveToBackground;
end;

procedure TMainForm.MouseUp(Button: TMouseButton; Shift: TShiftState; AFormX,
  AFormY: Single; DoClick: Boolean);
begin
  inherited;
  if Button <> TMouseButton.mbLeft then
    HomeView.CancelDrag;
end;

// A held Escape repeats the key-down: only the first counts, or what it closes would be followed
// by what is under it.
// While a card is dragged, Escape returns it before it means anything else, and no other key
// reaches the controls under it.
procedure TMainForm.KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
var
  IsTab: Boolean;
begin
  if Key = vkEscape then
  begin
    if FIsEscapeHeld then
    begin
      Key := 0;
      KeyChar := #0;
      Exit;
    end;
    FIsEscapeHeld := True;
  end;
  if not HomeView.IsDragging then
  begin
    IsTab := Key = vkTab;
    inherited;
    if IsTab and (Focused <> nil) then
      ScrollIntoView(TControl(Focused.GetObject));
    Exit;
  end;
  if Key = vkEscape then
    HomeView.CancelDrag;
  Key := 0;
  KeyChar := #0;
end;

// Here and not in KeyReleased, which is not called when a control uses the key.
procedure TMainForm.KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if Key = vkEscape then
    FIsEscapeHeld := False;
  inherited;
end;

// Heard only when no control used the key: an open list closes on Escape and keeps it.
procedure TMainForm.KeyPressed(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if Key = vkEscape then
    FEscapePressed := True;
end;

// Keys held now are released in another window.
procedure TMainForm.FormDeactivated(Sender: TObject);
begin
  TActivationKey.Release;
  FEscapePressed := False;
  FIsEscapeHeld := False;
  HomeView.CancelDrag;
end;

// The back button of Android, and Escape, close what is on top. With nothing there, back leaves
// the app running behind, so that the session is not lost.
procedure TMainForm.KeyReleased(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
var
  Closed: Boolean;
begin
  // The action key of the Android keyboard sends the up with what the field left of the down:
  // nothing.
  if (Key = vkReturn) or (Key = vkSpace) or (KeyChar = ' ') or ((Key = 0) and (KeyChar = #0)) then
    TActivationKey.Release;
  if (Key <> vkHardwareBack) and ((Key <> vkEscape) or not FEscapePressed) then
    Exit;
  FEscapePressed := False;
  // The first back only takes the keyboard away, which FMX does when the key is left alone.
  if (Key = vkHardwareBack) and KeyboardIsVisible then
    Exit;
  Closed := HomeView.Visible and HomeView.HandleBack;
  if not Closed and (Key = vkHardwareBack) then
    LeaveApp;
  if Closed or (Key = vkHardwareBack) then
    Key := 0;
end;

procedure TMainForm.SignOutClick(Sender: TObject);
begin
  FApp.App.SignOut;
end;

procedure TMainForm.ShowLogin;
begin
  HomeView.Visible := False;
  LoginView.Visible := True;
end;

procedure TMainForm.ShowHome(const UserName: string);
begin
  LoginView.Visible := False;
  HomeView.Visible := True;
  HomeView.ShowUser(UserName);
end;

end.
