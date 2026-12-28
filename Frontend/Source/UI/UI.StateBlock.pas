/// <summary> What stands in the list area when there is no list, design system section 3.8.
/// </summary>
unit UI.StateBlock;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.WinXCtrls, UI.Button,
  UI.WrapLabel;

type
  TUIStateBlock = class(TFrame)
    TitleText: TLabel;
    MessageText: TLabel;
    Spinner: TActivityIndicator;
    ActionButton: TButton;
    procedure ActionClick(Sender: TObject);
  private
    FOnAction: TNotifyEvent;
    procedure ApplyTheme;
    procedure ShowSpinner(Value: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowLoading(const Text: string);
    /// <summary> An empty caption means there is nothing to do but read. </summary>
    procedure ShowMessage(const Title, Text, ButtonCaption: string; Kind: TButtonKind);
    /// <summary> Gives the frame this width and the height its parts need. </summary>
    procedure Arrange(AvailableWidth: Integer);
    property OnAction: TNotifyEvent read FOnAction write FOnAction;
  end;

implementation

{$R *.dfm}

uses
  System.Math, Vcl.Graphics, UI.Theme, UI.Drawing, UI.Controls;

const
  SizeSpinner = 32;
  WidthAction = 160;

constructor TUIStateBlock.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

procedure TUIStateBlock.ApplyTheme;
begin
  TitleText.Font.Height := -ScaleValue(FontSizeBody);
  TitleText.Font.Color := ToColor(ColorText);
  TitleText.Font.Style := [fsBold];
  MessageText.Font.Height := -ScaleValue(FontSizeLabel);
  MessageText.Font.Color := ToColor(ColorTextMuted);
  ShowSpinner(False);
  Spinner.IndicatorColor := aicCustom;
  Spinner.IndicatorCustomColor := ToColor(ColorPrimary);
end;

procedure TUIStateBlock.ShowSpinner(Value: Boolean);
begin
  Spinner.Visible := Value;
  Spinner.Animate := Value;
end;

procedure TUIStateBlock.ShowLoading(const Text: string);
begin
  ShowSpinner(True);
  TitleText.Visible := False;
  ActionButton.Visible := False;
  MessageText.Caption := Text;
end;

procedure TUIStateBlock.ShowMessage(const Title, Text, ButtonCaption: string; Kind: TButtonKind);
begin
  ShowSpinner(False);
  TitleText.Visible := True;
  TitleText.Caption := Title;
  MessageText.Caption := Text;
  ActionButton.Visible := ButtonCaption <> '';
  ActionButton.Setup(Kind, ButtonCaption);
end;

procedure TUIStateBlock.Arrange(AvailableWidth: Integer);
var
  Column: TColumnStack;
  Inner, Top, Gap: Integer;
begin
  Inner := AvailableWidth - 2 * ScaleValue(Space6);
  Top := ScaleValue(Space6);
  Gap := ScaleValue(Space3);
  if Spinner.Visible then
  begin
    Spinner.SetBounds((AvailableWidth - ScaleValue(SizeSpinner)) div 2, Top,
      ScaleValue(SizeSpinner), ScaleValue(SizeSpinner));
    Top := Top + ScaleValue(SizeSpinner) + Gap;
  end;
  Column := TColumnStack.Create(ScaleValue(Space6), Top, Inner);
  Column.Add(TitleText, ScaleValue(LineHeightBody), Gap);
  Column.Add(MessageText, Max(ScaleValue(LineHeightLabel),
    WrappedHeight(MessageText.Caption, MessageText.Font, Inner)), Gap);
  Column.Add(ActionButton, ScaleValue(HeightControl), Gap);
  if ActionButton.Visible then
    ActionButton.SetBounds((AvailableWidth - ScaleValue(WidthAction)) div 2, ActionButton.Top,
      ScaleValue(WidthAction), ActionButton.Height);
  SetBounds(Left, Self.Top, AvailableWidth, Column.Bottom + ScaleValue(Space6));
end;

procedure TUIStateBlock.ActionClick(Sender: TObject);
begin
  if Assigned(FOnAction) then
    FOnAction(Self);
end;

end.
