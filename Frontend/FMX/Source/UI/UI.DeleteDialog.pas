/// <summary> Confirmation dialog, design system section 3.6: a panel on a scrim over its parent.
/// It only shows and forwards. </summary>
unit UI.DeleteDialog;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, UI.Button,
  Controllers.TaskActions;

type
  TUIDeleteDialog = class(TFrame, IDeleteView)
    Scrim: TRectangle;
    Panel: TRectangle;
    TitleText: TText;
    MessageText: TText;
    CancelButton: TUIButton;
    ConfirmButton: TUIButton;
    procedure CancelClick(Sender: TObject);
    procedure ConfirmClick(Sender: TObject);
  private
    FOnCancel: TNotifyEvent;
    FOnConfirm: TNotifyEvent;
    FOnShownChanged: TNotifyEvent;
    procedure SetShown(Value: Boolean);
    procedure ApplyTheme;
    procedure Arrange;
    { IDeleteView }
    procedure ShowDeleteQuestion(const Question: string);
    procedure ShowDeleting(Value: Boolean);
    procedure HideDeleteQuestion;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    property OnCancel: TNotifyEvent read FOnCancel write FOnCancel;
    property OnConfirm: TNotifyEvent read FOnConfirm write FOnConfirm;
    /// <summary> The dialog came up or went away. </summary>
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.fmx}

uses
  System.Math, UI.Theme, UI.Texts, UI.Controls;

const
  WidthButton = 112;

constructor TUIDeleteDialog.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the buttons from the Tab key.
  Panel.TabOrder := 0;
  ApplyTheme;
end;

function TUIDeleteDialog.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIDeleteDialog.ApplyTheme;
begin
  Scrim.Fill.Color := ElevationOverlayScrim;
  Panel.Fill.Color := ColorSurface;
  TitleText.Text := STextDeleteTitle;
  TitleText.TextSettings.Font.Size := FontSizeTitle;
  TitleText.TextSettings.FontColor := ColorText;
  SetBold(TitleText);
  MessageText.TextSettings.Font.Size := FontSizeBody;
  MessageText.TextSettings.FontColor := ColorText;
  CancelButton.Setup(btSecondary, STextDeleteCancel);
  ConfirmButton.Setup(btDanger, STextDeleteConfirm);
end;

procedure TUIDeleteDialog.Resize;
begin
  inherited;
  Arrange;
end;

procedure TUIDeleteDialog.Arrange;
var
  PanelWidth, Inner, MessageHeight, PanelHeight, ButtonTop: Single;
begin
  if (csLoading in ComponentState) or (ConfirmButton = nil) or (Width <= 0) then
    Exit;
  PanelWidth := Min(WidthDialog, Width - 2 * Space4);
  Inner := PanelWidth - 2 * Space5;
  MessageHeight := Max(LineHeightBody,
    WrappedHeight(MessageText.Text, FontSizeBody, Inner));
  PanelHeight := 2 * Space5 + LineHeightDisplay + MessageHeight + HeightControl + 2 * Space4;
  Panel.SetBounds((Width - PanelWidth) / 2, (Height - PanelHeight) / 2, PanelWidth,
    PanelHeight);
  TitleText.SetBounds(Space5, Space5, Inner, LineHeightDisplay);
  MessageText.SetBounds(Space5, Space5 + LineHeightDisplay + Space4, Inner, MessageHeight);
  ButtonTop := PanelHeight - Space5 - HeightControl;
  ConfirmButton.SetBounds(PanelWidth - Space5 - WidthButton, ButtonTop, WidthButton,
    HeightControl);
  CancelButton.SetBounds(ConfirmButton.Position.X - Space2 - WidthButton, ButtonTop,
    WidthButton, HeightControl);
end;

procedure TUIDeleteDialog.ShowDeleteQuestion(const Question: string);
begin
  MessageText.Text := Question;
  ShowDeleting(False);
  SetShown(True);
  Arrange;
  CancelButton.SetFocus;
end;

procedure TUIDeleteDialog.SetShown(Value: Boolean);
begin
  Visible := Value;
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TUIDeleteDialog.ShowDeleting(Value: Boolean);
begin
  CancelButton.Enabled := not Value;
  ConfirmButton.Enabled := not Value;
  if Value then
    ConfirmButton.Text := STextDeleteDeleting
  else
    ConfirmButton.Text := STextDeleteConfirm;
end;

procedure TUIDeleteDialog.HideDeleteQuestion;
begin
  SetShown(False);
end;

procedure TUIDeleteDialog.CancelClick(Sender: TObject);
begin
  if Assigned(FOnCancel) then
    FOnCancel(Self);
end;

procedure TUIDeleteDialog.ConfirmClick(Sender: TObject);
begin
  if Assigned(FOnConfirm) then
    FOnConfirm(Self);
end;

end.
