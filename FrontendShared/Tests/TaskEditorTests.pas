/// <summary> The screen logic of the task editor, and the rules of the description. </summary>
unit TaskEditorTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, Models.ApiFailure, Models.Task, Models.TaskRules,
  Controllers.Screens, Controllers.TaskEditor, Fakes, TaskFakes;

type
  [TestFixture]
  TDescriptionRulesTests = class
  public
    [Test]
    procedure Description_IsCheckedTrimmed_LikeTheApiDoes;
  end;

  [TestFixture]
  TTaskEditorTests = class
  private
    FService: TFakeTaskService;
    FRunner: TFakeRunner;
    FNotifier: TFakeNotifier;
    FList: TFakeListController;
    FView: TFakeEditorView;
    FEditor: ITaskEditorController;
    procedure Type_(const Description: string; Priority: TTaskPriority = tpLow);
    procedure OpenTask(Status: TTaskStatus = tsDoing);
    function Failure(Status: Integer; const Message: string;
      const Field: string = ''): TApiFailure;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OpenNew_ShowsAnEmptyFormWithLowPriority;
    [Test]
    procedure Save_EmptyDescription_SaysSoAndSendsNothing;
    [Test]
    procedure Error_IsUpdatedWhileTypingAfterASave;
    [Test]
    procedure Save_New_SendsTheTrimmedDraftClosesTellsAndReloads;
    [Test]
    procedure Save_Twice_SendsOnce;
    [Test]
    procedure Cancel_WhileSaving_IsIgnored;
    [Test]
    procedure Cancel_ClosesWithoutSendingEvenWithEdits;
    [Test]
    procedure OpenTask_LoadsItAndFillsTheForm;
    [Test]
    procedure OpenTask_Busy_IsIgnored;
    [Test]
    [TestCase('gone', '404,True')]
    [TestCase('server', '500,False')]
    procedure Load_Failed_ClosesAndTells(Status: Integer; Reloads: Boolean);
    [Test]
    procedure Load_AnswerAfterCancel_IsIgnored;
    [Test]
    procedure Save_Existing_Updates;
    [Test]
    procedure Save_FieldError_IsShownUnderTheDescriptionUntilItChanges;
    [Test]
    procedure Save_OtherError_IsShownInTheBannerAndKeepsTheData;
    [Test]
    procedure Save_GoneTask_ClosesTellsAndReloads;
    [Test]
    [TestCase('todo', '0,False')]
    [TestCase('doing', '1,True')]
    [TestCase('done', '2,False')]
    procedure MoveBack_IsOfferedForADoingTaskOnly(Status: Integer; Offered: Boolean);
    [Test]
    procedure MoveBack_WithUnsavedEdits_IsDisabledWithItsHint;
    [Test]
    procedure MoveBack_Succeeds_ClosesTellsAndReloads;
    [Test]
    [TestCase('conflict', '409')]
    [TestCase('gone', '404')]
    procedure MoveBack_Outdated_ClosesAndReloads(Status: Integer);
    [Test]
    procedure MoveBack_ServerError_StaysWithABanner;
    [Test]
    procedure SessionEnd_ClosesEvenWhileSavingAndIgnoresTheAnswer;
    [Test]
    procedure SessionEnded_Answer_IsLeftToTheApp;
    [Test]
    procedure OpenNew_WhileOpen_KeepsWhatWasTyped;
    [Test]
    procedure Change_WhileSaving_IsIgnored;
    [Test]
    procedure Cancel_WhileMovingBack_IsIgnored;
    [Test]
    procedure Open_AfterAFailedSave_StartsClean;
  end;

implementation

uses
  UI.Texts;

procedure TDescriptionRulesTests.Description_IsCheckedTrimmed_LikeTheApiDoes;
begin
  Assert.IsTrue(DescriptionProblem('') = dpRequired);
  Assert.IsTrue(DescriptionProblem(' '#9#13#10#$00A0#$3000#$FEFF) = dpRequired);
  Assert.IsTrue(DescriptionProblem('a'#1'b') = dpControlCharacter);
  Assert.IsTrue(DescriptionProblem('a'#9'b') = dpControlCharacter);
  Assert.IsTrue(DescriptionProblem(StringOfChar('a', 100)) = dpNone);
  Assert.IsTrue(DescriptionProblem('  ' + StringOfChar('a', 100) + '  ') = dpNone);
  Assert.IsTrue(DescriptionProblem(StringOfChar('a', 101)) = dpTooLong);
  Assert.AreEqual('a b', TrimDescription(#$2003' a b '#10));
  Assert.AreEqual(STextValidationDescriptionLength, DescriptionMessage(dpTooLong));
  Assert.AreEqual('', DescriptionMessage(dpNone));
end;

procedure TTaskEditorTests.Setup;
var
  Service: TFakeTaskService;
begin
  Service := TFakeTaskService.Create;
  FService := Service;
  FRunner := TFakeRunner.Create;
  FNotifier := TFakeNotifier.Create;
  FList := TFakeListController.Create;
  FView := TFakeEditorView.Create;
  FEditor := TTaskEditorController.Create(Service, FRunner, FNotifier, FList);
  FEditor.Attach(FView);
end;

procedure TTaskEditorTests.TearDown;
begin
  FRunner.Discard;
  FEditor.Detach;
  FEditor := nil;
end;

procedure TTaskEditorTests.Type_(const Description: string; Priority: TTaskPriority);
var
  Draft: TTaskDraft;
begin
  // The view keeps what it is told, as a form does.
  FView.Draft.Description := Description;
  FView.Draft.Priority := Priority;
  Draft.Description := Description;
  Draft.Priority := Priority;
  FEditor.Change(Draft);
end;

procedure TTaskEditorTests.OpenTask(Status: TTaskStatus);
begin
  FService.TaskStatus := Status;
  FEditor.OpenTask(ATask(5, Status));
end;

function TTaskEditorTests.Failure(Status: Integer; const Message, Field: string): TApiFailure;
var
  Error: TFieldError;
begin
  Result := TApiFailure.Http(Status, Message, nil);
  if Field = '' then
    Exit;
  Error.Field := Field;
  Error.Message := Message;
  Result.FieldErrors := [Error];
end;

procedure TTaskEditorTests.OpenNew_ShowsAnEmptyFormWithLowPriority;
begin
  FEditor.OpenNew;
  Assert.IsTrue(FView.IsShown);
  Assert.AreEqual(STextEditorTitleNew, FView.Title);
  Assert.AreEqual('', FView.Draft.Description);
  Assert.IsTrue(FView.Draft.Priority = tpLow);
  Assert.AreEqual('0/100', FView.Counter);
  Assert.IsTrue(FView.Activity = eaIdle);
  Assert.IsFalse(FView.MoveBackOffered);
  Assert.IsTrue(FView.Focused = efDescription);
end;

procedure TTaskEditorTests.Save_EmptyDescription_SaysSoAndSendsNothing;
begin
  FEditor.OpenNew;
  Type_('   ');
  Assert.AreEqual('', FView.DescriptionError, 'no error before the first save');
  FEditor.Save;
  Assert.AreEqual(STextValidationDescriptionRequired, FView.DescriptionError);
  Assert.IsTrue(FView.Focused = efDescription);
  Assert.AreEqual('', FService.Changes);
end;

procedure TTaskEditorTests.Error_IsUpdatedWhileTypingAfterASave;
begin
  FEditor.OpenNew;
  FEditor.Save;
  Type_('a');
  Assert.AreEqual('', FView.DescriptionError);
  Type_('a'#1);
  Assert.AreEqual(STextValidationDescriptionControl, FView.DescriptionError);
end;

procedure TTaskEditorTests.Save_New_SendsTheTrimmedDraftClosesTellsAndReloads;
begin
  FEditor.OpenNew;
  Type_('  Buy milk  ', tpHigh);
  Assert.AreEqual('12/100', FView.Counter);
  FEditor.Save;
  Assert.AreEqual('add:Buy milk:2 ', FService.Changes);
  Assert.IsFalse(FView.IsShown);
  Assert.AreEqual('ok:' + STextToastCreated + ' ', FNotifier.Messages);
  Assert.AreEqual('created ', FList.Calls);
end;

procedure TTaskEditorTests.Save_Twice_SendsOnce;
begin
  FRunner.Deferred := True;
  FEditor.OpenNew;
  Type_('a');
  FEditor.Save;
  Assert.IsTrue(FView.Activity = eaSaving);
  FEditor.Save;
  FRunner.Flush;
  Assert.AreEqual('add:a:0 ', FService.Changes);
end;

procedure TTaskEditorTests.Cancel_WhileSaving_IsIgnored;
begin
  FRunner.Deferred := True;
  FEditor.OpenNew;
  Type_('a');
  FEditor.Save;
  FEditor.Cancel;
  Assert.IsTrue(FView.IsShown);
end;

procedure TTaskEditorTests.Cancel_ClosesWithoutSendingEvenWithEdits;
begin
  FEditor.OpenNew;
  Type_('a');
  FEditor.Cancel;
  Assert.IsFalse(FView.IsShown);
  Assert.AreEqual('', FService.Changes);
  Assert.AreEqual('', FList.Calls);
end;

procedure TTaskEditorTests.OpenTask_LoadsItAndFillsTheForm;
begin
  FRunner.Deferred := True;
  OpenTask;
  Assert.AreEqual(STextEditorTitleEdit, FView.Title);
  Assert.IsTrue(FView.Activity = eaLoading);
  FEditor.Save;
  FRunner.Flush;
  Assert.AreEqual('get:5 ', FService.Changes);
  Assert.IsTrue(FView.Activity = eaIdle);
  Assert.AreEqual('Task 5', FView.Draft.Description);
  Assert.AreEqual(Int64(5), FView.Task.Id);
  Assert.AreEqual('6/100', FView.Counter);
  Assert.IsTrue(FView.Focused = efDescription);
end;

procedure TTaskEditorTests.OpenTask_Busy_IsIgnored;
begin
  FList.Busy := True;
  OpenTask;
  Assert.IsFalse(FView.IsShown);
end;

procedure TTaskEditorTests.Load_Failed_ClosesAndTells(Status: Integer; Reloads: Boolean);
begin
  FService.Failure := Failure(Status, 'Broken.');
  OpenTask;
  Assert.IsFalse(FView.IsShown);
  if Reloads then
  begin
    Assert.AreEqual('error:' + STextErrorNotFound + ' ', FNotifier.Messages);
    Assert.AreEqual('changed:5 ', FList.Calls);
  end
  else
  begin
    Assert.AreEqual('error:Broken. ', FNotifier.Messages);
    Assert.AreEqual('', FList.Calls);
  end;
end;

procedure TTaskEditorTests.Load_AnswerAfterCancel_IsIgnored;
begin
  FRunner.Deferred := True;
  OpenTask;
  FEditor.Cancel;
  FEditor.OpenNew;
  FRunner.Flush;
  Assert.AreEqual(STextEditorTitleNew, FView.Title);
  Assert.AreEqual('', FView.Draft.Description);
end;

procedure TTaskEditorTests.Save_Existing_Updates;
begin
  OpenTask;
  FService.Changes := '';
  Type_('New text', tpMedium);
  FEditor.Save;
  Assert.AreEqual('update:5:New text:1 ', FService.Changes);
  Assert.AreEqual('ok:' + STextToastUpdated + ' ', FNotifier.Messages);
  Assert.AreEqual('reload ', FList.Calls);
  Assert.IsFalse(FView.IsShown);
end;

procedure TTaskEditorTests.Save_FieldError_IsShownUnderTheDescriptionUntilItChanges;
begin
  FEditor.OpenNew;
  Type_('a');
  FService.Failure := Failure(400, 'Not this one.', 'description');
  FEditor.Save;
  Assert.IsTrue(FView.IsShown);
  Assert.AreEqual('Not this one.', FView.DescriptionError);
  Assert.AreEqual('', FView.Banner);
  Assert.IsTrue(FView.Focused = efDescription);
  Type_('a', tpHigh);
  Assert.AreEqual('Not this one.', FView.DescriptionError, 'only the text clears it');
  Type_('ab');
  Assert.AreEqual('', FView.DescriptionError);
end;

procedure TTaskEditorTests.Save_OtherError_IsShownInTheBannerAndKeepsTheData;
begin
  FEditor.OpenNew;
  Type_('a');
  FService.Failure := TApiFailure.Network;
  FEditor.Save;
  Assert.IsTrue(FView.IsShown);
  Assert.AreEqual(STextErrorNetwork, FView.Banner);
  Assert.IsTrue(FView.Activity = eaIdle);
  Assert.IsTrue(FView.Focused = efSave);
  Assert.AreEqual('a', FView.Draft.Description);
  FService.Failure := Default(TApiFailure);
  FRunner.Deferred := True;
  FEditor.Save;
  Assert.AreEqual('', FView.Banner, 'the banner goes when it is sent again');
end;

procedure TTaskEditorTests.Save_GoneTask_ClosesTellsAndReloads;
begin
  OpenTask;
  FService.Failure := Failure(404, 'Task not found.');
  FEditor.Save;
  Assert.IsFalse(FView.IsShown);
  Assert.AreEqual('error:' + STextErrorNotFound + ' ', FNotifier.Messages);
  Assert.AreEqual('changed:5 ', FList.Calls);
end;

procedure TTaskEditorTests.MoveBack_IsOfferedForADoingTaskOnly(Status: Integer; Offered: Boolean);
begin
  OpenTask(TTaskStatus(Status));
  Assert.AreEqual(Offered, FView.MoveBackOffered);
  FService.Changes := '';
  FEditor.MoveBack;
  Assert.AreEqual(Offered, FService.Changes <> '');
end;

procedure TTaskEditorTests.MoveBack_WithUnsavedEdits_IsDisabledWithItsHint;
begin
  OpenTask;
  Assert.IsTrue(FView.MoveBackEnabled);
  Assert.IsFalse(FView.MoveBackHinted);
  Type_('Task 5', tpHigh);
  Assert.IsFalse(FView.MoveBackEnabled);
  Assert.IsTrue(FView.MoveBackHinted);
  FService.Changes := '';
  FEditor.MoveBack;
  Assert.AreEqual('', FService.Changes);
  Type_('Task 5');
  Assert.IsTrue(FView.MoveBackEnabled);
end;

procedure TTaskEditorTests.MoveBack_Succeeds_ClosesTellsAndReloads;
begin
  OpenTask;
  FService.Changes := '';
  FEditor.MoveBack;
  Assert.AreEqual('status:5=0 ', FService.Changes);
  Assert.IsFalse(FView.IsShown);
  Assert.AreEqual('ok:' + STextToastStatus.Replace('{status}', STextStatusTodo) + ' ',
    FNotifier.Messages);
  Assert.AreEqual('changed:5 ', FList.Calls);
end;

procedure TTaskEditorTests.MoveBack_Outdated_ClosesAndReloads(Status: Integer);
begin
  OpenTask;
  FService.Failure := Failure(Status, 'Too late.');
  FEditor.MoveBack;
  Assert.IsFalse(FView.IsShown);
  Assert.AreEqual('changed:5 ', FList.Calls);
end;

procedure TTaskEditorTests.MoveBack_ServerError_StaysWithABanner;
begin
  OpenTask;
  FService.Failure := Failure(500, 'Broken.');
  FEditor.MoveBack;
  Assert.IsTrue(FView.IsShown);
  Assert.AreEqual('Broken.', FView.Banner);
  Assert.IsTrue(FView.Focused = efMoveBack);
  Assert.AreEqual('', FNotifier.Messages);
end;

procedure TTaskEditorTests.SessionEnd_ClosesEvenWhileSavingAndIgnoresTheAnswer;
begin
  FRunner.Deferred := True;
  FEditor.OpenNew;
  Type_('a');
  FEditor.Save;
  FEditor.Close;
  Assert.IsFalse(FView.IsShown);
  FRunner.Flush;
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('', FList.Calls);
end;

procedure TTaskEditorTests.SessionEnded_Answer_IsLeftToTheApp;
begin
  FService.Failure := TApiFailure.SessionEnded;
  OpenTask;
  Assert.AreEqual('', FNotifier.Messages);
  Assert.AreEqual('', FList.Calls);
end;

procedure TTaskEditorTests.OpenNew_WhileOpen_KeepsWhatWasTyped;
begin
  FEditor.OpenNew;
  Type_('a');
  FEditor.OpenNew;
  Assert.AreEqual('a', FView.Draft.Description);
end;

procedure TTaskEditorTests.Change_WhileSaving_IsIgnored;
begin
  FRunner.Deferred := True;
  FEditor.OpenNew;
  Type_('a');
  FEditor.Save;
  Type_('abc');
  Assert.AreEqual('1/100', FView.Counter);
end;

procedure TTaskEditorTests.Cancel_WhileMovingBack_IsIgnored;
begin
  OpenTask;
  FRunner.Deferred := True;
  FEditor.MoveBack;
  FEditor.Cancel;
  Assert.IsTrue(FView.IsShown);
end;

procedure TTaskEditorTests.Open_AfterAFailedSave_StartsClean;
begin
  FEditor.OpenNew;
  FEditor.Save;
  FEditor.Cancel;
  FEditor.OpenNew;
  Assert.AreEqual('', FView.DescriptionError, 'not submitted yet');
  Type_('a');
  FService.Failure := Failure(400, 'Taken.', 'description');
  FEditor.Save;
  Assert.AreEqual('Taken.', FView.DescriptionError);
  FEditor.Cancel;
  FEditor.OpenNew;
  Assert.AreEqual('', FView.DescriptionError, 'what the API said was about another task');
end;

initialization
  TDUnitX.RegisterTestFixture(TDescriptionRulesTests);
  TDUnitX.RegisterTestFixture(TTaskEditorTests);

end.
