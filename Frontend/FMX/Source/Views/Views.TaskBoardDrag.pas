/// <summary> Dragging a card to another column, design system sections 3.12 and 4.8. It follows
/// the pointer and shows where the card can go; what a drop does is the controller's. </summary>
unit Views.TaskBoardDrag;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Objects,
  UI.BoardCard, Views.TaskBoardFocus, Models.Task, Controllers.TaskBoard;

type
  TTaskBoardDrag = class
  private
    FBoard: TControl;
    FGhostImage: TImage;
    FGhostBorder: TRectangle;
    FColumns: TBoardColumns;
    FFocus: TTaskBoardFocus;
    FController: ITaskBoardController;
    /// <summary> The card under the button of the pointer, dragged or not yet. </summary>
    FPressed: TUIBoardCard;
    /// <summary> The task it showed when it was pressed: the frames are reused. </summary>
    FPressedId: Int64;
    FPressPoint: TPointF;
    FGrabOffset: TPointF;
    FIsDragging: Boolean;
    FCanDragHere: Boolean;
    function PointOf(Sender: TObject; X, Y: Single): TPointF;
    function ColumnAt(const Point: TPointF; out Status: TTaskStatus): Boolean;
    function StillShowsThePressedTask: Boolean;
    procedure Start;
    procedure FollowPointer(const Point: TPointF);
    procedure ReleasePointer;
    procedure CardMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Single);
    procedure CardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure CardMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Single);
    procedure SetCanDragHere(Value: Boolean);
  public
    constructor Create(Board: TControl; GhostImage: TImage; GhostBorder: TRectangle;
      const Columns: TBoardColumns; Focus: TTaskBoardFocus);
    procedure Attach(const Controller: ITaskBoardController);
    procedure Wire(Card: TUIBoardCard);
    /// <summary> Each card tells with its cursor whether it can be dragged. </summary>
    procedure ShowCursors;
    /// <summary> The controller ended the drag: the card is put down. </summary>
    procedure Finish;
    /// <summary> Gives up the press or the drag, and the card returns. </summary>
    procedure Cancel;
    property IsDragging: Boolean read FIsDragging;
    /// <summary> The board is wide enough for it; Android never drags. </summary>
    property CanDragHere: Boolean write SetCanDragHere;
  end;

implementation

uses
  FMX.Graphics, UI.Theme, Controllers.BoardColumn, Views.BoardColumn;

type
  // Releasing the capture is protected.
  TControlAccess = class(TControl);

const
{$IFDEF ANDROID}
  PlatformDrags = False;
{$ELSE}
  PlatformDrags = True;
{$ENDIF}

constructor TTaskBoardDrag.Create(Board: TControl; GhostImage: TImage; GhostBorder: TRectangle;
  const Columns: TBoardColumns; Focus: TTaskBoardFocus);
begin
  inherited Create;
  FBoard := Board;
  FGhostImage := GhostImage;
  FGhostBorder := GhostBorder;
  FColumns := Columns;
  FFocus := Focus;
end;

procedure TTaskBoardDrag.Attach(const Controller: ITaskBoardController);
begin
  FController := Controller;
end;

procedure TTaskBoardDrag.Wire(Card: TUIBoardCard);
begin
  Card.Surface.OnMouseDown := CardMouseDown;
  Card.Surface.OnMouseMove := CardMouseMove;
  Card.Surface.OnMouseUp := CardMouseUp;
end;

procedure TTaskBoardDrag.SetCanDragHere(Value: Boolean);
begin
  FCanDragHere := PlatformDrags and Value;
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
      if FCanDragHere and FController.CanDrag(Card.Task.Id) then
        Card.Surface.Cursor := crHandPoint
      else
        Card.Surface.Cursor := crDefault;
end;

// In the coordinates of the board.
function TTaskBoardDrag.PointOf(Sender: TObject; X, Y: Single): TPointF;
begin
  Result := FBoard.AbsoluteToLocal(TControl(Sender).LocalToAbsolute(PointF(X, Y)));
end;

function TTaskBoardDrag.ColumnAt(const Point: TPointF; out Status: TTaskStatus): Boolean;
var
  Each: TTaskStatus;
begin
  Result := False;
  for Each := Low(TTaskStatus) to High(TTaskStatus) do
    if FColumns[Each].AbsoluteRect.Contains(FBoard.LocalToAbsolute(Point)) then
    begin
      Status := Each;
      Exit(True);
    end;
end;

procedure TTaskBoardDrag.CardMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
var
  Card: TUIBoardCard;
begin
  Card := TUIBoardCard(TControl(Sender).Owner);
  if (Button <> TMouseButton.mbLeft) or not FCanDragHere or
    not FController.CanDrag(Card.Task.Id) then
    Exit;
  FPressed := Card;
  FPressedId := Card.Task.Id;
  FPressPoint := PointOf(Sender, X, Y);
end;

procedure TTaskBoardDrag.CardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
var
  Point: TPointF;
begin
  if (FPressed = nil) or (Sender <> FPressed.Surface) then
    Exit;
  Point := PointOf(Sender, X, Y);
  if not (ssLeft in Shift) then
  begin
    // A pointer that leaves the window is told as a move far away, with no button: the press
    // or the drag goes on. Over the board it means the button was let go unseen.
    if FBoard.LocalRect.Contains(Point) then
      Cancel;
    Exit;
  end;
  if not FIsDragging and (Point.Distance(FPressPoint) >= DragThreshold) then
  begin
    if StillShowsThePressedTask then
      Start
    else
      FPressed := nil;
  end;
  if FIsDragging then
    FollowPointer(Point);
end;

// A reload may have put another task in the frame, or put the frame away.
function TTaskBoardDrag.StillShowsThePressedTask: Boolean;
begin
  Result := (FPressed.Task.Id = FPressedId) and FPressed.ParentedVisible;
end;

procedure TTaskBoardDrag.Start;
var
  Screenshot: TBitmap;
  Origin: TPointF;
  Status: TTaskStatus;
begin
  // Taken before the card becomes the empty slot.
  Screenshot := FPressed.MakeScreenshot;
  try
    if not FController.StartDrag(FPressedId) then
    begin
      FPressed := nil;
      Exit;
    end;
    FGhostImage.Bitmap.Assign(Screenshot);
  finally
    Screenshot.Free;
  end;
  FIsDragging := True;
  Origin := FBoard.AbsoluteToLocal(FPressed.LocalToAbsolute(TPointF.Zero));
  FGrabOffset := FPressPoint - Origin;
  FGhostImage.SetBounds(Origin.X, Origin.Y, FPressed.Width, FPressed.Height);
  FGhostBorder.BoundsRect := FGhostImage.BoundsRect;
  FGhostImage.Visible := True;
  FGhostBorder.Visible := True;
  FFocus.DragStarted(FBoard.Root, FPressed);
  FPressed.IsSlot := True;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].ShowTarget(FController.DropTarget(Status), False);
end;

procedure TTaskBoardDrag.FollowPointer(const Point: TPointF);
var
  Status, Hovered: TTaskStatus;
  IsOverColumn: Boolean;
begin
  FGhostImage.Position.Point := Point - FGrabOffset;
  FGhostBorder.Position.Point := FGhostImage.Position.Point;
  IsOverColumn := ColumnAt(Point, Hovered);
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].ShowTarget(FController.DropTarget(Status),
      IsOverColumn and (Status = Hovered));
  if IsOverColumn and (FController.DropTarget(Hovered) = dtRefused) then
    FPressed.Surface.Cursor := crNo
  else
    FPressed.Surface.Cursor := crSizeAll;
end;

procedure TTaskBoardDrag.CardMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
var
  Target: TTaskStatus;
  HasTarget: Boolean;
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  if not FIsDragging then
  begin
    FPressed := nil;
    Exit;
  end;
  Target := tsTodo;
  HasTarget := ColumnAt(PointOf(Sender, X, Y), Target);
  FController.EndDrag(HasTarget, Target);
end;

procedure TTaskBoardDrag.Finish;
var
  Column: TBoardColumnView;
begin
  if not FIsDragging then
    Exit;
  FIsDragging := False;
  FGhostImage.Visible := False;
  FGhostBorder.Visible := False;
  FGhostImage.Bitmap.SetSize(0, 0);
  for Column in FColumns do
    Column.ShowTarget(dtNone, False);
  FPressed.IsSlot := False;
  ReleasePointer;
end;

// The capture ends with the drag, also when the button is still down.
procedure TTaskBoardDrag.ReleasePointer;
begin
  TControlAccess(FPressed.Surface).ReleaseCapture;
  FPressed := nil;
end;

procedure TTaskBoardDrag.Cancel;
begin
  if FIsDragging then
    FController.CancelDrag
  else
    FPressed := nil;
end;

end.
