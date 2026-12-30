/// <summary> The frames of the task list as they are streamed from their .fmx files: what the user
/// does must reach the controllers, and the parts must take the places of each width. </summary>
unit TaskViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types,
  FMX.Controls, FMX.Forms, Models.Task, Models.TaskQuery, Controllers.TaskList,
  Controllers.TaskActions, Controllers.TaskEditor, Controllers.Messages, Views.Home, TaskFakes;

type
  [TestFixture]
  TTaskViewTests = class
  private
    FHome: THomeView;
    FWindow: TForm;
    FList: TFakeListController;
    FActions: TFakeActionsController;
    FListKeeper: ITaskListController;
    FActionsKeeper: ITaskActionsController;
    FEditor: TFakeEditorController;
    FEditorKeeper: ITaskEditorController;
    function Form: ITaskEditorView;
    procedure OpenExisting(Width: Integer);
    function View: ITaskListView;
    procedure Show(Width, Height: Integer; const Ids: array of Int64);
    procedure Click(Control: TControl);
    procedure AssertNoOverlap(const Controls: array of TControl);
    procedure AssertReachableByTab(Control: TControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Search_TypingPauseAndEnter_ReachTheController;
    [Test]
    procedure Selects_AndClear_ReachTheController;
    [Test]
    procedure Selects_StartOnTheirFirstOption;
    [Test]
    procedure ShowQuery_GivesTheControlsTheSelection;
    [Test]
    procedure Paging_Buttons_ReachTheControllerWhenEnabled;
    [Test]
    procedure Item_Buttons_ReachTheActionsWithTheirTask;
    [Test]
    procedure StatusAction_DoubleClickAndHeldEnter_CountOnce;
    [Test]
    procedure StateBlock_Button_RetriesOrClears;
    [Test]
    procedure Desktop_IsATableUnderAFixedHeader;
    [Test]
    procedure Phone_IsCardsUnderAFilterPanel;
    [Test]
    procedure Items_AreReusedAndHiddenWhenTheyAreNotNeeded;
    [Test]
    procedure BusyTask_HasItsActionsDisabled;
    [Test]
    procedure Dialog_ButtonsAndBack_ReachTheActions;
    [Test]
    procedure Toast_Error_CanBeClosedAndSuccessGoesByItself;
    [Test]
    procedure Toast_CloseButton_HasAFocusRingThatShows;
    [Test]
    procedure NewTask_Buttons_OpenTheEditor;
    [Test]
    procedure Card_LongDescription_IsTwoLinesWithAnEllipsis;
    [Test]
    procedure Editor_FieldsAndButtons_ReachTheController;
    [Test]
    procedure Editor_Desktop_IsADialog;
    [Test]
    procedure Editor_Phone_IsAScreenWithABottomBar;
    [Test]
    procedure Editor_Keyboard_LeavesTheFieldAndTheButtonsAboveIt;
    [Test]
    procedure Editor_CoversTheScreenAndGivesTheFocusBack;
    [Test]
    procedure Editor_Activity_DisablesTheFormAndTheWayOut;
    [Test]
    [TestCase('desktop', '1366,DescriptionInput PrioritySelect MoveBackButton CancelButton SaveButton')]
    [TestCase('phone', '390,BackButton DescriptionInput PrioritySelect MoveBackButton CancelButton SaveButton')]
    procedure Editor_TabKey_StaysInTheEditor(Width: Integer; const Walk: string);
    [Test]
    procedure StatusAction_HeldSpaceOrEnterAcrossTheBusyTime_CountsOnce;
    [Test]
    procedure Item_Reused_ShowsNothingOfTheLastTask;
    [Test]
    procedure List_ScrollToTop_GoesBackUp;
    [Test]
    procedure Selects_ShowTheFocus;
    [Test]
    procedure Phone_ClearFilters_IsInThePanel;
    [Test]
    procedure Dates_AreShownInLocalTime;
    [Test]
    procedure Toast_StaysAboveTheKeyboard;
    [Test]
    procedure Editor_Focus_GoesWhereAsked;
    [Test]
    procedure Editor_WhileBusy_TheFieldsAndMoveBackAreDisabled;
    [Test]
    procedure Editor_OpenedAgain_StartsClean;
    [Test]
    procedure Editor_Desktop_StaysAboveTheKeyboard;
    [Test]
    procedure Editor_Phone_TheKeyboardBringsTheDescriptionUp;
    [Test]
    procedure HeldEnter_OnAField_SubmitsOnce;
    [Test]
    procedure HeldEnter_OnASelect_SubmitsOnce;
    [Test]
    procedure Clear_OfAFocusedField_KeepsTheFocusAndTheHeldKey;
    [Test]
    procedure List_Desktop_TheScrollBarLeavesTheRowsAlone;
    [Test]
    procedure Phone_ClearFilters_WithNothingToClear_IsNotInThePanel;
    [Test]
    procedure Editor_StatusCaption_HasTheSizeOfALabel;
    [Test]
    procedure Focusable_Parts_AreInTheTabLists;
    [Test]
    [TestCase('desktop', '1366,ListSegment BoardSegment SignOutButton SearchInput StatusSelect PrioritySelect SortSelect NewButton KindSelect FromField ToField ReportButton,')]
    [TestCase('phone', '390,ListSegment BoardSegment SignOutIconButton SearchInput FiltersButton ReportIconButton,NewBarButton ')]
    procedure TabKey_WalksTheScreenFromTheTopDown(Width: Integer; const Top, Bottom: string);
  end;

implementation

uses
  System.StrUtils, System.DateUtils, UI.Select, UI.Button, UI.ActivationKey, UI.Input, UI.TaskLooks, UI.Theme, UI.Texts, UI.TaskItem, UI.Controls, Views.TaskEditor;

type
  TControlAccess = class(TControl);

function Item(Home: THomeView; Index: Integer): TUITaskItem;
var
  Child: TControl;
begin
  Result := nil;
  for Child in Home.TaskList.Scroll.Content.Controls do
    if Child is TUITaskItem then
    begin
      if Index = 0 then
        Exit(TUITaskItem(Child));
      Dec(Index);
    end;
end;

procedure TTaskViewTests.Setup;
begin
  TActivationKey.Release;
  FHome := THomeView.Create(nil);
  FList := TFakeListController.Create;
  FListKeeper := FList;
  FActions := TFakeActionsController.Create;
  FActionsKeeper := FActions;
  FEditor := TFakeEditorController.Create;
  FEditorKeeper := FEditor;
  FHome.Attach(FList, FActions, FEditor);
  // A real window, which is never shown, gives the view focus.
  FWindow := TForm.CreateNew(nil);
  FHome.Parent := FWindow;
end;

procedure TTaskViewTests.TearDown;
begin
  FWindow.Focused := nil;
  FHome.Parent := nil;
  FreeAndNil(FWindow);
  FHome.Free;
  // The styles are let go by a queued call, which the tests do not pump.
  CheckSynchronize;
  FListKeeper := nil;
  FActionsKeeper := nil;
  FEditorKeeper := nil;
end;

function TTaskViewTests.Form: ITaskEditorView;
begin
  Result := FHome.EditorView;
end;

// What the controller does when a task that is being done is opened.
procedure TTaskViewTests.OpenExisting(Width: Integer);
begin
  Show(Width, 700, [1]);
  Form.Present(STextEditorTitleEdit, Default(TTaskDraft));
  Form.ShowTask(ATask(1, tsDoing));
  Form.ShowActivity(eaIdle);
  Form.ShowCounter('6/100');
  Form.ShowMoveBack(True, True, False);
end;

function TTaskViewTests.View: ITaskListView;
begin
  Result := FHome.ListView;
end;

procedure TTaskViewTests.Show(Width, Height: Integer; const Ids: array of Int64);
var
  Page: TTaskPage;
begin
  FHome.SetBounds(0, 0, Width, Height);
  Page := APage(Ids, 1, 1, Length(Ids));
  View.ShowState(lsTasks, '');
  View.ShowTasks(Page.Items);
end;

procedure TTaskViewTests.Click(Control: TControl);
begin
  TControlAccess(Control).Click;
end;

procedure TTaskViewTests.AssertNoOverlap(const Controls: array of TControl);
var
  First, Second: Integer;
  Common: TRectF;
begin
  for First := 0 to High(Controls) do
    for Second := First + 1 to High(Controls) do
    begin
      Common := TRectF.Intersect(Controls[First].BoundsRect, Controls[Second].BoundsRect);
      Assert.IsFalse(Common.Width * Common.Height > 0.5,
        Controls[First].Name + ' and ' + Controls[Second].Name);
    end;
end;

procedure TTaskViewTests.Search_TypingPauseAndEnter_ReachTheController;
var
  Key: Word;
  KeyChar: WideChar;
begin
  Show(1366, 768, [1]);
  FList.Calls := '';
  FHome.TaskList.Toolbar.SearchInput.Edit.Text := 'milk';
  Assert.AreEqual('type:milk ', FList.Calls);
  Assert.IsTrue(FHome.TaskList.Toolbar.SearchTimer.Enabled);
  Assert.AreEqual(400, Integer(FHome.TaskList.Toolbar.SearchTimer.Interval));
  FList.Calls := '';
  FHome.TaskList.Toolbar.SearchTimer.OnTimer(FHome.TaskList.Toolbar.SearchTimer);
  Assert.AreEqual('settle ', FList.Calls);
  Assert.IsFalse(FHome.TaskList.Toolbar.SearchTimer.Enabled);
  FList.Calls := '';
  Key := vkReturn;
  KeyChar := #0;
  FHome.TaskList.Toolbar.SearchInput.EditKeyDown(FHome.TaskList.Toolbar.SearchInput.Edit, Key, KeyChar, []);
  Assert.AreEqual('type:milk now ', FList.Calls);
end;

procedure TTaskViewTests.Selects_AndClear_ReachTheController;
begin
  Show(1366, 768, [1]);
  FList.Calls := '';
  FHome.TaskList.Toolbar.StatusSelect.Combo.ItemIndex := 2;
  FHome.TaskList.Toolbar.PrioritySelect.Combo.ItemIndex := 3;
  FHome.TaskList.Toolbar.SortSelect.Combo.ItemIndex := 4;
  Assert.AreEqual('status:1 priority:2 sort:4 ', FList.Calls);
  Assert.AreEqual(STextStatusDoing, FHome.TaskList.Toolbar.StatusSelect.ValueText.Text);
  FList.Calls := '';
  Click(FHome.TaskList.Toolbar.ClearButton);
  Assert.AreEqual('clear ', FList.Calls);
end;

procedure TTaskViewTests.Selects_StartOnTheirFirstOption;
begin
  Assert.AreEqual(STextListAll, FHome.TaskList.Toolbar.StatusSelect.ValueText.Text);
  Assert.AreEqual(STextListAll, FHome.TaskList.Toolbar.PrioritySelect.ValueText.Text);
  Assert.AreEqual(STextSortNewest, FHome.TaskList.Toolbar.SortSelect.ValueText.Text);
end;

procedure TTaskViewTests.ShowQuery_GivesTheControlsTheSelection;
var
  Query: TTaskQuery;
begin
  Show(1366, 768, [1]);
  Query := TTaskQuery.Initial;
  Query.Status := Ord(tsDone);
  Query.Sort := soDescription;
  View.ShowQuery('abc', Query, 'Filters (1)', True);
  Assert.AreEqual('abc', FHome.TaskList.Toolbar.SearchInput.Text);
  Assert.AreEqual(3, FHome.TaskList.Toolbar.StatusSelect.ItemIndex);
  Assert.AreEqual(0, FHome.TaskList.Toolbar.PrioritySelect.ItemIndex);
  Assert.AreEqual(4, FHome.TaskList.Toolbar.SortSelect.ItemIndex);
  Assert.IsTrue(FHome.TaskList.Toolbar.ClearButton.Visible);
  View.ShowQuery('', TTaskQuery.Initial, STextListFilters, False);
  Assert.IsFalse(FHome.TaskList.Toolbar.ClearButton.Visible);
end;

procedure TTaskViewTests.Paging_Buttons_ReachTheControllerWhenEnabled;
begin
  Show(1366, 768, [1]);
  View.ShowPaging('', False, False);
  Assert.IsFalse(FHome.TaskList.Paging.Visible);
  View.ShowPaging('Page 2 of 3', True, True);
  Assert.IsTrue(FHome.TaskList.Paging.Visible);
  FList.Calls := '';
  Click(FHome.TaskList.PreviousButton);
  Click(FHome.TaskList.NextButton);
  Assert.AreEqual('previous next ', FList.Calls);
  View.ShowReloading(True);
  Assert.IsFalse(FHome.TaskList.NextButton.Available);
  Assert.IsTrue(FHome.TaskList.Toolbar.ReloadIndicator.Visible);
  View.ShowReloading(False);
  Assert.IsTrue(FHome.TaskList.NextButton.Available);
  View.ShowPaging('Page 1 of 3', False, True);
  Assert.IsFalse(FHome.TaskList.PreviousButton.Available);
  FList.Calls := '';
  Click(FHome.TaskList.PreviousButton);
  Assert.AreEqual('', FList.Calls, 'a button that is not available does nothing');
end;

procedure TTaskViewTests.Item_Buttons_ReachTheActionsWithTheirTask;
begin
  Show(1366, 768, [7, 8]);
  Click(Item(FHome, 1).ActionButton);
  Click(Item(FHome, 0).DeleteButton);
  Click(Item(FHome, 1).EditButton);
  Assert.AreEqual('advance:8 ask:7 ', FActions.Calls);
  Assert.AreEqual('edit:8 ', FEditor.Calls);
end;

// The button turns into the opposite action, so a second click would undo the first.
procedure TTaskViewTests.StatusAction_DoubleClickAndHeldEnter_CountOnce;
var
  Button: TControlAccess;
  Key: Word;
  KeyChar: WideChar;

  procedure Enter(Down: Boolean);
  begin
    Key := vkReturn;
    KeyChar := #0;
    if Down then
      Button.KeyDown(Key, KeyChar, [])
    else
      Button.KeyUp(Key, KeyChar, []);
  end;

begin
  Show(1366, 768, [7]);
  Button := TControlAccess(Item(FHome, 0).ActionButton);
  Button.MouseDown(TMouseButton.mbLeft, [ssLeft], 1, 1);
  Button.Click;
  Button.MouseDown(TMouseButton.mbLeft, [ssLeft, ssDouble], 1, 1);
  Button.Click;
  Assert.AreEqual('advance:7 ', FActions.Calls);
  FActions.Calls := '';
  Enter(True);
  Enter(True);
  Assert.AreEqual('advance:7 ', FActions.Calls);
  Enter(False);
  Enter(True);
  Assert.AreEqual('advance:7 advance:7 ', FActions.Calls);
end;

procedure TTaskViewTests.StateBlock_Button_RetriesOrClears;
begin
  Show(1366, 768, []);
  View.ShowState(lsFailed, STextErrorNetwork);
  Assert.AreEqual(STextLoadErrorTitle, FHome.TaskList.StateBlock.TitleText.Text);
  Assert.AreEqual(STextErrorNetwork, FHome.TaskList.StateBlock.MessageText.Text);
  FList.Calls := '';
  Click(FHome.TaskList.StateBlock.ActionButton);
  Assert.AreEqual('reload ', FList.Calls);
  View.ShowState(lsNoMatch, '');
  FList.Calls := '';
  Click(FHome.TaskList.StateBlock.ActionButton);
  Assert.AreEqual('clear ', FList.Calls);
  View.ShowState(lsEmpty, '');
  Assert.AreEqual(STextListNewTask, FHome.TaskList.StateBlock.ActionButton.Text);
  Click(FHome.TaskList.StateBlock.ActionButton);
  Assert.AreEqual('new ', FEditor.Calls);
  View.ShowState(lsLoading, '');
  Assert.IsTrue(FHome.TaskList.StateBlock.Spinner.Visible);
  Assert.IsFalse(FHome.TaskList.TableHeader.Visible);
end;

procedure TTaskViewTests.Desktop_IsATableUnderAFixedHeader;
var
  Row: TUITaskItem;
begin
  Show(1366, 768, [1, 2]);
  Row := Item(FHome, 0);
  Assert.IsTrue(FHome.TaskList.TableHeader.Visible);
  Assert.IsTrue(FHome.TaskList.Toolbar.ParentControl = FHome.TaskList);
  Assert.IsFalse(FHome.TaskList.Toolbar.FiltersButton.Visible);
  Assert.AreEqual(Single(HeightRow), Row.Height);
  Assert.AreEqual(Single(WidthContent), Row.Width);
  Assert.AreEqual(Single(HeightRow), Item(FHome, 1).Position.Y);
  AssertNoOverlap([Row.DescriptionText, Row.PriorityChip, Row.StatusChip, Row.CreatedText,
    Row.FinishedText, Row.ActionButton, Row.EditButton, Row.DeleteButton]);
  Assert.IsTrue(Row.DeleteButton.Position.X + Row.DeleteButton.Width <= Row.Width);
  AssertNoOverlap([FHome.TaskList.Toolbar.SearchInput, FHome.TaskList.Toolbar.StatusSelect,
    FHome.TaskList.Toolbar.PrioritySelect, FHome.TaskList.Toolbar.SortSelect, FHome.TaskList.Toolbar.NewButton,
    FHome.TaskList.Toolbar.ClearButton, FHome.TaskList.Toolbar.CountText]);
  Assert.IsFalse(FHome.TaskList.BottomBar.Visible);
end;

procedure TTaskViewTests.Phone_IsCardsUnderAFilterPanel;
var
  Card: TUITaskItem;
begin
  Show(390, 700, [1, 2]);
  Card := Item(FHome, 0);
  Assert.IsFalse(FHome.TaskList.TableHeader.Visible);
  Assert.IsTrue(FHome.TaskList.Toolbar.ParentControl = FHome.TaskList.Scroll.Content);
  Assert.IsTrue(FHome.TaskList.Toolbar.FiltersButton.Visible);
  Assert.IsFalse(FHome.TaskList.Toolbar.StatusSelect.Visible);
  Assert.AreEqual(Single(HeightCard), Card.Height);
  Assert.AreEqual(Single(390 - 2 * Space4), Card.Width);
  Assert.AreEqual(Single(Card.Position.Y + HeightCard + Space2), Item(FHome, 1).Position.Y);
  Assert.IsTrue(Card.Position.Y >= FHome.TaskList.Toolbar.Position.Y +
    FHome.TaskList.Toolbar.Height);
  AssertNoOverlap([Card.DescriptionText, Card.StatusChip, Card.PriorityChip, Card.CreatedText,
    Card.ActionButton, Card.EditButton, Card.DeleteButton]);
  Assert.IsFalse(FHome.TaskList.CloseFilters);
  Click(FHome.TaskList.Toolbar.FiltersButton);
  Assert.IsTrue(FHome.TaskList.Toolbar.StatusSelect.Visible);
  AssertNoOverlap([FHome.TaskList.Toolbar.SearchInput, FHome.TaskList.Toolbar.FiltersButton,
    FHome.TaskList.Toolbar.StatusSelect, FHome.TaskList.Toolbar.PrioritySelect, FHome.TaskList.Toolbar.SortSelect]);
  Assert.IsTrue(FHome.HandleBack);
  Assert.IsFalse(FHome.TaskList.Toolbar.StatusSelect.Visible);
  Assert.IsFalse(FHome.HandleBack);
  // Back to the desktop, the toolbar returns to its place.
  FHome.SetBounds(0, 0, 1366, 768);
  Assert.IsTrue(FHome.TaskList.Toolbar.ParentControl = FHome.TaskList);
  Assert.IsTrue(FHome.TaskList.Toolbar.StatusSelect.Visible);
end;

procedure TTaskViewTests.Items_AreReusedAndHiddenWhenTheyAreNotNeeded;
var
  First: TUITaskItem;
begin
  Show(1366, 768, [1, 2, 3]);
  First := Item(FHome, 0);
  Show(1366, 768, [9]);
  Assert.IsTrue(Item(FHome, 0) = First);
  Assert.AreEqual('Task 9', First.DescriptionText.Text);
  // A description cut short is read by resting the pointer on it.
  Assert.AreEqual('Task 9', First.Surface.Hint);
  Assert.IsTrue(First.Surface.ShowHint);
  Assert.IsFalse(Item(FHome, 1).Visible);
  Assert.IsFalse(Item(FHome, 2).Visible);
  Assert.IsTrue(Item(FHome, 3) = nil);
end;

procedure TTaskViewTests.BusyTask_HasItsActionsDisabled;
begin
  Show(1366, 768, [1, 2]);
  View.SetTaskBusy(2, True);
  Assert.IsTrue(Item(FHome, 0).ActionButton.Enabled);
  Assert.IsFalse(Item(FHome, 1).ActionButton.Enabled);
  Assert.IsFalse(Item(FHome, 1).DeleteButton.Enabled);
  Assert.IsFalse(Item(FHome, 1).EditButton.Enabled);
  Assert.IsTrue(Item(FHome, 1).BusyIndicator.Visible);
  // The spinner takes the place of the caption.
  Assert.AreEqual('', Item(FHome, 1).ActionButton.Text);
  View.SetTaskBusy(2, False);
  Assert.AreEqual(STextActionStart, Item(FHome, 1).ActionButton.Text);
  Assert.IsTrue(Item(FHome, 1).DeleteButton.Enabled);
end;

procedure TTaskViewTests.Dialog_ButtonsAndBack_ReachTheActions;
begin
  Show(390, 700, [1]);
  FHome.DeleteView.ShowDeleteQuestion('Delete it?');
  Assert.IsTrue(FHome.Dialog.Visible);
  Assert.IsFalse(FHome.TaskList.Enabled);
  Assert.IsFalse(FHome.AppBar.Enabled);
  Assert.IsTrue(FHome.Dialog.Panel.Width <= 390 - 2 * Space4);
  Assert.IsTrue(FWindow.Focused.GetObject = FHome.Dialog.CancelButton);
  Click(FHome.Dialog.CancelButton);
  Click(FHome.Dialog.ConfirmButton);
  Assert.IsTrue(FHome.HandleBack);
  Assert.AreEqual('cancel confirm cancel ', FActions.Calls);
  FHome.DeleteView.ShowDeleting(True);
  Assert.IsFalse(FHome.Dialog.CancelButton.Enabled);
  Assert.IsFalse(FHome.Dialog.ConfirmButton.Enabled);
  Assert.AreEqual(STextDeleteDeleting, FHome.Dialog.ConfirmButton.Text);
  FHome.DeleteView.HideDeleteQuestion;
  Assert.IsFalse(FHome.Dialog.Visible);
  Assert.IsTrue(FHome.TaskList.Enabled);
  Assert.IsTrue(FHome.AppBar.Enabled);
end;

// The primary color would not show on the red of the toast.
procedure TTaskViewTests.Toast_CloseButton_HasAFocusRingThatShows;
begin
  Show(1366, 700, [1]);
  FHome.Notifier.Error(STextErrorNetwork);
  Assert.IsTrue(FHome.Toast.CloseButton.FocusRing.Stroke.Color = ColorOnPrimary);
end;

procedure TTaskViewTests.Toast_Error_CanBeClosedAndSuccessGoesByItself;
begin
  Show(390, 700, [1]);
  FHome.Notifier.Success(STextToastDeleted);
  Assert.IsTrue(FHome.Toast.Visible);
  Assert.IsFalse(FHome.Toast.CloseButton.Visible);
  Assert.AreEqual(4000, Integer(FHome.Toast.HideTimer.Interval));
  Assert.IsTrue(FHome.Toast.Position.Y + FHome.Toast.Height <= 700 - Space4 + 0.5);
  FHome.Toast.HideTimer.OnTimer(FHome.Toast.HideTimer);
  Assert.IsFalse(FHome.Toast.Visible);
  FHome.Notifier.Error(STextErrorGeneric);
  Assert.IsTrue(FHome.Toast.CloseButton.Visible);
  Assert.AreEqual(6000, Integer(FHome.Toast.HideTimer.Interval));
  Click(FHome.Toast.CloseButton);
  Assert.IsFalse(FHome.Toast.Visible);
  FHome.Notifier.Error(STextErrorGeneric);
  // Signing in again starts with nothing to read.
  FHome.ShowUser('admin');
  Assert.IsFalse(FHome.Toast.Visible);
end;

procedure TTaskViewTests.NewTask_Buttons_OpenTheEditor;
begin
  Show(1366, 768, [1]);
  Click(FHome.TaskList.Toolbar.NewButton);
  Show(390, 700, [1]);
  Assert.IsTrue(FHome.TaskList.BottomBar.Visible);
  Assert.AreEqual(Single(700 - HeightAppBar - HeightBottomBar),
    FHome.TaskList.BottomBar.Position.Y, 0.5);
  Assert.AreEqual(Single(390 - 2 * Space4), FHome.TaskList.NewBarButton.Width);
  Assert.IsTrue(FHome.TaskList.Scroll.Height <= FHome.TaskList.BottomBar.Position.Y + 0.5);
  Click(FHome.TaskList.NewBarButton);
  Assert.AreEqual('new new ', FEditor.Calls);
  FHome.Notifier.Success(STextToastCreated);
  Assert.IsTrue(FHome.Toast.Position.Y + FHome.Toast.Height <= 700 - HeightBottomBar - Space4 + 0.5,
    'the toast stays above the bar');
end;

procedure TTaskViewTests.Card_LongDescription_IsTwoLinesWithAnEllipsis;
var
  Long, Shown: string;
  Task: TTaskItem;
begin
  Long := DupeString('word ', 19) + 'end.';
  Task := ATask(1);
  Task.Description := Long;
  FHome.SetBounds(0, 0, 320, 700);
  View.ShowState(lsTasks, '');
  View.ShowTasks([Task]);
  Shown := Item(FHome, 0).DescriptionText.Text;
  Assert.IsTrue(Shown.EndsWith(#$2026), Shown);
  Assert.IsTrue(Long.StartsWith(Shown.Substring(0, Shown.Length - 1)));
  Assert.IsTrue(WrappedHeight(Shown, FontSizeBody, Item(FHome, 0).DescriptionText.Width) <=
    Item(FHome, 0).DescriptionText.Height + 0.5);
  Assert.AreEqual(Long, Item(FHome, 0).Surface.Hint);
  // The row has one line, which the text control cuts itself.
  FHome.SetBounds(0, 0, 1366, 768);
  Assert.AreEqual(Long, Item(FHome, 0).DescriptionText.Text);
  Assert.AreEqual('Short', ClampToLines('Short', FontSizeBody, 300, 2));
end;

procedure TTaskViewTests.Editor_FieldsAndButtons_ReachTheController;
var
  Key: Word;
  KeyChar: WideChar;

  procedure PressEnter;
  begin
    // A new press each time.
    TActivationKey.Release;
    Key := vkReturn;
    KeyChar := #0;
  end;

begin
  OpenExisting(1366);
  FEditor.Calls := '';
  FHome.Editor.DescriptionInput.Edit.Text := 'milk';
  FHome.Editor.PrioritySelect.Combo.ItemIndex := 2;
  Assert.AreEqual('change change ', FEditor.Calls);
  Assert.AreEqual('milk', FEditor.Draft.Description);
  Assert.IsTrue(FEditor.Draft.Priority = tpHigh);
  FEditor.Calls := '';
  PressEnter;
  FHome.Editor.DescriptionInput.Edit.OnKeyDown(nil, Key, KeyChar, []);
  PressEnter;
  Assert.IsTrue(Assigned(FHome.Editor.PrioritySelect.Combo.OnKeyDown), 'Enter is not wired');
  FHome.Editor.PrioritySelect.Combo.OnKeyDown(nil, Key, KeyChar, []);
  Click(FHome.Editor.SaveButton);
  Click(FHome.Editor.MoveBackButton);
  Click(FHome.Editor.CancelButton);
  Click(FHome.Editor.BackButton);
  Assert.AreEqual('save save save back cancel cancel ', FEditor.Calls);
end;

procedure TTaskViewTests.Editor_Focus_GoesWhereAsked;
var
  Editor: TTaskEditorView;

  procedure AssertFocused(Control: TControl; const Message: string);
  begin
    Assert.IsTrue((FWindow.Focused <> nil) and (FWindow.Focused.GetObject = Control), Message);
  end;

begin
  OpenExisting(1366);
  Editor := FHome.Editor;
  Form.Focus(efSave);
  AssertFocused(Editor.SaveButton, 'save');
  Form.Focus(efMoveBack);
  AssertFocused(Editor.MoveBackButton, 'move back');
  Editor.DescriptionInput.Edit.CaretPosition := 0;
  Form.Focus(efDescription);
  AssertFocused(Editor.DescriptionInput.Edit, 'description');
  Assert.IsTrue(Editor.DescriptionInput.Text <> '');
  Assert.AreEqual(Length(Editor.DescriptionInput.Text),
    Editor.DescriptionInput.Edit.CaretPosition, 'the text is continued');
end;

procedure TTaskViewTests.Editor_WhileBusy_TheFieldsAndMoveBackAreDisabled;
begin
  OpenExisting(1366);
  Form.ShowActivity(eaSaving);
  Assert.IsFalse(FHome.Editor.DescriptionInput.Enabled);
  Assert.IsFalse(FHome.Editor.PrioritySelect.Enabled);
  Form.ShowActivity(eaIdle);
  Assert.IsTrue(FHome.Editor.PrioritySelect.Enabled);
  Form.ShowMoveBack(True, False, True);
  Assert.IsFalse(FHome.Editor.MoveBackButton.Enabled);
end;

procedure TTaskViewTests.Editor_OpenedAgain_StartsClean;
var
  Editor: TTaskEditorView;
begin
  OpenExisting(390);
  FHome.SetBounds(0, 0, 390, 400);
  Editor := FHome.Editor;
  Form.ShowBanner('Broken.');
  Form.ShowDescriptionError(STextValidationDescriptionRequired);
  Editor.Scroll.ViewportPosition := PointF(0, 80);
  Assert.IsTrue(Editor.Scroll.ViewportPosition.Y > 0, 'nothing to scroll');
  Form.Dismiss;
  Form.Present(STextEditorTitleNew, Default(TTaskDraft));
  Assert.IsFalse(Editor.Banner.Visible);
  Assert.AreEqual('', Editor.DescriptionInput.Error);
  Assert.AreEqual(Single(0), Single(Editor.Scroll.ViewportPosition.Y));
end;

procedure TTaskViewTests.Editor_Desktop_StaysAboveTheKeyboard;
var
  Panel: TControl;
begin
  OpenExisting(1366);
  FHome.Editor.KeyboardChanged(300);
  Panel := FHome.Editor.Panel;
  Assert.IsTrue(Panel.Position.Y + Panel.Height <= FHome.Editor.Height - 300);
end;

procedure TTaskViewTests.Editor_Phone_TheKeyboardBringsTheDescriptionUp;
var
  Editor: TTaskEditorView;
begin
  OpenExisting(390);
  FHome.SetBounds(0, 0, 390, 400);
  Editor := FHome.Editor;
  // Something above the description, so that there is a way to go.
  Form.ShowBanner('Broken.');
  Editor.KeyboardChanged(200);
  Assert.IsTrue(Editor.DescriptionInput.Position.Y > Space4, 'the banner is above it');
  Assert.AreEqual(Single(Editor.DescriptionInput.Position.Y - Space4),
    Single(Editor.Scroll.ViewportPosition.Y), 0.5);
end;

procedure TTaskViewTests.HeldEnter_OnAField_SubmitsOnce;
var
  Key: Word;
  KeyChar: WideChar;

  procedure PressEnter;
  begin
    Key := vkReturn;
    KeyChar := #0;
    FHome.Editor.DescriptionInput.Edit.OnKeyDown(nil, Key, KeyChar, []);
  end;

begin
  OpenExisting(1366);
  FEditor.Calls := '';
  PressEnter;
  PressEnter;
  Assert.AreEqual('save ', FEditor.Calls);
  Assert.AreEqual(0, Integer(Key), 'the repeat is used up too');
  // Nothing of the key may reach what the handler leaves behind.
  Key := vkReturn;
  KeyChar := #13;
  FHome.Editor.DescriptionInput.Edit.OnKeyDown(nil, Key, KeyChar, []);
  Assert.IsTrue(KeyChar = #0);
  TActivationKey.Release;
end;

procedure TTaskViewTests.HeldEnter_OnASelect_SubmitsOnce;
var
  Key: Word;
  KeyChar: WideChar;

  procedure PressEnter;
  begin
    Key := vkReturn;
    KeyChar := #0;
    FHome.Editor.PrioritySelect.Combo.OnKeyDown(nil, Key, KeyChar, []);
  end;

begin
  OpenExisting(1366);
  FEditor.Calls := '';
  PressEnter;
  PressEnter;
  Assert.AreEqual('save ', FEditor.Calls);
  Assert.AreEqual(0, Integer(Key), 'a repeat does not drop the list down');
  TActivationKey.Release;
end;

procedure TTaskViewTests.Clear_OfAFocusedField_KeepsTheFocusAndTheHeldKey;
var
  Input: TUIInput;
  Key: Word;
  KeyChar: WideChar;

  procedure PressEnter;
  begin
    Key := vkReturn;
    KeyChar := #0;
    Input.Edit.OnKeyDown(nil, Key, KeyChar, []);
  end;

begin
  OpenExisting(1366);
  Input := FHome.Editor.DescriptionInput;
  Input.FocusInput;
  FEditor.Calls := '';
  PressEnter;
  // As after a refused password, with the key still down.
  Input.Clear;
  Assert.AreEqual('', Input.Text);
  Assert.IsTrue((FWindow.Focused <> nil) and (FWindow.Focused.GetObject = Input.Edit));
  PressEnter;
  Assert.AreEqual(1, Integer(Length(FEditor.Calls.Split(['save'])) - 1), FEditor.Calls);
  TActivationKey.Release;
end;

// The focus ring stands out of its button, and the scroll bar covers what it lies on.
procedure TTaskViewTests.List_Desktop_TheScrollBarLeavesTheRowsAlone;
const
  ScrollBarWidth = 16;
var
  Ring: TControl;
  Scroll: TControl;
begin
  Show(1366, 768, [1]);
  Ring := Item(FHome, 0).DeleteButton.FocusRing;
  Scroll := FHome.TaskList.Scroll;
  Assert.IsTrue(Ring.AbsoluteRect.Right <= Scroll.AbsoluteRect.Right - ScrollBarWidth);
  Assert.IsTrue(Scroll.AbsoluteRect.Right <= FHome.AbsoluteRect.Right);
end;

procedure TTaskViewTests.Phone_ClearFilters_WithNothingToClear_IsNotInThePanel;
begin
  Show(390, 700, [1]);
  Click(FHome.TaskList.Toolbar.FiltersButton);
  Assert.IsTrue(FHome.TaskList.Toolbar.StatusSelect.Visible);
  Assert.IsFalse(FHome.TaskList.Toolbar.ClearButton.Visible);
end;

procedure TTaskViewTests.Editor_Desktop_IsADialog;
var
  Editor: TTaskEditorView;
begin
  OpenExisting(1366);
  Editor := FHome.Editor;
  Assert.IsTrue(Editor.Visible);
  Assert.AreEqual(Single(WidthDialog), Editor.Panel.Width);
  Assert.IsFalse(Editor.BackButton.Visible);
  Assert.IsTrue(Editor.Panel.Height < Editor.Height);
  AssertNoOverlap([Editor.Header, Editor.Scroll, Editor.Footer]);
  AssertNoOverlap([Editor.DescriptionInput, Editor.PrioritySelect, Editor.StatusRow,
    Editor.DatesText]);
  AssertNoOverlap([Editor.StatusCaption, Editor.StatusChip, Editor.MoveBackButton]);
  // The counter shares the line of the error, not its place.
  Form.ShowDescriptionError(STextValidationDescriptionControl);
  Assert.IsTrue(Editor.DescriptionInput.ErrorRow.Margins.Right >= Editor.CounterText.Width);
  // Nothing needs to be scrolled.
  Assert.IsTrue(Editor.DatesText.Position.Y + Editor.DatesText.Height <= Editor.Scroll.Height);
  Form.ShowMoveBack(True, False, True);
  Assert.IsTrue(Editor.HintText.Visible);
  AssertNoOverlap([Editor.StatusRow, Editor.HintText, Editor.DatesText]);
  Assert.IsTrue(Editor.DatesText.Position.Y + Editor.DatesText.Height <= Editor.Scroll.Height);
end;

procedure TTaskViewTests.Editor_Phone_IsAScreenWithABottomBar;
var
  Editor: TTaskEditorView;
begin
  OpenExisting(390);
  Editor := FHome.Editor;
  Assert.AreEqual(Single(390), Editor.Panel.Width);
  Assert.AreEqual(Editor.Height, Editor.Panel.Height);
  Assert.IsTrue(Editor.BackButton.Visible);
  Assert.AreEqual(Single(HeightBottomBar), Editor.Footer.Height);
  Assert.AreEqual(Editor.CancelButton.Width, Editor.SaveButton.Width);
  AssertNoOverlap([Editor.CancelButton, Editor.SaveButton]);
  AssertNoOverlap([Editor.BackButton, Editor.TitleText, Editor.LoadingIndicator]);
  Assert.IsTrue(Editor.StatusRow.Width >= Editor.MoveBackButton.Position.X +
    Editor.MoveBackButton.Width);
end;

procedure TTaskViewTests.Editor_Keyboard_LeavesTheFieldAndTheButtonsAboveIt;
begin
  OpenExisting(390);
  FHome.KeyboardChanged(300);
  Assert.AreEqual(Single(FHome.Editor.Height - 300), FHome.Editor.Panel.Height, 0.5);
  Assert.IsTrue(FHome.Editor.Scroll.Height >= FHome.Editor.DescriptionInput.Height);
  FHome.KeyboardChanged(0);
  Assert.AreEqual(FHome.Editor.Height, FHome.Editor.Panel.Height, 0.5);
end;

procedure TTaskViewTests.Editor_CoversTheScreenAndGivesTheFocusBack;
begin
  Show(1366, 768, [1]);
  Click(FHome.TaskList.Toolbar.NewButton);
  FHome.TaskList.Toolbar.NewButton.SetFocus;
  FEditor.Calls := '';
  Form.Present(STextEditorTitleNew, Default(TTaskDraft));
  Assert.IsFalse(FHome.TaskList.Enabled);
  Assert.IsFalse(FHome.AppBar.Enabled);
  Assert.IsTrue(FWindow.Focused.GetObject = FHome.Editor.CancelButton);
  Form.Focus(efDescription);
  Assert.IsTrue(FWindow.Focused.GetObject = FHome.Editor.DescriptionInput.Edit);
  Assert.AreEqual(Length(FHome.Editor.DescriptionInput.Text),
    FHome.Editor.DescriptionInput.Edit.CaretPosition);
  Assert.IsTrue(FHome.HandleBack);
  Assert.AreEqual('cancel ', FEditor.Calls);
  Form.Dismiss;
  Assert.IsTrue(FHome.TaskList.Enabled);
  Assert.IsTrue(FHome.AppBar.Enabled);
  Assert.IsTrue(FWindow.Focused.GetObject = FHome.TaskList.Toolbar.NewButton);
  Assert.IsFalse(FHome.HandleBack);
end;

procedure TTaskViewTests.Editor_Activity_DisablesTheFormAndTheWayOut;
begin
  OpenExisting(390);
  Form.ShowActivity(eaLoading);
  Assert.IsTrue(FHome.Editor.LoadingIndicator.Visible);
  Assert.IsFalse(FHome.Editor.DescriptionInput.Enabled);
  Assert.IsFalse(FHome.Editor.SaveButton.Enabled);
  Assert.IsTrue(FHome.Editor.CancelButton.Enabled);
  Form.ShowActivity(eaSaving);
  Assert.AreEqual(STextEditorSaving, FHome.Editor.SaveButton.Text);
  Assert.IsFalse(FHome.Editor.CancelButton.Enabled);
  Assert.IsFalse(FHome.Editor.BackButton.Enabled);
  Form.ShowActivity(eaMovingBack);
  Assert.AreEqual(STextEditorMovingBack, FHome.Editor.MoveBackButton.Text);
  Form.ShowActivity(eaIdle);
  Assert.AreEqual(STextEditorSave, FHome.Editor.SaveButton.Text);
  Assert.IsTrue(FHome.Editor.CancelButton.Enabled);
  Form.ShowBanner(STextErrorNetwork);
  Assert.IsTrue(FHome.Editor.Banner.Visible);
  AssertNoOverlap([FHome.Editor.Banner, FHome.Editor.DescriptionInput]);
  Form.ShowBanner('');
  Assert.IsFalse(FHome.Editor.Banner.Visible);
end;

procedure TTaskViewTests.Editor_TabKey_StaysInTheEditor(Width: Integer; const Walk: string);
var
  Walked: string;
  Step: Integer;
  Key: Word;
  KeyChar: WideChar;
  Current: TControl;
begin
  OpenExisting(Width);
  FWindow.Focused := nil;
  Walked := '';
  for Step := 1 to Length(Walk.Split([' '])) do
  begin
    Key := vkTab;
    KeyChar := #0;
    FWindow.KeyDown(Key, KeyChar, []);
    Current := TControl(FWindow.Focused.GetObject);
    if (Current.Name = 'Edit') or (Current.Name = 'Combo') or (Current.Name = 'TextBox') then
      Walked := Walked + Current.Owner.Name + ' '
    else
      Walked := Walked + Current.Name + ' ';
  end;
  Assert.AreEqual(Walk + ' ', Walked);
end;

procedure TTaskViewTests.StatusAction_HeldSpaceOrEnterAcrossTheBusyTime_CountsOnce;
var
  Button: TControlAccess;
  Key: Word;
  KeyChar: WideChar;

  procedure Press(Code: Word; Character: WideChar);
  begin
    Key := Code;
    KeyChar := Character;
    Button.KeyDown(Key, KeyChar, []);
  end;

  procedure LetGo(Code: Word);
  begin
    Key := Code;
    KeyChar := #0;
    Button.KeyUp(Key, KeyChar, []);
  end;

  // As the list does while the change is sent: the focus goes, and later comes back.
  procedure WorkAndReturn;
  begin
    View.SetTaskBusy(7, True);
    View.SetTaskBusy(7, False);
    Item(FHome, 0).ActionButton.SetFocus;
  end;

begin
  Show(1366, 768, [7]);
  Button := TControlAccess(Item(FHome, 0).ActionButton);
  Item(FHome, 0).ActionButton.SetFocus;
  Press(0, ' ');
  Press(0, ' ');
  WorkAndReturn;
  Press(0, ' ');
  Assert.AreEqual('advance:7 ', FActions.Calls, 'space held');
  LetGo(vkSpace);
  Press(0, ' ');
  Assert.AreEqual('advance:7 advance:7 ', FActions.Calls, 'space pressed again');
  LetGo(vkSpace);
  FActions.Calls := '';
  Press(vkReturn, #0);
  WorkAndReturn;
  Press(vkReturn, #0);
  Assert.AreEqual('advance:7 ', FActions.Calls, 'enter held');
  // Let go where no button has the focus: the window hears it.
  TActivationKey.Release;
  Press(vkReturn, #0);
  Assert.AreEqual('advance:7 advance:7 ', FActions.Calls);
  LetGo(vkReturn);
end;

procedure TTaskViewTests.Item_Reused_ShowsNothingOfTheLastTask;
var
  Task: TTaskItem;
  Frame: TUITaskItem;
begin
  Task := ATask(1, tsDone);
  Task.Priority := tpHigh;
  Task.Created := EncodeDate(2026, 1, 2) + 0.5;
  Task.Finished := EncodeDate(2026, 3, 4) + 0.5;
  FHome.SetBounds(0, 0, 1366, 768);
  View.ShowState(lsTasks, '');
  View.ShowTasks([Task]);
  View.SetTaskBusy(1, True);
  Frame := Item(FHome, 0);
  Task := ATask(2);
  Task.Priority := tpLow;
  Task.Created := EncodeDate(2026, 5, 6) + 0.5;
  View.ShowTasks([Task]);
  Assert.IsTrue(Item(FHome, 0) = Frame);
  Assert.AreEqual(STextStatusTodo, Frame.StatusChip.CaptionText.Text);
  Assert.AreEqual(STextPriorityLow, Frame.PriorityChip.CaptionText.Text);
  Assert.AreEqual(ListDate(Task.Created), Frame.CreatedText.Text);
  Assert.AreEqual(STextListNoDate, Frame.FinishedText.Text);
  Assert.AreEqual(STextActionStart, Frame.ActionButton.Text);
  Assert.IsTrue(Frame.ActionButton.Enabled and Frame.EditButton.Enabled and
    Frame.DeleteButton.Enabled);
  Assert.IsFalse(Frame.BusyIndicator.Visible);
  // Without being placed again, as between two arranges of the list.
  Task.Created := EncodeDate(2026, 7, 8) + 0.5;
  Frame.ShowTask(Task);
  Assert.AreEqual(ListDate(Task.Created), Frame.CreatedText.Text);
end;

procedure TTaskViewTests.List_ScrollToTop_GoesBackUp;
var
  Ids: array[0..19] of Int64;
  Index: Integer;
begin
  for Index := 0 to High(Ids) do
    Ids[Index] := Index + 1;
  Show(1366, 768, Ids);
  FHome.TaskList.Scroll.ViewportPosition := PointF(0, 200);
  Assert.IsTrue(FHome.TaskList.Scroll.ViewportPosition.Y > 0, 'nothing to scroll');
  View.ScrollToTop;
  Assert.AreEqual(Single(0), Single(FHome.TaskList.Scroll.ViewportPosition.Y));
end;

procedure TTaskViewTests.Selects_ShowTheFocus;
var
  Select: TUISelect;
begin
  Show(1366, 768, [1]);
  for Select in [FHome.TaskList.Toolbar.StatusSelect, FHome.TaskList.Toolbar.PrioritySelect,
    FHome.TaskList.Toolbar.SortSelect, FHome.Editor.PrioritySelect] do
  begin
    Assert.IsTrue(Assigned(Select.Combo.OnEnter) and Assigned(Select.Combo.OnExit));
    Select.Combo.OnEnter(Select.Combo);
    Assert.AreEqual(ColorPrimary, Select.Box.Stroke.Color);
    Select.Combo.OnExit(Select.Combo);
    Assert.AreEqual(ColorBorderStrong, Select.Box.Stroke.Color);
  end;
end;

procedure TTaskViewTests.Phone_ClearFilters_IsInThePanel;
begin
  Show(390, 700, [1]);
  View.ShowQuery('', TTaskQuery.Initial, STextListFilters, True);
  Assert.IsFalse(FHome.TaskList.Toolbar.ClearButton.Visible);
  Click(FHome.TaskList.Toolbar.FiltersButton);
  Assert.IsTrue(FHome.TaskList.Toolbar.ClearButton.Visible);
  Assert.IsTrue(FHome.TaskList.Toolbar.ClearButton.Position.Y +
    FHome.TaskList.Toolbar.ClearButton.Height <= FHome.TaskList.Toolbar.Height + 0.5);
end;

procedure TTaskViewTests.Dates_AreShownInLocalTime;
var
  Utc: TDateTime;
  Local: string;
begin
  // Just past midnight: west of Greenwich it is still the day before.
  Utc := EncodeDate(2026, 12, 27) + EncodeTime(1, 0, 0, 0);
  Local := FormatDateTime('d', TTimeZone.Local.ToLocalTime(Utc)) + ' Dec 2026';
  Assert.AreEqual(Local, ListDate(Utc));
  Assert.AreEqual(Local + ', ' + FormatDateTime('hh:nn', TTimeZone.Local.ToLocalTime(Utc)),
    EditorDate(Utc));
  Assert.AreEqual(STextListNoDate, EditorDate(0));
end;

procedure TTaskViewTests.Toast_StaysAboveTheKeyboard;

  function Bottom: Single;
  begin
    Result := FHome.Toast.Position.Y + FHome.Toast.Height;
  end;

begin
  Show(390, 700, [1]);
  FHome.Notifier.Error(STextErrorGeneric);
  FHome.KeyboardChanged(300);
  Assert.AreEqual(Single(700 - 300 - Space4), Bottom, 0.5, 'list');
  Form.Present(STextEditorTitleNew, Default(TTaskDraft));
  Assert.AreEqual(Single(700 - 300 - HeightBottomBar - Space4), Bottom, 0.5, 'editor');
  FHome.KeyboardChanged(0);
  Assert.AreEqual(Single(700 - HeightBottomBar - Space4), Bottom, 0.5, 'keyboard away');
  Form.Dismiss;
  Show(1366, 768, [1]);
  Assert.AreEqual(Single(768 - Space4), Bottom, 0.5, 'desktop');
  FHome.KeyboardChanged(300);
  Assert.AreEqual(Single(768 - 300 - Space4), Bottom, 0.5, 'desktop keyboard');
end;

procedure TTaskViewTests.AssertReachableByTab(Control: TControl);
var
  Child: TControl;
begin
  Child := Control;
  while Child <> FHome do
  begin
    // The content of a scroll box is not listed itself.
    if not Supports(Child, IContent) then
      Assert.IsTrue((Child.ParentControl as ITabStopController).TabList.GetTabOrder(Child) >= 0,
        Control.Name + ': ' + Child.ClassName + ' ' + Child.Name + ' is not listed');
    Child := Child.ParentControl;
  end;
end;

procedure TTaskViewTests.Editor_StatusCaption_HasTheSizeOfALabel;
begin
  OpenExisting(1366);
  Assert.AreEqual(Single(FontSizeLabel), Single(FHome.Editor.StatusCaption.TextSettings.Font.Size));
end;

procedure TTaskViewTests.Focusable_Parts_AreInTheTabLists;
var
  Width: Integer;
begin
  for Width in [1366, 390] do
  begin
    Show(Width, 700, [1]);
    AssertReachableByTab(FHome.TaskList.Toolbar.SearchInput.Edit);
    AssertReachableByTab(FHome.TaskList.Toolbar.StatusSelect.Combo);
    AssertReachableByTab(FHome.TaskList.Toolbar.SortSelect.Combo);
    AssertReachableByTab(FHome.TaskList.Toolbar.FiltersButton);
    AssertReachableByTab(FHome.TaskList.PreviousButton);
    AssertReachableByTab(FHome.TaskList.StateBlock.ActionButton);
    AssertReachableByTab(Item(FHome, 0).ActionButton);
    AssertReachableByTab(Item(FHome, 0).DeleteButton);
  end;
  AssertReachableByTab(FHome.Dialog.CancelButton);
  AssertReachableByTab(FHome.Dialog.ConfirmButton);
  AssertReachableByTab(FHome.Toast.CloseButton);
end;

// The keys go to a real window, which is never shown: the walk is the one of the framework.
procedure TTaskViewTests.TabKey_WalksTheScreenFromTheTopDown(Width: Integer;
  const Top, Bottom: string);
var
  Walk: string;
  Step: Integer;

  procedure PressTab;
  var
    Key: Word;
    KeyChar: WideChar;
    Current: TControl;
  begin
    Key := vkTab;
    KeyChar := #0;
    FWindow.KeyDown(Key, KeyChar, []);
    Current := TControl(FWindow.Focused.GetObject);
    // What is inside a part of the screen is named after that part.
    if (Current.Name = 'Edit') or (Current.Name = 'Combo') or (Current.Name = 'TextBox') then
      Walk := Walk + Current.Owner.Name + ' '
    else
      Walk := Walk + Current.Name + ' ';
  end;

begin
  // Once at the other width first, as the toolbar changes parent between them.
  FHome.SetBounds(0, 0, BreakpointDesktop - 1, 768);
  Show(Width, 768, [1, 2]);
  View.ShowPaging('Page 1 of 2', False, True);
  Walk := '';
  for Step := 1 to Length(Top.Split([' '])) + 8 + Ord(Bottom <> '') do
    PressTab;
  Assert.AreEqual(Top + ' ActionButton EditButton DeleteButton ActionButton EditButton ' +
    'DeleteButton PreviousButton NextButton ' + Bottom, Walk);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskViewTests);

end.
