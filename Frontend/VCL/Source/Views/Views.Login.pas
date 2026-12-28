/// <summary> Login screen, design system section 4.1. It only shows and forwards. The parts are in
/// the .dfm; ApplyTheme gives their colours and texts and Arrange their place. </summary>
unit Views.Login;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, UI.Button, UI.Surface,
  UI.Input, UI.Banner, Controllers.Login;

type
  TLoginView = class(TFrame, ILoginView)
    Scroll: TScrollBox;
    Card: TPanel;
    TitleText: TLabel;
    SubtitleText: TLabel;
    Banner: TUIBanner;
    UserNameInput: TUIInput;
    PasswordInput: TUIInput;
    SignInButton: TButton;
    SettingsLink: TButton;
    AddressInput: TUIInput;
    procedure SignInClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
  private
    FController: ILoginController;
    FInputs: array[TLoginField] of TUIInput;
    procedure ApplyTheme;
    procedure WireInputs;
    procedure Arrange;
    function ArrangeCard(CardWidth: Integer): Integer;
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
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Attach(const Controller: ILoginController);
  end;

implementation

{$R *.dfm}

uses
  System.Math, Vcl.Graphics, UI.Theme, UI.Texts, UI.Drawing, UI.Controls;

const
  UserNameMaxLength = 100;
  PasswordMaxLength = 128;
  // Not limited by the contract; long enough for any host name.
  ServerAddressMaxLength = 260;

constructor TLoginView.Create(AOwner: TComponent);
begin
  inherited;
  WireInputs;
  ApplyTheme;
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
  Color := ToColor(ColorBackground);
  Card.SetupCard(ColorSurface, ColorBorder, RadiusLg);
  TitleText.Caption := STextAppTitle;
  TitleText.Font.Height := -ScaleValue(FontSizeDisplay);
  TitleText.Font.Style := [fsBold];
  TitleText.Font.Color := ToColor(ColorText);
  SubtitleText.Caption := STextLoginSubtitle;
  SubtitleText.Font.Height := -ScaleValue(FontSizeBody);
  SubtitleText.Font.Color := ToColor(ColorTextMuted);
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

procedure TLoginView.Resize;
begin
  inherited;
  Arrange;
end;

procedure TLoginView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Arrange;
end;

// A centered card, which scrolls in a window too low for it.
procedure TLoginView.Arrange;
var
  CardWidth, CardHeight, Margin, Top: Integer;
begin
  // A resize can arrive while the screen is still being loaded or has no window to measure.
  if (csLoading in ComponentState) or (Parent = nil) or (FInputs[lfServerAddress] = nil) then
    Exit;
  Margin := ScaleValue(Space5);
  CardWidth := ScaleValue(WidthLogin);
  CardHeight := ArrangeCard(CardWidth);
  Top := Max(Margin, (Scroll.ClientHeight - CardHeight) div 2);
  Card.SetBounds((Scroll.ClientWidth - CardWidth) div 2, Top - Scroll.VertScrollBar.Position,
    CardWidth, CardHeight);
  Scroll.VertScrollBar.Margin := Margin;
end;

// Stacks the visible parts and answers the height of the card around them.
function TLoginView.ArrangeCard(CardWidth: Integer): Integer;
var
  Column: TColumnStack;
  Padding, Inner: Integer;
  Field: TLoginField;
begin
  Padding := ScaleValue(Space6);
  Inner := CardWidth - 2 * Padding;
  if Banner.Visible then
    Banner.Arrange(Inner);
  for Field := Low(TLoginField) to High(TLoginField) do
    FInputs[Field].Arrange(Inner);
  Column := TColumnStack.Create(Padding, Padding, Inner);
  Column.Add(TitleText, ScaleValue(LineHeightDisplay), ScaleValue(Space1));
  Column.Add(SubtitleText, ScaleValue(LineHeightBody), ScaleValue(Space4));
  Column.Add(Banner, Banner.Height, ScaleValue(Space4));
  Column.Add(UserNameInput, UserNameInput.Height, ScaleValue(Space4));
  Column.Add(PasswordInput, PasswordInput.Height, ScaleValue(Space4));
  Column.Add(SignInButton, ScaleValue(HeightControl), ScaleValue(Space2));
  Column.Add(SettingsLink, ScaleValue(HeightControl), ScaleValue(Space2));
  Column.Add(AddressInput, AddressInput.Height, ScaleValue(Space4));
  Result := Column.Bottom + Padding;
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
    SignInButton.Caption := STextLoginSubmitting
  else
    SignInButton.Caption := STextLoginSubmit;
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
