/// <summary> Dragging a card to another column, design system sections 3.12 and 4.8. The
/// control holds the pointer from the press on and is the copy that follows it; what a drop does
/// is the controller's. </summary>
unit Views.TaskBoardDrag;

interface

uses
  System.Classes, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.Graphics, UI.BoardCard, Views.TaskBoardFocus, Models.Task, Controllers.TaskBoard;

type
  TTaskBoardDrag = class(TCustomControl)
  private
    FColumns: TBoardColumns;
    FFocus: TTaskBoardFocus;
    FController: ITaskBoardController;
    FCopy: Vcl.Graphics.TBitmap;
    /// <summary> The card under the button of the pointer, dragged or not yet. </summary>
    FPressed: TUIBoardCard;
    /// <summary> The task it showed when it was pressed: the frames are reused. </summary>
    FPressedId: Int64;
    FPressPoint: TPoint;
    FGrabOffset: TPoint;
    FIsDragging: Boolean;
    function ColumnAt(const Point: TPoint; out Status: TTaskStatus): Boolean;
    function OriginOf(Control: TControl): TPoint;
    function StillShowsThePressedTask: Boolean;
    function IsPastThreshold(const Point: TPoint): Boolean;
    procedure Start;
    procedure TakePicture;
    procedure FollowPointer(const Point: TPoint);
    procedure LetGo;
    procedure WMCaptureChanged(var Message: TMessage); message WM_CAPTURECHANGED;
    procedure WMCancelMode(var Message: TWMCancelMode); message WM_CANCELMODE;
  protected
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure Paint; override;
  public
    /// <summary> The owner is the board, which the copy moves over. </summary>
    constructor Create(Board: TWinControl; const Columns: TBoardColumns;
      Focus: TTaskBoardFocus); reintroduce;
    destructor Destroy; override;
    procedure Attach(const Controller: ITaskBoardController);
    procedure Press(Card: TUIBoardCard; const ScreenPoint: TPoint);
    /// <summary> Each card tells with its pointer whether it can be dragged. </summary>
    procedure ShowCursors;
    /// <summary> The controller ended the drag: the card is put down. </summary>
    procedure Finish;
    /// <summary> Gives up the press or the drag, and the card returns. </summary>
    procedure Cancel;
    property IsDragging: Boolean read FIsDragging;
  end;

implementation

uses
  Vcl.Forms, UI.Theme, UI.Drawing, UI.Controls, Views.BoardColumn;

constructor TTaskBoardDrag.Create(Board: TWinControl; const Columns: TBoardColumns;
  Focus: TTaskBoardFocus);
begin
  inherited Create(Board);
  // A release of the button must not end the capture before it is heard.
  ControlStyle := ControlStyle - [csCaptureMouse, csClickEvents] + [csOpaque];
  Visible := False;
  Parent := Board;
  FColumns := Columns;
  FFocus := Focus;
  FCopy := Vcl.Graphics.TBitmap.Create;
end;

destructor TTaskBoardDrag.Destroy;
begin
  FCopy.Free;
  inherited;
end;

procedure TTaskBoardDrag.Attach(const Controller: ITaskBoardController);
begin
  FController := Controller;
end;

procedure TTaskBoardDrag.ShowCursors;
var
  Column: TBoardColumnView;
  Card: TUIBoardCard;
begin
  if (FController = nil) or FIsDragging then
    Exit;
  for Column in FColumns do
    for Card in Column.Cards do
      Card.ShowDraggable(FController.CanDrag(Card.Task.Id));
end;

// In the coordinates of the board.
function TTaskBoardDrag.OriginOf(Control: TControl): TPoint;
begin
  Result := Parent.ScreenToClient(Control.ClientToScreen(Point(0, 0)));
end;

function TTaskBoardDrag.ColumnAt(const Point: TPoint; out Status: TTaskStatus): Boolean;
var
  Each: TTaskStatus;
  Area: TRect;
begin
  Result := False;
  for Each := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    Area := Bounds(OriginOf(FColumns[Each]).X, OriginOf(FColumns[Each]).Y,
      FColumns[Each].Width, FColumns[Each].Height);
    if Area.Contains(Point) then
    begin
      Status := Each;
      Exit(True);
    end;
  end;
end;

procedure TTaskBoardDrag.Press(Card: TUIBoardCard; const ScreenPoint: TPoint);
begin
  if (FController = nil) or not FController.CanDrag(Card.Task.Id) then
    Exit;
  FPressed := Card;
  FPressedId := Card.Task.Id;
  FPressPoint := Parent.ScreenToClient(ScreenPoint);
  SetBounds(OriginOf(Card).X, OriginOf(Card).Y, Card.Width, Card.Height);
  SetCaptureControl(Self);
end;

// Another button while this one is held gives the drag up.
procedure TTaskBoardDrag.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then
    Cancel;
end;

procedure TTaskBoardDrag.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Pointer: TPoint;
begin
  inherited;
  if FPressed = nil then
    Exit;
  // The button was let go unseen.
  if not (ssLeft in Shift) then
  begin
    Cancel;
    Exit;
  end;
  Pointer := Parent.ScreenToClient(ClientToScreen(Point(X, Y)));
  if not FIsDragging and IsPastThreshold(Pointer) then
  begin
    if StillShowsThePressedTask then
      Start
    else
      LetGo;
  end;
  if FIsDragging then
    FollowPointer(Pointer);
end;

function TTaskBoardDrag.IsPastThreshold(const Point: TPoint): Boolean;
begin
  Result := Point.Distance(FPressPoint) >= ScaleValue(DragThreshold);
end;

// A reload may have put another task in the frame, or put the frame away.
function TTaskBoardDrag.StillShowsThePressedTask: Boolean;
begin
  Result := (FPressed.Task.Id = FPressedId) and FPressed.Visible;
end;

procedure TTaskBoardDrag.TakePicture;
begin
  FCopy.SetSize(FPressed.Width, FPressed.Height);
  FPressed.PaintTo(FCopy.Canvas, 0, 0);
end;

procedure TTaskBoardDrag.Start;
var
  Status: TTaskStatus;
  Origin: TPoint;
begin
  // Taken before the card becomes the empty slot.
  TakePicture;
  if not FController.StartDrag(FPressedId) then
  begin
    LetGo;
    Exit;
  end;
  FIsDragging := True;
  Origin := OriginOf(FPressed);
  FGrabOffset := FPressPoint - Origin;
  SetBounds(Origin.X, Origin.Y, FPressed.Width, FPressed.Height);
  RoundCorners(Self, ScaleValue(RadiusMd));
  Visible := True;
  BringToFront;
  FFocus.DragStarted(FPressed);
  FPressed.IsSlot := True;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].ShowTarget(FController.DropTarget(Status), False);
end;

procedure TTaskBoardDrag.FollowPointer(const Point: TPoint);
var
  Status, Hovered: TTaskStatus;
  IsOverColumn: Boolean;
begin
  SetBounds(Point.X - FGrabOffset.X, Point.Y - FGrabOffset.Y, Width, Height);
  IsOverColumn := ColumnAt(Point, Hovered);
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].ShowTarget(FController.DropTarget(Status),
      IsOverColumn and (Status = Hovered));
  // Of the screen: what holds the pointer is not asked for its cursor.
  if IsOverColumn and (FController.DropTarget(Hovered) = dtRefused) then
    Screen.Cursor := crNo
  else
    Screen.Cursor := crSizeAll;
end;

procedure TTaskBoardDrag.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Target: TTaskStatus;
  HasTarget: Boolean;
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  if not FIsDragging then
  begin
    LetGo;
    Exit;
  end;
  Target := tsTodo;
  HasTarget := ColumnAt(Parent.ScreenToClient(ClientToScreen(Point(X, Y))), Target);
  FController.EndDrag(HasTarget, Target);
end;

procedure TTaskBoardDrag.Finish;
var
  Column: TBoardColumnView;
begin
  if not FIsDragging then
    Exit;
  FIsDragging := False;
  Visible := False;
  Screen.Cursor := crDefault;
  for Column in FColumns do
    Column.ShowTarget(dtNone, False);
  FPressed.IsSlot := False;
  LetGo;
end;

// Forgotten first, so that the loss of the capture that follows is not taken for a cancel.
procedure TTaskBoardDrag.LetGo;
begin
  FPressed := nil;
  if GetCaptureControl = Self then
    SetCaptureControl(nil);
end;

procedure TTaskBoardDrag.Cancel;
begin
  if FIsDragging then
    FController.CancelDrag
  else if FPressed <> nil then
    LetGo;
end;

procedure TTaskBoardDrag.WMCaptureChanged(var Message: TMessage);
begin
  inherited;
  if HWND(Message.LParam) <> Handle then
    Cancel;
end;

procedure TTaskBoardDrag.WMCancelMode(var Message: TWMCancelMode);
begin
  inherited;
  Cancel;
end;

// The card as it was, inside the ring of what is being moved.
procedure TTaskBoardDrag.Paint;
begin
  Canvas.Draw(0, 0, FCopy);
  DrawSurface(Canvas.Handle, ClientRect, ScaleValue(RadiusMd), TAlphaColors.Null,
    ColorPrimary, ScaleValue(FocusWidth));
end;

end.
