/// <summary> What is done to a task of the list: change its status and delete it. </summary>
unit Controllers.TaskActions;

interface

uses
  System.SysUtils, Models.ApiFailure, Models.Task, Services.Tasks, Services.Background,
  Controllers.Messages, Controllers.TaskList, Controllers.Screens;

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
    procedure AskToDelete(const Task: TTaskItem);
    procedure ConfirmDelete;
    procedure CancelDelete;
  end;

  TTaskActionsController = class(TInterfacedObject, ITaskActionsController, ISignedInScreen)
  private
    FService: ITaskService;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FList: ITaskListController;
    FView: IDeleteView;
    FPending: TTaskItem;
    FIsAsking: Boolean;
    FIsDeleting: Boolean;
    /// <summary> Changes with each session: answers to the calls of an ended one are ignored.
    /// </summary>
    FRequest: Integer;
    procedure Send(Id: Int64; const Work: TProc; const Succeeded: TProc);
    procedure Deleted(const Failure: TApiFailure);
    procedure Report(Id: Int64; const Failure: TApiFailure);
    procedure DismissQuestion;
  public
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const List: ITaskListController);
    procedure Attach(const View: IDeleteView);
    procedure Detach;
    procedure Open;
    procedure Close;
    procedure Advance(const Task: TTaskItem);
    procedure AskToDelete(const Task: TTaskItem);
    procedure ConfirmDelete;
    procedure CancelDelete;
  end;

implementation

uses
  UI.Texts, UI.TaskLooks;

constructor TTaskActionsController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier; const List: ITaskListController);
begin
  inherited Create;
  FService := Service;
  FRunner := Runner;
  FNotifier := Notifier;
  FList := List;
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
var
  Service: ITaskService;
  Id: Int64;
  Target: TTaskStatus;
begin
  if FList.IsBusy(Task.Id) then
    Exit;
  Service := FService;
  Id := Task.Id;
  Target := NextStatus(Task.Status);
  Send(Id,
    procedure
    begin
      Service.ChangeStatus(Id, Target);
    end,
    procedure
    begin
      FNotifier.Success(STextToastStatus.Replace('{status}', StatusLook(Target).Caption));
      FList.ReloadAfterChange(Id);
    end);
end;

procedure TTaskActionsController.Send(Id: Int64; const Work: TProc; const Succeeded: TProc);
var
  KeepAlive: ITaskActionsController;
  Request: Integer;
begin
  KeepAlive := Self;
  Request := FRequest;
  FList.BeginChange(Id);
  FRunner.Run(Work,
    procedure(Failure: TApiFailure)
    begin
      // An answer that comes while the app closes, or after its session, has no one to be told.
      if (KeepAlive = nil) or (FView = nil) or (Request <> FRequest) then
        Exit;
      if Failure.Kind = fkNone then
        Succeeded()
      else
        Report(Id, Failure);
    end);
end;

// A task that is gone or was changed by someone else also leaves the list behind.
procedure TTaskActionsController.Report(Id: Int64; const Failure: TApiFailure);
begin
  if Failure.Kind = fkSessionEnded then
    Exit;
  FNotifier.Error(TaskFailureText(Failure));
  if IsOutdatedTask(Failure) then
    FList.ReloadAfterChange(Id)
  else
    FList.EndChange(Id);
end;

procedure TTaskActionsController.AskToDelete(const Task: TTaskItem);
begin
  if FIsAsking or FList.IsBusy(Task.Id) then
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
  FList.BeginChange(Id);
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
  FList.ReloadAfterChange(FPending.Id);
end;

end.
