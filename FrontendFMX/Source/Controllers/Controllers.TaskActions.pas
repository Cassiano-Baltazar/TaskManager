/// <summary> What is done to a task of the list: change its status and delete it. </summary>
unit Controllers.TaskActions;

interface

uses
  System.SysUtils, Models.ApiFailure, Models.Task, Services.Tasks, Services.Background,
  Controllers.Messages, Controllers.TaskChanges, Controllers.Screens;

type
  IDeleteView = interface
    ['{F5092B7C-83D1-4A6E-BC45-E7A19D3F6208}']
    procedure ShowDeleteQuestion(const Question: string);
    /// <summary> While it deletes, the dialog cannot be closed. </summary>
    procedure ShowDeleting(Value: Boolean);
    procedure HideDeleteQuestion;
  end;

  ITaskActionsController = interface(ISignedInScreen)
    ['{6B3D8E25-1F90-47CA-A8D2-04C5B9E7136A}']
    procedure Attach(const View: IDeleteView);
    procedure Detach;
    procedure Advance(const Task: TTaskItem);
    procedure ChangeStatus(const Task: TTaskItem; Target: TTaskStatus);
    procedure AskToDelete(const Task: TTaskItem);
    procedure ConfirmDelete;
    procedure CancelDelete;
  end;

  TTaskActionsController = class(TInterfacedObject, ITaskActionsController, ITaskMover,
    ISignedInScreen)
  private
    FService: ITaskService;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FChanges: ITaskChanges;
    FView: IDeleteView;
    FPending: TTaskItem;
    FIsAsking: Boolean;
    FIsDeleting: Boolean;
    /// <summary> Changes with each session: answers to the calls of an ended one are ignored.
    /// </summary>
    FRequest: Integer;
    procedure SendStatus(Id: Int64; Target: TTaskStatus; const Shown: IShownMove);
    procedure Send(Id: Int64; const Work: TProc; const Succeeded: TProc;
      const Shown: IShownMove);
    procedure Deleted(const Failure: TApiFailure);
    procedure Report(Id: Int64; const Failure: TApiFailure);
    procedure DismissQuestion;
  public
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const Changes: ITaskChanges);
    procedure Attach(const View: IDeleteView);
    procedure Detach;
    procedure Open;
    procedure Close;
    procedure Advance(const Task: TTaskItem);
    procedure ChangeStatus(const Task: TTaskItem; Target: TTaskStatus);
    procedure Move(const Task: TTaskItem; Target: TTaskStatus; const Shown: IShownMove);
    procedure AskToDelete(const Task: TTaskItem);
    procedure ConfirmDelete;
    procedure CancelDelete;
  end;

implementation

uses
  UI.Texts, UI.TaskLooks;

constructor TTaskActionsController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier; const Changes: ITaskChanges);
begin
  inherited Create;
  FService := Service;
  FRunner := Runner;
  FNotifier := Notifier;
  FChanges := Changes;
end;

procedure TTaskActionsController.Attach(const View: IDeleteView);
begin
  FView := View;
end;

// The notifier is a screen too: nothing of them is held once they are let go.
procedure TTaskActionsController.Detach;
begin
  FView := nil;
  FNotifier := nil;
end;

procedure TTaskActionsController.Open;
begin
  Close;
end;

procedure TTaskActionsController.Close;
begin
  Inc(FRequest);
  FIsDeleting := False;
  DismissQuestion;
end;

procedure TTaskActionsController.DismissQuestion;
begin
  FIsAsking := False;
  if FView <> nil then
    FView.HideDeleteQuestion;
end;

procedure TTaskActionsController.Advance(const Task: TTaskItem);
begin
  ChangeStatus(Task, NextStatus(Task.Status));
end;

procedure TTaskActionsController.ChangeStatus(const Task: TTaskItem; Target: TTaskStatus);
begin
  if not FChanges.IsBusy(Task.Id) then
    SendStatus(Task.Id, Target, nil);
end;

// The card is already in its new column: what the API answers keeps it there or takes it back.
procedure TTaskActionsController.Move(const Task: TTaskItem; Target: TTaskStatus;
  const Shown: IShownMove);
begin
  if FChanges.IsBusy(Task.Id) then
    Shown.Undo
  else
    SendStatus(Task.Id, Target, Shown);
end;

procedure TTaskActionsController.SendStatus(Id: Int64; Target: TTaskStatus;
  const Shown: IShownMove);
var
  Service: ITaskService;
begin
  Service := FService;
  Send(Id,
    procedure
    begin
      Service.ChangeStatus(Id, Target);
    end,
    procedure
    begin
      FNotifier.Success(STextToastStatus.Replace('{status}', StatusLook(Target).Caption));
      if Shown <> nil then
        Shown.Confirm;
      FChanges.ReloadAfterChange(Id);
    end, Shown);
end;

procedure TTaskActionsController.Send(Id: Int64; const Work: TProc; const Succeeded: TProc;
  const Shown: IShownMove);
var
  KeepAlive: ITaskActionsController;
  Request: Integer;
  Move: IShownMove;
begin
  KeepAlive := Self;
  Request := FRequest;
  Move := Shown;
  FChanges.BeginChange(Id);
  FRunner.Run(Work,
    procedure(Failure: TApiFailure)
    begin
      // An answer that comes while the app closes, or after its session, has no one to be told.
      if (KeepAlive = nil) or (FView = nil) or (Request <> FRequest) then
        Exit;
      if Failure.Kind = fkNone then
      begin
        Succeeded();
        Exit;
      end;
      if (Move <> nil) and (Failure.Kind <> fkSessionEnded) then
        Move.Undo;
      Report(Id, Failure);
    end);
end;

// A task that is gone or was changed by someone else also leaves the view behind.
procedure TTaskActionsController.Report(Id: Int64; const Failure: TApiFailure);
begin
  if Failure.Kind = fkSessionEnded then
    Exit;
  FNotifier.Error(TaskFailureText(Failure));
  if IsOutdatedTask(Failure) then
    FChanges.ReloadAfterConflict(Id)
  else
    FChanges.EndChange(Id);
end;

procedure TTaskActionsController.AskToDelete(const Task: TTaskItem);
begin
  if FIsAsking or FChanges.IsBusy(Task.Id) then
    Exit;
  FPending := Task;
  FIsAsking := True;
  FView.ShowDeleteQuestion(STextDeleteMessage.Replace('{description}', Task.Description));
end;

procedure TTaskActionsController.CancelDelete;
begin
  if FIsAsking and not FIsDeleting then
    DismissQuestion;
end;

procedure TTaskActionsController.ConfirmDelete;
var
  KeepAlive: ITaskActionsController;
  Service: ITaskService;
  Id: Int64;
  Request: Integer;
begin
  if not FIsAsking or FIsDeleting then
    Exit;
  KeepAlive := Self;
  Request := FRequest;
  Service := FService;
  Id := FPending.Id;
  FIsDeleting := True;
  FView.ShowDeleting(True);
  FChanges.BeginChange(Id);
  FRunner.Run(
    procedure
    begin
      Service.Remove(Id);
    end,
    procedure(Failure: TApiFailure)
    begin
      if (KeepAlive <> nil) and (FView <> nil) and (Request = FRequest) then
        Deleted(Failure);
    end);
end;

procedure TTaskActionsController.Deleted(const Failure: TApiFailure);
begin
  FIsDeleting := False;
  DismissQuestion;
  if Failure.Kind <> fkNone then
  begin
    Report(FPending.Id, Failure);
    Exit;
  end;
  FNotifier.Success(STextToastDeleted);
  FChanges.ReloadAfterChange(FPending.Id);
end;

end.
