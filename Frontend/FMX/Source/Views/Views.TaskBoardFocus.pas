/// <summary> Where the keyboard focus goes back to when a change of the board takes it away,
/// design system section 4.9. A task is followed by its number, from column to column. </summary>
unit Views.TaskBoardFocus;

interface

uses
  FMX.Types, FMX.Controls, Models.Task, UI.BoardCard, Views.BoardColumn;

type
  TCardAction = (caStatus, caMoveBack, caEdit, caDelete);
  TBoardColumns = array[TTaskStatus] of TBoardColumnView;

  TTaskBoardFocus = class
  private
    type
      TAnchor = (faNone, faTask, faNewTask, faLoadMore);
    var
      FAnchor: TAnchor;
      FAction: TCardAction;
      /// <summary> What had the focus on the card before it was dragged. </summary>
      FActionBeforeDrag: TCardAction;
      FTaskId: Int64;
      FStatus: TTaskStatus;
      FConflicted: Boolean;
      FControl: TControl;
    function IsLost(const Root: IRoot): Boolean;
    function ButtonOf(Card: TUIBoardCard): TControl;
  public
    procedure Forget;
    /// <summary> An action of a card was used: the focus stays with that task. </summary>
    procedure RememberTask(Action: TCardAction; Card: TUIBoardCard);
    /// <summary> New task takes over. Acting is the button used, when it stays on screen but
    /// is to lose the focus all the same. </summary>
    procedure RememberNewTask(Acting: TControl = nil);
    procedure RememberLoadMore(Column: TBoardColumnView; Status: TTaskStatus);
    /// <summary> A card is lifted. The focus follows it only when the card holds it. </summary>
    procedure DragStarted(const Root: IRoot; Card: TUIBoardCard);
    procedure MoveRolledBack(Id: Int64);
    /// <summary> Another user moved the task: the focus goes to its Edit button. </summary>
    procedure Conflicted(Id: Int64);
    /// <summary> Gives the focus back, if it is lost. Answers the card that took it, if one did.
    /// </summary>
    function Restore(const Root: IRoot; const Columns: TBoardColumns;
      NewTask: TControl): TUIBoardCard;
  end;

implementation

procedure TTaskBoardFocus.Forget;
begin
  FAnchor := faNone;
  FControl := nil;
  FConflicted := False;
end;

procedure TTaskBoardFocus.RememberTask(Action: TCardAction; Card: TUIBoardCard);
begin
  Forget;
  FAnchor := faTask;
  FAction := Action;
  FActionBeforeDrag := Action;
  FTaskId := Card.Task.Id;
  FStatus := Card.Task.Status;
  FControl := ButtonOf(Card);
end;

procedure TTaskBoardFocus.RememberNewTask(Acting: TControl);
begin
  Forget;
  FAnchor := faNewTask;
  FControl := Acting;
end;

procedure TTaskBoardFocus.RememberLoadMore(Column: TBoardColumnView; Status: TTaskStatus);
begin
  Forget;
  FAnchor := faLoadMore;
  FStatus := Status;
  FControl := Column.MoreButton;
end;

procedure TTaskBoardFocus.DragStarted(const Root: IRoot; Card: TUIBoardCard);
var
  Held: TControl;
  Action: TCardAction;
begin
  // What is remembered stays when another card is dragged: its change may still be on its way.
  if (Root = nil) or (Root.Focused = nil) then
    Exit;
  Held := TControl(Root.Focused.GetObject);
  if Held = Card.EditButton then
    Action := caEdit
  else if Held = Card.DeleteButton then
    Action := caDelete
  else if Held = Card.MoveBackButton then
    Action := caMoveBack
  else if Held = Card.StatusButton then
    Action := caStatus
  else
    Exit;
  RememberTask(Action, Card);
  // In its new column the task is taken by its status button.
  FAction := caStatus;
  FControl := Held;
end;

procedure TTaskBoardFocus.MoveRolledBack(Id: Int64);
begin
  if (FAnchor = faTask) and (FTaskId = Id) then
    FAction := FActionBeforeDrag;
end;

procedure TTaskBoardFocus.Conflicted(Id: Int64);
begin
  if (FAnchor <> faTask) or (FTaskId <> Id) then
    Exit;
  FAction := caEdit;
  FConflicted := True;
end;

// Also when it stayed on a button that now stands for something else, or that is gone from the
// screen. Where the user has moved it meanwhile, it is not lost.
function TTaskBoardFocus.IsLost(const Root: IRoot): Boolean;
var
  Focused: TControl;
begin
  if Root.Focused = nil then
    Exit(True);
  Focused := TControl(Root.Focused.GetObject);
  if not Focused.ParentedVisible then
    Exit(True);
  if Focused <> FControl then
    Exit(False);
  Result := (FAnchor = faNewTask) or
    ((FAnchor = faTask) and (TUIBoardCard(FControl.Owner).Task.Id <> FTaskId));
end;

function TTaskBoardFocus.ButtonOf(Card: TUIBoardCard): TControl;
var
  MovedBack: Boolean;
begin
  // Move back in the editor was opened with Edit: the task is then followed to its new column.
  MovedBack := not FConflicted and (FStatus = tsDoing) and (Card.Task.Status = tsTodo);
  case FAction of
    caEdit:
      if MovedBack and (FAnchor = faTask) then
        Result := Card.StatusButton
      else
        Result := Card.EditButton;
    caDelete:
      Result := Card.DeleteButton;
    caMoveBack:
      if Card.Task.Status = FStatus then
        Result := Card.MoveBackButton
      else
        Result := Card.StatusButton;
  else
    Result := Card.StatusButton;
  end;
end;

function TTaskBoardFocus.Restore(const Root: IRoot; const Columns: TBoardColumns;
  NewTask: TControl): TUIBoardCard;
var
  Control: TControl;
  Column: TBoardColumnView;
  Card: TUIBoardCard;
begin
  Result := nil;
  if (FAnchor = faNone) or not IsLost(Root) then
    Exit;
  Control := NewTask;
  if (FAnchor = faLoadMore) and Columns[FStatus].MoreButton.ParentedVisible then
    Control := Columns[FStatus].MoreButton;
  if FAnchor = faTask then
    for Column in Columns do
    begin
      Card := Column.FindCard(FTaskId);
      // A card of a tab that is not shown is not on screen.
      if (Card <> nil) and Card.ParentedVisible then
      begin
        Result := Card;
        Control := ButtonOf(Card);
      end;
    end;
  if Control.AbsoluteEnabled then
    Control.SetFocus;
end;

end.
