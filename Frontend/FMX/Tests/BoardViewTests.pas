/// <summary> The board inside the real main form, with the real controllers and services and a
/// server that keeps tasks in memory. </summary>
unit BoardViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.Generics.Collections, FMX.Types, FMX.Controls, FMX.Forms, Models.Task, Services.Http,
  UI.BoardCard, Views.BoardColumn, Views.TaskBoard, Views.Home, Fakes, MainFormTests;

type
  [TestFixture]
  TBoardViewTests = class
  private
    FTransport: TFakeTransport;
    FForm: TTestMainForm;
    /// <summary> The status of each task, by its number. </summary>
    FTasks: TDictionary<Int64, TTaskStatus>;
    FWriteStatus: Integer;
    FWrites: string;
    function Answer(const Request: THttpRequest): THttpResponse;
    function ListBody(const Url: string): string;
    function Home: THomeView;
    function Board: TTaskBoardView;
    function Column(Status: TTaskStatus): TBoardColumnView;
    function Card(Id: Int64): TUIBoardCard;
    function CardsOf(Status: TTaskStatus): string;
    procedure SignIn(Width: Integer);
    procedure Click(Control: TControl);
    procedure Press(Control: TControl);
    /// <summary> The answers arrive after all the calls were sent, as they do in the app.
    /// </summary>
    procedure Settle;
    procedure Stroke(Key: Word);
    procedure AssertFocused(Control: TControl; const Message: string);
    function FocusedName: string;
    function CenterOf(Status: TTaskStatus; Card: TUIBoardCard): TPointF;
    procedure PressCard(Card: TUIBoardCard);
    procedure MoveTo(Card: TUIBoardCard; Status: TTaskStatus);
    procedure ReleaseOn(Card: TUIBoardCard; Status: TTaskStatus);
    procedure Drag(Id: Int64; Status: TTaskStatus);
    function Walk(Steps: Integer): string;
    function FormPoint(Control: TControl): TPointF;
    /// <summary> On the target, or where the drag is without one. </summary>
    procedure RightClickDuringADrag(Target: TControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Switch_ShowsOneViewAndKeepsTheFocusOnTheSegment;
    [Test]
    procedure Desktop_HasThreeEqualColumnsUnderTheToolbarOfTheList;
    [Test]
    procedure Columns_HoldTheCardsOfTheirStatus;
    [Test]
    procedure Phone_ShowsOneColumnUnderItsTab;
    [Test]
    procedure Resize_ToPhoneAndBack_KeepsTheTasks;
    [Test]
    procedure StatusButton_MovesTheCardAndTheFocusWithIt;
    [Test]
    procedure MoveBack_ReturnsTheTaskToToDo;
    [Test]
    procedure StatusButton_OnAPhone_GivesTheFocusToNewTask;
    [Test]
    procedure Edit_Closed_GivesTheFocusBack;
    [Test]
    procedure Delete_Confirmed_GivesTheFocusToNewTask;
    [Test]
    procedure LoadMore_AddsTheRestAndGivesTheFocusToNewTask;
    [Test]
    procedure TabKey_WalksTheBoardFromTheTopDown;
    [Test]
    procedure TabKey_KeepsTheFocusedCardInViewInItsColumn;
    [Test]
    procedure TabKey_FasterThanTheBoxScrolls_EndsWithTheFocusedCardInView;
    [Test]
    procedure TabKey_OnAPhone_KeepsTheFocusedCardInViewOfThePage;
    [Test]
    procedure TabKey_PartAlreadyInView_DoesNotScroll;
    [Test]
    procedure Phone_TabFocusRing_StaysWithinTheTab;
    [Test]
    procedure Card_CapturesThePointer;
    [Test]
    procedure Drag_ShowsWhereTheCardCanGo;
    [Test]
    procedure Drag_ToTheNextColumn_SendsTheStatus;
    [Test]
    procedure Drag_TwoStepsAway_SendsNothing;
    [Test]
    procedure Drag_ShortOfTheThreshold_IsNoDrag;
    [Test]
    procedure Drag_Escape_ReturnsTheCardAndDoesNothingElse;
    [Test]
    procedure Drag_WindowLeft_IsCancelled;
    [Test]
    procedure Drag_WindowNarrowed_IsCancelled;
    [Test]
    procedure Drag_PointerOutOfTheWindow_GoesOn;
    [Test]
    procedure Drag_PointerOutOfTheWindowBeforeTheThreshold_CanStillStart;
    [Test]
    procedure Drag_ButtonLetGoUnseen_IsCancelled;
    [Test]
    procedure Drag_OnAPhone_IsNotPossible;
    [Test]
    procedure Drag_OtherCard_LeavesTheFocusWhereItWas;
    [Test]
    procedure Drag_FocusedCard_KeepsItsFocusInTheNewColumn;
    [Test]
    procedure Drag_OtherCardWhileSending_KeepsTheFocusOfTheSentTask;
    [Test]
    procedure Drag_Refused_PutsTheCardAndTheFocusBack;
    [Test]
    procedure SignOut_DuringADrag_IsSafe;
    [Test]
    procedure Drag_RightClick_IsCancelled;
    [Test]
    procedure Drag_RightClickOnAnotherCard_IsCancelled;
    [Test]
    procedure Drag_RightClickOnACardButton_IsCancelled;
    [Test]
    procedure Press_CardReusedForAnotherTask_IsNoDrag;
    [Test]
    procedure Resize_AcrossTheBreakpoint_KeepsTheFocusOnACardStillOnScreen;
    [Test]
    procedure Resize_HidingTheFocusedCard_GivesTheFocusToNewTask;
    [Test]
    procedure Phone_HiddenColumnsShowWhenTheWindowWidensAgain;
  end;

implementation

uses
  FMX.Graphics, UI.Theme, UI.Texts, UI.Button, UI.ActivationKey;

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

procedure TBoardViewTests.Setup;
begin
  FTasks := TDictionary<Int64, TTaskStatus>.Create;
  FTasks.Add(TodoTask, tsTodo);
  FTasks.Add(DoingTask, tsDoing);
  FTasks.Add(DoneTask, tsDone);
  FTasks.Add(SecondTodoTask, tsTodo);
  FWriteStatus := 200;
  FWrites := '';
  TTestMainForm.KeyboardOpen := False;
  TTestMainForm.Departures := 0;
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  TTestMainForm.Transport := FTransport;
  FForm := TTestMainForm.Create(nil);
end;

procedure TBoardViewTests.TearDown;
begin
  TTestMainForm.Runner.Discard;
  TActivationKey.Release;
  FForm.Focused := nil;
  FForm.Free;
  // The styles are let go by a queued call, which the tests do not pump.
  CheckSynchronize;
  TTestMainForm.Transport := nil;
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
      Exit(Respond(200, Format(TaskJson, [Int64(TodoTask), 0])));
    Exit(Respond(200, ListBody(Request.Url)));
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
  Result := FForm.HomeView.Board;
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
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    Result := Column(Status).FindCard(Id);
    if Result <> nil then
      Exit;
  end;
  Result := nil;
end;

function TBoardViewTests.CardsOf(Status: TTaskStatus): string;
var
  Each: TUIBoardCard;
begin
  Result := '';
  for Each in Column(Status).Cards do
    Result := Result + Each.Task.Id.ToString + ' ';
end;

procedure TBoardViewTests.SignIn(Width: Integer);
begin
  FForm.ClientWidth := Width;
  FForm.OnShow(FForm);
  FForm.LoginView.UserNameInput.Text := 'admin';
  FForm.LoginView.PasswordInput.Text := 'secret';
  Click(FForm.LoginView.SignInButton);
  TTestMainForm.Runner.HoldAnswers := True;
  Press(Home.BoardSegment);
end;

procedure TBoardViewTests.Settle;
begin
  TTestMainForm.Runner.Flush;
end;

procedure TBoardViewTests.Click(Control: TControl);
begin
  TControlAccess(Control).Click;
end;

// As the pointer does it: the control takes the focus, then acts.
procedure TBoardViewTests.Press(Control: TControl);
begin
  Control.SetFocus;
  Click(Control);
  Settle;
end;

procedure TBoardViewTests.Stroke(Key: Word);
var
  Down, Up: Word;
  DownChar, UpChar: WideChar;
begin
  Down := Key;
  DownChar := #0;
  FForm.KeyDown(Down, DownChar, []);
  Up := Key;
  UpChar := #0;
  FForm.KeyUp(Up, UpChar, []);
end;

function TBoardViewTests.FocusedName: string;
begin
  Result := 'nothing';
  if FForm.Focused <> nil then
    Result := FForm.Focused.GetObject.Name;
end;

procedure TBoardViewTests.AssertFocused(Control: TControl; const Message: string);
begin
  Assert.IsTrue((FForm.Focused <> nil) and (FForm.Focused.GetObject = Control),
    Message + ': the focus is on ' + FocusedName);
end;

// A point of a column, as the card under the pointer is told of it.
function TBoardViewTests.CenterOf(Status: TTaskStatus; Card: TUIBoardCard): TPointF;
var
  Target: TBoardColumnView;
begin
  Target := Column(Status);
  Result := Card.Surface.AbsoluteToLocal(
    Target.LocalToAbsolute(PointF(Target.Width / 2, Target.Height / 2)));
end;

procedure TBoardViewTests.PressCard(Card: TUIBoardCard);
begin
  TControlAccess(Card.Surface).MouseDown(TMouseButton.mbLeft, [ssLeft], 20, 20);
end;

procedure TBoardViewTests.MoveTo(Card: TUIBoardCard; Status: TTaskStatus);
var
  Point: TPointF;
begin
  Point := CenterOf(Status, Card);
  TControlAccess(Card.Surface).MouseMove([ssLeft], Point.X, Point.Y);
end;

procedure TBoardViewTests.ReleaseOn(Card: TUIBoardCard; Status: TTaskStatus);
var
  Point: TPointF;
begin
  Point := CenterOf(Status, Card);
  TControlAccess(Card.Surface).MouseUp(TMouseButton.mbLeft, [ssLeft], Point.X, Point.Y);
end;

procedure TBoardViewTests.Drag(Id: Int64; Status: TTaskStatus);
var
  Dragged: TUIBoardCard;
begin
  Dragged := Card(Id);
  PressCard(Dragged);
  MoveTo(Dragged, Status);
  ReleaseOn(Dragged, Status);
  Settle;
end;

// The names of what the Tab key goes through, with the number of the card before each of its
// buttons.
function TBoardViewTests.Walk(Steps: Integer): string;
var
  Step: Integer;
  Key: Word;
  KeyChar: WideChar;
  Current: TControl;
begin
  Result := '';
  for Step := 1 to Steps do
  begin
    Key := vkTab;
    KeyChar := #0;
    FForm.KeyDown(Key, KeyChar, []);
    if FForm.Focused = nil then
      Exit(Result + 'nothing');
    Current := TControl(FForm.Focused.GetObject);
    // The field of an input is named by its frame.
    while (Current.Name = 'Edit') or (Current.Name = 'Combo') or (Current.Name = 'TextBox') do
      Current := TControl(Current.Owner);
    if Current.Owner is TUIBoardCard then
      Result := Result + TUIBoardCard(Current.Owner).Task.Id.ToString + ':';
    Result := Result + Current.Name + ' ';
  end;
end;

procedure TBoardViewTests.Switch_ShowsOneViewAndKeepsTheFocusOnTheSegment;
begin
  SignIn(1366);
  Assert.IsTrue(Board.Visible);
  Assert.IsFalse(Home.TaskList.Visible);
  Assert.IsTrue(Home.BoardSegment.Selected);
  Assert.IsFalse(Home.ListSegment.Selected);
  AssertFocused(Home.BoardSegment, 'board');
  Press(Home.ListSegment);
  Assert.IsFalse(Board.Visible);
  Assert.IsTrue(Home.TaskList.Visible);
  AssertFocused(Home.ListSegment, 'list');
end;

procedure TBoardViewTests.Desktop_HasThreeEqualColumnsUnderTheToolbarOfTheList;
var
  BoardToolbar, ListToolbar: TRectF;
begin
  SignIn(1366);
  BoardToolbar := Board.Toolbar.AbsoluteRect;
  Assert.AreEqual(Single(389.33), Single(Board.TodoColumn.Width), 0.5);
  Assert.AreEqual(Board.TodoColumn.Width, Board.DoneColumn.Width);
  Assert.AreEqual(Single(Board.TodoColumn.BoundsRect.Right + Space4),
    Single(Board.DoingColumn.Position.X), 0.5);
  Assert.AreEqual(Single(Board.Height - Space5),
    Single(Board.TodoColumn.BoundsRect.Bottom), 0.5);
  Assert.IsFalse(Board.Toolbar.StatusSelect.Visible);
  Assert.IsFalse(Board.BottomBar.Visible);
  Assert.AreEqual('4 tasks', Board.Toolbar.CountText.Text);
  Press(Home.ListSegment);
  ListToolbar := Home.TaskList.Toolbar.AbsoluteRect;
  Assert.AreEqual(Single(ListToolbar.Left), Single(BoardToolbar.Left), 0.5);
  Assert.AreEqual(Single(ListToolbar.Top), Single(BoardToolbar.Top), 0.5);
  Assert.AreEqual(Single(ListToolbar.Width), Single(BoardToolbar.Width), 0.5);
end;

procedure TBoardViewTests.Columns_HoldTheCardsOfTheirStatus;
begin
  SignIn(1366);
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  Assert.AreEqual('2 ', CardsOf(tsDoing));
  Assert.AreEqual('3 ', CardsOf(tsDone));
  Assert.AreEqual('2', Board.TodoColumn.TotalText.Text);
  Assert.IsFalse(Card(TodoTask).LeftButton.Visible);
  Assert.AreEqual(STextActionStart, Card(TodoTask).RightButton.Text);
  Assert.AreEqual(STextEditorMoveBack, Card(DoingTask).LeftButton.Text);
  Assert.AreEqual(STextActionComplete, Card(DoingTask).RightButton.Text);
  Assert.AreEqual(STextActionReopen, Card(DoneTask).LeftButton.Text);
  Assert.IsFalse(Card(DoneTask).RightButton.Visible);
end;

procedure TBoardViewTests.Phone_ShowsOneColumnUnderItsTab;
begin
  SignIn(390);
  Assert.IsTrue(Board.TodoTab.Visible);
  Assert.AreEqual('To do (2)', Board.TodoTab.Text);
  Assert.AreEqual('Done (1)', Board.DoneTab.Text);
  Assert.IsTrue(Board.TodoTab.Selected);
  Assert.IsFalse(Board.TodoColumn.Visible, 'no panel on the phone');
  Assert.IsTrue(Card(TodoTask).ParentedVisible);
  Assert.IsFalse(Card(DoingTask).ParentedVisible);
  Assert.AreEqual(Single(390 - 2 * Space4), Single(Card(TodoTask).Width), 0.5);
  Assert.IsTrue(Board.BottomBar.Visible);
  Press(Board.DoingTab);
  Assert.IsTrue(Board.DoingTab.Selected);
  Assert.IsTrue(Card(DoingTask).ParentedVisible);
  Assert.IsFalse(Card(TodoTask).ParentedVisible);
  AssertFocused(Board.DoingTab, 'tab');
end;

procedure TBoardViewTests.Resize_ToPhoneAndBack_KeepsTheTasks;
var
  Calls: Integer;
begin
  SignIn(1366);
  Calls := FTransport.Count('');
  FForm.ClientWidth := 390;
  Assert.IsTrue(Board.TodoTab.Visible);
  Assert.IsTrue(Card(TodoTask).ParentedVisible);
  FForm.ClientWidth := 1366;
  Assert.IsFalse(Board.TodoTab.Visible);
  Assert.IsTrue(Card(DoingTask).ParentedVisible);
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  Assert.AreEqual(Calls, FTransport.Count(''), 'nothing is loaded again');
end;

procedure TBoardViewTests.StatusButton_MovesTheCardAndTheFocusWithIt;
begin
  SignIn(1366);
  Press(Card(TodoTask).RightButton);
  Assert.AreEqual('PATCH 1 ', FWrites);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing));
  Assert.AreEqual('4 ', CardsOf(tsTodo));
  AssertFocused(Card(TodoTask).StatusButton, 'started');
end;

procedure TBoardViewTests.MoveBack_ReturnsTheTaskToToDo;
begin
  SignIn(1366);
  Press(Card(DoingTask).LeftButton);
  Assert.AreEqual('1 2 4 ', CardsOf(tsTodo));
  AssertFocused(Card(DoingTask).StatusButton, 'moved back');
end;

procedure TBoardViewTests.StatusButton_OnAPhone_GivesTheFocusToNewTask;
begin
  SignIn(390);
  Press(Card(TodoTask).RightButton);
  AssertFocused(Board.NewBarButton, 'the task left the tab');
end;

procedure TBoardViewTests.Edit_Closed_GivesTheFocusBack;
begin
  SignIn(1366);
  Press(Card(DoingTask).EditButton);
  Assert.IsTrue(Home.Editor.Visible);
  Assert.IsFalse(Board.Enabled);
  Stroke(vkEscape);
  Assert.IsFalse(Home.Editor.Visible);
  AssertFocused(Card(DoingTask).EditButton, 'closed');
end;

procedure TBoardViewTests.Delete_Confirmed_GivesTheFocusToNewTask;
begin
  SignIn(1366);
  Press(Card(DoingTask).DeleteButton);
  Assert.IsTrue(Home.Dialog.Visible);
  Press(Home.Dialog.ConfirmButton);
  Assert.AreEqual('DELETE 2 ', FWrites);
  Assert.AreEqual('', CardsOf(tsDoing));
  Assert.IsTrue(Board.DoingColumn.EmptyText.Visible);
  AssertFocused(Board.Toolbar.NewButton, 'deleted');
end;

procedure TBoardViewTests.LoadMore_AddsTheRestAndGivesTheFocusToNewTask;
var
  Id: Int64;
begin
  for Id := 10 to 30 do
    FTasks.Add(Id, tsTodo);
  SignIn(1366);
  Assert.AreEqual(20, Integer(Length(Board.TodoColumn.Cards)));
  Assert.IsTrue(Board.TodoColumn.MoreButton.Visible);
  Press(Board.TodoColumn.MoreButton);
  Assert.AreEqual(23, Integer(Length(Board.TodoColumn.Cards)));
  Assert.IsFalse(Board.TodoColumn.MoreButton.Visible);
  AssertFocused(Board.Toolbar.NewButton, 'no more to load');
end;

procedure TBoardViewTests.TabKey_WalksTheBoardFromTheTopDown;
begin
  SignIn(1366);
  Board.Toolbar.SearchInput.FocusInput;
  Assert.AreEqual('PrioritySelect SortSelect NewButton KindSelect FromField ' +
    'ToField ReportButton ' +
    '1:EditButton 1:DeleteButton 1:RightButton 4:EditButton 4:DeleteButton 4:RightButton ' +
    '2:EditButton 2:DeleteButton 2:LeftButton 2:RightButton ' +
    '3:EditButton 3:DeleteButton 3:LeftButton ' +
    'ListSegment BoardSegment SignOutButton SearchInput ', Walk(24));
end;

// Twenty of the 25 are loaded, so Load more is walked too.
procedure TBoardViewTests.TabKey_KeepsTheFocusedCardInViewInItsColumn;
var
  Id: Int64;
begin
  for Id := 10 to 32 do
    FTasks.Add(Id, tsTodo);
  SignIn(1366);
  FForm.ClientHeight := 768;
  Board.Toolbar.SearchInput.FocusInput;
  Assert.IsTrue(TabThroughInView(FForm, 80, []) > 0, 'forward');
  Assert.IsTrue(TabThroughInView(FForm, 80, [ssShift]) > 0, 'backward');
end;

// The page is low, so both it and the column have to scroll.
procedure TBoardViewTests.TabKey_FasterThanTheBoxScrolls_EndsWithTheFocusedCardInView;
const
  Steps = 25;
  SettleTime = 300;
var
  Id: Int64;
  Step: Integer;
  Settled: UInt64;
begin
  for Id := 10 to 32 do
    FTasks.Add(Id, tsTodo);
  SignIn(1366);
  FForm.ClientHeight := 330;
  Board.Toolbar.SearchInput.FocusInput;
  StyleScrollBoxes(FForm);
  for Step := 1 to Steps do
    Stroke(vkTab);
  // The timers of the boxes move what they still have to move.
  Settled := TThread.GetTickCount64 + SettleTime;
  while TThread.GetTickCount64 < Settled do
    Application.ProcessMessages;
  AssertFocusInView(FForm, 'after the last one');
end;

procedure TBoardViewTests.TabKey_OnAPhone_KeepsTheFocusedCardInViewOfThePage;
var
  Id: Int64;
begin
  for Id := 10 to 14 do
    FTasks.Add(Id, tsTodo);
  SignIn(390);
  FForm.ClientHeight := 768;
  Board.TodoTab.SetFocus;
  Assert.IsTrue(TabThroughInView(FForm, 24, []) > 0, 'forward');
  Assert.IsTrue(TabThroughInView(FForm, 24, [ssShift]) > 0, 'backward');
end;

procedure TBoardViewTests.TabKey_PartAlreadyInView_DoesNotScroll;
var
  Id: Int64;
  Position: Single;
begin
  for Id := 10 to 14 do
    FTasks.Add(Id, tsTodo);
  SignIn(1366);
  FForm.ClientHeight := 768;
  Board.TodoColumn.Body.ViewportPosition := PointF(0, 20);
  Position := Board.TodoColumn.Body.ViewportPosition.Y;
  Card(SecondTodoTask).EditButton.SetFocus;
  Stroke(vkTab);
  AssertFocused(Card(SecondTodoTask).DeleteButton, 'next');
  Assert.AreEqual(Position, Single(Board.TodoColumn.Body.ViewportPosition.Y), 0.5);
end;

// The scroll bar of the page lies over its right edge.
procedure TBoardViewTests.Phone_TabFocusRing_StaysWithinTheTab;
begin
  SignIn(390);
  Board.DoneTab.SetFocus;
  Assert.IsTrue(Board.DoneTab.FocusRing.AbsoluteRect.Right <=
    Board.DoneTab.AbsoluteRect.Right + 0.5);
end;

// Without it the moves of a drag go to whatever is under the pointer.
procedure TBoardViewTests.Card_CapturesThePointer;
begin
  SignIn(1366);
  Assert.IsTrue(TControlAccess(Card(TodoTask).Surface).AutoCapture);
  PressCard(Card(TodoTask));
  Assert.IsTrue((FForm.Captured <> nil) and
    (FForm.Captured.GetObject = Card(TodoTask).Surface));
  MoveTo(Card(TodoTask), tsDoing);
  Stroke(vkEscape);
  Assert.IsTrue(FForm.Captured = nil, 'released when the drag ends');
end;

procedure TBoardViewTests.Drag_ShowsWhereTheCardCanGo;
var
  Dragged: TUIBoardCard;
begin
  SignIn(1366);
  Dragged := Card(TodoTask);
  Assert.AreEqual(Integer(crHandPoint), Integer(Dragged.Surface.Cursor));
  PressCard(Dragged);
  MoveTo(Dragged, tsDoing);
  Assert.IsTrue(Board.IsDragging);
  Assert.IsTrue(Board.GhostImage.Visible);
  Assert.AreEqual(Dragged.Width, Board.GhostImage.Width);
  Assert.IsTrue(Dragged.IsSlot);
  Assert.AreEqual(ColorPrimary, Board.DoingColumn.Surface.Stroke.Color);
  Assert.AreEqual(ColorPrimarySubtle, Board.DoingColumn.Surface.Fill.Color);
  Assert.AreEqual(Integer(TBrushKind.Solid), Integer(Board.DoingColumn.Surface.Fill.Kind));
  Assert.AreEqual(STextBoardDropRefused, Board.DoneColumn.TotalText.Text);
  Assert.AreEqual(ColorBorder, Board.TodoColumn.Surface.Stroke.Color, 'its own column');
  MoveTo(Dragged, tsDone);
  Assert.AreEqual(Integer(crNo), Integer(Dragged.Surface.Cursor));
  Assert.AreEqual(Integer(TBrushKind.None), Integer(Board.DoingColumn.Surface.Fill.Kind));
  Stroke(vkEscape);
  Assert.AreEqual('1', Board.DoneColumn.TotalText.Text);
  Assert.IsFalse(Dragged.IsSlot);
  Assert.IsFalse(Board.GhostImage.Visible);
end;

procedure TBoardViewTests.Drag_ToTheNextColumn_SendsTheStatus;
begin
  SignIn(1366);
  Drag(TodoTask, tsDoing);
  Assert.IsFalse(Board.IsDragging);
  Assert.AreEqual('PATCH 1 ', FWrites);
  Assert.AreEqual('1 2 ', CardsOf(tsDoing));
  Assert.AreEqual('4 ', CardsOf(tsTodo));
  Assert.IsFalse(Card(TodoTask).IsSlot);
end;

procedure TBoardViewTests.Drag_TwoStepsAway_SendsNothing;
begin
  SignIn(1366);
  Drag(TodoTask, tsDone);
  Assert.AreEqual('', FWrites);
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
end;

procedure TBoardViewTests.Drag_ShortOfTheThreshold_IsNoDrag;
var
  Pressed: TUIBoardCard;
begin
  SignIn(1366);
  Pressed := Card(TodoTask);
  PressCard(Pressed);
  TControlAccess(Pressed.Surface).MouseMove([ssLeft], 20 + DragThreshold - 1, 20);
  Assert.IsFalse(Board.IsDragging);
end;

procedure TBoardViewTests.Drag_Escape_ReturnsTheCardAndDoesNothingElse;
var
  Dragged: TUIBoardCard;
begin
  SignIn(1366);
  Press(Card(SecondTodoTask).EditButton);
  Stroke(vkEscape);
  Dragged := Card(TodoTask);
  PressCard(Dragged);
  MoveTo(Dragged, tsDoing);
  // Enter would press the focused button under the drag.
  Stroke(vkReturn);
  Assert.IsFalse(Home.Editor.Visible);
  Stroke(vkEscape);
  Assert.IsFalse(Board.IsDragging);
  ReleaseOn(Dragged, tsDoing);
  Assert.AreEqual('', FWrites);
  Assert.AreEqual(0, TTestMainForm.Departures);
end;

procedure TBoardViewTests.Drag_WindowLeft_IsCancelled;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  MoveTo(Card(TodoTask), tsDoing);
  FForm.OnDeactivate(FForm);
  Assert.IsFalse(Board.IsDragging);
  Assert.IsFalse(Card(TodoTask).IsSlot);
  Assert.AreEqual('', FWrites);
end;

procedure TBoardViewTests.Drag_WindowNarrowed_IsCancelled;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  MoveTo(Card(TodoTask), tsDoing);
  FForm.ClientWidth := BreakpointDesktop - 1;
  Assert.IsFalse(Board.IsDragging);
  Assert.IsFalse(Card(TodoTask).IsSlot);
  Assert.AreEqual('', FWrites);
end;

procedure TBoardViewTests.Drag_PointerOutOfTheWindow_GoesOn;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  MoveTo(Card(TodoTask), tsDoing);
  // What FMX tells when the pointer leaves the window.
  TControlAccess(Card(TodoTask).Surface).MouseMove([], -9999, -9999);
  Assert.IsTrue(Board.IsDragging);
  Stroke(vkEscape);
end;

procedure TBoardViewTests.Drag_PointerOutOfTheWindowBeforeTheThreshold_CanStillStart;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  TControlAccess(Card(TodoTask).Surface).MouseMove([], -9999, -9999);
  MoveTo(Card(TodoTask), tsDoing);
  Assert.IsTrue(Board.IsDragging);
  Stroke(vkEscape);
end;

procedure TBoardViewTests.Drag_ButtonLetGoUnseen_IsCancelled;
var
  Point: TPointF;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  MoveTo(Card(TodoTask), tsDoing);
  Point := CenterOf(tsDoing, Card(TodoTask));
  TControlAccess(Card(TodoTask).Surface).MouseMove([], Point.X, Point.Y);
  Assert.IsFalse(Board.IsDragging);
  Assert.AreEqual('', FWrites);
end;

procedure TBoardViewTests.Drag_OnAPhone_IsNotPossible;
var
  Pressed: TUIBoardCard;
begin
  SignIn(390);
  Pressed := Card(TodoTask);
  Assert.AreEqual(Integer(crDefault), Integer(Pressed.Surface.Cursor));
  PressCard(Pressed);
  TControlAccess(Pressed.Surface).MouseMove([ssLeft], 200, 200);
  Assert.IsFalse(Board.IsDragging);
end;

procedure TBoardViewTests.Drag_OtherCard_LeavesTheFocusWhereItWas;
begin
  SignIn(1366);
  Card(DoneTask).EditButton.SetFocus;
  Drag(TodoTask, tsDoing);
  AssertFocused(Card(DoneTask).EditButton, 'not the dragged card');
  Board.Toolbar.SearchInput.FocusInput;
  Drag(SecondTodoTask, tsDoing);
  AssertFocused(Board.Toolbar.SearchInput.Edit, 'the search field');
end;

procedure TBoardViewTests.Drag_FocusedCard_KeepsItsFocusInTheNewColumn;
begin
  SignIn(1366);
  Card(TodoTask).DeleteButton.SetFocus;
  Drag(TodoTask, tsDoing);
  AssertFocused(Card(TodoTask).StatusButton, 'dropped');
end;

procedure TBoardViewTests.Drag_OtherCardWhileSending_KeepsTheFocusOfTheSentTask;
begin
  SignIn(1366);
  Card(TodoTask).StatusButton.SetFocus;
  Click(Card(TodoTask).StatusButton);
  PressCard(Card(DoingTask));
  MoveTo(Card(DoingTask), tsDone);
  Stroke(vkEscape);
  Settle;
  AssertFocused(Card(TodoTask).StatusButton, 'another card was dragged while sending');
end;

procedure TBoardViewTests.Drag_Refused_PutsTheCardAndTheFocusBack;
begin
  SignIn(1366);
  FWriteStatus := 500;
  Card(TodoTask).DeleteButton.SetFocus;
  Drag(TodoTask, tsDoing);
  Assert.AreEqual('PATCH 1 ', FWrites);
  Assert.AreEqual('1 4 ', CardsOf(tsTodo));
  Assert.AreEqual('2 ', CardsOf(tsDoing));
  Assert.AreEqual('2', Board.TodoColumn.TotalText.Text);
  AssertFocused(Card(TodoTask).DeleteButton, 'where it was');
end;

// A point of the form, as the platform tells where the pointer is.
function TBoardViewTests.FormPoint(Control: TControl): TPointF;
begin
  Result := Control.LocalToAbsolute(PointF(20, 20));
end;

procedure TBoardViewTests.RightClickDuringADrag(Target: TControl);
var
  Start, Over, Point: TPointF;
  Dragged: TUIBoardCard;
begin
  Dragged := Card(TodoTask);
  Start := FormPoint(Dragged.Surface);
  Over := Board.DoingColumn.LocalToAbsolute(
    PointF(Board.DoingColumn.Width / 2, Board.DoingColumn.Height / 2));
  FForm.MouseDown(TMouseButton.mbLeft, [ssLeft], Start.X, Start.Y);
  FForm.MouseMove([ssLeft], Over.X, Over.Y);
  Assert.IsTrue(Board.IsDragging, 'dragging');
  Point := Over;
  if Target <> nil then
    Point := FormPoint(Target);
  FForm.MouseDown(TMouseButton.mbRight, [ssLeft, ssRight], Point.X, Point.Y);
  FForm.MouseUp(TMouseButton.mbRight, [ssLeft], Point.X, Point.Y);
  Assert.IsFalse(Board.IsDragging);
  Assert.IsFalse(Board.GhostImage.Visible);
  Assert.IsFalse(Dragged.IsSlot);
  FForm.MouseUp(TMouseButton.mbLeft, [ssLeft], Over.X, Over.Y);
  Settle;
  Assert.AreEqual('', FWrites);
end;

procedure TBoardViewTests.Drag_RightClick_IsCancelled;
begin
  SignIn(1366);
  RightClickDuringADrag(nil);
end;

procedure TBoardViewTests.Drag_RightClickOnAnotherCard_IsCancelled;
begin
  SignIn(1366);
  RightClickDuringADrag(Card(DoneTask).Surface);
end;

// A button takes the capture, so the card is not told that the pointer went up.
procedure TBoardViewTests.Drag_RightClickOnACardButton_IsCancelled;
begin
  SignIn(1366);
  RightClickDuringADrag(Card(DoneTask).EditButton);
end;

// The frames of the cards are reused, so a reload can put another task in the pressed one.
procedure TBoardViewTests.Press_CardReusedForAnotherTask_IsNoDrag;
var
  Pressed: TUIBoardCard;
begin
  SignIn(1366);
  Pressed := Card(TodoTask);
  PressCard(Pressed);
  FTasks[TodoTask] := tsDone;
  Click(Card(DoingTask).LeftButton);
  Settle;
  Assert.AreNotEqual(Int64(TodoTask), Pressed.Task.Id, 'the frame shows another task');
  MoveTo(Pressed, tsDoing);
  Assert.IsFalse(Board.IsDragging);
  ReleaseOn(Pressed, tsDoing);
  Settle;
  Assert.AreEqual('PATCH 2 ', FWrites);
end;

procedure TBoardViewTests.Resize_AcrossTheBreakpoint_KeepsTheFocusOnACardStillOnScreen;
begin
  SignIn(1366);
  Card(TodoTask).DeleteButton.SetFocus;
  FForm.ClientWidth := 390;
  AssertFocused(Card(TodoTask).DeleteButton, 'narrowed');
  FForm.ClientWidth := 1366;
  AssertFocused(Card(TodoTask).DeleteButton, 'widened');
end;

procedure TBoardViewTests.Resize_HidingTheFocusedCard_GivesTheFocusToNewTask;
begin
  SignIn(1366);
  Card(DoingTask).EditButton.SetFocus;
  FForm.ClientWidth := 390;
  AssertFocused(Board.NewBarButton, 'its tab is not the one shown');
  FForm.ClientWidth := 1366;
  AssertFocused(Board.Toolbar.NewButton, 'the bar is gone');
end;

procedure TBoardViewTests.Phone_HiddenColumnsShowWhenTheWindowWidensAgain;
begin
  SignIn(390);
  Press(Board.DoingTab);
  Press(Board.TodoTab);
  FForm.ClientWidth := 1366;
  Assert.IsTrue(Card(TodoTask).ParentedVisible, 'to do');
  Assert.IsTrue(Card(DoingTask).ParentedVisible, 'doing');
  Assert.IsTrue(Card(DoneTask).ParentedVisible, 'done');
end;

procedure TBoardViewTests.SignOut_DuringADrag_IsSafe;
begin
  SignIn(1366);
  PressCard(Card(TodoTask));
  MoveTo(Card(TodoTask), tsDoing);
  Click(Home.SignOutButton);
  Assert.IsFalse(Board.IsDragging);
  Assert.IsFalse(Board.GhostImage.Visible);
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.AreEqual('', FWrites);
end;

initialization
  TDUnitX.RegisterTestFixture(TBoardViewTests);

end.
