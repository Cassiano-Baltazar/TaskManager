/// <summary> Delete confirmation, design system section 3.6. It stands over the scrim, only as
/// large as its panel. The message seen in the designer is a sample. </summary>
unit UI.DeleteDialog;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UI.Button, UI.WrapLabel,
  Controllers.TaskActions;

type
  TUIDeleteDialog = class(TFrame, IDeleteView)
    TitleText: TLabel;
    MessageText: TLabel;
    CancelButton: TButton;
    DeleteButton: TButton;
    procedure CancelClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
  private
    FActions: ITaskActionsController;
    FOnShownChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure NotifyShownChanged;
    { IDeleteView }
    procedure ShowDeleteQuestion(const Question: string);
    procedure ShowDeleting(Value: Boolean);
    procedure HideDeleteQuestion;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Attach(const Actions: ITaskActionsController);
    /// <summary> Places the dialog in the middle of its parent. </summary>
    procedure Arrange;
    /// <summary> Cancel, the Escape key: nothing while it deletes. </summary>
    procedure Cancel;
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.dfm}

uses
  System.Math, Vcl.Graphics, UI.Theme, UI.Texts, UI.Drawing, UI.Controls;

const
  WidthDialogButton = 112;

constructor TUIDeleteDialog.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

procedure TUIDeleteDialog.ApplyTheme;
begin
  Color := ToColor(ColorSurface);
  TitleText.Caption := STextDeleteTitle;
  TitleText.Font.Height := -ScaleValue(FontSizeTitle);
  TitleText.Font.Style := [fsBold];
  TitleText.Font.Color := ToColor(ColorText);
  MessageText.Font.Height := -ScaleValue(FontSizeBody);
  MessageText.Font.Color := ToColor(ColorText);
  CancelButton.Setup(btSecondary, STextDeleteCancel);
  DeleteButton.Setup(btDanger, STextDeleteConfirm);
end;

procedure TUIDeleteDialog.Attach(const Actions: ITaskActionsController);
begin
  FActions := Actions;
end;

procedure TUIDeleteDialog.Arrange;
var
  Padding, PanelWidth, Inner, Top, MessageHeight, ButtonWidth, ButtonHeight: Integer;
begin
  if Parent = nil then
    Exit;
  Padding := ScaleValue(Space5);
  PanelWidth := Min(ScaleValue(WidthDialog), Parent.ClientWidth - 2 * ScaleValue(Space4));
  Inner := PanelWidth - 2 * Padding;
  TitleText.SetBounds(Padding, Padding, Inner, ScaleValue(LineHeightDisplay));
  Top := TitleText.BoundsRect.Bottom + ScaleValue(Space4);
  MessageHeight := WrappedHeight(MessageText.Caption, MessageText.Font, Inner);
  MessageText.SetBounds(Padding, Top, Inner, MessageHeight);
  Top := MessageText.BoundsRect.Bottom + ScaleValue(Space4);
  ButtonWidth := ScaleValue(WidthDialogButton);
  ButtonHeight := ScaleValue(HeightControl);
  DeleteButton.SetBounds(PanelWidth - Padding - ButtonWidth, Top, ButtonWidth, ButtonHeight);
  CancelButton.SetBounds(DeleteButton.Left - ScaleValue(Space2) - ButtonWidth, Top,
    ButtonWidth, ButtonHeight);
  Top := Top + ButtonHeight + Padding;
  SetBounds((Parent.ClientWidth - PanelWidth) div 2, (Parent.ClientHeight - Top) div 2,
    PanelWidth, Top);
  RoundCorners(Self, ScaleValue(RadiusLg));
end;

procedure TUIDeleteDialog.ShowDeleteQuestion(const Question: string);
begin
  MessageText.Caption := Question;
  ShowDeleting(False);
  Visible := True;
  Arrange;
  NotifyShownChanged;
  FocusIfPossible(CancelButton);
end;

procedure TUIDeleteDialog.ShowDeleting(Value: Boolean);
const
  Captions: array[Boolean] of string = (STextDeleteConfirm, STextDeleteDeleting);
begin
  CancelButton.Enabled := not Value;
  DeleteButton.Enabled := not Value;
  DeleteButton.Caption := Captions[Value];
end;

procedure TUIDeleteDialog.HideDeleteQuestion;
begin
  if not Visible then
    Exit;
  Visible := False;
  NotifyShownChanged;
end;

procedure TUIDeleteDialog.NotifyShownChanged;
begin
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TUIDeleteDialog.Cancel;
begin
  FActions.CancelDelete;
end;

procedure TUIDeleteDialog.CancelClick(Sender: TObject);
begin
  Cancel;
end;

procedure TUIDeleteDialog.DeleteClick(Sender: TObject);
begin
  FActions.ConfirmDelete;
end;

end.
