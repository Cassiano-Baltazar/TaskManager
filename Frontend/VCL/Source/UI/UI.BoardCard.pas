/// <summary> One task of the board, design system section 3.13. It only shows the task and
/// forwards the actions and the presses on the rest of it. The texts seen in the designer are
/// samples. </summary>
unit UI.BoardCard;

interface

uses
  System.Classes, System.Types, System.UITypes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.WinXCtrls, UI.Button, UI.Surface, UI.WrapLabel, Models.Task;

type
  TUIBoardCard = class;
  /// <summary> The left button went down on the card, outside its buttons. </summary>
  TCardPressEvent = procedure(Card: TUIBoardCard; const ScreenPoint: TPoint) of object;

  TUIBoardCard = class(TFrame)
    Surface: TPanel;
    DescriptionText: TLabel;
    PriorityChip: TPaintBox;
    BusyIndicator: TActivityIndicator;
    EditButton: TButton;
    DeleteButton: TButton;
    DateText: TLabel;
    LeftButton: TButton;
    RightButton: TButton;
    SlotPanel: TPanel;
    procedure PriorityChipPaint(Sender: TObject);
    procedure PartMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure LeftClick(Sender: TObject);
    procedure RightClick(Sender: TObject);
  private
    FTask: TTaskItem;
    FOnPress: TCardPressEvent;
    FOnAdvance: TNotifyEvent;
    FOnMoveBack: TNotifyEvent;
    FOnEdit: TNotifyEvent;
    FOnDelete: TNotifyEvent;
    procedure ApplyTheme;
    procedure ShowSteps;
    function GetIsSlot: Boolean;
    procedure SetIsSlot(Value: Boolean);
    procedure Notify(Event: TNotifyEvent);
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowTask(const Task: TTaskItem);
    /// <summary> The buttons keep their texts and the focus. </summary>
    procedure ShowBusy(Value: Boolean);
    /// <summary> What is behind the card, which its corners show. </summary>
    procedure ShowPaper(Paper: TAlphaColor);
    /// <summary> The pointer tells whether the card can be dragged. </summary>
    procedure ShowDraggable(Value: Boolean);
    /// <summary> Gives the card this width and places its parts. </summary>
    procedure Arrange(AvailableWidth: Integer);
    /// <summary> The button that sends the task on: Start, Complete or Reopen. </summary>
    function StatusButton: TButton;
    /// <summary> Nil when the task cannot be moved back. </summary>
    function MoveBackButton: TButton;
    property Task: TTaskItem read FTask;
    /// <summary> The empty place a dragged card leaves. What it holds keeps the focus.
    /// </summary>
    property IsSlot: Boolean read GetIsSlot write SetIsSlot;
    property OnPress: TCardPressEvent read FOnPress write FOnPress;
    property OnAdvance: TNotifyEvent read FOnAdvance write FOnAdvance;
    property OnMoveBack: TNotifyEvent read FOnMoveBack write FOnMoveBack;
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnDelete: TNotifyEvent read FOnDelete write FOnDelete;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, Vcl.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing, UI.Icons,
  UI.Controls;

const
  HeightDescription = 2 * LineHeightBody;
  TopRow = Space3 + HeightDescription;
  TopDate = TopRow + TouchTargetMin;
  TopSteps = HeightCard - Space3 - HeightControl;

type
  TControlAccess = class(TControl);

constructor TUIBoardCard.Create(AOwner: TComponent);
begin
  inherited;
  LeftButton.CountsOnce := True;
  RightButton.CountsOnce := True;
  ApplyTheme;
end;

procedure TUIBoardCard.ApplyTheme;
begin
  Surface.SetupCard(ColorSurface, ColorBorder, RadiusMd);
  DescriptionText.Font.Height := -ScaleValue(FontSizeBody);
  DescriptionText.Font.Color := ToColor(ColorText);
  DateText.Font.Height := -ScaleValue(FontSizeCaption);
  DateText.Font.Color := ToColor(ColorTextMuted);
  ShowPaper(ColorBackground);
end;

procedure TUIBoardCard.ShowPaper(Paper: TAlphaColor);
begin
  Color := ToColor(Paper);
  SlotPanel.SetupOutline(Paper, ColorBorderStrong, RadiusMd, UI.Theme.BorderWidth, True);
  Surface.Invalidate;
end;

function TUIBoardCard.GetIsSlot: Boolean;
begin
  Result := SlotPanel.Visible;
end;

// Covered and not hidden: a hidden button would lose the focus.
procedure TUIBoardCard.SetIsSlot(Value: Boolean);
begin
  SlotPanel.Visible := Value;
  if Value then
    SlotPanel.BringToFront;
end;

procedure TUIBoardCard.ShowTask(const Task: TTaskItem);
begin
  FTask := Task;
  DescriptionText.Caption := Task.Description;
  DescriptionText.Hint := Task.Description;
  PriorityChip.Invalidate;
  if (Task.Status = tsDone) and Task.IsFinished then
    DateText.Caption := STextCardFinished.Replace('{date}', ListDate(Task.Finished))
  else
    DateText.Caption := STextCardCreated.Replace('{date}', ListDate(Task.Created));
  // Named after the task, so that a screen reader tells the cards apart.
  EditButton.SetupIcon(btIcon, IconEdit, STextActionEdit,
    STextActionEditTask.Replace('{description}', Task.Description));
  DeleteButton.SetupIcon(btIcon, IconDelete, STextActionDelete,
    STextActionDeleteTask.Replace('{description}', Task.Description));
  ShowSteps;
  ShowBusy(False);
end;

// Each button stands on the side of the column it sends the task to.
procedure TUIBoardCard.ShowSteps;
begin
  LeftButton.Visible := FTask.Status <> tsTodo;
  RightButton.Visible := FTask.Status <> tsDone;
  case FTask.Status of
    tsDoing:
      LeftButton.Setup(btSecondary, STextEditorMoveBack);
    tsDone:
      LeftButton.Setup(btSecondary, ActionCaption(tsDone));
  end;
  if RightButton.Visible then
    RightButton.Setup(btSecondary, ActionCaption(FTask.Status));
end;

function TUIBoardCard.StatusButton: TButton;
begin
  if FTask.Status = tsDone then
    Result := LeftButton
  else
    Result := RightButton;
end;

function TUIBoardCard.MoveBackButton: TButton;
begin
  Result := nil;
  if FTask.Status = tsDoing then
    Result := LeftButton;
end;

procedure TUIBoardCard.ShowBusy(Value: Boolean);
begin
  // Not disabled, so that they keep the focus.
  EditButton.Available := not Value;
  DeleteButton.Available := not Value;
  LeftButton.Available := not Value;
  RightButton.Available := not Value;
  ShowSpinning(BusyIndicator, Value);
end;

procedure TUIBoardCard.ShowDraggable(Value: Boolean);
const
  Cursors: array[Boolean] of TCursor = (crDefault, crHandPoint);
var
  Part: TControl;
begin
  for Part in TArray<TControl>.Create(Surface, DescriptionText, PriorityChip, DateText) do
    TControlAccess(Part).Cursor := Cursors[Value];
end;

procedure TUIBoardCard.Arrange(AvailableWidth: Integer);
var
  Margin, Inner, Touch, Left, Spinner, HalfWidth, Gap: Integer;
begin
  SetBounds(Self.Left, Top, AvailableWidth, ScaleValue(HeightCard));
  Surface.SetBounds(0, 0, Width, Height);
  SlotPanel.SetBounds(0, 0, Width, Height);
  Margin := ScaleValue(Space3);
  Gap := ScaleValue(Space2);
  Inner := Width - 2 * Margin;
  Touch := ScaleValue(TouchTargetMin);
  DescriptionText.SetBounds(Margin, Margin, Inner, ScaleValue(HeightDescription));
  PriorityChip.SetBounds(Margin, ScaleValue(TopRow + (TouchTargetMin - HeightChip) div 2),
    ScaleValue(WidthChip), ScaleValue(HeightChip));
  Left := Width - Margin - Touch;
  DeleteButton.SetBounds(Left, ScaleValue(TopRow), Touch, Touch);
  Dec(Left, Gap + Touch);
  EditButton.SetBounds(Left, ScaleValue(TopRow), Touch, Touch);
  Spinner := ScaleValue(SizeIcon);
  BusyIndicator.SetBounds(Left - Gap - Spinner,
    ScaleValue(TopRow + (TouchTargetMin - SizeIcon) div 2), Spinner, Spinner);
  DateText.SetBounds(Margin, ScaleValue(TopDate), Inner, ScaleValue(LineHeightCaption));
  HalfWidth := (Inner - Gap) div 2;
  LeftButton.SetBounds(Margin, ScaleValue(TopSteps), HalfWidth, ScaleValue(HeightControl));
  RightButton.SetBounds(Margin + HalfWidth + Gap, ScaleValue(TopSteps), HalfWidth,
    ScaleValue(HeightControl));
end;

procedure TUIBoardCard.PriorityChipPaint(Sender: TObject);
begin
  DrawChip(PriorityChip.Canvas, PriorityChip.ClientRect, PriorityLook(FTask.Priority));
end;

procedure TUIBoardCard.PartMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and Assigned(FOnPress) then
    FOnPress(Self, TControl(Sender).ClientToScreen(Point(X, Y)));
end;

procedure TUIBoardCard.Notify(Event: TNotifyEvent);
begin
  if Assigned(Event) then
    Event(Self);
end;

procedure TUIBoardCard.EditClick(Sender: TObject);
begin
  Notify(FOnEdit);
end;

procedure TUIBoardCard.DeleteClick(Sender: TObject);
begin
  Notify(FOnDelete);
end;

// On a Done task the left button is Reopen, which advances it.
procedure TUIBoardCard.LeftClick(Sender: TObject);
begin
  if FTask.Status = tsDone then
    Notify(FOnAdvance)
  else
    Notify(FOnMoveBack);
end;

procedure TUIBoardCard.RightClick(Sender: TObject);
begin
  Notify(FOnAdvance);
end;

end.
