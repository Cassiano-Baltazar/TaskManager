/// <summary> Where the keyboard focus goes back to when a change of the task list takes it away,
/// design system section 1. </summary>
unit Views.TaskListFocus;

interface

uses
  System.Generics.Collections, Vcl.Controls, Vcl.Forms, UI.TaskRow, Models.Task;

type
  TTaskListFocus = class
  private
    type
      TAnchor = (faNone, faTask, faNewTask);
    var
      FAnchor: TAnchor;
      FAction: TTaskAction;
      FTaskId: Int64;
      FStatus: TTaskStatus;
      FControl: TWinControl;
    function IsLost(Focused: TWinControl): Boolean;
    function WasMovedBack(Row: TUITaskRow): Boolean;
    function Target(Rows: TList<TUITaskRow>; NewTask: TWinControl): TWinControl;
  public
    procedure Forget;
    /// <summary> An action of a task was used: the focus stays with that task. </summary>
    procedure RememberTask(Action: TTaskAction; Row: TUITaskRow);
    /// <summary> New task takes over. Acting is the button used, when it stays on screen but
    /// is to lose the focus all the same. </summary>
    procedure RememberNewTask(Acting: TWinControl = nil);
    /// <summary> Gives the focus back, if it is lost. </summary>
    procedure Restore(Rows: TList<TUITaskRow>; NewTask: TWinControl);
  end;

implementation

uses
  UI.Controls;

procedure TTaskListFocus.Forget;
begin
  FAnchor := faNone;
  FControl := nil;
end;

procedure TTaskListFocus.RememberTask(Action: TTaskAction; Row: TUITaskRow);
begin
  FAnchor := faTask;
  FAction := Action;
  FTaskId := Row.Task.Id;
  FStatus := Row.Task.Status;
  FControl := Row.ButtonOf(Action);
end;

procedure TTaskListFocus.RememberNewTask(Acting: TWinControl);
begin
  FAnchor := faNewTask;
  FControl := Acting;
end;

// Move back in the editor sends the focus to the status action, as a status change does.
function TTaskListFocus.WasMovedBack(Row: TUITaskRow): Boolean;
begin
  Result := (FAction = taEdit) and (FStatus = tsDoing) and (Row.Task.Status = tsTodo);
end;

// VCL leaves the focus on a control that is hidden, and takes it from one that is disabled. It is
// also lost when it stayed on a button that now stands for something else: the row of another task,
// or the action of the state block; and after Move back. Where the user has moved it meanwhile, it
// is not lost.
function TTaskListFocus.IsLost(Focused: TWinControl): Boolean;
begin
  if (Focused = nil) or not Focused.CanFocus then
    Exit(True);
  if Focused <> FControl then
    Exit(False);
  Result := (FAnchor = faNewTask) or (TUITaskRow(FControl.Owner).Task.Id <> FTaskId) or
    WasMovedBack(TUITaskRow(FControl.Owner));
end;

// By the number of the task: the rows are reused from load to load. New task takes the place of
// what is no longer on screen.
function TTaskListFocus.Target(Rows: TList<TUITaskRow>; NewTask: TWinControl): TWinControl;
var
  Row: TUITaskRow;
begin
  if FAnchor = faTask then
    for Row in Rows do
      if Row.Visible and (Row.Task.Id = FTaskId) then
      begin
        if WasMovedBack(Row) then
          Exit(Row.ActionButton);
        Exit(Row.ButtonOf(FAction));
      end;
  Result := NewTask;
end;

procedure TTaskListFocus.Restore(Rows: TList<TUITaskRow>; NewTask: TWinControl);
begin
  if (FAnchor = faNone) or not IsLost(GetParentForm(NewTask).ActiveControl) then
    Exit;
  // A task still being changed waits for the list to be up to date.
  FocusIfPossible(Target(Rows, NewTask));
end;

end.
