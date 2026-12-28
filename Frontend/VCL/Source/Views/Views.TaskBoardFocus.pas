/// <summary> Where the keyboard focus goes back to when a change of the board takes it away,
/// design system section 4.9. A task is followed by its number, from column to column. </summary>
unit Views.TaskBoardFocus;

interface

uses
  Vcl.Controls, Vcl.Forms, Models.Task, UI.BoardCard, Views.BoardColumn;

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
      FControl: TWinControl;
    function IsLost(Focused: TWinControl): Boolean;
    function ButtonOf(Card: TUIBoardCard): TWinControl;
    function Target(const Columns: TBoardColumns; NewTask: TWinControl): TWinControl;
  public
    procedure Forget;
    /// <summary> An action of a card was used: the focus stays with that task. </summary>
    procedure RememberTask(Action: TCardAction; Card: TUIBoardCard);
    /// <summary> New task takes over. Acting is the button used, when it stays on screen but
    /// is to lose the focus all the same. </summary>
    procedure RememberNewTask(Acting: TWinControl = nil);
    procedure RememberLoadMore(Column: TBoardColumnView; Status: TTaskStatus);
    /// <summary> A card is lifted. The focus follows it only when the card holds it. </summary>
    procedure DragStarted(Card: TUIBoardCard);
    procedure MoveRolledBack(Id: Int64);
    /// <summary> Another user moved the task: the focus goes to its Edit button. </summary>
    procedure Conflicted(Id: Int64);
    /// <summary> Gives the focus back, if it is lost. </summary>
    procedure Restore(const Columns: TBoardColumns; NewTask: TWinControl);
  end;

implementation

uses
  UI.Controls;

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

procedure TTaskBoardFocus.RememberNewTask(Acting: TWinControl);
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

procedure TTaskBoardFocus.DragStarted(Card: TUIBoardCard);
var
  Held: TWinControl;
  Action: TCardAction;
begin
  // What is remembered stays when another card is dragged: its change may still be on its way.
  Held := GetParentForm(Card).ActiveControl;
  if Held = nil then
    Exit;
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

// VCL leaves the focus on a control that is hidden. It is also lost when it stayed on a button
// that now stands for something else. Where the user has moved it meanwhile, it is not lost.
function TTaskBoardFocus.IsLost(Focused: TWinControl): Boolean;
begin
  if (Focused = nil) or not Focused.CanFocus then
    Exit(True);
  if Focused <> FControl then
    Exit(False);
  Result := (FAnchor = faNewTask) or
    ((FAnchor = faTask) and (TUIBoardCard(FControl.Owner).Task.Id <> FTaskId));
end;

function TTaskBoardFocus.ButtonOf(Card: TUIBoardCard): TWinControl;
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

// New task takes the place of what is no longer on screen.
function TTaskBoardFocus.Target(const Columns: TBoardColumns;
  NewTask: TWinControl): TWinControl;
var
  Column: TBoardColumnView;
  Card: TUIBoardCard;
begin
  Result := NewTask;
  if (FAnchor = faLoadMore) and Columns[FStatus].MoreButton.Visible then
    Result := Columns[FStatus].MoreButton;
  if FAnchor <> faTask then
    Exit;
  for Column in Columns do
  begin
    Card := Column.FindCard(FTaskId);
    if Card <> nil then
      Result := ButtonOf(Card);
  end;
end;

procedure TTaskBoardFocus.Restore(const Columns: TBoardColumns; NewTask: TWinControl);
begin
  if (FAnchor = faNone) or not IsLost(GetParentForm(NewTask).ActiveControl) then
    Exit;
  FocusIfPossible(Target(Columns, NewTask));
end;

end.
