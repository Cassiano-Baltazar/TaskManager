/// <summary> The parts of the signed-in screen as they are streamed from their .dfm, with
/// controllers that write down what they are asked. </summary>
unit TaskViewTests;

interface

uses
  DUnitX.TestFramework, System.Classes, System.Types, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Winapi.Windows, Winapi.Messages, Views.TaskList, Views.TaskEditor, UI.DeleteDialog, UI.Select,
  UI.TaskRow, UI.Button, UI.Toast,
  Models.Task, Models.TaskQuery, Controllers.TaskList, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.Messages, Models.TaskRules, UI.Input, TaskFakes;

type
  [TestFixture]
  TTaskViewTests = class
  private
    FForm: TForm;
    FList: TTaskListView;
    FToast: TUIToast;
    FFocusLost: Integer;
    FController: TFakeListController;
    FActions: TFakeActionsController;
    FControllerHold: ITaskListController;
    FActionsHold: ITaskActionsController;
    FEditorController: TFakeEditorController;
    FEditorHold: ITaskEditorController;
    FEditor: TTaskEditorView;
    FDialog: TUIDeleteDialog;
    FShownChanges: Integer;
    procedure ShownChanged(Sender: TObject);
    function EditorView: ITaskEditorView;
    function DeleteView: IDeleteView;
    procedure PresentTask(Status: TTaskStatus);
    procedure AssertBodyHasNoOverlap;
    procedure AssertWrapsToTheEnd(Message: TControl; LineHeight: Integer);
    procedure ToastFocusLost(Sender: TObject);
    function ListView: ITaskListView;
    function Notifier: INotifier;
    function Row(Index: Integer): TUITaskRow;
    function RowCount: Integer;
    function VisibleRows: Integer;
    procedure ShowPage(const Ids: array of Int64);
    procedure Choose(Select: TUISelect; Index: Integer);
    procedure TypeSearch(const Text: string);
    procedure ClickTwice(Button: TWinControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Loading_ShowsTheSpinner;
    [Test]
    procedure LoadFailed_TriesAgain;
    [Test]
    procedure NoTasks_OffersANewTask;
    [Test]
    procedure NoMatch_ClearsTheFilters;
    [Test]
    procedure Count_StandsInTheToolbar;
    [Test]
    procedure LongMessage_GrowsTheStateBlock;
    [Test]
    procedure Search_WaitsForAPauseInTheTyping;
    [Test]
    procedure Search_IsSubmittedByEnter;
    [Test]
    procedure Selects_TellTheChoiceOfTheUser;
    [Test]
    procedure Selects_KeepTheirValueUnderTheWheel;
    [Test]
    procedure Selects_AreAsHighAsTheInputs;
    [Test]
    procedure Selects_KeepTheirHeightWhenTheListOpens;
    [Test]
    procedure Query_IsShownAndCanBeCleared;
    [Test]
    procedure Rows_AreReusedAndHidden;
    [Test]
    procedure BusyRow_KeepsTheFocusAndDoesNothing;
    [Test]
    procedure Paging_UnavailableButtonDoesNothing;
    [Test]
    procedure StatusAction_CountsADoubleClickOnce;
    [Test]
    procedure Description_KeepsAmpersandAndBar;
    [Test]
    procedure Widths_LeaveNoOverlap;
    [Test]
    procedure Toast_Success_HasNoCloseButton;
    [Test]
    procedure Toast_Error_ClosesAndReportsTheLostFocus;
    [Test]
    procedure ListButtons_AskForTheEditorAndTheDelete;
    [Test]
    procedure Editor_NewTask_HasNoStatusAndNoDates;
    [Test]
    procedure Editor_ExistingTask_ShowsStatusDatesAndMoveBack;
    [Test]
    procedure Editor_Fields_ReportTheDraft;
    [Test]
    procedure Editor_Activity_DisablesTheFormAndTheWayOut;
    [Test]
    procedure Editor_Error_StandsBesideTheCounter;
    [Test]
    procedure Editor_EnterOnTheClosedPriority_Saves;
    [Test]
    procedure Editor_LowWindow_ScrollsTheBodyAndKeepsTheButtons;
    [Test]
    procedure Editor_Dismiss_LeavesNothingToUndo;
    [Test]
    procedure DeleteDialog_AsksAndForwards;
    [Test]
    procedure DeleteDialog_WrapsADescriptionWithNoSpaces;
    [Test]
    procedure Toast_WrapsAMessageWithNoSpaces;
    [Test]
    procedure StateBlock_WrapsAMessageWithNoSpaces;
    [Test]
    procedure Editor_WrapsServerMessagesWithNoSpaces;
    [Test]
    procedure Selects_EnterLeavesTheListOpen;
    [Test]
    procedure Toast_CloseButton_HasAFocusRingThatShows;
  end;

implementation

uses
  System.SysUtils, Vcl.Graphics, UI.Texts, Vcl.WinXCtrls, UI.Theme, UI.Drawing, UI.ActivationKey;

const
  /// <summary> As an address is: nowhere to break the line but inside it. </summary>
  LongWord = 'https://tracker.example.com/projects/taskmanager/issues/2026/' +
    'aaaaaaaaaabbbbbbbbbbccccccccccdddd';

// What the window measures: Height may lag behind after a change of scale.
function WindowHeight(Control: TWinControl): Integer;
var
  Window: TRect;
begin
  GetWindowRect(Control.Handle, Window);
  Result := Window.Height;
end;

procedure TTaskViewTests.Setup;
begin
  TActivationKey.Release;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1366, 700);
  FList := TTaskListView.Create(FForm);
  FList.Parent := FForm;
  FList.Align := alClient;
  FToast := TUIToast.Create(FForm);
  FToast.Parent := FForm;
  FToast.OnFocusLost := ToastFocusLost;
  FFocusLost := 0;
  FController := TFakeListController.Create;
  FControllerHold := FController;
  FActions := TFakeActionsController.Create;
  FActionsHold := FActions;
  FEditorController := TFakeEditorController.Create;
  FEditorHold := FEditorController;
  FList.Attach(FControllerHold, FActionsHold, FEditorHold);
  FShownChanges := 0;
  FEditor := TTaskEditorView.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.Visible := False;
  FEditor.OnShownChanged := ShownChanged;
  FEditor.Attach(FEditorHold);
  FDialog := TUIDeleteDialog.Create(FForm);
  FDialog.Parent := FForm;
  FDialog.Visible := False;
  FDialog.OnShownChanged := ShownChanged;
  FDialog.Attach(FActionsHold);
end;

procedure TTaskViewTests.TearDown;
begin
  FForm.Free;
  FControllerHold := nil;
  FActionsHold := nil;
  FEditorHold := nil;
end;

procedure TTaskViewTests.ShownChanged(Sender: TObject);
begin
  Inc(FShownChanges);
end;

function TTaskViewTests.EditorView: ITaskEditorView;
begin
  Result := FEditor;
end;

function TTaskViewTests.DeleteView: IDeleteView;
begin
  Result := FDialog;
end;

procedure TTaskViewTests.PresentTask(Status: TTaskStatus);
begin
  EditorView.Present(STextEditorTitleEdit, Default(TTaskDraft));
  EditorView.ShowTask(ATask(3, Status));
end;

procedure TTaskViewTests.AssertBodyHasNoOverlap;
var
  First, Second: Integer;
  One, Other: TControl;
  Shared: TRect;
begin
  for First := 0 to FEditor.Body.ControlCount - 1 do
  begin
    One := FEditor.Body.Controls[First];
    for Second := First + 1 to FEditor.Body.ControlCount - 1 do
    begin
      Other := FEditor.Body.Controls[Second];
      // The counter stands in the room that the error of the input leaves.
      if ((One = FEditor.CounterText) and (Other = FEditor.DescriptionInput)) or
        ((One = FEditor.DescriptionInput) and (Other = FEditor.CounterText)) then
        Continue;
      if One.Visible and Other.Visible and
        IntersectRect(Shared, One.BoundsRect, Other.BoundsRect) then
        Assert.Fail(One.Name + ' overlaps ' + Other.Name);
    end;
  end;
end;

procedure TTaskViewTests.ToastFocusLost(Sender: TObject);
begin
  Inc(FFocusLost);
end;

function TTaskViewTests.ListView: ITaskListView;
begin
  Result := FList;
end;

function TTaskViewTests.Notifier: INotifier;
begin
  Result := FToast;
end;

// The rows are the frames that the list created, in the order they stand.
function TTaskViewTests.Row(Index: Integer): TUITaskRow;
var
  Child, Found: Integer;
begin
  Found := 0;
  for Child := 0 to FList.Content.ControlCount - 1 do
    if FList.Content.Controls[Child] is TUITaskRow then
    begin
      if Found = Index then
        Exit(TUITaskRow(FList.Content.Controls[Child]));
      Inc(Found);
    end;
  Result := nil;
end;

function TTaskViewTests.RowCount: Integer;
begin
  Result := 0;
  while Row(Result) <> nil do
    Inc(Result);
end;

function TTaskViewTests.VisibleRows: Integer;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 0 to RowCount - 1 do
    if Row(Index).Visible then
      Inc(Result);
end;

procedure TTaskViewTests.ShowPage(const Ids: array of Int64);
var
  Page: TTaskPage;
begin
  Page := APage(Ids, 1, 1, Length(Ids));
  ListView.ShowState(lsTasks, '');
  ListView.ShowTasks(Page.Items);
end;

// What Windows tells the combo box when the user picks an item.
procedure TTaskViewTests.Choose(Select: TUISelect; Index: Integer);
begin
  Select.Combo.HandleNeeded;
  Select.Combo.ItemIndex := Index;
  Select.Combo.Perform(CN_COMMAND, MakeWParam(0, CBN_SELCHANGE), Select.Combo.Handle);
end;

procedure TTaskViewTests.TypeSearch(const Text: string);
var
  Character: Char;
begin
  FList.Toolbar.SearchInput.Edit.HandleNeeded;
  for Character in Text do
    FList.Toolbar.SearchInput.Edit.Perform(WM_CHAR, Ord(Character), 0);
end;

procedure TTaskViewTests.ClickTwice(Button: TWinControl);
const
  Messages: array[0..3] of Cardinal = (WM_LBUTTONDOWN, WM_LBUTTONUP, WM_LBUTTONDBLCLK,
    WM_LBUTTONUP);
var
  Message: Cardinal;
begin
  Button.HandleNeeded;
  for Message in Messages do
    Button.Perform(Message, MK_LBUTTON, MakeLParam(5, 5));
end;

procedure TTaskViewTests.Loading_ShowsTheSpinner;
begin
  ListView.ShowState(lsLoading, '');
  Assert.IsTrue(FList.StateBlock.Visible);
  Assert.IsTrue(FList.StateBlock.Spinner.Visible);
  Assert.AreEqual(STextListLoading, FList.StateBlock.MessageText.Caption);
  Assert.IsFalse(FList.StateBlock.ActionButton.Visible);
  Assert.IsFalse(FList.TableHeader.Visible);
end;

procedure TTaskViewTests.LoadFailed_TriesAgain;
begin
  ListView.ShowState(lsFailed, STextErrorNetwork);
  Assert.AreEqual(STextLoadErrorTitle, FList.StateBlock.TitleText.Caption);
  Assert.AreEqual(STextErrorNetwork, FList.StateBlock.MessageText.Caption);
  Assert.AreEqual(STextLoadErrorRetry, FList.StateBlock.ActionButton.Caption);
  FList.StateBlock.ActionButton.Click;
  Assert.AreEqual('reload ', FController.Calls);
end;

procedure TTaskViewTests.NoTasks_OffersANewTask;
begin
  ListView.ShowState(lsEmpty, '');
  Assert.AreEqual(STextEmptyTitle, FList.StateBlock.TitleText.Caption);
  Assert.AreEqual(STextListNewTask, FList.StateBlock.ActionButton.Caption);
  FList.StateBlock.ActionButton.Click;
  Assert.AreEqual('new ', FEditorController.Calls);
end;

procedure TTaskViewTests.NoMatch_ClearsTheFilters;
begin
  ListView.ShowState(lsNoMatch, '');
  Assert.AreEqual(STextListClearFilters, FList.StateBlock.ActionButton.Caption);
  FList.StateBlock.ActionButton.Click;
  Assert.AreEqual('clear ', FController.Calls);
end;

procedure TTaskViewTests.Count_StandsInTheToolbar;
begin
  ShowPage([1]);
  ListView.ShowCount('8 tasks');
  ListView.ShowReloading(True);
  Assert.IsFalse(FList.StateBlock.Visible);
  Assert.IsTrue(FList.TableHeader.Visible);
  Assert.AreEqual('8 tasks', FList.Toolbar.CountText.Caption);
  Assert.IsTrue(FList.Toolbar.ReloadIndicator.Visible);
  Assert.IsTrue(FList.Toolbar.ReloadIndicator.BoundsRect.Right <
    FList.Toolbar.CountText.BoundsRect.Right);
end;

procedure TTaskViewTests.LongMessage_GrowsTheStateBlock;
var
  Short: Integer;
begin
  ListView.ShowState(lsFailed, 'Short.');
  Short := FList.StateBlock.Height;
  ListView.ShowState(lsFailed, STextErrorNetwork + STextErrorNetwork + STextErrorNetwork +
    STextErrorNetwork + STextErrorNetwork + STextErrorNetwork);
  Assert.IsTrue(FList.StateBlock.Height > Short);
  Assert.IsTrue(FList.StateBlock.MessageText.BoundsRect.Bottom <=
    FList.StateBlock.ActionButton.Top);
end;

procedure TTaskViewTests.Search_WaitsForAPauseInTheTyping;
begin
  TypeSearch('ab');
  Assert.AreEqual('type:a type:ab ', FController.Calls);
  Assert.AreEqual(400, Integer(FList.Toolbar.SearchTimer.Interval));
  Assert.IsTrue(FList.Toolbar.SearchTimer.Enabled);
  FList.Toolbar.SearchTimer.OnTimer(FList.Toolbar.SearchTimer);
  Assert.IsFalse(FList.Toolbar.SearchTimer.Enabled);
  Assert.AreEqual('type:a type:ab settle ', FController.Calls);
end;

procedure TTaskViewTests.Search_IsSubmittedByEnter;
var
  Key: Word;
begin
  TypeSearch('a');
  Key := VK_RETURN;
  FList.Toolbar.SearchInput.Edit.OnKeyDown(FList.Toolbar.SearchInput.Edit, Key, []);
  Assert.IsFalse(FList.Toolbar.SearchTimer.Enabled);
  Assert.AreEqual('type:a type:a now ', FController.Calls);
end;

procedure TTaskViewTests.Selects_TellTheChoiceOfTheUser;
begin
  Choose(FList.Toolbar.StatusSelect, 2);
  Choose(FList.Toolbar.PrioritySelect, 1);
  Choose(FList.Toolbar.SortSelect, 4);
  Assert.AreEqual('status:1 priority:0 sort:4 ', FController.Calls);
end;

procedure TTaskViewTests.Selects_KeepTheirValueUnderTheWheel;
begin
  FList.Toolbar.StatusSelect.Combo.HandleNeeded;
  FList.Toolbar.StatusSelect.Combo.Perform(WM_MOUSEWHEEL, MakeWParam(0, Word(-WHEEL_DELTA)),
    0);
  Assert.AreEqual(0, FList.Toolbar.StatusSelect.ItemIndex);
  Assert.AreEqual('', FController.Calls);
end;

procedure TTaskViewTests.Selects_AreAsHighAsTheInputs;
begin
  ListView.ShowState(lsLoading, '');
  Assert.AreEqual(44, WindowHeight(FList.Toolbar.StatusSelect.Combo));
  Assert.AreEqual(FList.Toolbar.SearchInput.Height, FList.Toolbar.StatusSelect.Height);
  FForm.ScaleForPPI(144);
  Assert.AreEqual(66, WindowHeight(FList.Toolbar.StatusSelect.Combo));
end;

// What Windows tells the combo box as its list opens.
procedure TTaskViewTests.Selects_KeepTheirHeightWhenTheListOpens;
var
  Combo: TWinControl;
begin
  ListView.ShowState(lsLoading, '');
  Combo := FList.Toolbar.SortSelect.Combo;
  Combo.HandleNeeded;
  Combo.Perform(CN_COMMAND, MakeWParam(0, CBN_DROPDOWN), Combo.Handle);
  Assert.AreEqual(44, WindowHeight(Combo));
end;

procedure TTaskViewTests.Query_IsShownAndCanBeCleared;
var
  Query: TTaskQuery;
begin
  Query := TTaskQuery.Initial;
  Query.Status := Ord(tsDone);
  Query.Sort := soDescription;
  ListView.ShowQuery('milk', Query, '', True);
  Assert.AreEqual('milk', FList.Toolbar.SearchInput.Text);
  Assert.AreEqual(3, FList.Toolbar.StatusSelect.ItemIndex);
  Assert.AreEqual(0, FList.Toolbar.PrioritySelect.ItemIndex);
  Assert.AreEqual(4, FList.Toolbar.SortSelect.ItemIndex);
  Assert.IsTrue(FList.Toolbar.ClearButton.Visible);
  FController.Calls := '';
  FList.Toolbar.ClearButton.Click;
  Assert.AreEqual('clear ', FController.Calls);
  ListView.ShowQuery('', TTaskQuery.Initial, '', False);
  Assert.IsFalse(FList.Toolbar.ClearButton.Visible);
end;

procedure TTaskViewTests.Rows_AreReusedAndHidden;
var
  First: TUITaskRow;
begin
  ShowPage([1, 2, 3]);
  First := Row(0);
  Assert.AreEqual(3, VisibleRows);
  Assert.AreEqual(56, Row(1).Top);
  ShowPage([4]);
  Assert.AreEqual(3, RowCount);
  Assert.AreEqual(1, VisibleRows);
  Assert.AreSame(First, Row(0));
  Assert.AreEqual(Int64(4), First.Task.Id);
  ListView.ShowState(lsNoMatch, '');
  Assert.AreEqual(0, VisibleRows);
end;

procedure TTaskViewTests.BusyRow_KeepsTheFocusAndDoesNothing;
begin
  ShowPage([1, 2]);
  Assert.IsTrue(Row(1).BusyIndicator.IndicatorColor <> aicCustom, 'an idle row loaded its spinner again');
  FForm.ActiveControl := Row(1).ActionButton;
  ListView.SetTaskBusy(2, True);
  Assert.IsTrue(Row(1).BusyIndicator.IndicatorColor = aicCustom);
  Assert.IsTrue(Row(0).ActionButton.Available);
  Assert.IsTrue(Row(1).ActionButton.Enabled, 'disabled');
  Assert.IsTrue(FForm.ActiveControl = Row(1).ActionButton, 'the focus is lost');
  Assert.IsFalse(Row(1).ActionButton.Available);
  Assert.IsFalse(Row(1).EditButton.Available);
  Assert.IsFalse(Row(1).DeleteButton.Available);
  Assert.IsTrue(Row(1).BusyIndicator.Visible);
  Assert.AreEqual('', Row(1).ActionButton.Caption);
  Row(1).ActionButton.Click;
  Row(1).DeleteButton.Click;
  Assert.AreEqual('', FActions.Calls);
  ListView.SetTaskBusy(2, False);
  Assert.IsTrue(Row(1).ActionButton.Available);
  Assert.IsFalse(Row(1).BusyIndicator.Visible);
  Assert.AreEqual(STextActionStart, Row(1).ActionButton.Caption);
end;

procedure TTaskViewTests.Paging_UnavailableButtonDoesNothing;
begin
  ShowPage([1]);
  ListView.ShowPaging('Page 1 of 2', False, True);
  Assert.IsTrue(FList.Paging.Visible);
  Assert.IsFalse(FList.PreviousButton.Available);
  Assert.IsTrue(FList.PreviousButton.Enabled);
  FList.PreviousButton.Click;
  FList.NextButton.Click;
  Assert.AreEqual('next ', FController.Calls);
  ListView.ShowReloading(True);
  Assert.IsFalse(FList.NextButton.Available);
  ListView.ShowPaging('', False, False);
  Assert.IsFalse(FList.Paging.Visible);
end;

procedure TTaskViewTests.StatusAction_CountsADoubleClickOnce;
begin
  ShowPage([5]);
  ClickTwice(Row(0).ActionButton);
  Assert.AreEqual('advance:5 ', FActions.Calls);
end;

procedure TTaskViewTests.Description_KeepsAmpersandAndBar;
const
  Description = 'R&D | plan';
var
  Page: TTaskPage;
begin
  Page := APage([1], 1, 1, 1);
  Page.Items[0].Description := Description;
  ListView.ShowState(lsTasks, '');
  ListView.ShowTasks(Page.Items);
  Assert.AreEqual(Description, Row(0).DescriptionText.Caption);
  Assert.IsFalse(Row(0).DescriptionText.ShowAccelChar);
  Assert.AreEqual(Description, Row(0).DescriptionText.Hint);
  Assert.AreEqual('Edit "R&&D | plan"', Row(0).EditButton.Caption);
end;

procedure TTaskViewTests.Widths_LeaveNoOverlap;

  procedure AssertNoOverlap(Parent: TWinControl);
  var
    First, Second: Integer;
    One, Other: TControl;
    Shared: TRect;
  begin
    for First := 0 to Parent.ControlCount - 1 do
    begin
      One := Parent.Controls[First];
      // The spinner stands over the action button while the row is busy.
      if not One.Visible then
        Continue;
      for Second := First + 1 to Parent.ControlCount - 1 do
      begin
        Other := Parent.Controls[Second];
        if Other.Visible and IntersectRect(Shared, One.BoundsRect, Other.BoundsRect) then
          Assert.Fail(Format('%s overlaps %s at %d', [One.Name, Other.Name, FForm.Width]));
      end;
      Assert.IsTrue(One.BoundsRect.Right <= Parent.Width, One.Name + ' is cut at the right');
    end;
  end;

const
  Widths: array[0..1] of Integer = (900, 1366);
var
  Width: Integer;
begin
  ShowPage([1]);
  ListView.ShowCount('1000 tasks');
  ListView.ShowPaging('Page 1 of 50', False, True);
  ListView.ShowQuery('a', TTaskQuery.Initial, '', True);
  for Width in Widths do
  begin
    FForm.ClientWidth := Width;
    AssertNoOverlap(FList.Toolbar);
    AssertNoOverlap(FList.TableHeader);
    AssertNoOverlap(Row(0).Surface);
    AssertNoOverlap(FList.Paging);
  end;
end;

procedure TTaskViewTests.Toast_Success_HasNoCloseButton;
begin
  Notifier.Success(STextToastStatus);
  Assert.IsTrue(FToast.Visible);
  Assert.IsFalse(FToast.CloseButton.Visible);
  Assert.AreEqual(FForm.ClientHeight - 16, FToast.BoundsRect.Bottom);
end;

procedure TTaskViewTests.Toast_Error_ClosesAndReportsTheLostFocus;
begin
  Notifier.Error(STextErrorNetwork);
  Assert.IsTrue(FToast.CloseButton.Visible);
  Assert.AreEqual(STextActionClose, FToast.CloseButton.Caption);
  FForm.ActiveControl := FToast.CloseButton;
  FToast.CloseButton.Click;
  Assert.IsFalse(FToast.Visible);
  Assert.AreEqual(1, FFocusLost);
end;

procedure TTaskViewTests.ListButtons_AskForTheEditorAndTheDelete;
begin
  ShowPage([5]);
  FList.Toolbar.NewButton.Click;
  Row(0).EditButton.Click;
  Row(0).DeleteButton.Click;
  Assert.AreEqual('new edit:5 ', FEditorController.Calls);
  Assert.AreEqual('ask:5 ', FActions.Calls);
end;

procedure TTaskViewTests.Editor_NewTask_HasNoStatusAndNoDates;
begin
  PresentTask(tsDoing);
  EditorView.ShowMoveBack(True, True, True);
  EditorView.ShowBanner(STextErrorNetwork);
  EditorView.ShowCounter('6/100');
  EditorView.Present(STextEditorTitleNew, Default(TTaskDraft));
  Assert.IsTrue(FEditor.Visible);
  Assert.AreEqual(STextEditorTitleNew, FEditor.TitleText.Caption);
  Assert.IsFalse(FEditor.StatusChip.Visible);
  Assert.IsFalse(FEditor.StatusCaption.Visible);
  Assert.IsFalse(FEditor.MoveBackButton.Visible);
  Assert.IsFalse(FEditor.HintText.Visible);
  Assert.IsFalse(FEditor.DatesText.Visible);
  Assert.IsFalse(FEditor.Banner.Visible);
  Assert.AreEqual('', FEditor.DescriptionInput.Text);
  Assert.AreEqual(0, FEditor.PrioritySelect.ItemIndex);
  Assert.AreEqual('', FEditor.CounterText.Caption);
  Assert.IsTrue(FForm.ActiveControl = FEditor.CancelButton);
  Assert.AreEqual(480, FEditor.Width);
  Assert.AreEqual(44, WindowHeight(FEditor.PrioritySelect.Combo));
  Assert.AreEqual(2, FShownChanges);
end;

procedure TTaskViewTests.Editor_ExistingTask_ShowsStatusDatesAndMoveBack;
begin
  PresentTask(tsDoing);
  EditorView.ShowMoveBack(True, False, True);
  Assert.AreEqual('Task 3', FEditor.DescriptionInput.Text);
  Assert.IsTrue(FEditor.StatusChip.Visible);
  Assert.IsTrue(string(FEditor.DatesText.Caption).StartsWith('Created '), FEditor.DatesText.Caption);
  Assert.IsTrue(string(FEditor.DatesText.Caption).EndsWith('Finished -'), FEditor.DatesText.Caption);
  Assert.IsTrue(FEditor.MoveBackButton.Visible);
  Assert.IsFalse(FEditor.MoveBackButton.Enabled);
  Assert.IsTrue(FEditor.HintText.Visible);
  AssertBodyHasNoOverlap;
  EditorView.ShowMoveBack(False, False, False);
  Assert.IsFalse(FEditor.MoveBackButton.Visible);
end;

procedure TTaskViewTests.Editor_Fields_ReportTheDraft;
begin
  EditorView.Present(STextEditorTitleNew, Default(TTaskDraft));
  FEditor.DescriptionInput.Edit.HandleNeeded;
  FEditor.DescriptionInput.Edit.Perform(WM_CHAR, Ord('a'), 0);
  Assert.AreEqual('a', FEditorController.Draft.Description);
  Choose(FEditor.PrioritySelect, 2);
  Assert.AreEqual(Ord(tpHigh), Ord(FEditorController.Draft.Priority));
  Assert.AreEqual(DescriptionMaxLength, FEditor.DescriptionInput.Edit.MaxLength);
end;

procedure TTaskViewTests.Editor_Activity_DisablesTheFormAndTheWayOut;
begin
  PresentTask(tsTodo);
  EditorView.ShowActivity(eaLoading);
  Assert.IsTrue(FEditor.LoadingIndicator.Visible);
  Assert.IsTrue(FEditor.CancelButton.Enabled);
  Assert.IsFalse(FEditor.SaveButton.Enabled);
  EditorView.ShowActivity(eaSaving);
  Assert.IsFalse(FEditor.LoadingIndicator.Visible);
  Assert.IsFalse(FEditor.CancelButton.Enabled);
  Assert.IsFalse(FEditor.DescriptionInput.Edit.Enabled);
  Assert.IsFalse(FEditor.PrioritySelect.Combo.Enabled);
  Assert.AreEqual(STextEditorSaving, FEditor.SaveButton.Caption);
  EditorView.ShowActivity(eaMovingBack);
  Assert.AreEqual(STextEditorMovingBack, FEditor.MoveBackButton.Caption);
  Assert.IsFalse(FEditor.CancelButton.Enabled);
  EditorView.ShowActivity(eaIdle);
  Assert.IsTrue(FEditor.PrioritySelect.Combo.Enabled);
  Assert.IsTrue(FEditor.SaveButton.Enabled);
  Assert.AreEqual(STextEditorSave, FEditor.SaveButton.Caption);
end;

procedure TTaskViewTests.Editor_Error_StandsBesideTheCounter;
var
  Input: TUIInput;
begin
  EditorView.Present(STextEditorTitleNew, Default(TTaskDraft));
  EditorView.ShowCounter('0/100');
  EditorView.ShowDescriptionError(STextValidationDescriptionRequired);
  Input := FEditor.DescriptionInput;
  Assert.IsTrue(Input.ErrorText.Visible);
  Assert.AreEqual(Input.Top + Input.ErrorText.Top, FEditor.CounterText.Top);
  Assert.IsTrue(Input.ErrorText.BoundsRect.Right <= FEditor.CounterText.Left);
  // The frame of the input is as wide as the body: the counter must be stacked over it.
  FEditor.CounterText.HandleNeeded;
  Input.HandleNeeded;
  Assert.IsTrue(ChildWindowFromPoint(FEditor.Body.Handle, FEditor.CounterText.BoundsRect.CenterPoint) =
    FEditor.CounterText.Handle, 'the counter is covered');
  AssertBodyHasNoOverlap;
end;

procedure TTaskViewTests.Editor_EnterOnTheClosedPriority_Saves;
var
  Key: Word;
begin
  EditorView.Present(STextEditorTitleNew, Default(TTaskDraft));
  FEditor.PrioritySelect.Combo.HandleNeeded;
  Key := VK_RETURN;
  FEditor.PrioritySelect.Combo.OnKeyDown(FEditor.PrioritySelect.Combo, Key, []);
  Assert.AreEqual('save ', FEditorController.Calls);
  Assert.IsFalse(FEditor.PrioritySelect.Combo.DroppedDown);
end;

procedure TTaskViewTests.Editor_LowWindow_ScrollsTheBodyAndKeepsTheButtons;
begin
  FForm.ClientHeight := 400;
  PresentTask(tsDoing);
  EditorView.ShowMoveBack(True, False, True);
  EditorView.ShowBanner(STextErrorNetwork);
  Assert.AreEqual(400 - 32, FEditor.Height);
  Assert.IsTrue(FEditor.Scroll.VertScrollBar.Range > FEditor.Scroll.ClientHeight);
  Assert.AreEqual(FEditor.Height - 24, FEditor.SaveButton.BoundsRect.Bottom);
  Assert.IsTrue(FEditor.Scroll.BoundsRect.Bottom <= FEditor.SaveButton.Top);
  Assert.AreEqual(FEditor.DescriptionInput.Width, FEditor.Scroll.ClientWidth);
  AssertBodyHasNoOverlap;
end;

procedure TTaskViewTests.Editor_Dismiss_LeavesNothingToUndo;
begin
  PresentTask(tsTodo);
  FEditor.DescriptionInput.Edit.HandleNeeded;
  FEditor.DescriptionInput.Edit.Perform(WM_CHAR, Ord('a'), 0);
  EditorView.Dismiss;
  Assert.IsFalse(FEditor.Visible);
  Assert.AreEqual('', FEditor.DescriptionInput.Text);
  Assert.AreEqual(0, Integer(FEditor.DescriptionInput.Edit.Perform(EM_CANUNDO, 0, 0)));
  Assert.AreEqual(2, FShownChanges);
end;

procedure TTaskViewTests.DeleteDialog_AsksAndForwards;
begin
  DeleteView.ShowDeleteQuestion('"R&D" will be deleted.');
  Assert.IsTrue(FDialog.Visible);
  Assert.AreEqual(STextDeleteTitle, FDialog.TitleText.Caption);
  Assert.AreEqual('"R&D" will be deleted.', FDialog.MessageText.Caption);
  Assert.IsTrue(FForm.ActiveControl = FDialog.CancelButton);
  FDialog.DeleteButton.Click;
  FDialog.CancelButton.Click;
  Assert.AreEqual('confirm cancel ', FActions.Calls);
  DeleteView.ShowDeleting(True);
  Assert.IsFalse(FDialog.CancelButton.Enabled);
  Assert.IsFalse(FDialog.DeleteButton.Enabled);
  Assert.AreEqual(STextDeleteDeleting, FDialog.DeleteButton.Caption);
  DeleteView.HideDeleteQuestion;
  DeleteView.HideDeleteQuestion;
  Assert.IsFalse(FDialog.Visible);
  Assert.AreEqual(2, FShownChanges);
end;

// The label is high enough for more than one line, and something is written below the first.
procedure TTaskViewTests.AssertWrapsToTheEnd(Message: TControl; LineHeight: Integer);
var
  Picture: TBitmap;
  X, Y: Integer;
begin
  Assert.IsTrue(Message.Height > LineHeight, 'one line only: ' + Message.Name);
  Picture := TBitmap.Create;
  try
    Picture.SetSize(Message.Parent.Width, Message.Parent.Height);
    Message.Parent.HandleNeeded;
    Picture.Canvas.Lock;
    Message.Parent.PaintTo(Picture.Canvas.Handle, 0, 0);
    for Y := Message.Top + LineHeight to Message.BoundsRect.Bottom - 1 do
      for X := Message.Left to Message.BoundsRect.Right - 1 do
        if Picture.Canvas.Pixels[X, Y] <>
          Picture.Canvas.Pixels[Message.Left, Message.Top + LineHeight] then
          Exit;
    Assert.Fail('nothing below the first line: ' + Message.Name);
  finally
    Picture.Canvas.Unlock;
    Picture.Free;
  end;
end;

procedure TTaskViewTests.DeleteDialog_WrapsADescriptionWithNoSpaces;
begin
  DeleteView.ShowDeleteQuestion(LongWord);
  AssertWrapsToTheEnd(FDialog.MessageText, LineHeightBody);
  Assert.IsTrue(FDialog.MessageText.BoundsRect.Bottom <= FDialog.CancelButton.Top);
end;

procedure TTaskViewTests.Toast_WrapsAMessageWithNoSpaces;
begin
  Notifier.Error(LongWord);
  AssertWrapsToTheEnd(FToast.MessageText, LineHeightLabel);
end;

procedure TTaskViewTests.StateBlock_WrapsAMessageWithNoSpaces;
begin
  ListView.ShowState(lsFailed, LongWord + LongWord);
  AssertWrapsToTheEnd(FList.StateBlock.MessageText, LineHeightLabel);
end;

procedure TTaskViewTests.Editor_WrapsServerMessagesWithNoSpaces;
begin
  EditorView.Present(STextEditorTitleNew, Default(TTaskDraft));
  EditorView.ShowBanner(LongWord);
  EditorView.ShowDescriptionError(LongWord);
  AssertWrapsToTheEnd(FEditor.Banner.MessageText, LineHeightLabel);
  AssertWrapsToTheEnd(FEditor.DescriptionInput.ErrorText, LineHeightCaption);
end;

// Posted, so that the message loop turns the key into its character, as for a real one.
procedure TTaskViewTests.Selects_EnterLeavesTheListOpen;
var
  Combo: TComboBox;
begin
  ListView.ShowState(lsLoading, '');
  Combo := FList.Toolbar.SortSelect.Combo;
  Combo.HandleNeeded;
  PostMessage(Combo.Handle, WM_KEYDOWN, VK_RETURN, 0);
  Application.ProcessMessages;
  Assert.IsTrue(Combo.DroppedDown);
  Combo.DroppedDown := False;
end;

procedure TTaskViewTests.Toast_CloseButton_HasAFocusRingThatShows;
var
  Picture: TBitmap;
  Item: TDrawItemStruct;
begin
  Notifier.Error(STextErrorNetwork);
  Picture := TBitmap.Create;
  try
    Picture.SetSize(FToast.CloseButton.Width, FToast.CloseButton.Height);
    Picture.Canvas.Lock;
    Item := Default(TDrawItemStruct);
    Item.itemState := ODS_FOCUS;
    Item.hDC := Picture.Canvas.Handle;
    FToast.CloseButton.Perform(CN_DRAWITEM, 0, LPARAM(@Item));
    Assert.AreEqual(Integer(ToColor(ColorOnPrimary)),
      Integer(Picture.Canvas.Pixels[Picture.Width div 2, 0]));
    Picture.Canvas.Unlock;
  finally
    Picture.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskViewTests);

end.
