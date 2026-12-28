/// <summary> Screen logic of the task editor: create, edit and move back to To do. </summary>
unit Controllers.TaskEditor;

interface

uses
  System.SysUtils, Models.ApiFailure, Models.Task, Models.TaskRules, Services.Tasks,
  Services.Background, Controllers.Messages, Controllers.TaskChanges, Controllers.Screens;

type
  TEditorActivity = (eaIdle, eaLoading, eaSaving, eaMovingBack);
  TEditorFocus = (efDescription, efSave, efMoveBack);

  ITaskEditorView = interface
    ['{B2E47C19-0A85-4D3F-9C61-7F5D28A4E0B3}']
    /// <summary> Opens the editor with this form and nothing else: no status, no errors.
    /// </summary>
    procedure Present(const Title: string; const Draft: TTaskDraft);
    /// <summary> Fills the form with a task that exists, and shows its status and dates.
    /// </summary>
    procedure ShowTask(const Task: TTaskItem);
    /// <summary> Anything but idle disables the form; saving and moving back also the way out.
    /// </summary>
    procedure ShowActivity(Activity: TEditorActivity);
    procedure ShowCounter(const Text: string);
    /// <summary> An empty text takes the error away. </summary>
    procedure ShowDescriptionError(const Text: string);
    procedure ShowBanner(const Text: string);
    procedure ShowMoveBack(Offered, Enabled, Hinted: Boolean);
    procedure Focus(Target: TEditorFocus);
    procedure Dismiss;
  end;

  ITaskEditorController = interface(ISignedInScreen)
    ['{94D7A3F0-52BE-4C18-8E2A-1B6C0D9F47A5}']
    procedure Attach(const View: ITaskEditorView);
    procedure Detach;
    procedure OpenNew;
    procedure OpenTask(const Task: TTaskItem);
    /// <summary> The form as the user has it now. </summary>
    procedure Change(const Draft: TTaskDraft);
    procedure Save;
    procedure MoveBack;
    /// <summary> Closes without asking, unless a change is being sent. </summary>
    procedure Cancel;
  end;

  TTaskEditorController = class(TInterfacedObject, ITaskEditorController, ISignedInScreen)
  private
    FService: ITaskService;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FChanges: ITaskChanges;
    FView: ITaskEditorView;
    FTask: TTaskItem;
    FDraft: TTaskDraft;
    FActivity: TEditorActivity;
    FIsOpen: Boolean;
    FIsExisting: Boolean;
    FIsSubmitted: Boolean;
    FApiError: string;
    /// <summary> Changes whenever the editor opens or closes: older answers are ignored.
    /// </summary>
    FRequest: Integer;
    procedure Present(const Title: string);
    procedure Dismiss;
    procedure Run(Activity: TEditorActivity; const Work: TProc;
      const Completed: TProc<TApiFailure>);
    procedure SetActivity(Value: TEditorActivity);
    procedure Loaded(Id: Int64; const Task: TTaskItem; const Failure: TApiFailure);
    procedure Saved(const Failure: TApiFailure);
    procedure MovedBack(const Failure: TApiFailure);
    procedure DismissWith(Id: Int64; const Failure: TApiFailure);
    procedure ShowSaveFailure(const Failure: TApiFailure);
    function CanSend: Boolean;
    function HasUnsavedChanges: Boolean;
    function CanMoveBack: Boolean;
    procedure ShowForm;
    procedure ShowDescriptionError;
    procedure ShowMoveBack;
  public
    constructor Create(const Service: ITaskService; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const Changes: ITaskChanges);
    procedure Attach(const View: ITaskEditorView);
    procedure Detach;
    procedure Open;
    procedure Close;
    procedure OpenNew;
    procedure OpenTask(const Task: TTaskItem);
    procedure Change(const Draft: TTaskDraft);
    procedure Save;
    procedure MoveBack;
    procedure Cancel;
  end;

function DescriptionMessage(Problem: TDescriptionProblem): string;

implementation

uses
  UI.Texts, UI.TaskLooks;

function DescriptionMessage(Problem: TDescriptionProblem): string;
const
  Messages: array[TDescriptionProblem] of string = ('', STextValidationDescriptionRequired,
    STextValidationDescriptionControl, STextValidationDescriptionLength);
begin
  Result := Messages[Problem];
end;

constructor TTaskEditorController.Create(const Service: ITaskService;
  const Runner: IBackgroundRunner; const Notifier: INotifier; const Changes: ITaskChanges);
begin
  inherited Create;
  FService := Service;
  FRunner := Runner;
  FNotifier := Notifier;
  FChanges := Changes;
end;

procedure TTaskEditorController.Attach(const View: ITaskEditorView);
begin
  FView := View;
end;

// The notifier is a screen too: nothing of them is held once they are let go.
procedure TTaskEditorController.Detach;
begin
  FView := nil;
  FNotifier := nil;
end;

procedure TTaskEditorController.Open;
begin
  Close;
end;

// The end of the session: the editor goes, whatever it was doing.
procedure TTaskEditorController.Close;
begin
  if FIsOpen then
    Dismiss;
end;

procedure TTaskEditorController.Cancel;
begin
  if FIsOpen and not (FActivity in [eaSaving, eaMovingBack]) then
    Dismiss;
end;

procedure TTaskEditorController.Dismiss;
begin
  Inc(FRequest);
  FIsOpen := False;
  if FView <> nil then
    FView.Dismiss;
end;

procedure TTaskEditorController.Present(const Title: string);
begin
  Inc(FRequest);
  FDraft := Default(TTaskDraft);
  FTask := Default(TTaskItem);
  FIsOpen := True;
  FIsSubmitted := False;
  FApiError := '';
  // While it fills the form, what the view reports is not an edit.
  FActivity := eaLoading;
  FView.Present(Title, FDraft);
end;

procedure TTaskEditorController.OpenNew;
begin
  if FIsOpen then
    Exit;
  FIsExisting := False;
  Present(STextEditorTitleNew);
  SetActivity(eaIdle);
  ShowForm;
  FView.Focus(efDescription);
end;

// The task is asked again, so that an old list does not overwrite the change of another user.
procedure TTaskEditorController.OpenTask(const Task: TTaskItem);
var
  Service: ITaskService;
  Id: Int64;
  Answer: TTaskItem;
begin
  if FIsOpen or FChanges.IsBusy(Task.Id) then
    Exit;
  FIsExisting := True;
  Present(STextEditorTitleEdit);
  Service := FService;
  Id := Task.Id;
  Run(eaLoading,
    procedure
    begin
      Answer := Service.Get(Id);
    end,
    procedure(Failure: TApiFailure)
    begin
      Loaded(Id, Answer, Failure);
    end);
end;

procedure TTaskEditorController.Loaded(Id: Int64; const Task: TTaskItem;
  const Failure: TApiFailure);
begin
  if Failure.Kind <> fkNone then
  begin
    DismissWith(Id, Failure);
    Exit;
  end;
  FTask := Task;
  FView.ShowTask(Task);
  FDraft.Description := Task.Description;
  FDraft.Priority := Task.Priority;
  SetActivity(eaIdle);
  ShowForm;
  FView.Focus(efDescription);
end;

// An answer that is not for the editor on screen is dropped; a session that ended closes it.
procedure TTaskEditorController.Run(Activity: TEditorActivity; const Work: TProc;
  const Completed: TProc<TApiFailure>);
var
  KeepAlive: ITaskEditorController;
  Request: Integer;
begin
  KeepAlive := Self;
  Request := FRequest;
  SetActivity(Activity);
  FRunner.Run(Work,
    procedure(Failure: TApiFailure)
    begin
      if (KeepAlive = nil) or (FView = nil) or (Request <> FRequest) then
        Exit;
      if Failure.Kind <> fkSessionEnded then
        Completed(Failure);
    end);
end;

procedure TTaskEditorController.SetActivity(Value: TEditorActivity);
begin
  FActivity := Value;
  FView.ShowActivity(Value);
  ShowMoveBack;
end;

procedure TTaskEditorController.Change(const Draft: TTaskDraft);
begin
  if not FIsOpen or (FActivity <> eaIdle) then
    Exit;
  // What the API said was about the text it was sent.
  if Draft.Description <> FDraft.Description then
    FApiError := '';
  FDraft := Draft;
  ShowForm;
end;

function TTaskEditorController.CanSend: Boolean;
begin
  Result := FIsOpen and (FActivity = eaIdle);
end;

procedure TTaskEditorController.Save;
var
  Service: ITaskService;
  Draft: TTaskDraft;
  Existing: Boolean;
  Id: Int64;
begin
  if not CanSend then
    Exit;
  FIsSubmitted := True;
  ShowDescriptionError;
  if DescriptionProblem(FDraft.Description) <> dpNone then
  begin
    FView.Focus(efDescription);
    Exit;
  end;
  Service := FService;
  Draft := FDraft;
  Draft.Description := TrimDescription(Draft.Description);
  Existing := FIsExisting;
  Id := FTask.Id;
  FView.ShowBanner('');
  Run(eaSaving,
    procedure
    begin
      if Existing then
        Service.Update(Id, Draft)
      else
        Service.Add(Draft);
    end,
    procedure(Failure: TApiFailure)
    begin
      Saved(Failure);
    end);
end;

procedure TTaskEditorController.Saved(const Failure: TApiFailure);
begin
  if Failure.Kind = fkNone then
  begin
    Dismiss;
    if FIsExisting then
    begin
      FNotifier.Success(STextToastUpdated);
      FChanges.Reload;
    end
    else
    begin
      FNotifier.Success(STextToastCreated);
      FChanges.ReloadAfterCreate;
    end;
    Exit;
  end;
  if FIsExisting and (Failure.Status = HttpNotFound) then
  begin
    DismissWith(FTask.Id, Failure);
    Exit;
  end;
  SetActivity(eaIdle);
  ShowSaveFailure(Failure);
end;

procedure TTaskEditorController.ShowSaveFailure(const Failure: TApiFailure);
begin
  FApiError := Failure.FieldMessage('description');
  if FApiError <> '' then
  begin
    ShowDescriptionError;
    FView.Focus(efDescription);
    Exit;
  end;
  FView.ShowBanner(FirstFailureText(Failure));
  FView.Focus(efSave);
end;

function TTaskEditorController.HasUnsavedChanges: Boolean;
begin
  Result := FIsExisting and
    ((FDraft.Description <> FTask.Description) or (FDraft.Priority <> FTask.Priority));
end;

function TTaskEditorController.CanMoveBack: Boolean;
begin
  Result := FIsExisting and (FTask.Id <> 0) and (FTask.Status = tsDoing);
end;

procedure TTaskEditorController.MoveBack;
var
  Service: ITaskService;
  Id: Int64;
begin
  if not CanSend or not CanMoveBack or HasUnsavedChanges then
    Exit;
  Service := FService;
  Id := FTask.Id;
  FView.ShowBanner('');
  Run(eaMovingBack,
    procedure
    begin
      Service.ChangeStatus(Id, tsTodo);
    end,
    procedure(Failure: TApiFailure)
    begin
      MovedBack(Failure);
    end);
end;

procedure TTaskEditorController.MovedBack(const Failure: TApiFailure);
begin
  if Failure.Kind = fkNone then
  begin
    Dismiss;
    FNotifier.Success(STextToastStatus.Replace('{status}', StatusLook(tsTodo).Caption));
    FChanges.ReloadAfterChange(FTask.Id);
    Exit;
  end;
  if IsOutdatedTask(Failure) then
  begin
    DismissWith(FTask.Id, Failure);
    Exit;
  end;
  SetActivity(eaIdle);
  FView.ShowBanner(FailureText(Failure));
  FView.Focus(efMoveBack);
end;

procedure TTaskEditorController.DismissWith(Id: Int64; const Failure: TApiFailure);
begin
  Dismiss;
  FNotifier.Error(TaskFailureText(Failure));
  if IsOutdatedTask(Failure) then
    FChanges.ReloadAfterConflict(Id);
end;

procedure TTaskEditorController.ShowForm;
begin
  FView.ShowCounter(STextEditorCounter.Replace('{count}',
    Length(FDraft.Description).ToString));
  ShowDescriptionError;
  ShowMoveBack;
end;

// Before the first save only what the API said is shown.
procedure TTaskEditorController.ShowDescriptionError;
begin
  if FApiError <> '' then
    FView.ShowDescriptionError(FApiError)
  else if FIsSubmitted then
    FView.ShowDescriptionError(DescriptionMessage(DescriptionProblem(FDraft.Description)))
  else
    FView.ShowDescriptionError('');
end;

procedure TTaskEditorController.ShowMoveBack;
begin
  FView.ShowMoveBack(CanMoveBack, (FActivity = eaIdle) and not HasUnsavedChanges,
    CanMoveBack and HasUnsavedChanges);
end;

end.
