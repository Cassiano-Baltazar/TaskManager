/// <summary> Toast, design system section 3.7: one at a time, at the bottom of its parent. </summary>
unit UI.Toast;

interface

uses
  System.Classes, System.Types, System.UITypes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, UI.Button, UI.WrapLabel, Controllers.Messages;

type
  TUIToast = class(TFrame, INotifier)
    IconBox: TPaintBox;
    MessageText: TLabel;
    CloseButton: TButton;
    HideTimer: TTimer;
    procedure IconBoxPaint(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure HideTimerTimer(Sender: TObject);
  private
    FIcon: string;
    FOnFocusLost: TNotifyEvent;
    FFocusReturn: TWinControl;
    procedure Present(Fill: TAlphaColor; const Icon, Text: string; Closable: Boolean;
      DurationMs: Integer);
    { INotifier }
    procedure Success(const Text: string);
    procedure Error(const Text: string);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> Puts the toast at the bottom center of its parent. </summary>
    procedure Arrange;
    procedure Dismiss;
    /// <summary> The toast went away with the focus on its close button. </summary>
    property OnFocusLost: TNotifyEvent read FOnFocusLost write FOnFocusLost;
    /// <summary> Then: where the focus was before that button took it; nil if nowhere.
    /// </summary>
    property FocusReturn: TWinControl read FFocusReturn;
  end;

implementation

{$R *.dfm}

uses
  System.Math, UI.Theme, UI.Texts, UI.Drawing, UI.Controls, UI.Icons;

const
  SuccessDurationMs = 4000;
  ErrorDurationMs = 6000;

constructor TUIToast.Create(AOwner: TComponent);
begin
  inherited;
  CloseButton.SetupIcon(btIconOnDanger, IconClose, STextActionClose, STextActionClose);
  MessageText.Font.Height := -ScaleValue(FontSizeLabel);
  MessageText.Font.Color := ToColor(ColorOnPrimary);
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
  Color := ToColor(Fill);
  FIcon := Icon;
  MessageText.Caption := Text;
  CloseButton.Visible := Closable;
  Visible := True;
  Arrange;
  BringToFront;
  Invalidate;
  HideTimer.Enabled := False;
  HideTimer.Interval := DurationMs;
  HideTimer.Enabled := True;
end;

procedure TUIToast.Arrange;
var
  ToastWidth, TextLeft, TextWidth, TextHeight, ToastHeight, Right: Integer;
begin
  if Parent = nil then
    Exit;
  ToastWidth := Min(ScaleValue(WidthDialog), Parent.ClientWidth - 2 * ScaleValue(Space4));
  Right := ScaleValue(Space3);
  if CloseButton.Visible then
    Right := ScaleValue(Space2 + TouchTargetMin);
  TextLeft := ScaleValue(Space3 + SizeIcon + Space2);
  TextWidth := ToastWidth - TextLeft - Right;
  TextHeight := Max(ScaleValue(LineHeightLabel),
    WrappedHeight(MessageText.Caption, MessageText.Font, TextWidth));
  ToastHeight := Max(TextHeight + 2 * ScaleValue(Space3), ScaleValue(HeightControl));
  SetBounds((Parent.ClientWidth - ToastWidth) div 2,
    Parent.ClientHeight - ScaleValue(Space4) - ToastHeight, ToastWidth, ToastHeight);
  IconBox.SetBounds(ScaleValue(Space3), (ToastHeight - ScaleValue(SizeIcon)) div 2,
    ScaleValue(SizeIcon), ScaleValue(SizeIcon));
  MessageText.SetBounds(TextLeft, (ToastHeight - TextHeight) div 2, TextWidth, TextHeight);
  CloseButton.SetBounds(ToastWidth - ScaleValue(TouchTargetMin),
    (ToastHeight - ScaleValue(HeightControl)) div 2, ScaleValue(TouchTargetMin),
    ScaleValue(HeightControl));
  RoundCorners(Self, ScaleValue(RadiusMd));
end;

procedure TUIToast.Dismiss;
var
  Form: TCustomForm;
  HadFocus: Boolean;
begin
  HideTimer.Enabled := False;
  Form := GetParentForm(Self);
  HadFocus := (Form <> nil) and (Form.ActiveControl = CloseButton);
  // Read before the button loses the focus and forgets it.
  FFocusReturn := CloseButton.FocusedBefore;
  Visible := False;
  if HadFocus and Assigned(FOnFocusLost) then
    FOnFocusLost(Self);
end;

procedure TUIToast.IconBoxPaint(Sender: TObject);
begin
  DrawIcon(IconBox.Canvas.Handle, IconBox.ClientRect, FIcon, ColorOnPrimary);
end;

procedure TUIToast.CloseClick(Sender: TObject);
begin
  Dismiss;
end;

procedure TUIToast.HideTimerTimer(Sender: TObject);
begin
  Dismiss;
end;

end.
