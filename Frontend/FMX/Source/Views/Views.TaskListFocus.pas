/// <summary> Where the keyboard focus goes back to when a change of the task list takes it away,
/// design system section 1. </summary>
unit Views.TaskListFocus;

interface

uses
  System.Generics.Collections, FMX.Types, FMX.Controls, UI.TaskItem, Models.Task;

type
  TTaskAction = (taStatus, taEdit, taDelete);

  TTaskListFocus = class
  private
    type
      TAnchor = (faNone, faTask, faNewTask);
    var
      FAnchor: TAnchor;
      FAction: TTaskAction;
      FTaskId: Int64;
      FStatus: TTaskStatus;
      FControl: TControl;
    function IsLost(const Root: IRoot): Boolean;
    function WasMovedBack(Item: TUITaskItem): Boolean;
    function Target(Items: TList<TUITaskItem>; NewTask: TControl): TControl;
  public
    procedure Forget;
    /// <summary> An action of a task was used: the focus stays with that task. </summary>
    procedure RememberTask(Action: TTaskAction; Item: TUITaskItem);
    /// <summary> New task takes over. Acting is the button used, when it stays on screen but
    /// is to lose the focus all the same. </summary>
    procedure RememberNewTask(Acting: TControl = nil);
    /// <summary> Gives the focus back, if it is lost. </summary>
    procedure Restore(const Root: IRoot; Items: TList<TUITaskItem>; NewTask: TControl);
  end;

implementation

function ActionButtonOf(Item: TUITaskItem; Action: TTaskAction): TControl;
begin
  case Action of
    taStatus:
      Result := Item.ActionButton;
    taEdit:
      Result := Item.EditButton;
  else
    Result := Item.DeleteButton;
  end;
end;

procedure TTaskListFocus.Forget;
begin
  FAnchor := faNone;
  FControl := nil;
end;

procedure TTaskListFocus.RememberTask(Action: TTaskAction; Item: TUITaskItem);
begin
  FAnchor := faTask;
  FAction := Action;
  FTaskId := Item.Task.Id;
  FStatus := Item.Task.Status;
  FControl := ActionButtonOf(Item, Action);
end;

procedure TTaskListFocus.RememberNewTask(Acting: TControl);
begin
  FAnchor := faNewTask;
  FControl := Acting;
end;

// Move back in the editor sends the focus to the status action, as a status change does.
function TTaskListFocus.WasMovedBack(Item: TUITaskItem): Boolean;
begin
  Result := (FAction = taEdit) and (FStatus = tsDoing) and (Item.Task.Status = tsTodo);
end;

// Also when it stayed on a button that now stands for something else: the frame of another task,
// or the action of the state block; and after Move back. Where the user has moved it meanwhile,
// it is not lost.
function TTaskListFocus.IsLost(const Root: IRoot): Boolean;
begin
  if Root.Focused = nil then
    Exit(True);
  if Root.Focused.GetObject <> FControl then
    Exit(False);
  Result := (FAnchor = faNewTask) or (TUITaskItem(FControl.Owner).Task.Id <> FTaskId) or
    WasMovedBack(TUITaskItem(FControl.Owner));
end;

// By the number of the task: the frames are reused from load to load. New task takes the place
// of what is no longer on screen.
function TTaskListFocus.Target(Items: TList<TUITaskItem>; NewTask: TControl): TControl;
var
  Item: TUITaskItem;
begin
  if FAnchor = faTask then
    for Item in Items do
      if Item.Visible and (Item.Task.Id = FTaskId) then
      begin
        if WasMovedBack(Item) then
          Exit(Item.ActionButton);
        Exit(ActionButtonOf(Item, FAction));
      end;
  Result := NewTask;
end;

procedure TTaskListFocus.Restore(const Root: IRoot; Items: TList<TUITaskItem>;
  NewTask: TControl);
var
  Control: TControl;
begin
  if (FAnchor = faNone) or not IsLost(Root) then
    Exit;
  Control := Target(Items, NewTask);
  // A task still being changed waits for the list to be up to date.
  if Control.AbsoluteEnabled then
    Control.SetFocus;
end;

end.
