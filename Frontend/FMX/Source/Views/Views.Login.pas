/// <summary> Login screen, design system section 4.1. It only shows and forwards. The layout is in
/// the .fmx; its colours and texts are samples for the designer: ApplyTheme gives the real ones. </summary>
unit Views.Login;

interface

uses
  System.Classes, System.Types, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.Objects,
  Controllers.Login, UI.Input, UI.Button, UI.Banner;

type
  TLoginView = class(TFrame, ILoginView)
    Background: TRectangle;
    Scroll: TVertScrollBox;
    Card: TRectangle;
    TitleText: TText;
    SubtitleText: TText;
    Banner: TUIBanner;
    UserNameInput: TUIInput;
    PasswordInput: TUIInput;
    SignInButton: TUIButton;
    SettingsLink: TUIButton;
    AddressInput: TUIInput;
    procedure SignInClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
  private
    FController: ILoginController;
    FInputs: array[TLoginField] of TUIInput;
    procedure ApplyTheme;
    procedure WireInputs;
    procedure Arrange;
    function StackHeight(ContentWidth: Single): Single;
    function IsDesktop: Boolean;
    procedure InputChanged(Sender: TObject);
    procedure InputSubmitKey(Sender: TObject);
    { ILoginView }
    function UserName: string;
    function Password: string;
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
    procedure SetServerSettingsVisible(Visible: Boolean);
    procedure ClearCredentials;
    procedure ClearPassword;
    procedure SetBusy(Value: Boolean);
    procedure ShowFieldError(Field: TLoginField; const Text: string);
    procedure ShowBanner(Kind: TBannerKind; const Text: string);
    procedure HideBanner;
    procedure Focus(Field: TLoginField);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Attach(const Controller: ILoginController);
    /// <summary> Keeps the focused field above the virtual keyboard; 0 when it is hidden. </summary>
    procedure KeyboardChanged(KeyboardHeight: Single);
  end;

implementation

uses
  System.Math, System.SysUtils, System.UITypes, FMX.Graphics, FMX.Edit, UI.Theme,
  UI.Texts, UI.Controls;

const
  UserNameMaxLength = 100;
  PasswordMaxLength = 128;
  // Not limited by the contract; long enough for any host name.
  ServerAddressMaxLength = 260;

{$R *.fmx}

constructor TLoginView.Create(AOwner: TComponent);
begin
  inherited;
  WireInputs;
  ApplyTheme;
  Arrange;
end;

procedure TLoginView.WireInputs;
var
  Field: TLoginField;
begin
  FInputs[lfUserName] := UserNameInput;
  FInputs[lfPassword] := PasswordInput;
  FInputs[lfServerAddress] := AddressInput;
  for Field := Low(TLoginField) to High(TLoginField) do
  begin
    FInputs[Field].Tag := Ord(Field);
    FInputs[Field].OnChanged := InputChanged;
    FInputs[Field].OnSubmitKey := InputSubmitKey;
  end;
end;

procedure TLoginView.ApplyTheme;
begin
  Card.Fill.Color := ColorSurface;
  Card.Stroke.Color := ColorBorder;
  TitleText.Text := STextAppTitle;
  TitleText.TextSettings.Font.Size := FontSizeDisplay;
  TitleText.TextSettings.FontColor := ColorText;
  SetBold(TitleText);
  SubtitleText.Text := STextLoginSubtitle;
  SubtitleText.TextSettings.Font.Size := FontSizeBody;
  SubtitleText.TextSettings.FontColor := ColorTextMuted;
  UserNameInput.Setup(STextLoginUsername, UserNameMaxLength);
  PasswordInput.Setup(STextLoginPassword, PasswordMaxLength);
  AddressInput.Setup(STextLoginServerAddress, ServerAddressMaxLength);
  SignInButton.Setup(btPrimary, STextLoginSubmit);
  SettingsLink.Setup(btLink, STextLoginServerSettings);
end;

procedure TLoginView.Attach(const Controller: ILoginController);
begin
  FController := Controller;
end;

function TLoginView.IsDesktop: Boolean;
begin
  Result := Width >= BreakpointDesktop;
end;

procedure TLoginView.Resize;
begin
  inherited;
  Arrange;
end;

// Desktop: a centered card. Phone: the same column on the whole surface.
procedure TLoginView.Arrange;
var
  CardWidth, CardHeight, Padding, Top: Single;
begin
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (FInputs[lfServerAddress] = nil) or (Width <= 0) then
    Exit;
  if IsDesktop then
  begin
    Padding := Space6;
    CardWidth := WidthLogin;
    Card.Stroke.Kind := TBrushKind.Solid;
    Card.XRadius := RadiusLg;
    Background.Fill.Color := ColorBackground;
  end
  else
  begin
    Padding := Space5;
    CardWidth := Min(Width, WidthLogin + 2 * Padding);
    Card.Stroke.Kind := TBrushKind.None;
    Card.XRadius := 0;
    Background.Fill.Color := ColorSurface;
  end;
  Card.YRadius := Card.XRadius;
  Card.Padding.Rect := TRectF.Create(Padding, Padding, Padding, Padding);
  CardHeight := StackHeight(CardWidth - 2 * Padding);
  Top := 0;
  if IsDesktop then
    Top := Max(Space5, (Height - CardHeight) / 2);
  Card.SetBounds((Width - CardWidth) / 2, Top, CardWidth, CardHeight);
end;

// The height of the card: its visible parts, stacked by their alignment.
function TLoginView.StackHeight(ContentWidth: Single): Single;
var
  Field: TLoginField;
  Part: TControl;
begin
  if Banner.Visible then
    Banner.Arrange(ContentWidth);
  for Field := Low(TLoginField) to High(TLoginField) do
    FInputs[Field].Arrange(ContentWidth);
  // The link's margin only separates it from the address.
  Result := Card.Padding.Top + Card.Padding.Bottom - SettingsLink.Margins.Bottom;
  for Part in Card.Controls do
    if Part.Visible then
      Result := Result + Part.Height + Part.Margins.Bottom;
end;

procedure TLoginView.KeyboardChanged(KeyboardHeight: Single);
var
  Focused: TFmxObject;
  Bottom: Single;
begin
  // FMX leaves the navigation bar out of the keyboard height; the safe area already pads it.
  Scroll.Margins.Bottom := KeyboardHeight;
  if (KeyboardHeight = 0) or (Root = nil) or (Root.Focused = nil) then
    Exit;
  Focused := Root.Focused.GetObject;
  if Focused is TEdit then
  begin
    Bottom := TEdit(Focused).LocalToAbsolute(PointF(0, TEdit(Focused).Height)).Y -
      Scroll.LocalToAbsolute(PointF(0, 0)).Y + Space4;
    if Bottom > Height - KeyboardHeight then
      Scroll.ViewportPosition := PointF(0,
        Scroll.ViewportPosition.Y + Bottom - (Height - KeyboardHeight));
  end;
end;

procedure TLoginView.InputChanged(Sender: TObject);
begin
  if FController <> nil then
    FController.FieldChanged(TLoginField(TUIInput(Sender).Tag));
end;

// Enter goes to the next field and submits from the last one.
procedure TLoginView.InputSubmitKey(Sender: TObject);
begin
  if Sender = FInputs[lfUserName] then
    PasswordInput.FocusInput
  else
    SignInClick(Sender);
end;

procedure TLoginView.SignInClick(Sender: TObject);
begin
  FController.Submit;
end;

procedure TLoginView.SettingsClick(Sender: TObject);
begin
  FController.ToggleServerSettings;
end;

function TLoginView.UserName: string;
begin
  Result := FInputs[lfUserName].Text;
end;

function TLoginView.Password: string;
begin
  Result := FInputs[lfPassword].Text;
end;

function TLoginView.ServerAddress: string;
begin
  Result := FInputs[lfServerAddress].Text;
end;

procedure TLoginView.SetServerAddress(const Value: string);
begin
  FInputs[lfServerAddress].Text := Value;
end;

procedure TLoginView.SetServerSettingsVisible(Visible: Boolean);
begin
  // Align orders by position, and a hidden part keeps an old one.
  AddressInput.Position.Y := SettingsLink.BoundsRect.Bottom;
  FInputs[lfServerAddress].Visible := Visible;
  Arrange;
end;

procedure TLoginView.ClearCredentials;
begin
  FInputs[lfUserName].Clear;
  ClearPassword;
end;

procedure TLoginView.ClearPassword;
begin
  FInputs[lfPassword].Clear;
end;

procedure TLoginView.SetBusy(Value: Boolean);
var
  Field: TLoginField;
begin
  for Field := Low(TLoginField) to High(TLoginField) do
    FInputs[Field].Enabled := not Value;
  SignInButton.Enabled := not Value;
  SettingsLink.Enabled := not Value;
  if Value then
    SignInButton.Text := STextLoginSubmitting
  else
    SignInButton.Text := STextLoginSubmit;
end;

procedure TLoginView.ShowFieldError(Field: TLoginField; const Text: string);
begin
  if FInputs[Field].Error = Text then
    Exit;
  FInputs[Field].Error := Text;
  Arrange;
end;

procedure TLoginView.ShowBanner(Kind: TBannerKind; const Text: string);
begin
  if Kind = bkWarning then
    Banner.ShowWarning(Text)
  else
    Banner.ShowError(Text);
  Arrange;
end;

procedure TLoginView.HideBanner;
begin
  Banner.Visible := False;
  Arrange;
end;

procedure TLoginView.Focus(Field: TLoginField);
begin
  FInputs[Field].FocusInput;
end;

end.
