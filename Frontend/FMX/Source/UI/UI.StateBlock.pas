/// <summary> What stands in the list area when there is no list, design system section 3.8.
/// </summary>
unit UI.StateBlock;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, FMX.StdCtrls, UI.Button;

type
  TUIStateBlock = class(TFrame)
    Spinner: TAniIndicator;
    TitleText: TText;
    MessageText: TText;
    ActionButton: TUIButton;
    procedure ActionClick(Sender: TObject);
  private
    FOnAction: TNotifyEvent;
    procedure ApplyTheme;
    procedure ShowSpinner(Value: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure ShowLoading(const Text: string);
    /// <summary> An empty caption means there is nothing to do but read. </summary>
    procedure ShowMessage(const Title, Text, ButtonCaption: string; Kind: TButtonKind);
    /// <summary> Gives the frame this width and the height its parts need. </summary>
    procedure Arrange(AvailableWidth: Single);
    property OnAction: TNotifyEvent read FOnAction write FOnAction;
  end;

implementation

{$R *.fmx}

uses
  System.Math, UI.Theme, UI.Controls;

const
  SizeSpinner = 32;
  WidthAction = 160;

constructor TUIStateBlock.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

function TUIStateBlock.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIStateBlock.ApplyTheme;
begin
  TitleText.TextSettings.Font.Size := FontSizeBody;
  TitleText.TextSettings.FontColor := ColorText;
  SetBold(TitleText);
  MessageText.TextSettings.Font.Size := FontSizeLabel;
  MessageText.TextSettings.FontColor := ColorTextMuted;
end;

procedure TUIStateBlock.ShowSpinner(Value: Boolean);
begin
  Spinner.Visible := Value;
  Spinner.Enabled := Value;
end;

procedure TUIStateBlock.ShowLoading(const Text: string);
begin
  ShowSpinner(True);
  TitleText.Visible := False;
  ActionButton.Visible := False;
  MessageText.Text := Text;
end;

procedure TUIStateBlock.ShowMessage(const Title, Text, ButtonCaption: string; Kind: TButtonKind);
begin
  ShowSpinner(False);
  TitleText.Visible := True;
  TitleText.Text := Title;
  MessageText.Text := Text;
  ActionButton.Visible := ButtonCaption <> '';
  ActionButton.Setup(Kind, ButtonCaption);
end;

procedure TUIStateBlock.Arrange(AvailableWidth: Single);
var
  Inner, Top, TextHeight: Single;

  procedure Stack(Control: TControl; ControlHeight: Single);
  begin
    if not Control.Visible then
      Exit;
    Control.SetBounds(Space6, Top, Inner, ControlHeight);
    Top := Top + ControlHeight + Space3;
  end;

begin
  Inner := AvailableWidth - 2 * Space6;
  Top := Space6;
  if Spinner.Visible then
  begin
    Spinner.SetBounds((AvailableWidth - SizeSpinner) / 2, Top, SizeSpinner, SizeSpinner);
    Top := Top + SizeSpinner + Space3;
  end;
  Stack(TitleText, LineHeightBody);
  TextHeight := Max(LineHeightLabel, WrappedHeight(MessageText.Text, FontSizeLabel, Inner));
  Stack(MessageText, TextHeight);
  if ActionButton.Visible then
  begin
    ActionButton.SetBounds((AvailableWidth - WidthAction) / 2, Top, WidthAction, HeightControl);
    Top := Top + HeightControl + Space3;
  end;
  SetBounds(Position.X, Position.Y, AvailableWidth, Top - Space3 + Space6);
end;

procedure TUIStateBlock.ActionClick(Sender: TObject);
begin
  if Assigned(FOnAction) then
    FOnAction(Self);
end;

end.
