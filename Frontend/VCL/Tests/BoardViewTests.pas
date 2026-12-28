/// <summary> The board inside the real main form, with the real controllers and services and a
/// server that keeps tasks in memory. The pointer is played by the messages Windows sends.
/// </summary>
unit BoardViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types,
  System.Generics.Collections, Winapi.Windows, Winapi.Messages, Vcl.Controls, Vcl.Forms,
  Models.Task, Services.Http, UI.BoardCard, Views.BoardColumn, Views.TaskBoard, Views.Home,
  Fakes, MainFormTests;

type
  [TestFixture]
  TBoardViewTests = class
  private
    FTransport: TFakeTransport;
    FRunner: TFakeRunner;
    FForm: TTestMainForm;
    /// <summary> The status of each task, by its number. </summary>
    FTasks: TDictionary<Int64, TTaskStatus>;
    FWriteStatus: Integer;
    FListStatus: Integer;
    FWrites: string;
    FLists: Integer;
    /// <summary> The frame that showed the first task before a reload. </summary>
    FPressedFrame: TUIBoardCard;
    function TabWalk: string;
    procedure MoveTaskAndAddAnother;
    function Answer(const Request: THttpRequest): THttpResponse;
    function ListBody(const Url: string): string;
    function Home: THomeView;
    function Board: TTaskBoardView;
    function Column(Status: TTaskStatus): TBoardColumnView;
    function Card(Id: Int64): TUIBoardCard;
    function CardsOf(Status: TTaskStatus): string;
    procedure SignIn(Width: Integer = 1366);
    /// <summary> The answers arrive after all the calls were sent, as they do in the app.
    /// </summary>
    procedure Settle;
    procedure Press(Button: TWinControl);
    procedure AssertFocused(Control: TWinControl; const Message: string);
    function CenterOf(Status: TTaskStatus): TPoint;
    procedure PressCard(Id: Int64);
    procedure MovePointer(const BoardPoint: TPoint; Buttons: WPARAM = MK_LBUTTON);
    procedure ReleasePointer(const BoardPoint: TPoint);
    procedure Drag(Id: Int64; Status: TTaskStatus);
    function ToDrag(const BoardPoint: TPoint): LPARAM;
    procedure AssertNoDrag(const Message: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Switch_ShowsTheBoardRemembersItAndKeepsTheFocusOnTheSegment;
    [Test]
    procedure RememberedBoard_OpensOnTheBoard;
    [Test]
    [TestCase('narrowest', '900')]
    [TestCase('desktop', '1366')]
    procedure Columns_AreThreeEqualOnesInsideTheWindow(Width: Integer);
    [Test]
    procedure Columns_HoldTheCardsOfTheirStatusAndTheirTotals;
    [Test]
    procedure Card_OffersTheStepsOfItsStatus;
    [Test]
    procedure EmptyColumn_SaysSo;
    [Test]
    procedure FailedColumns_OfferToTryAgain;
    [Test]
    procedure StatusButton_MovesTheCardAndTheFocusWithIt;
    [Test]
    procedure BusyCard_KeepsTheFocusAndDoesNothing;
    [Test]
    procedure MoveBack_ReturnsTheTaskToToDo;
    [Test]
    procedure Edit_Closed_GivesTheFocusBack;
    [Test]
    procedure Delete_Confirmed_GivesTheFocusToNewTask;
    [Test]
    procedure LoadMore_AddsTheRestAndGivesTheFocusToNewTask;
    [Test]
    procedure TabKey_WalksTheBoardColumnByColumn;
    [Test]
    procedure LowWindow_ScrollsTheFocusedCardIntoView;
    [Test]
    procedure Drag_ShowsWhereTheCardCanGo;
    [Test]
    procedure Drag_ToTheNextColumn_SendsTheStatus;
    [Test]
    procedure Drag_TwoStepsAway_SendsNothing;
    [Test]
    procedure Drag_ShortOfTheThreshold_IsNoDragAndClicksNothing;
    [Test]
    procedure Drag_Escape_ReturnsTheCardAndDoesNothingElse;
    [Test]
    procedure Drag_WindowLeft_IsCancelled;
    [Test]
    procedure Drag_CaptureLost_IsCancelled;
    [Test]
    procedure Drag_RightButton_IsCancelled;
    [Test]
    procedure Drag_ButtonLetGoUnseen_IsCancelled;
    [Test]
    procedure Drag_OtherCard_LeavesTheFocusWhereItWas;
    [Test]
    procedure Drag_FocusedCard_KeepsItsFocusInTheNewColumn;
    [Test]
    procedure Drag_Refused_PutsTheCardAndTheFocusBack;
    [Test]
    procedure Drag_ReloadAndSignOutOnTheWay_IsSafe;
    [Test]
    procedure Press_CardReusedForAnotherTask_IsNoDrag;
    [Test]
    procedure Card_SetsItsSpinnerColorOnlyWhenBusy;
    [Test]
    procedure Drag_OtherCardWhileSending_KeepsTheFocusOfTheSentTask;
    [Test]
    procedure MoveBackInTheEditor_GivesTheFocusToTheStatusButton;
    [Test]
    procedure Conflict_GivesTheFocusToEdit;
    [Test]
    procedure SwitchWhilePending_LeavesTheBoardForgotten;
    [Test]
    procedure Reload_CardReusedForAnotherTask_TakesTheFocusFromIt;
    [Test]
    procedure Reload_TaskGone_LeavesNoFocusOnItsHiddenCard;
    [Test]
    procedure Wheel_OverAColumn_ScrollsTheColumnBeforeThePage;
    [Test]
    procedure Wheel_InSmallSteps_ScrollsAsMuchAsOneNotch;
    [Test]
    procedure TabKey_ReachesTheToastAfterTheBoard;
  end;

implementation

uses
  System.IOUtils, Vcl.StdCtrls, Vcl.Graphics, Vcl.WinXCtrls, UI.Theme, UI.Texts, UI.Drawing, UI.Button, UI.ActivationKey,
  Models.ViewMode, Services.Settings, Views.TaskBoardDrag;

type
  TControlAccess = class(TControl);

const
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';
  TaskJson = '{"id":%d,"description":"Task %0:d","priority":1,"status":%1:d,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}';
  TodoTask = 1;
  DoingTask = 2;
  DoneTask = 3;
  SecondTodoTask = 4;
  NewTodoTask = 5;

procedure TBoardViewTests.Setup;
begin
  TActivationKey.Release;
  FTasks := TDictionary<Int64, TTaskStatus>.Create;
  FTasks.Add(TodoTask, tsTodo);
  FTasks.Add(DoingTask, tsDoing);
  FTasks.Add(DoneTask, tsDone);
  FTasks.Add(SecondTodoTask, tsTodo);
  FWriteStatus := 200;
  FListStatus := 200;
  FWrites := '';
  FLists := 0;
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  TTestMainForm.Transport := FTransport;
  FRunner := TFakeRunner.Create;
  TTestMainForm.Runner := FRunner;
  TTestMainForm.SettingsFile := TPath.Combine(TPath.GetTempPath,
    TPath.GetGUIDFileName + '.ini');
end;

procedure TBoardViewTests.TearDown;
begin
  FRunner.Discard;
  FreeAndNil(FForm);
  TTestMainForm.Transport := nil;
  TTestMainForm.Runner := nil;
  TFile.Delete(TTestMainForm.SettingsFile);
  FTasks.Free;
end;

function TBoardViewTests.Answer(const Request: THttpRequest): THttpResponse;
var
  Id: Int64;
  Parts: TArray<string>;
  Status: TTaskStatus;
begin
  if Request.Url.EndsWith('/auth/login') then
    Exit(Respond(200, LoginAnswer));
  if Request.Url.Contains('/auth/') then
    Exit(Respond(401, '{"success":false,"message":"Unauthorized"}'));
  if Request.Method = 'GET' then
  begin
    if Request.Url.Contains('/tasks/') then
    begin
      Parts := Request.Url.Split(['/']);
      Id := Parts[High(Parts)].ToInt64;
      Exit(Respond(200, Format(TaskJson, [Id, Ord(FTasks[Id])])));
    end;
    Inc(FLists);
    Exit(Respond(FListStatus, ListBody(Request.Url)));
  end;
  Parts := Request.Url.Split(['/']);
  if Request.Method = 'PATCH' then
    Id := Parts[High(Parts) - 1].ToInt64
  else
    Id := Parts[High(Parts)].ToInt64;
  FWrites := FWrites + Request.Method + ' ' + Id.ToString + ' ';
  if FWriteStatus <> 200 then
    Exit(Respond(FWriteStatus, '{"success":false,"message":"Broken."}'));
  if Request.Method = 'DELETE' then
  begin
    FTasks.Remove(Id);
    Exit(Respond(204, ''));
  end;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    if Request.Body.Contains('"status":' + Ord(Status).ToString) then
      FTasks[Id] := Status;
  Result := Respond(200, Format(TaskJson, [Id, Ord(FTasks[Id])]));
end;

// By status and page, the newest (highest number) last.
function TBoardViewTests.ListBody(const Url: string): string;

  function Parameter(const Name: string; Missing: Integer): Integer;
  var
    Part: string;
  begin
    Result := Missing;
    for Part in Url.Split(['?', '&']) do
      if Part.StartsWith(Name + '=') then
        Result := Part.Substring(Name.Length + 1).ToInteger;
  end;

var
  Ids: TList<Int64>;
  Id: Int64;
  Index, Status, PageSize, PageIndex: Integer;
  Data: string;
begin
  Status := Parameter('status', -1);
  PageSize := Parameter('pageSize', 20);
  PageIndex := Parameter('pageIndex', 1);
  Data := '';
  Ids := TList<Int64>.Create;
  try
    for Id in FTasks.Keys do
      if (Status < 0) or (Ord(FTasks[Id]) = Status) then
        Ids.Add(Id);
    Ids.Sort;
    for Index := (PageIndex - 1) * PageSize to PageIndex * PageSize - 1 do
      if Index < Ids.Count then
        Data := Data + ',' + Format(TaskJson, [Ids[Index], Ord(FTasks[Ids[Index]])]);
    Result := Format('{"data":[%s],"pageIndex":%d,"pageSize":%d,"totalPages":%d,' +
      '"totalResults":%d}', [Data.Substring(1), PageIndex, PageSize,
      (Ids.Count + PageSize - 1) div PageSize, Ids.Count]);
  finally
    Ids.Free;
  end;
end;

function TBoardViewTests.Home: THomeView;
begin
  Result := FForm.HomeView;
end;

function TBoardViewTests.Board: TTaskBoardView;
begin
  Result := Home.Board;
end;

function TBoardViewTests.Column(Status: TTaskStatus): TBoardColumnView;
begin
  case Status of
    tsTodo:
      Result := Board.TodoColumn;
    tsDoing:
      Result := Board.DoingColumn;
  else
    Result := Board.DoneColumn;
  end;
end;

function TBoardViewTests.Card(Id: Int64): TUIBoardCard;
var
  Status: TTaskStatus;
begin
  Result := nil;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    if Result = nil then
      Result := Column(Status).FindCard(Id);
end;

function TBoardViewTests.CardsOf(Status: TTaskStatus): string;
var
  Each: TUIBoardCard;
begin
  Result := '';
  for Each in Column(Status).Cards do
    Result := Result + Each.Task.Id.ToString + ' ';
end;

// Signs in on the list and, unless the board was remembered, switches to it.
procedure TBoardViewTests.SignIn(Width: Integer);
begin
  FForm := TTestMainForm.Create(nil);
  FForm.ClientWidth := Width;
  FForm.ClientHeight := 768;
  FForm.OnShow(FForm);
  FForm.LoginView.UserNameInput.Text := 'admin';
  FForm.LoginView.PasswordInput.Text := 'secret';
  FForm.LoginView.SignInButton.Click;
  if not Board.Visible then
    Home.BoardSegment.Click;
  FRunner.HoldAnswers := True;
end;

procedure TBoardViewTests.Settle;
begin
  FRunner.Flush;
end;

// The control takes the focus, then acts, as under the pointer.
procedure TBoardViewTests.Press(Button: TWinControl);
begin
  FForm.ActiveControl := Button;
  TButton(Button).Click;
  Settle;
end;

procedure TBoardViewTests.AssertFocused(Control: TWinControl; const Message: string);
var
  Name: string;
begin
  Name := 'nothing';
  if FForm.ActiveControl <> nil then
    Name := FForm.ActiveControl.Name;
  Assert.IsTrue(FForm.ActiveControl = Control, Message + ': the focus is on ' + Name);
end;

// Of the body of a column, in the coordinates of the board.
function TBoardViewTests.CenterOf(Status: TTaskStatus): TPoint;
var
  Body: TControl;
begin
  Body := Column(Status).Body;
  Result := Board.ScreenToClient(Body.ClientToScreen(Point(Body.Width div 2,
    Body.Height div 2)));
end;

procedure TBoardViewTests.PressCard(Id: Int64);
begin
  Card(Id).Surface.HandleNeeded;
  Card(Id).DescriptionText.Perform(WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(5, 5));
end;

function TBoardViewTests.ToDrag(const BoardPoint: TPoint): LPARAM;
begin
  Board.Drag.HandleNeeded;
  Result := Longint(PointToSmallPoint(
    Board.Drag.ScreenToClient(Board.ClientToScreen(BoardPoint))));
end;

procedure TBoardViewTests.MovePointer(const BoardPoint: TPoint; Buttons: WPARAM);
begin
  Board.Drag.Perform(WM_MOUSEMOVE, Buttons, ToDrag(BoardPoint));
end;

procedure TBoardViewTests.ReleasePointer(const BoardPoint: TPoint);
begin
  Board.Drag.Perform(WM_LBUTTONUP, 0, ToDrag(BoardPoint));
end;

procedure TBoardViewTests.Drag(Id: Int64; Status: TTaskStatus);
begin
  PressCard(Id);
  MovePointer(CenterOf(Status));
  ReleasePointer(CenterOf(Status));
end;

procedure TBoardViewTests.AssertNoDrag(const Message: string);
begin
  Assert.IsFalse(Board.IsDragging, Message);
  Assert.IsFalse(Board.Drag.Visible, Message + ': the copy stays');
  Assert.IsFalse(Card(TodoTask).IsSlot, Message + ': the slot stays');
  Assert.AreEqual(Integer(crDefault), Integer(Screen.Cursor), Message + ': the cursor');
  Assert.AreEqual('', FWrites, Message + ': something was sent');
end;

procedure TBoardViewTests.Switch_ShowsTheBoardRemembersItAndKeepsTheFocusOnTheSegment;
var
  Settings: ISettings;
begin
  SignIn;
  Settle;
  Assert.IsTrue(Board.Visible);
  Assert.IsFalse(Home.TaskList.Visible);
  Assert.IsTrue(Home.BoardSegment.Selected);
  Settings := TIniSettings.Create(TTestMainForm.SettingsFile);
  Assert.IsTrue(Settings.ViewMode = vmBoard, 'not remembered');
  Press(Home.ListSegment);
  Assert.IsTrue(Home.TaskList.Visible);
  Assert.IsFalse(Board.Visible);
  Assert.IsTrue(Home.ListSegment.Selected);
  AssertFocused(Home.ListSegment, 'back to the list');
  Settings := TIniSettings.Create(TTestMainForm.SettingsFile);
  Assert.IsTrue(Settings.ViewMode = vmList);
end;

procedure TBoardViewTests.RememberedBoard_OpensOnTheBoard;
begin
  TFile.WriteAllText(TTestMainForm.SettingsFile, '[View]'#13#10'Mode=board'#13#10);
  SignIn;
  Assert.IsTrue(Board.Visible);
  Assert.IsFalse(Home.TaskList.Visible);
  Assert.AreEqual(3, FLists, 'one call per column');
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
end;

procedure TBoardViewTests.Columns_AreThreeEqualOnesInsideTheWindow(Width: Integer);
var
  Status: TTaskStatus;
  Each: TUIBoardCard;
begin
  SignIn(Width);
  Settle;
  Assert.AreEqual(Column(tsTodo).Width, Column(tsDoing).Width);
  Assert.AreEqual(Column(tsTodo).Width, Column(tsDone).Width);
  Assert.IsTrue(Column(tsDone).BoundsRect.Right <= Board.ClientWidth, 'out of the window');
  Assert.IsFalse(Board.Toolbar.StatusSelect.Visible, 'a status filter on the board');
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    for Each in Column(Status).Cards do
    begin
      Assert.IsTrue(Each.Width <= Column(Status).Body.ClientWidth, 'card wider than its body');
      Assert.IsTrue(Each.DeleteButton.BoundsRect.Right <= Each.Width);
      Assert.IsTrue(Each.RightButton.BoundsRect.Right <= Each.Width);
      Assert.IsTrue(Each.PriorityChip.BoundsRect.Right < Each.BusyIndicator.Left);
    end;
end;

procedure TBoardViewTests.Columns_HoldTheCardsOfTheirStatusAndTheirTotals;
begin
  SignIn;
  Settle;
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  Assert.AreEqual('2 ', CardsOf(tsDoing));
  Assert.AreEqual('3 ', CardsOf(tsDone));
  Assert.AreEqual('2', Column(tsTodo).TotalText.Caption);
  Assert.AreEqual(STextListCount.Replace('{count}', '4'),
    Board.Toolbar.CountText.Caption);
end;

procedure TBoardViewTests.Card_OffersTheStepsOfItsStatus;
begin
  SignIn;
  Settle;
  Assert.IsFalse(Card(TodoTask).LeftButton.Visible);
  Assert.AreEqual(STextActionStart, Card(TodoTask).RightButton.Caption);
  Assert.AreEqual(STextEditorMoveBack, Card(DoingTask).LeftButton.Caption);
  Assert.AreEqual(STextActionComplete, Card(DoingTask).RightButton.Caption);
  Assert.AreEqual(STextActionReopen, Card(DoneTask).LeftButton.Caption);
  Assert.IsFalse(Card(DoneTask).RightButton.Visible);
  Assert.AreEqual(STextActionEditTask.Replace('{description}', 'Task 1'),
    Card(TodoTask).EditButton.Caption);
end;

procedure TBoardViewTests.EmptyColumn_SaysSo;
begin
  FTasks.Remove(DoneTask);
  SignIn;
  Settle;
  Assert.IsTrue(Column(tsDone).EmptyText.Visible);
  Assert.AreEqual(STextBoardEmptyColumn, Column(tsDone).EmptyText.Caption);
  Assert.IsFalse(Column(tsDone).MoreButton.Visible);
end;

procedure TBoardViewTests.FailedColumns_OfferToTryAgain;
begin
  FListStatus := 500;
  TFile.WriteAllText(TTestMainForm.SettingsFile, '[View]'#13#10'Mode=board'#13#10);
  SignIn;
  Assert.AreEqual(STextLoadErrorTitle, Column(tsDoing).StateBlock.TitleText.Caption);
  FListStatus := 200;
  Press(Column(tsDoing).StateBlock.ActionButton);
  Assert.IsFalse(Column(tsDoing).StateBlock.Visible);
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  AssertFocused(Board.Toolbar.NewButton, 'after Try again');
end;

procedure TBoardViewTests.StatusButton_MovesTheCardAndTheFocusWithIt;
begin
  SignIn;
  Settle;
  Press(Card(TodoTask).RightButton);
  Assert.AreEqual('PATCH 1 ', FWrites);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing));
  AssertFocused(Card(TodoTask).StatusButton, 'started');
end;

procedure TBoardViewTests.BusyCard_KeepsTheFocusAndDoesNothing;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(TodoTask).RightButton;
  Card(TodoTask).RightButton.Click;
  Assert.IsTrue(Card(TodoTask).BusyIndicator.Visible);
  Assert.IsTrue(Card(TodoTask).RightButton.Enabled, 'disabled');
  Assert.IsFalse(Card(TodoTask).RightButton.Available);
  AssertFocused(Card(TodoTask).RightButton, 'while busy');
  Card(TodoTask).RightButton.Click;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  Assert.IsFalse(Board.IsDragging, 'a busy card was dragged');
  Settle;
  Assert.AreEqual('PATCH 1 ', FWrites);
end;

procedure TBoardViewTests.MoveBack_ReturnsTheTaskToToDo;
begin
  SignIn;
  Settle;
  Press(Card(DoingTask).LeftButton);
  Assert.AreEqual('1 2 4 ', CardsOf(tsTodo));
  AssertFocused(Card(DoingTask).StatusButton, 'moved back');
end;

procedure TBoardViewTests.Edit_Closed_GivesTheFocusBack;
begin
  SignIn;
  Settle;
  Press(Card(TodoTask).EditButton);
  Assert.IsTrue(Home.Editor.Visible);
  Assert.IsFalse(Board.Enabled, 'the board is not covered');
  Press(Home.Editor.CancelButton);
  AssertFocused(Card(TodoTask).EditButton, 'edit, cancelled');
end;

procedure TBoardViewTests.Delete_Confirmed_GivesTheFocusToNewTask;
begin
  SignIn;
  Settle;
  Press(Card(TodoTask).DeleteButton);
  Press(Home.DeleteDialog.DeleteButton);
  Assert.AreEqual('4 ', CardsOf(tsTodo));
  AssertFocused(Board.Toolbar.NewButton, 'deleted');
end;

procedure TBoardViewTests.LoadMore_AddsTheRestAndGivesTheFocusToNewTask;
var
  Id: Int64;
begin
  for Id := 10 to 30 do
    FTasks.Add(Id, tsTodo);
  SignIn;
  Settle;
  Assert.AreEqual(20, Integer(Length(Column(tsTodo).Cards)));
  Assert.IsTrue(Column(tsTodo).MoreButton.Visible);
  FForm.ActiveControl := Column(tsTodo).MoreButton;
  Column(tsTodo).MoreButton.Click;
  Assert.AreEqual(STextBoardLoadingMore, Column(tsTodo).MoreButton.Caption);
  AssertFocused(Column(tsTodo).MoreButton, 'while loading more');
  Settle;
  Assert.AreEqual(23, Integer(Length(Column(tsTodo).Cards)));
  Assert.IsFalse(Column(tsTodo).MoreButton.Visible);
  AssertFocused(Board.Toolbar.NewButton, 'all loaded');
end;

// The buttons in the order of the Tab key, those of a card after its task.
function TBoardViewTests.TabWalk: string;
var
  List: TList;
  Each: Pointer;
  Control: TWinControl;
begin
  Result := '';
  List := TList.Create;
  try
    FForm.GetTabOrderList(List);
    for Each in List do
    begin
      Control := TWinControl(Each);
      if not Control.TabStop or not Control.CanFocus or not (Control is TButton) then
        Continue;
      if Control.Owner is TUIBoardCard then
        Result := Result + TUIBoardCard(Control.Owner).Task.Id.ToString + ':' + Control.Name + ' '
      else
        Result := Result + Control.Name + ' ';
    end;
  finally
    List.Free;
  end;
end;

procedure TBoardViewTests.TabKey_WalksTheBoardColumnByColumn;
begin
  SignIn;
  Settle;
  Assert.AreEqual('ListSegment BoardSegment SignOutButton NewButton ReportButton ' +
    '1:EditButton 1:DeleteButton 1:RightButton 4:EditButton 4:DeleteButton 4:RightButton ' +
    '2:EditButton 2:DeleteButton 2:LeftButton 2:RightButton ' +
    '3:EditButton 3:DeleteButton 3:LeftButton ', TabWalk);
end;

procedure TBoardViewTests.LowWindow_ScrollsTheFocusedCardIntoView;
var
  Id: Int64;
  Body: TScrollBox;
  Button: TWinControl;
begin
  for Id := 10 to 14 do
    FTasks.Add(Id, tsTodo);
  SignIn(900);
  FForm.ClientHeight := 440;
  Settle;
  Assert.IsTrue(Board.Scroll.VertScrollBar.Range > Board.Scroll.ClientHeight, 'the page');
  Body := Column(tsTodo).Body;
  Button := Card(14).RightButton;
  // What the focus does in a form on screen, this one not being shown.
  FForm.SetFocusedControl(Button);
  Assert.IsTrue(Body.VertScrollBar.Position > 0, 'the column did not scroll');
  Assert.IsTrue(Body.ScreenToClient(Button.ClientToScreen(Point(0, Button.Height))).Y <=
    Body.ClientHeight, 'below the column');
end;

procedure TBoardViewTests.Drag_ShowsWhereTheCardCanGo;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  Assert.IsTrue(GetCaptureControl = Board.Drag, 'the pointer is not held');
  MovePointer(CenterOf(tsDoing));
  Assert.IsTrue(Board.IsDragging);
  Assert.IsTrue(Board.Drag.Visible);
  Assert.IsTrue(Card(TodoTask).IsSlot);
  Assert.AreEqual('1', Column(tsDoing).TotalText.Caption);
  Assert.AreEqual(STextBoardDropRefused, Column(tsDone).TotalText.Caption);
  Assert.AreEqual(Integer(crSizeAll), Integer(Screen.Cursor));
  MovePointer(CenterOf(tsDone));
  Assert.AreEqual(Integer(crNo), Integer(Screen.Cursor));
  Board.CancelDrag;
  AssertNoDrag('cancelled');
  Assert.AreEqual('1', Column(tsDone).TotalText.Caption);
end;

procedure TBoardViewTests.Drag_ToTheNextColumn_SendsTheStatus;
begin
  SignIn;
  Settle;
  Drag(TodoTask, tsDoing);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing), 'on top at once');
  Assert.IsTrue(Card(TodoTask).BusyIndicator.Visible);
  Settle;
  Assert.AreEqual('PATCH 1 ', FWrites);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing));
  Assert.IsFalse(Card(TodoTask).BusyIndicator.Visible);
  Assert.IsTrue(Home.Toast.Visible);
end;

procedure TBoardViewTests.Drag_TwoStepsAway_SendsNothing;
begin
  SignIn;
  Settle;
  Drag(TodoTask, tsDone);
  AssertNoDrag('two steps');
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
end;

procedure TBoardViewTests.Drag_ShortOfTheThreshold_IsNoDragAndClicksNothing;
var
  Start: TPoint;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  Start := Board.ScreenToClient(Card(TodoTask).DescriptionText.ClientToScreen(Point(5, 5)));
  MovePointer(Start + Point(DragThreshold - 1, 0));
  Assert.IsFalse(Board.IsDragging);
  ReleasePointer(Board.ScreenToClient(
    Card(TodoTask).RightButton.ClientToScreen(Point(5, 5))));
  Assert.IsTrue(GetCaptureControl = nil, 'the pointer is still held');
  AssertNoDrag('short of the threshold');
end;

procedure TBoardViewTests.Drag_Escape_ReturnsTheCardAndDoesNothingElse;
var
  Key: Word;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  Key := VK_ESCAPE;
  FForm.OnKeyDown(FForm, Key, []);
  AssertNoDrag('escape');
  Assert.IsFalse(Home.Editor.Visible);
end;

procedure TBoardViewTests.Drag_WindowLeft_IsCancelled;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  FForm.ApplicationEvents.OnDeactivate(FForm);
  AssertNoDrag('window left');
end;

procedure TBoardViewTests.Drag_CaptureLost_IsCancelled;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  SetCaptureControl(nil);
  AssertNoDrag('capture lost');
end;

procedure TBoardViewTests.Drag_RightButton_IsCancelled;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  Board.Drag.Perform(WM_RBUTTONDOWN, MK_LBUTTON or MK_RBUTTON, ToDrag(CenterOf(tsDoing)));
  AssertNoDrag('right button');
end;

procedure TBoardViewTests.Drag_ButtonLetGoUnseen_IsCancelled;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  MovePointer(CenterOf(tsDoing), 0);
  AssertNoDrag('let go unseen');
end;

procedure TBoardViewTests.Drag_OtherCard_LeavesTheFocusWhereItWas;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(DoneTask).EditButton;
  Drag(TodoTask, tsDoing);
  Settle;
  AssertFocused(Card(DoneTask).EditButton, 'another card was dragged');
end;

procedure TBoardViewTests.Drag_FocusedCard_KeepsItsFocusInTheNewColumn;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(TodoTask).EditButton;
  Drag(TodoTask, tsDoing);
  Settle;
  AssertFocused(Card(TodoTask).StatusButton, 'dragged with the focus');
end;

procedure TBoardViewTests.Drag_Refused_PutsTheCardAndTheFocusBack;
begin
  SignIn;
  Settle;
  FWriteStatus := 500;
  FForm.ActiveControl := Card(TodoTask).EditButton;
  Drag(TodoTask, tsDoing);
  Settle;
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  Assert.AreEqual('2 ', CardsOf(tsDoing));
  Assert.IsTrue(Home.Toast.Visible);
  AssertFocused(Card(TodoTask).EditButton, 'rolled back');
end;

procedure TBoardViewTests.Drag_ReloadAndSignOutOnTheWay_IsSafe;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MovePointer(CenterOf(tsDoing));
  // Another user completed the task meanwhile.
  FTasks[TodoTask] := tsDone;
  Board.Toolbar.ClearFilters;
  Settle;
  MovePointer(CenterOf(tsDoing));
  Home.SignOutButton.Click;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(Board.IsDragging);
  Assert.AreEqual(Integer(crDefault), Integer(Screen.Cursor));
  MovePointer(CenterOf(tsDoing));
  ReleasePointer(CenterOf(tsDoing));
  Assert.AreEqual('', FWrites);
end;

procedure TBoardViewTests.Press_CardReusedForAnotherTask_IsNoDrag;
begin
  SignIn;
  Settle;
  PressCard(TodoTask);
  MoveTaskAndAddAnother;
  Assert.AreEqual(Int64(NewTodoTask), FPressedFrame.Task.Id, 'the frame was not reused');
  MovePointer(CenterOf(tsDoing));
  Assert.IsFalse(Board.IsDragging);
  Assert.AreEqual('', FWrites);
end;

// Another user finished the first task and wrote a new one: the frame of the first is given to it.
procedure TBoardViewTests.MoveTaskAndAddAnother;
begin
  FPressedFrame := Card(TodoTask);
  FTasks[TodoTask] := tsDone;
  FTasks.Add(NewTodoTask, tsTodo);
  Board.Toolbar.ClearFilters;
  Settle;
end;

procedure TBoardViewTests.Card_SetsItsSpinnerColorOnlyWhenBusy;
begin
  SignIn;
  Settle;
  Assert.IsTrue(Card(TodoTask).BusyIndicator.IndicatorColor <> aicCustom,
    'an idle card loaded its spinner again');
  Card(TodoTask).RightButton.Click;
  Assert.IsTrue(Card(TodoTask).BusyIndicator.IndicatorColor = aicCustom);
  Assert.AreEqual(Integer(ToColor(ColorPrimary)),
    Integer(Card(TodoTask).BusyIndicator.IndicatorCustomColor));
end;

procedure TBoardViewTests.Drag_OtherCardWhileSending_KeepsTheFocusOfTheSentTask;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(TodoTask).RightButton;
  Card(TodoTask).RightButton.Click;
  PressCard(DoingTask);
  MovePointer(CenterOf(tsDone));
  Board.CancelDrag;
  Settle;
  AssertFocused(Card(TodoTask).StatusButton, 'another card was dragged while sending');
end;

procedure TBoardViewTests.MoveBackInTheEditor_GivesTheFocusToTheStatusButton;
begin
  SignIn;
  Settle;
  Press(Card(DoingTask).EditButton);
  Press(Home.Editor.MoveBackButton);
  Assert.IsFalse(Home.Editor.Visible);
  AssertFocused(Card(DoingTask).StatusButton, 'moved back in the editor');
end;

procedure TBoardViewTests.Conflict_GivesTheFocusToEdit;
begin
  SignIn;
  Settle;
  // Another user started it meanwhile.
  FTasks[TodoTask] := tsDoing;
  FWriteStatus := 409;
  Press(Card(TodoTask).RightButton);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing));
  AssertFocused(Card(TodoTask).EditButton, 'conflict');
end;

procedure TBoardViewTests.SwitchWhilePending_LeavesTheBoardForgotten;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(TodoTask).RightButton;
  Card(TodoTask).RightButton.Click;
  FForm.ActiveControl := Home.ListSegment;
  Home.ListSegment.Click;
  Settle;
  AssertFocused(Home.ListSegment, 'switched while sending');
  Press(Home.BoardSegment);
  // Whatever takes the focus away later does not send it to the task used before the switch.
  FForm.ActiveControl := nil;
  Board.RestoreFocus;
  AssertFocused(nil, 'the board remembered what was left');
end;

procedure TBoardViewTests.Reload_CardReusedForAnotherTask_TakesTheFocusFromIt;
begin
  SignIn;
  Settle;
  FForm.ActiveControl := Card(TodoTask).DeleteButton;
  MoveTaskAndAddAnother;
  Assert.IsTrue(FForm.ActiveControl <> FPressedFrame.DeleteButton,
    'Delete of another task has the focus');
end;

procedure TBoardViewTests.Reload_TaskGone_LeavesNoFocusOnItsHiddenCard;
var
  Frame: TUIBoardCard;
begin
  SignIn;
  Settle;
  Frame := Card(DoneTask);
  FForm.ActiveControl := Frame.DeleteButton;
  FTasks.Remove(DoneTask);
  Board.Toolbar.ClearFilters;
  Settle;
  Assert.IsFalse(Frame.Visible);
  Assert.IsTrue(FForm.ActiveControl <> Frame.DeleteButton, 'a hidden button has the focus');
end;

procedure TBoardViewTests.Wheel_OverAColumn_ScrollsTheColumnBeforeThePage;
const
  OneNotchDown = WPARAM($FF880000);
var
  Id: Int64;
  Body: TScrollBox;
  Over: TWinControl;
  Before: Integer;
begin
  for Id := 10 to 14 do
    FTasks.Add(Id, tsTodo);
  SignIn(900);
  FForm.ClientHeight := 440;
  Settle;
  Body := Column(tsTodo).Body;
  Over := Card(TodoTask).Surface;
  Over.HandleNeeded;
  Over.Perform(WM_MOUSEWHEEL, OneNotchDown, 0);
  Assert.IsTrue(Body.VertScrollBar.Position > 0, 'the column did not scroll');
  Assert.AreEqual(0, Board.Scroll.VertScrollBar.Position, 'the page scrolled with it');
  repeat
    Before := Body.VertScrollBar.Position;
    Over.Perform(WM_MOUSEWHEEL, OneNotchDown, 0);
  until Body.VertScrollBar.Position = Before;
  Assert.IsTrue(Board.Scroll.VertScrollBar.Position > 0, 'at its end the page does not scroll');
end;

// As a touchpad sends it.
procedure TBoardViewTests.Wheel_InSmallSteps_ScrollsAsMuchAsOneNotch;
const
  Steps = 8;
  OneNotchDown = WPARAM($FF880000);
  OneStepDown = WPARAM($FFF10000);
var
  Id: Int64;
  Step, Notch: Integer;
  Body: TScrollBox;
begin
  for Id := 10 to 14 do
    FTasks.Add(Id, tsTodo);
  SignIn(900);
  Settle;
  Body := Column(tsTodo).Body;
  Body.Perform(WM_MOUSEWHEEL, OneNotchDown, 0);
  Notch := Body.VertScrollBar.Position;
  Body.VertScrollBar.Position := 0;
  for Step := 1 to Steps do
    Body.Perform(WM_MOUSEWHEEL, OneStepDown, 0);
  Assert.IsTrue(Notch > 0, 'the column did not scroll');
  // Each step is rounded to a whole pixel.
  Assert.IsTrue(Abs(Body.VertScrollBar.Position - Notch) <= Steps,
    Format('%d instead of %d', [Body.VertScrollBar.Position, Notch]));
end;

procedure TBoardViewTests.TabKey_ReachesTheToastAfterTheBoard;
var
  Walk: string;
begin
  SignIn;
  Settle;
  FWriteStatus := 500;
  Press(Card(TodoTask).RightButton);
  Assert.IsTrue(Home.Toast.Visible);
  Walk := TabWalk;
  Assert.IsTrue(Walk.EndsWith('3:LeftButton CloseButton '), Walk);
end;

initialization
  TDUnitX.RegisterTestFixture(TBoardViewTests);

end.
