/// <summary> One task of the board, design system section 3.13. It only shows the task and
/// forwards the actions and the presses on its surface. The texts seen in the designer are
/// samples. </summary>
unit UI.BoardCard;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, FMX.Layouts, FMX.StdCtrls,
  UI.Button, UI.Chip, Models.Task;

type
  TUIBoardCard = class(TFrame)
    Surface: TRectangle;
    Content: TLayout;
    DescriptionText: TText;
    PriorityChip: TUIChip;
    BusyIndicator: TAniIndicator;
    EditButton: TUIButton;
    DeleteButton: TUIButton;
    DateText: TText;
    LeftButton: TUIButton;
    RightButton: TUIButton;
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure LeftClick(Sender: TObject);
    procedure RightClick(Sender: TObject);
  private
    FTask: TTaskItem;
    FIsSlot: Boolean;
    FOnAdvance: TNotifyEvent;
    FOnMoveBack: TNotifyEvent;
    FOnEdit: TNotifyEvent;
    FOnDelete: TNotifyEvent;
    procedure ApplyTheme;
    procedure ApplySurfaceLook;
    procedure ShowSteps;
    procedure ShowDescription;
    procedure SetIsSlot(Value: Boolean);
    procedure Notify(Event: TNotifyEvent);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure ShowTask(const Task: TTaskItem);
    /// <summary> The buttons keep their texts and the focus. </summary>
    procedure ShowBusy(Value: Boolean);
    /// <summary> The button that sends the task on: Start, Complete or Reopen. </summary>
    function StatusButton: TUIButton;
    /// <summary> Nil when the task cannot be moved back. </summary>
    function MoveBackButton: TUIButton;
    property Task: TTaskItem read FTask;
    /// <summary> The empty place a dragged card leaves. What it holds keeps the focus.
    /// </summary>
    property IsSlot: Boolean read FIsSlot write SetIsSlot;
    property OnAdvance: TNotifyEvent read FOnAdvance write FOnAdvance;
    property OnMoveBack: TNotifyEvent read FOnMoveBack write FOnMoveBack;
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnDelete: TNotifyEvent read FOnDelete write FOnDelete;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Types, System.UITypes, FMX.Graphics, UI.Theme, UI.Texts,
  UI.TaskLooks, UI.Controls, UI.Icons;

const
  LinesDescription = 2;
  HeightDescription = LinesDescription * LineHeightBody;
  TopRow = Space3 + HeightDescription;
  TopDate = TopRow + TouchTargetMin;
  TopSteps = HeightCard - Space3 - HeightControl;

constructor TUIBoardCard.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide its parts from the Tab key.
  Surface.TabOrder := 0;
  // A drag goes on wherever the pointer is taken.
  Surface.AutoCapture := True;
  LeftButton.CountsOnce := True;
  RightButton.CountsOnce := True;
  ApplyTheme;
end;

function TUIBoardCard.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIBoardCard.ApplyTheme;
begin
  DescriptionText.TextSettings.Font.Size := FontSizeBody;
  DescriptionText.TextSettings.FontColor := ColorText;
  DateText.TextSettings.Font.Size := FontSizeCaption;
  DateText.TextSettings.FontColor := ColorTextMuted;
  EditButton.SetupIcon(IconEdit, STextActionEdit);
  DeleteButton.SetupIcon(IconDelete, STextActionDelete);
  ApplySurfaceLook;
end;

procedure TUIBoardCard.ApplySurfaceLook;
begin
  if FIsSlot then
  begin
    Surface.Fill.Kind := TBrushKind.None;
    Surface.Stroke.Color := ColorBorderStrong;
    Surface.Stroke.Dash := TStrokeDash.Dash;
    Exit;
  end;
  Surface.Fill.Kind := TBrushKind.Solid;
  Surface.Fill.Color := ColorSurface;
  Surface.Stroke.Color := ColorBorder;
  Surface.Stroke.Dash := TStrokeDash.Solid;
end;

procedure TUIBoardCard.SetIsSlot(Value: Boolean);
begin
  FIsSlot := Value;
  // Transparent and not hidden: a hidden button would lose the focus.
  if Value then
    Content.Opacity := 0
  else
    Content.Opacity := 1;
  ApplySurfaceLook;
end;

procedure TUIBoardCard.ShowTask(const Task: TTaskItem);
begin
  FTask := Task;
  // The text lets the pointer through to the surface under it.
  Surface.Hint := Task.Description;
  Surface.ShowHint := True;
  ShowDescription;
  PriorityChip.ShowPriority(Task.Priority);
  if (Task.Status = tsDone) and Task.IsFinished then
    DateText.Text := STextCardFinished.Replace('{date}', ListDate(Task.Finished))
  else
    DateText.Text := STextCardCreated.Replace('{date}', ListDate(Task.Created));
  ShowSteps;
  ShowBusy(False);
end;

procedure TUIBoardCard.ShowDescription;
begin
  DescriptionText.Text := ClampToLines(FTask.Description, FontSizeBody, DescriptionText.Width,
    LinesDescription);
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

function TUIBoardCard.StatusButton: TUIButton;
begin
  if FTask.Status = tsDone then
    Result := LeftButton
  else
    Result := RightButton;
end;

function TUIBoardCard.MoveBackButton: TUIButton;
begin
  Result := nil;
  if FTask.Status = tsDoing then
    Result := LeftButton;
end;

procedure TUIBoardCard.ShowBusy(Value: Boolean);
begin
  EditButton.Available := not Value;
  DeleteButton.Available := not Value;
  LeftButton.Available := not Value;
  RightButton.Available := not Value;
  BusyIndicator.Visible := Value;
  BusyIndicator.Enabled := Value;
end;

procedure TUIBoardCard.Resize;
var
  Inner, HalfWidth, Left: Single;
begin
  inherited;
  if (csLoading in ComponentState) or (RightButton = nil) then
    Exit;
  Inner := Width - 2 * Space3;
  DescriptionText.SetBounds(Space3, Space3, Inner, HeightDescription);
  ShowDescription;
  PriorityChip.SetBounds(Space3, TopRow + (TouchTargetMin - HeightChip) / 2, WidthChip,
    HeightChip);
  Left := Width - Space3 - TouchTargetMin;
  DeleteButton.SetBounds(Left, TopRow, TouchTargetMin, TouchTargetMin);
  Left := Left - Space2 - TouchTargetMin;
  EditButton.SetBounds(Left, TopRow, TouchTargetMin, TouchTargetMin);
  BusyIndicator.SetBounds(Left - Space2 - SizeIcon, TopRow + (TouchTargetMin - SizeIcon) / 2,
    SizeIcon, SizeIcon);
  DateText.SetBounds(Space3, TopDate, Inner, LineHeightCaption);
  HalfWidth := (Inner - Space2) / 2;
  LeftButton.SetBounds(Space3, TopSteps, HalfWidth, HeightControl);
  RightButton.SetBounds(Space3 + HalfWidth + Space2, TopSteps, HalfWidth, HeightControl);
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
