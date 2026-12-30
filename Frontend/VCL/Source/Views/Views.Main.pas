/// <summary> The only window: it holds the screens and shows the one the controller asks for. </summary>
unit Views.Main;

interface

uses
  System.Classes, System.SysUtils, Winapi.Windows, Vcl.Controls, Vcl.Forms, Vcl.AppEvnts,
  Vcl.StdCtrls, Vcl.WinXCalendars, UI.DatePicker,
  Views.Login, Views.Home, Controllers.App, App.Composition;

type
  TMainForm = class(TForm, IAppView)
    HomeView: THomeView;
    LoginView: TLoginView;
    ApplicationEvents: TApplicationEvents;
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ApplicationDeactivate(Sender: TObject);
    procedure ApplicationShowHint(var HintStr: string; var CanShow: Boolean;
      var HintInfo: Vcl.Controls.THintInfo);
  private
    FApp: TAppComposition;
    FStarted: Boolean;
    /// <summary> Down since its last release: the repeats of a held key act no more. </summary>
    FIsEscapeHeld: Boolean;
    procedure ApplyTheme;
    procedure FitToWorkArea;
    /// <summary> A list or a calendar, which closes on Escape by itself. </summary>
    function HasOpenDropDown: Boolean;
    procedure SignOutClick(Sender: TObject);
    { IAppView }
    procedure ShowLogin;
    procedure ShowHome(const UserName: string);
  protected
    /// <summary> A test stands in for what reaches outside the app. </summary>
    function CreateServices: TAppServices; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

uses
  System.Math, UI.Theme, UI.Texts, UI.Drawing, UI.ActivationKey;

const
  // In units of 96 PPI; smaller than this the list and the toolbar do not fit.
  MinClientWidth = 900;
  MinClientHeight = 440;

constructor TMainForm.Create(AOwner: TComponent);
var
  Views: TAppViews;
begin
  inherited;
  ApplyTheme;
  FitToWorkArea;
  HomeView.OnSignOut := SignOutClick;
  Views := Default(TAppViews);
  Views.App := Self;
  Views.Login := LoginView;
  Views.TaskList := HomeView.ListView;
  Views.Board := HomeView.BoardView;
  Views.TaskScreen := HomeView.ScreenView;
  Views.DeleteQuestion := HomeView.DeleteQuestion;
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
  Color := ToColor(ColorBackground);
end;

// The design size, or what the screen has room for; never under the minimum.
procedure TMainForm.FitToWorkArea;
var
  FrameWidth, FrameHeight: Integer;
begin
  FrameWidth := Width - ClientWidth;
  FrameHeight := Height - ClientHeight;
  Constraints.MinWidth := ScaleValue(MinClientWidth) + FrameWidth;
  Constraints.MinHeight := ScaleValue(MinClientHeight) + FrameHeight;
  ClientWidth := Min(ScaleValue(WidthWindow), Screen.WorkAreaWidth - FrameWidth);
  ClientHeight := Min(ScaleValue(HeightWindow), Screen.WorkAreaHeight - FrameHeight);
end;

// The controllers let go of the views before the views are destroyed.
destructor TMainForm.Destroy;
begin
  FApp.Free;
  inherited;
end;

// The window goes away at once, even if the app still waits for a call to end.
procedure TMainForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Hide;
end;

procedure TMainForm.FormShow(Sender: TObject);
begin
  if FStarted then
    Exit;
  FStarted := True;
  FApp.App.Start;
end;

function TMainForm.HasOpenDropDown: Boolean;
begin
  Result := ((ActiveControl is TCustomCombo) and TCustomCombo(ActiveControl).DroppedDown) or
    ((ActiveControl is TCalendarPicker) and TCalendarPicker(ActiveControl).IsCalendarOpen);
end;

// An open list closes on Escape by itself. A held key does one thing only: the press that closed a
// list or cancelled must not, repeating, close what is behind as well.
procedure TMainForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  IsRepeat: Boolean;
begin
  if Key <> VK_ESCAPE then
    Exit;
  IsRepeat := FIsEscapeHeld;
  FIsEscapeHeld := True;
  if HasOpenDropDown then
    Exit;
  Key := 0;
  if not IsRepeat then
    HomeView.CancelOverlay;
end;

// A single-line edit beeps on Enter and Escape; an open list takes them.
procedure TMainForm.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if CharInSet(Key, [#13, #27]) and not HasOpenDropDown then
    Key := #0;
end;

procedure TMainForm.FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) or (Key = VK_SPACE) then
    TActivationKey.Release;
  if Key = VK_ESCAPE then
    FIsEscapeHeld := False;
end;

// Keys held now are released in another window, and so is the button that drags a card.
procedure TMainForm.ApplicationDeactivate(Sender: TObject);
begin
  TActivationKey.Release;
  FIsEscapeHeld := False;
  HomeView.CancelDrag;
end;

// VCL takes a "|" in a hint for the end of the text; the hint of a task is what its user wrote.
procedure TMainForm.ApplicationShowHint(var HintStr: string; var CanShow: Boolean;
  var HintInfo: Vcl.Controls.THintInfo);
begin
  if HintInfo.HintControl <> nil then
    HintStr := HintInfo.HintControl.Hint;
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
