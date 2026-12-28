/// <summary> Toast, design system section 3.7: one at a time, at the bottom of its parent. </summary>
unit UI.Toast;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, UI.Button,
  Controllers.Messages;

type
  TUIToast = class(TFrame, INotifier)
    Surface: TRectangle;
    IconPath: TPath;
    MessageText: TText;
    CloseButton: TUIButton;
    HideTimer: TTimer;
    procedure CloseClick(Sender: TObject);
    procedure HideTimerElapsed(Sender: TObject);
  private
    FBottomInset: Single;
    FOnFocusLost: TNotifyEvent;
    FFocusReturn: TControl;
    procedure Present(Fill: TAlphaColor; const Icon, Text: string; Closable: Boolean;
      DurationMs: Integer);
    { INotifier }
    procedure Success(const Text: string);
    procedure Error(const Text: string);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    /// <summary> Puts the toast at the bottom center of its parent. </summary>
    procedure Arrange;
    procedure Dismiss;
    /// <summary> What the screen keeps at its bottom and the toast stays above. </summary>
    property BottomInset: Single read FBottomInset write FBottomInset;
    /// <summary> The toast went away with the focus on its close button. </summary>
    property OnFocusLost: TNotifyEvent read FOnFocusLost write FOnFocusLost;
    /// <summary> Then: where the focus was before the pointer took it; nil if the keys did.
    /// </summary>
    property FocusReturn: TControl read FFocusReturn;
  end;

implementation

{$R *.fmx}

uses
  System.Math, UI.Theme, UI.Texts, UI.Controls, UI.Icons;

const
  SuccessDurationMs = 4000;
  ErrorDurationMs = 6000;
  SpaceIconAndText = SizeIcon + Space2;

constructor TUIToast.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the button from the Tab key.
  Surface.TabOrder := 0;
  CloseButton.SetupIcon(IconClose, STextActionClose);
  CloseButton.IconPath.Fill.Color := ColorOnPrimary;
  // The primary color would not show on the red of the toast.
  CloseButton.FocusRing.Stroke.Color := ColorOnPrimary;
  MessageText.TextSettings.Font.Size := FontSizeLabel;
  MessageText.TextSettings.FontColor := ColorOnPrimary;
end;

function TUIToast.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIToast.Success(const Text: string);
begin
  Present(ColorSuccess, IconCheck, Text, False, SuccessDurationMs);
end;

procedure TUIToast.Error(const Text: string);
begin
  Present(ColorDanger, IconError, Text, True, ErrorDurationMs);
end;

procedure TUIToast.Present(Fill: TAlphaColor; const Icon, Text: string; Closable: Boolean;
  DurationMs: Integer);
begin
  Surface.Fill.Color := Fill;
  SetIcon(IconPath, Icon, ColorOnPrimary);
  MessageText.Text := Text;
  CloseButton.Visible := Closable;
  Visible := True;
  Arrange;
  BringToFront;
  HideTimer.Enabled := False;
  HideTimer.Interval := DurationMs;
  HideTimer.Enabled := True;
end;

procedure TUIToast.Arrange;
var
  ToastWidth, TextWidth, TextHeight, ToastHeight, Right: Single;
begin
  if not (Parent is TControl) then
    Exit;
  ToastWidth := Min(WidthDialog, TControl(Parent).Width - 2 * Space4);
  Right := Space3;
  if CloseButton.Visible then
    Right := Space2 + TouchTargetMin;
  TextWidth := ToastWidth - Space3 - SpaceIconAndText - Right;
  TextHeight := Max(LineHeightLabel,
    WrappedHeight(MessageText.Text, FontSizeLabel, TextWidth));
  ToastHeight := Max(TextHeight + 2 * Space3, HeightControl);
  SetBounds((TControl(Parent).Width - ToastWidth) / 2,
    TControl(Parent).Height - FBottomInset - Space4 - ToastHeight, ToastWidth, ToastHeight);
  IconPath.SetBounds(Space3, (ToastHeight - SizeIcon) / 2, SizeIcon, SizeIcon);
  MessageText.SetBounds(Space3 + SpaceIconAndText, (ToastHeight - TextHeight) / 2, TextWidth,
    TextHeight);
  CloseButton.SetBounds(ToastWidth - TouchTargetMin, (ToastHeight - HeightControl) / 2,
    TouchTargetMin, HeightControl);
end;

procedure TUIToast.Dismiss;
var
  HadFocus: Boolean;
begin
  HideTimer.Enabled := False;
  HadFocus := CloseButton.IsFocused;
  // Read before the button loses the focus and forgets it.
  FFocusReturn := CloseButton.FocusedBefore;
  Visible := False;
  if HadFocus and Assigned(FOnFocusLost) then
    FOnFocusLost(Self);
end;

procedure TUIToast.CloseClick(Sender: TObject);
begin
  Dismiss;
end;

procedure TUIToast.HideTimerElapsed(Sender: TObject);
begin
  Dismiss;
end;

end.
