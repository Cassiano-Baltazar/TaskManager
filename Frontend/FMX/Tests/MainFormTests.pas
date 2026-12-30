/// <summary> The main form as it is streamed from its .fmx, with the real controllers and services
/// and only what reaches outside the app replaced. </summary>
unit MainFormTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types,
  FMX.Controls, FMX.Forms, FMX.ListBox, UI.Input, App.Composition, Services.Http,
  Services.Session, Views.Main, UI.TaskItem, Services.PdfFile, Fakes;

type
  /// <summary> Reads no file of the user's and calls no server. </summary>
  TTestMainForm = class(TMainForm)
  public
    class var Transport: IHttpTransport;
    class var KeyboardOpen: Boolean;
    class var Departures: Integer;
    class var Runner: TFakeRunner;
    /// <summary> Set by a test that looks at the reports; else each form has its own.
    /// </summary>
    class var ReportFiles: IReportFiles;
  protected
    function CreateServices: TAppServices; override;
    function KeyboardIsVisible: Boolean; override;
    procedure LeaveApp; override;
  end;

  [TestFixture]
  TMainFormTests = class
  private
    FTransport: TFakeTransport;
    FForm: TTestMainForm;
    FListStatus: Integer;
    FSent: string;
    /// <summary> What the list answers: the ids of its tasks, and its pages. </summary>
    FIds: TArray<Int64>;
    FPages: Integer;
    FPageIndex: Integer;
    FWriteStatus: Integer;
    /// <summary> The status of the tasks the server answers with. </summary>
    FTaskStatus: Integer;
    FStatusChanges: Integer;
    FUpdates: Integer;
    FCreations: Integer;
    FLogins: Integer;
    FLoginStatus: Integer;
    function ListBody: string;
    function Item(Id: Int64): TUITaskItem;
    procedure Press(Control: TControl);
    procedure AssertFocused(Control: TControl; const Message: string);
    procedure SignInOnAPhone;
    function Answer(const Request: THttpRequest): THttpResponse;
    procedure Start;
    procedure SignIn;
    procedure Click(Control: TControl);
    procedure PressBack(var Key: Word);
    procedure KeyGoesDown(Key: Word; KeyChar: WideChar; Shift: TShiftState = []);
    procedure KeyGoesUp(Key: Word; KeyChar: WideChar; Shift: TShiftState = []);
    procedure Stroke(Key: Word; KeyChar: WideChar = #0; Shift: TShiftState = []);
    procedure TypeInto(Input: TUIInput; const Text: string);
    procedure AssertNothingToUndo(Input: TUIInput; const Name: string);
    procedure SignInByTyping;
    procedure PressActionKey;
    procedure ResizeToAPhoneAndBack;
    function TabbedTo(Steps: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Shown_StartsAtTheLogin;
    [Test]
    procedure SignInAndOut_ShowTheListAndTheLogin;
    [Test]
    procedure ExpiredSession_ReturnsToTheLoginWithItsBanner;
    [Test]
    procedure Keyboard_ReachesBothScreens;
    [Test]
    procedure Back_ClosesTheDialogAndThenLeavesTheApp;
    [Test]
    procedure Back_WithTheKeyboardOpen_OnlyLetsItGo;
    [Test]
    procedure Escape_ClosesTheDialogAndNeverLeaves;
    [Test]
    procedure Back_OnTheLogin_LeavesWhateverWasOpenBefore;
    [Test]
    procedure SignOut_ClosesTheDialog;
    [Test]
    procedure SignIn_Desktop_FocusesTheSearch;
    [Test]
    procedure SignIn_Again_OnAPhone_StartsWithTheFiltersClosed;
    [Test]
    procedure Focus_AfterAStatusChange_StaysWithTheTask;
    [Test]
    procedure Focus_TaskThatLeftTheList_GoesToNewTask;
    [Test]
    procedure Focus_ChangeThatFailed_GoesBackToTheAction;
    [Test]
    procedure Focus_AfterTheDialog_GoesBackOrToNewTask;
    [Test]
    procedure Focus_OnAPhone_GoesToTheNewTaskBar;
    [Test]
    procedure Focus_Paging_StaysOnItsButton;
    [Test]
    procedure Focus_AfterClearAndRetry_GoesToNewTask;
    [Test]
    procedure Focus_AfterTheEditor_GoesBackToWhatOpenedIt;
    [Test]
    procedure Focus_AfterMoveBackInTheEditor_GoesToTheStatusAction;
    [Test]
    procedure Focus_MovedMeanwhile_IsLeftAlone;
    [Test]
    procedure Focus_AfterClosingTheToast_ReturnsWhereItWas;
    [Test]
    procedure Focus_AfterRetry_GoesToNewTask;
    [Test]
    [TestCase('previous', 'True')]
    [TestCase('next', 'False')]
    procedure Focus_PagesGone_GoesToNewTask(Previous: Boolean);
    [Test]
    procedure SignIn_Again_OnAPhone_FocusesNothing;
    [Test]
    procedure HeldEnter_CountsAgainOnceTheWindowSawItReleased;
    [Test]
    procedure SignOut_LeavesNothingToUndo;
    [Test]
    procedure WrongPassword_LeavesNothingToUndo;
    [Test]
    procedure Escape_WithAListOpen_OnlyClosesTheList;
    [Test]
    procedure HeldEscape_InTheEditorList_KeepsWhatWasTyped;
    [Test]
    procedure HeldEscape_OnTheDeleteDialog_ClosesOnlyTheDialog;
    [Test]
    procedure Escape_WithTheFilterListOpen_KeepsThePanel;
    [Test]
    procedure Escape_InAField_ClosesTheEditor;
    [Test]
    procedure Back_WithTheEditorOverTheFilters_ClosesTheEditorFirst;
    [Test]
    procedure HeldEnter_OnNewTask_DoesNotSubmitTheEditor;
    [Test]
    procedure HeldEnter_OnEdit_DoesNotSave;
    [Test]
    procedure HeldEnter_OnTheUserName_DoesNotSubmit;
    [Test]
    procedure HeldEnter_IsForgottenWhenTheWindowIsLeft;
    [Test]
    procedure HeldEnter_IsForgottenWhenTheUserMovesOn;
    [Test]
    procedure ActionKey_AfterARefusedPassword_SignsInAgain;
    [Test]
    procedure ActionKey_SignsInAndThenSavesEachNewTask;
    [Test]
    procedure Enter_OnTheOpenPriorityList_OnlyPicks;
    [Test]
    procedure Enter_OnTheOpenFilterList_IsNotReopenedByTheRepeat;
    [Test]
    procedure Escape_IsForgottenWhenTheWindowIsLeft;
    [Test]
    procedure NewTask_IsSavedThroughTheWholeApp;
    [Test]
    procedure BackAndEscape_CloseTheEditor;
    [Test]
    procedure SafeArea_PadsTheScreens;
    [Test]
    procedure AppBar_BackOnTheDesktop_EndsWithTheNameAndSignOut;
    [Test]
    procedure Resize_FocusedSearch_KeepsTheFocusAndLosesTheRingWithIt;
    [Test]
    procedure Resize_FocusedSelect_LeavesNoRingBehind;
    [Test]
    [TestCase('as signed in', 'False')]
    [TestCase('after a phone and back', 'True')]
    procedure TabKey_OnTheDesktop_WalksTheScreenFromTheTopDown(Resized: Boolean);
    [Test]
    procedure TabKey_InALowWindow_KeepsTheFocusedPartOfTheTableInView;
    [Test]
    procedure TabKey_InALowWindow_KeepsTheFocusedPartOfTheEditorInView;
    [Test]
    procedure FiltersButton_HasItsIcon_AndShowsItsWholeCaption;
  end;

/// <summary> Presses Tab, or Shift+Tab, this many times: whatever takes the focus inside scroll
/// boxes has to be in view, with its ring. Answers how often one of them had to scroll.
/// </summary>
function TabThroughInView(Form: TForm; Steps: Integer; Shift: TShiftState): Integer;
/// <summary> The part with the focus has to be in view, with its ring, in every scroll box around
/// it. </summary>
procedure AssertFocusInView(Form: TForm; const Moment: string);
/// <summary> A form that is never painted has not styled its scroll boxes, which do not move
/// without it. </summary>
procedure StyleScrollBoxes(Parent: TFmxObject);

implementation

uses
  System.Generics.Collections, FMX.Layouts, UI.Controls, UI.Theme, UI.Texts, UI.Button,
  UI.ActivationKey, UI.Select, Views.Home, Services.Background;

type
  TControlAccess = class(TControl);

const
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';
  ListAnswer = '{"data":[{"id":5,"description":"Buy milk","priority":1,"status":0,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}],' +
    '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}';
  KeyboardHeight = 300;

function TTestMainForm.KeyboardIsVisible: Boolean;
begin
  Result := KeyboardOpen;
end;

procedure TTestMainForm.LeaveApp;
begin
  Inc(Departures);
end;

function TTestMainForm.CreateServices: TAppServices;
begin
  Result.Transport := Transport;
  Result.Settings := TFakeSettings.Create;
  Result.Store := TSessionStore.Create;
  Runner := TFakeRunner.Create;
  Result.Runner := Runner;
  Result.ReportFiles := ReportFiles;
  if Result.ReportFiles = nil then
    Result.ReportFiles := TFakeReportFiles.Create;
  Result.DeviceZone := TFakeDeviceZone.Create;
end;

procedure StyleScrollBoxes(Parent: TFmxObject);
var
  Index: Integer;
begin
  if Parent is TCustomScrollBox then
  begin
    TCustomScrollBox(Parent).ApplyStyleLookup;
    TCustomScrollBox(Parent).RealignContent;
  end;
  for Index := 0 to Parent.ChildrenCount - 1 do
    StyleScrollBoxes(Parent.Children[Index]);
end;

// The field of an input is seen with the whole of its frame.
function FocusedPart(Form: TForm): TControl;
begin
  Assert.IsTrue(Form.Focused <> nil, 'nothing has the focus');
  Result := TControl(Form.Focused.GetObject);
  while not (Result is TFrame) do
    Result := Result.ParentControl;
end;

procedure AssertFocusInView(Form: TForm; const Moment: string);
const
  Tolerance = 0.5;
var
  Part: TControl;
  Ancestor: TFmxObject;
  Ring, View: TRectF;
begin
  Part := FocusedPart(Form);
  Ring := Part.AbsoluteRect;
  Ring.Inflate(Space1, Space1);
  Ancestor := Part.Parent;
  while Ancestor <> nil do
  begin
    if Ancestor is TCustomScrollBox then
    begin
      View := TCustomScrollBox(Ancestor).AbsoluteRect;
      Assert.IsTrue((Ring.Top >= View.Top - Tolerance) and
        (Ring.Bottom <= View.Bottom + Tolerance),
        Format('%s, %s: %g..%g outside %g..%g', [Moment, Part.Name, Ring.Top, Ring.Bottom,
        View.Top, View.Bottom]));
    end;
    Ancestor := Ancestor.Parent;
  end;
end;

function TabThroughInView(Form: TForm; Steps: Integer; Shift: TShiftState): Integer;
const
  FrameTime = 40;
var
  Step: Integer;
  Key: Word;
  KeyChar: WideChar;
  Ancestor: TFmxObject;
  Box: TCustomScrollBox;
  Before: TDictionary<TCustomScrollBox, Single>;
  Position: Single;
begin
  Result := 0;
  StyleScrollBoxes(Form);
  Before := TDictionary<TCustomScrollBox, Single>.Create;
  try
    for Step := 1 to Steps do
    begin
      // A scroll box moves its content at most once in a frame of its animation: nobody presses
      // keys faster than that.
      Sleep(FrameTime);
      Key := vkTab;
      KeyChar := #0;
      Form.KeyDown(Key, KeyChar, Shift);
      AssertFocusInView(Form, Format('step %d', [Step]));
      Ancestor := FocusedPart(Form).Parent;
      while Ancestor <> nil do
      begin
        if Ancestor is TCustomScrollBox then
        begin
          Box := TCustomScrollBox(Ancestor);
          // A box starts at its top.
          if not Before.TryGetValue(Box, Position) then
            Position := 0;
          if Position <> Box.ViewportPosition.Y then
            Inc(Result);
          Before.AddOrSetValue(Box, Box.ViewportPosition.Y);
        end;
        Ancestor := Ancestor.Parent;
      end;
    end;
  finally
    Before.Free;
  end;
end;

procedure TMainFormTests.TabKey_InALowWindow_KeepsTheFocusedPartOfTheTableInView;
var
  Id: Int64;
begin
  FIds := [];
  for Id := 1 to 12 do
    FIds := FIds + [Id];
  FPages := 3;
  SignIn;
  FForm.ClientHeight := 500;
  FForm.HomeView.TaskList.Toolbar.SearchInput.FocusInput;
  Assert.IsTrue(TabThroughInView(FForm, 45, []) > 0, 'forward');
  Assert.IsTrue(TabThroughInView(FForm, 45, [ssShift]) > 0, 'backward');
end;

procedure TMainFormTests.TabKey_InALowWindow_KeepsTheFocusedPartOfTheEditorInView;
begin
  SignIn;
  FForm.ClientHeight := 300;
  Press(FForm.HomeView.TaskList.Toolbar.NewButton);
  Assert.IsTrue(TabThroughInView(FForm, 12, []) > 0, 'forward');
  Assert.IsTrue(TabThroughInView(FForm, 12, [ssShift]) > 0, 'backward');
end;

procedure TMainFormTests.FiltersButton_HasItsIcon_AndShowsItsWholeCaption;
var
  Button: TUIButton;
begin
  FForm.ClientWidth := 360;
  SignIn;
  Button := FForm.HomeView.TaskList.Toolbar.FiltersButton;
  Assert.IsTrue(Button.IconPath.Visible);
  Button.Text := STextListFilters + ' (1)';
  Assert.IsTrue(Button.CaptionText.Width >= TextWidth(Button.CaptionText) - 0.5, 'cut');
  Assert.IsTrue(Button.IconPath.Position.X >= 0, 'icon out');
  Assert.IsTrue(Button.CaptionText.BoundsRect.Right <= Button.Width, 'caption out');
  Assert.AreEqual(Single(Button.IconPath.Position.X),
    Single(Button.Width - Button.CaptionText.BoundsRect.Right), 0.5, 'centered');
end;

procedure TMainFormTests.Setup;
begin
  FListStatus := 200;
  FWriteStatus := 200;
  FTaskStatus := 0;
  FIds := [5];
  FPages := 1;
  FPageIndex := 1;
  FStatusChanges := 0;
  FUpdates := 0;
  FCreations := 0;
  FLogins := 0;
  FLoginStatus := 200;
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

procedure TMainFormTests.TearDown;
begin
  TActivationKey.Release;
  FForm.Focused := nil;
  FForm.Free;
  // The styles are let go by a queued call, which the tests do not pump.
  CheckSynchronize;
  TTestMainForm.Transport := nil;
end;

function TMainFormTests.Answer(const Request: THttpRequest): THttpResponse;
begin
  if Request.Url.EndsWith('/auth/login') then
    Inc(FLogins);
  if Request.Url.EndsWith('/auth/login') then
    if FLoginStatus = 200 then
      Exit(Respond(200, LoginAnswer))
    else
      Exit(Respond(FLoginStatus, '{"success":false,"message":"Unauthorized"}'));
  if Request.Method = 'PUT' then
    Inc(FUpdates);
  if Request.Url.Contains('/auth/') then
    Exit(Respond(401, '{"success":false,"message":"Unauthorized"}'));
  if (Request.Method <> 'GET') and (FWriteStatus <> 200) then
    Exit(Respond(FWriteStatus, '{"success":false,"message":"Broken."}'));
  if Request.Method = 'PATCH' then
    Inc(FStatusChanges);
  if Request.Method = 'DELETE' then
    Exit(Respond(204, ''));
  if (Request.Method = 'GET') and Request.Url.Contains('/tasks/') then
    Exit(Respond(200, Format('{"id":5,"description":"Buy milk","priority":1,"status":%d,' +
      '"created":"2026-12-26T12:00:00.000Z","finished":null}', [FTaskStatus])));
  if Request.Method = 'POST' then
  begin
    Inc(FCreations);
    FSent := Request.Method + ' ' + Request.Body;
    Exit(Respond(201, '{"id":6,"description":"Call Ana","priority":0,"status":0,' +
      '"created":"2026-12-26T12:00:00.000Z","finished":null}'));
  end;
  if Request.Url.Contains('pageIndex=2') then
    FPageIndex := 2
  else
    FPageIndex := 1;
  Result := Respond(FListStatus, ListBody);
end;

function TMainFormTests.ListBody: string;
var
  Id: Int64;
  Tasks: string;
begin
  Tasks := '';
  for Id in FIds do
    Tasks := Tasks + Format(',{"id":%d,"description":"Buy milk","priority":1,"status":%d,' +
      '"created":"2026-12-26T12:00:00.000Z","finished":null}', [Id, FTaskStatus]);
  Result := Format('{"data":[%s],"pageIndex":%d,"pageSize":20,"totalPages":%d,' +
    '"totalResults":%d}', [Tasks.Substring(1), FPageIndex, FPages, Length(FIds)]);
end;

function TMainFormTests.Item(Id: Int64): TUITaskItem;
var
  Child: TControl;
begin
  for Child in FForm.HomeView.TaskList.Scroll.Content.Controls do
    if (Child is TUITaskItem) and Child.Visible and (TUITaskItem(Child).Task.Id = Id) then
      Exit(TUITaskItem(Child));
  Result := nil;
end;

// As the pointer does it: the control takes the focus, then acts.
procedure TMainFormTests.Press(Control: TControl);
begin
  Control.SetFocus;
  Click(Control);
end;

procedure TMainFormTests.AssertFocused(Control: TControl; const Message: string);
var
  Name: string;
begin
  Name := 'nothing';
  if FForm.Focused <> nil then
    Name := FForm.Focused.GetObject.GetNamePath;
  Assert.IsTrue((FForm.Focused <> nil) and (FForm.Focused.GetObject = Control),
    Message + ': the focus is on ' + Name);
end;

procedure TMainFormTests.SignInOnAPhone;
begin
  FForm.ClientWidth := 390;
  SignIn;
end;

procedure TMainFormTests.Click(Control: TControl);
begin
  TControlAccess(Control).Click;
end;

procedure TMainFormTests.Start;
begin
  Assert.IsTrue(Assigned(FForm.OnShow), 'OnShow is not wired');
  FForm.OnShow(FForm);
end;

procedure TMainFormTests.SignIn;
begin
  Start;
  FForm.LoginView.UserNameInput.Text := 'admin';
  FForm.LoginView.PasswordInput.Text := 'secret';
  Click(FForm.LoginView.SignInButton);
end;

procedure TMainFormTests.PressBack(var Key: Word);
var
  KeyChar: WideChar;
begin
  Key := vkHardwareBack;
  KeyChar := #0;
  Assert.IsTrue(Assigned(FForm.OnKeyUp), 'OnKeyUp is not wired');
  FForm.OnKeyUp(FForm, Key, KeyChar, []);
end;

// As the platform does: the window passes the key to what has the focus.
procedure TMainFormTests.KeyGoesDown(Key: Word; KeyChar: WideChar; Shift: TShiftState);
begin
  FForm.KeyDown(Key, KeyChar, Shift);
end;

procedure TMainFormTests.KeyGoesUp(Key: Word; KeyChar: WideChar; Shift: TShiftState);
begin
  FForm.KeyUp(Key, KeyChar, Shift);
end;

procedure TMainFormTests.Stroke(Key: Word; KeyChar: WideChar; Shift: TShiftState);
begin
  KeyGoesDown(Key, KeyChar, Shift);
  KeyGoesUp(Key, KeyChar, Shift);
end;

// Setting the text would leave no history to undo.
procedure TMainFormTests.TypeInto(Input: TUIInput; const Text: string);
var
  Character: Char;
begin
  Input.Edit.SetFocus;
  for Character in Text do
    Stroke(0, Character);
  Assert.IsTrue(Input.Text.EndsWith(Text), 'typed: ' + Input.Text);
end;

procedure TMainFormTests.AssertNothingToUndo(Input: TUIInput; const Name: string);
begin
  Input.Edit.SetFocus;
  Stroke(vkZ, #0, [ssCtrl]);
  Assert.AreEqual('', Input.Text, Name + ', undone');
  Stroke(vkZ, #0, [ssCtrl, ssShift]);
  Assert.AreEqual('', Input.Text, Name + ', redone');
end;

procedure TMainFormTests.SignInByTyping;
begin
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  TypeInto(FForm.LoginView.PasswordInput, 'secret');
  Stroke(vkReturn);
end;

procedure TMainFormTests.SignOut_LeavesNothingToUndo;
begin
  Start;
  SignInByTyping;
  Assert.IsTrue(FForm.HomeView.Visible);
  TypeInto(FForm.HomeView.TaskList.Toolbar.SearchInput, 'milk');
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  TypeInto(FForm.HomeView.Editor.DescriptionInput, 'private');
  Click(FForm.HomeView.SignOutButton);
  AssertNothingToUndo(FForm.LoginView.UserNameInput, 'user name');
  AssertNothingToUndo(FForm.LoginView.PasswordInput, 'password');
  SignIn;
  AssertNothingToUndo(FForm.HomeView.TaskList.Toolbar.SearchInput, 'search');
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  AssertNothingToUndo(FForm.HomeView.Editor.DescriptionInput, 'description');
end;

procedure TMainFormTests.WrongPassword_LeavesNothingToUndo;
begin
  FLoginStatus := 401;
  Start;
  SignInByTyping;
  AssertFocused(FForm.LoginView.PasswordInput.Edit, 'after the refusal');
  AssertNothingToUndo(FForm.LoginView.PasswordInput, 'password');
  // The field still works.
  TypeInto(FForm.LoginView.PasswordInput, 'again');
end;

procedure TMainFormTests.Escape_WithAListOpen_OnlyClosesTheList;
var
  Combo: TComboBox;
begin
  SignIn;
  // An Escape used before does not count for the next one.
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  Stroke(vkEscape);
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  Combo := FForm.HomeView.Editor.PrioritySelect.Combo;
  Combo.SetFocus;
  Combo.DropDown;
  Assert.IsTrue(Combo.DroppedDown, 'the list did not open');
  Stroke(vkEscape);
  Assert.IsFalse(Combo.DroppedDown);
  Assert.IsTrue(FForm.HomeView.Editor.Visible, 'the editor keeps what was typed');
  Stroke(vkEscape);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
end;

// The repeats of a held key arrive after the first one has closed the list.
procedure TMainFormTests.HeldEscape_InTheEditorList_KeepsWhatWasTyped;
var
  Combo: TComboBox;
  Repeats: Integer;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  TypeInto(FForm.HomeView.Editor.DescriptionInput, 'Draft');
  Combo := FForm.HomeView.Editor.PrioritySelect.Combo;
  Combo.SetFocus;
  Combo.DropDown;
  Assert.IsTrue(Combo.DroppedDown, 'the list did not open');
  for Repeats := 1 to 3 do
    KeyGoesDown(vkEscape, #0);
  KeyGoesUp(vkEscape, #0);
  Assert.IsFalse(Combo.DroppedDown);
  Assert.IsTrue(FForm.HomeView.Editor.Visible, 'the editor closed');
  Assert.AreEqual('Draft', FForm.HomeView.Editor.DescriptionInput.Text);
end;

procedure TMainFormTests.HeldEscape_OnTheDeleteDialog_ClosesOnlyTheDialog;
var
  Repeats: Integer;
begin
  SignInOnAPhone;
  Click(FForm.HomeView.TaskList.Toolbar.FiltersButton);
  Press(Item(5).DeleteButton);
  for Repeats := 1 to 3 do
    KeyGoesDown(vkEscape, #0);
  KeyGoesUp(vkEscape, #0);
  Assert.IsFalse(FForm.HomeView.Dialog.Visible);
  Assert.IsTrue(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible, 'the filters closed');
  Stroke(vkEscape);
  Assert.IsFalse(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible);
end;

procedure TMainFormTests.Escape_WithTheFilterListOpen_KeepsThePanel;
var
  Combo: TComboBox;
begin
  SignInOnAPhone;
  Click(FForm.HomeView.TaskList.Toolbar.FiltersButton);
  Combo := FForm.HomeView.TaskList.Toolbar.StatusSelect.Combo;
  Combo.SetFocus;
  Combo.DropDown;
  Assert.IsTrue(Combo.DroppedDown, 'the list did not open');
  Stroke(vkEscape);
  Assert.IsTrue(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible);
  Stroke(vkEscape);
  Assert.IsFalse(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible);
end;

procedure TMainFormTests.Escape_InAField_ClosesTheEditor;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  AssertFocused(FForm.HomeView.Editor.DescriptionInput.Edit, 'new task');
  Stroke(vkEscape);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
end;

procedure TMainFormTests.Back_WithTheEditorOverTheFilters_ClosesTheEditorFirst;
var
  Key: Word;
begin
  SignInOnAPhone;
  Click(FForm.HomeView.TaskList.Toolbar.FiltersButton);
  Click(FForm.HomeView.TaskList.NewBarButton);
  PressBack(Key);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
  Assert.IsTrue(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible);
end;

procedure TMainFormTests.HeldEnter_OnNewTask_DoesNotSubmitTheEditor;
begin
  SignIn;
  FForm.HomeView.TaskList.Toolbar.NewButton.SetFocus;
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  Assert.IsTrue(FForm.HomeView.Editor.Visible);
  Assert.AreEqual('', FForm.HomeView.Editor.DescriptionInput.Error);
  // Let go and pressed again, it submits.
  KeyGoesUp(vkReturn, #0);
  Stroke(vkReturn);
  Assert.AreEqual(STextValidationDescriptionRequired,
    FForm.HomeView.Editor.DescriptionInput.Error);
end;

procedure TMainFormTests.HeldEnter_OnEdit_DoesNotSave;
begin
  SignIn;
  Item(5).EditButton.SetFocus;
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  Assert.IsTrue(FForm.HomeView.Editor.Visible);
  Assert.AreEqual(0, FUpdates);
  KeyGoesUp(vkReturn, #0);
  Stroke(vkReturn);
  Assert.AreEqual(1, FUpdates);
end;

procedure TMainFormTests.HeldEnter_OnTheUserName_DoesNotSubmit;
begin
  Start;
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  AssertFocused(FForm.LoginView.PasswordInput.Edit, 'next field');
  Assert.AreEqual('', FForm.LoginView.PasswordInput.Error);
end;

procedure TMainFormTests.HeldEnter_IsForgottenWhenTheWindowIsLeft;
begin
  SignIn;
  FForm.HomeView.TaskList.Toolbar.NewButton.SetFocus;
  KeyGoesDown(vkReturn, #0);
  // Alt+Tab with the key down: its release goes to another window.
  Assert.IsTrue(Assigned(FForm.OnDeactivate), 'OnDeactivate is not wired');
  FForm.OnDeactivate(FForm);
  KeyGoesDown(vkReturn, #0);
  Assert.AreEqual(STextValidationDescriptionRequired,
    FForm.HomeView.Editor.DescriptionInput.Error);
end;

// The release reaches the window wherever the focus is by then.
procedure TMainFormTests.HeldEnter_IsForgottenWhenTheUserMovesOn;
begin
  SignIn;
  Item(5).ActionButton.SetFocus;
  KeyGoesDown(vkReturn, #0);
  FForm.HomeView.TaskList.Toolbar.SearchInput.Edit.SetFocus;
  KeyGoesUp(vkReturn, #0);
  Item(5).EditButton.SetFocus;
  KeyGoesDown(vkReturn, #0);
  Assert.IsTrue(FForm.HomeView.Editor.Visible, 'from a button');
  KeyGoesUp(vkReturn, #0);
  Click(FForm.HomeView.Editor.CancelButton);
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  KeyGoesDown(vkReturn, #0);
  FForm.HomeView.Editor.CancelButton.SetFocus;
  KeyGoesUp(vkReturn, #0);
  TypeInto(FForm.HomeView.Editor.DescriptionInput, 'a');
  Stroke(vkReturn);
  Assert.AreEqual(1, FCreations, 'from a field');
end;

// The action key of the Android keyboard: down and up with the same variables, which the field
// has emptied by the time of the up.
procedure TMainFormTests.PressActionKey;
var
  Key: Word;
  KeyChar: WideChar;
begin
  Key := vkReturn;
  KeyChar := #0;
  FForm.KeyDown(Key, KeyChar, []);
  FForm.KeyUp(Key, KeyChar, []);
end;

procedure TMainFormTests.ActionKey_AfterARefusedPassword_SignsInAgain;
begin
  FLoginStatus := 401;
  Start;
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  TypeInto(FForm.LoginView.PasswordInput, 'wrong');
  PressActionKey;
  FLoginStatus := 200;
  TypeInto(FForm.LoginView.PasswordInput, 'secret');
  PressActionKey;
  Assert.AreEqual(2, FLogins);
  Assert.IsTrue(FForm.HomeView.Visible);
end;

procedure TMainFormTests.ActionKey_SignsInAndThenSavesEachNewTask;
var
  Index: Integer;
begin
  Start;
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  TypeInto(FForm.LoginView.PasswordInput, 'secret');
  PressActionKey;
  for Index := 1 to 2 do
  begin
    Click(FForm.HomeView.TaskList.Toolbar.NewButton);
    TypeInto(FForm.HomeView.Editor.DescriptionInput, 'milk');
    PressActionKey;
    Assert.AreEqual(Index, FCreations);
  end;
end;

procedure TMainFormTests.Enter_OnTheOpenPriorityList_OnlyPicks;
var
  Combo: TComboBox;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  TypeInto(FForm.HomeView.Editor.DescriptionInput, 'milk');
  Combo := FForm.HomeView.Editor.PrioritySelect.Combo;
  Combo.SetFocus;
  Combo.DropDown;
  Stroke(vkDown);
  Stroke(vkDown);
  // Held a little: the repeat does not submit either.
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  Assert.IsFalse(Combo.DroppedDown);
  Assert.AreEqual(2, Combo.ItemIndex);
  Assert.AreEqual(0, FCreations);
  KeyGoesUp(vkReturn, #0);
  Stroke(vkReturn);
  Assert.AreEqual('POST {"description":"milk","priority":2}', FSent);
end;

procedure TMainFormTests.Enter_OnTheOpenFilterList_IsNotReopenedByTheRepeat;
var
  Combo: TComboBox;
begin
  SignIn;
  Combo := FForm.HomeView.TaskList.Toolbar.StatusSelect.Combo;
  Combo.SetFocus;
  Combo.DropDown;
  Stroke(vkDown);
  KeyGoesDown(vkReturn, #0);
  KeyGoesDown(vkReturn, #0);
  Assert.IsFalse(Combo.DroppedDown);
  Assert.AreEqual(1, Combo.ItemIndex);
  // Pressed anew on the closed field, it opens the list.
  KeyGoesUp(vkReturn, #0);
  Stroke(vkReturn);
  Assert.IsTrue(Combo.DroppedDown);
  Stroke(vkEscape);
end;

procedure TMainFormTests.Escape_IsForgottenWhenTheWindowIsLeft;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  KeyGoesDown(vkEscape, #0);
  FForm.OnDeactivate(FForm);
  // Back in the window, the release of a key that went down in another one.
  KeyGoesUp(vkEscape, #0);
  Assert.IsTrue(FForm.HomeView.Editor.Visible);
end;

procedure TMainFormTests.Shown_StartsAtTheLogin;
begin
  Start;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(FForm.HomeView.Visible);
  Assert.AreEqual('http://api.test:9000', FForm.LoginView.AddressInput.Text);
end;

procedure TMainFormTests.SignInAndOut_ShowTheListAndTheLogin;
begin
  SignIn;
  Assert.IsTrue(FForm.HomeView.Visible);
  Assert.IsFalse(FForm.LoginView.Visible);
  Assert.AreEqual(STextListCountOne, FForm.HomeView.TaskList.Toolbar.CountText.Text);
  Click(FForm.HomeView.SignOutButton);
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(FForm.HomeView.Visible);
  Assert.IsFalse(FForm.LoginView.Banner.Visible);
end;

procedure TMainFormTests.ExpiredSession_ReturnsToTheLoginWithItsBanner;
begin
  FListStatus := 401;
  SignIn;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsTrue(FForm.LoginView.Banner.Visible);
  Assert.AreEqual(STextLoginSessionExpired, FForm.LoginView.Banner.MessageText.Text);
end;

procedure TMainFormTests.Keyboard_ReachesBothScreens;
var
  Before: Single;
begin
  SignIn;
  Before := FForm.HomeView.TaskList.Scroll.Height;
  Assert.IsTrue(Assigned(FForm.OnVirtualKeyboardShown), 'keyboard shown is not wired');
  FForm.OnVirtualKeyboardShown(FForm, True, Rect(0, 0, 0, KeyboardHeight));
  Assert.AreEqual(Single(KeyboardHeight), FForm.LoginView.Scroll.Margins.Bottom);
  Assert.AreEqual(Single(Before - KeyboardHeight), FForm.HomeView.TaskList.Scroll.Height, 0.5);
  Assert.IsTrue(Assigned(FForm.OnVirtualKeyboardHidden), 'keyboard hidden is not wired');
  FForm.OnVirtualKeyboardHidden(FForm, False, Rect(0, 0, 0, 0));
  Assert.AreEqual(Single(0), FForm.LoginView.Scroll.Margins.Bottom);
  Assert.AreEqual(Before, FForm.HomeView.TaskList.Scroll.Height, 0.5);
end;

procedure TMainFormTests.Back_ClosesTheDialogAndThenLeavesTheApp;
var
  Key: Word;
begin
  SignIn;
  Click(Item(5).DeleteButton);
  Assert.IsTrue(FForm.HomeView.Dialog.Visible);
  PressBack(Key);
  Assert.AreEqual(0, Integer(Key));
  Assert.IsFalse(FForm.HomeView.Dialog.Visible);
  Assert.AreEqual(0, TTestMainForm.Departures);
  PressBack(Key);
  Assert.AreEqual(0, Integer(Key), 'left to the system, the process would end');
  Assert.AreEqual(1, TTestMainForm.Departures);
end;

procedure TMainFormTests.NewTask_IsSavedThroughTheWholeApp;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  Assert.IsTrue(FForm.HomeView.Editor.Visible);
  FForm.HomeView.Editor.DescriptionInput.Text := ' Call Ana ';
  Click(FForm.HomeView.Editor.SaveButton);
  Assert.AreEqual('POST {"description":"Call Ana","priority":0}', FSent);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
  Assert.AreEqual(STextToastCreated, FForm.HomeView.Toast.MessageText.Text);
end;

procedure TMainFormTests.BackAndEscape_CloseTheEditor;
var
  Key: Word;
begin
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  PressBack(Key);
  Assert.AreEqual(0, Integer(Key));
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  Stroke(vkEscape);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
  // Signing out leaves no editor behind.
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  Click(FForm.HomeView.SignOutButton);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
end;

procedure TMainFormTests.Back_WithTheKeyboardOpen_OnlyLetsItGo;
var
  Key: Word;
begin
  Start;
  TTestMainForm.KeyboardOpen := True;
  PressBack(Key);
  Assert.AreEqual(Integer(vkHardwareBack), Integer(Key), 'login: FMX hides the keyboard');
  TTestMainForm.KeyboardOpen := False;
  SignIn;
  Click(FForm.HomeView.TaskList.Toolbar.NewButton);
  TTestMainForm.KeyboardOpen := True;
  PressBack(Key);
  Assert.AreEqual(Integer(vkHardwareBack), Integer(Key));
  Assert.IsTrue(FForm.HomeView.Editor.Visible, 'the editor keeps what was typed');
  Assert.AreEqual(0, TTestMainForm.Departures);
  TTestMainForm.KeyboardOpen := False;
  PressBack(Key);
  Assert.IsFalse(FForm.HomeView.Editor.Visible);
  Assert.AreEqual(0, TTestMainForm.Departures);
end;

procedure TMainFormTests.Escape_ClosesTheDialogAndNeverLeaves;
var
  Key: Word;
  KeyChar: WideChar;

  procedure PressEscape;
  begin
    KeyGoesDown(vkEscape, #0);
    Key := vkEscape;
    KeyChar := #0;
    FForm.KeyUp(Key, KeyChar, []);
  end;

begin
  SignIn;
  Click(Item(5).DeleteButton);
  PressEscape;
  Assert.IsFalse(FForm.HomeView.Dialog.Visible);
  Assert.AreEqual(0, Integer(Key));
  PressEscape;
  Assert.AreEqual(Integer(vkEscape), Integer(Key));
  Assert.AreEqual(0, TTestMainForm.Departures);
end;

procedure TMainFormTests.Back_OnTheLogin_LeavesWhateverWasOpenBefore;
var
  Key: Word;
begin
  SignInOnAPhone;
  Click(FForm.HomeView.TaskList.Toolbar.FiltersButton);
  Click(FForm.HomeView.SignOutIconButton);
  PressBack(Key);
  Assert.AreEqual(1, TTestMainForm.Departures);
  Assert.AreEqual(0, Integer(Key));
end;

procedure TMainFormTests.SignOut_ClosesTheDialog;
begin
  SignIn;
  Click(Item(5).DeleteButton);
  Click(FForm.HomeView.SignOutButton);
  Assert.IsFalse(FForm.HomeView.Dialog.Visible);
end;

procedure TMainFormTests.SignIn_Desktop_FocusesTheSearch;
begin
  SignIn;
  AssertFocused(FForm.HomeView.TaskList.Toolbar.SearchInput.Edit, 'sign in');
end;

procedure TMainFormTests.SignIn_Again_OnAPhone_StartsWithTheFiltersClosed;
begin
  SignInOnAPhone;
  Assert.IsTrue((FForm.Focused = nil) or
    (FForm.Focused.GetObject <> FForm.HomeView.TaskList.Toolbar.SearchInput.Edit),
    'the keyboard of a phone stays away');
  Click(FForm.HomeView.TaskList.Toolbar.FiltersButton);
  Click(FForm.HomeView.SignOutIconButton);
  SignIn;
  Assert.IsFalse(FForm.HomeView.TaskList.Toolbar.StatusSelect.Visible);
end;

procedure TMainFormTests.Focus_AfterAStatusChange_StaysWithTheTask;
begin
  FIds := [5, 6];
  SignIn;
  Item(5).ActionButton.SetFocus;
  // Once changed, the task comes second.
  FIds := [6, 5];
  Click(Item(5).ActionButton);
  AssertFocused(Item(5).ActionButton, 'the same task, in another frame');
end;

procedure TMainFormTests.Focus_TaskThatLeftTheList_GoesToNewTask;
begin
  FIds := [5, 6];
  SignIn;
  Item(5).ActionButton.SetFocus;
  FIds := [6];
  Click(Item(5).ActionButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'gone');
end;

procedure TMainFormTests.Focus_ChangeThatFailed_GoesBackToTheAction;
begin
  SignIn;
  FWriteStatus := 500;
  Press(Item(5).ActionButton);
  AssertFocused(Item(5).ActionButton, 'status');
  Press(Item(5).DeleteButton);
  Click(FForm.HomeView.Dialog.ConfirmButton);
  AssertFocused(Item(5).DeleteButton, 'delete');
end;

procedure TMainFormTests.Focus_AfterTheDialog_GoesBackOrToNewTask;
begin
  FIds := [5, 6];
  SignIn;
  Press(Item(5).DeleteButton);
  Click(FForm.HomeView.Dialog.CancelButton);
  AssertFocused(Item(5).DeleteButton, 'cancelled');
  Press(Item(5).DeleteButton);
  FIds := [6];
  Click(FForm.HomeView.Dialog.ConfirmButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'deleted');
end;

procedure TMainFormTests.Focus_OnAPhone_GoesToTheNewTaskBar;
begin
  FIds := [5, 6];
  SignInOnAPhone;
  Press(Item(5).DeleteButton);
  FIds := [6];
  Click(FForm.HomeView.Dialog.ConfirmButton);
  AssertFocused(FForm.HomeView.TaskList.NewBarButton, 'deleted');
end;

procedure TMainFormTests.Focus_Paging_StaysOnItsButton;
begin
  FPages := 2;
  SignIn;
  Press(FForm.HomeView.TaskList.NextButton);
  // The last page: nothing to go to, and the focus stays.
  Assert.IsFalse(FForm.HomeView.TaskList.NextButton.Available);
  AssertFocused(FForm.HomeView.TaskList.NextButton, 'next');
  // The pages are gone with the next answer.
  FPages := 1;
  Press(FForm.HomeView.TaskList.PreviousButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'no paging');
end;

procedure TMainFormTests.Focus_AfterClearAndRetry_GoesToNewTask;
begin
  SignIn;
  FForm.HomeView.TaskList.Toolbar.StatusSelect.Combo.ItemIndex := 1;
  Press(FForm.HomeView.TaskList.Toolbar.ClearButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'clear');
  FIds := nil;
  FForm.HomeView.TaskList.Toolbar.StatusSelect.Combo.ItemIndex := 1;
  Press(FForm.HomeView.TaskList.StateBlock.ActionButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'clear from the empty list');
end;

procedure TMainFormTests.Focus_AfterRetry_GoesToNewTask;
begin
  FListStatus := 500;
  SignIn;
  FListStatus := 200;
  Press(FForm.HomeView.TaskList.StateBlock.ActionButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'tried again');
end;

procedure TMainFormTests.Focus_PagesGone_GoesToNewTask(Previous: Boolean);
begin
  FPages := 2;
  SignIn;
  if Previous then
    Click(FForm.HomeView.TaskList.NextButton);
  // An earlier action of a task must not be what the focus goes back to.
  Press(Item(5).DeleteButton);
  Click(FForm.HomeView.Dialog.CancelButton);
  FPages := 1;
  if Previous then
    Press(FForm.HomeView.TaskList.PreviousButton)
  else
    Press(FForm.HomeView.TaskList.NextButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'no paging');
end;

procedure TMainFormTests.SignIn_Again_OnAPhone_FocusesNothing;
begin
  SignInOnAPhone;
  Press(Item(5).DeleteButton);
  Click(FForm.HomeView.Dialog.CancelButton);
  Click(FForm.HomeView.SignOutIconButton);
  FForm.LoginView.PasswordInput.Edit.SetFocus;
  SignIn;
  Assert.IsTrue(FForm.Focused = nil);
end;

procedure TMainFormTests.HeldEnter_CountsAgainOnceTheWindowSawItReleased;

  procedure PressEnterOnTheStatus;
  var
    Key: Word;
    KeyChar: WideChar;
  begin
    Key := vkReturn;
    KeyChar := #0;
    TControlAccess(Item(5).ActionButton).KeyDown(Key, KeyChar, []);
  end;

var
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn;
  PressEnterOnTheStatus;
  PressEnterOnTheStatus;
  Assert.AreEqual(1, FStatusChanges, 'held');
  Key := vkReturn;
  KeyChar := #0;
  FForm.OnKeyUp(FForm, Key, KeyChar, []);
  PressEnterOnTheStatus;
  Assert.AreEqual(2, FStatusChanges, 'let go');
  FForm.OnKeyUp(FForm, Key, KeyChar, []);
end;

procedure TMainFormTests.Focus_AfterMoveBackInTheEditor_GoesToTheStatusAction;
begin
  FIds := [5, 6];
  FTaskStatus := 1;
  SignIn;
  Press(Item(5).EditButton);
  // Moved back, the task is To do again.
  FTaskStatus := 0;
  Click(FForm.HomeView.Editor.MoveBackButton);
  AssertFocused(Item(5).ActionButton, 'moved back');
end;

procedure TMainFormTests.Focus_AfterTheEditor_GoesBackToWhatOpenedIt;
begin
  FIds := [5, 6];
  SignIn;
  Press(FForm.HomeView.TaskList.Toolbar.NewButton);
  Click(FForm.HomeView.Editor.CancelButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'new, cancelled');
  Press(Item(5).EditButton);
  Click(FForm.HomeView.Editor.CancelButton);
  AssertFocused(Item(5).EditButton, 'edit, cancelled');
  Press(Item(5).EditButton);
  // Saved, the task comes second.
  FIds := [6, 5];
  Click(FForm.HomeView.Editor.SaveButton);
  AssertFocused(Item(5).EditButton, 'edit, saved');
  FIds := nil;
  Press(Item(5).EditButton);
  Click(FForm.HomeView.Editor.SaveButton);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.NewButton, 'the task left the list');
end;

procedure TMainFormTests.Focus_MovedMeanwhile_IsLeftAlone;
var
  Edit: TControl;
begin
  SignIn;
  Press(Item(5).ActionButton);
  Edit := FForm.HomeView.TaskList.Toolbar.SearchInput.Edit;
  Edit.SetFocus;
  FForm.HomeView.TaskList.Toolbar.StatusSelect.Combo.ItemIndex := 1;
  AssertFocused(Edit, 'typing');
end;

procedure TMainFormTests.Focus_AfterClosingTheToast_ReturnsWhereItWas;
var
  Close: TControlAccess;
  Edit: TControl;
begin
  SignIn;
  FWriteStatus := 500;
  Press(Item(5).ActionButton);
  Edit := FForm.HomeView.TaskList.Toolbar.SearchInput.Edit;
  Edit.SetFocus;
  // The pointer: down takes the focus, the click closes.
  Close := TControlAccess(FForm.HomeView.Toast.CloseButton);
  Close.MouseDown(TMouseButton.mbLeft, [ssLeft], 1, 1);
  Click(FForm.HomeView.Toast.CloseButton);
  AssertFocused(Edit, 'pointer');
  // The keys: Tab to it and Enter.
  Press(Item(5).ActionButton);
  FForm.HomeView.Toast.CloseButton.SetFocus;
  Click(FForm.HomeView.Toast.CloseButton);
  AssertFocused(Item(5).ActionButton, 'keys');
end;

procedure TMainFormTests.SafeArea_PadsTheScreens;
var
  SafeArea: ISafeAreaContainer;
begin
  Assert.IsTrue(Supports(FForm, ISafeAreaContainer, SafeArea));
  SafeArea.SafeAreaChanged(TRectF.Create(1, 24, 2, 48));
  Assert.AreEqual(Single(24), FForm.LoginView.Position.Y);
  Assert.AreEqual(Single(1), FForm.LoginView.Position.X);
  Assert.AreEqual(Single(FForm.ClientHeight - 24 - 48), FForm.LoginView.Height);
  Assert.AreEqual(Single(FForm.ClientWidth - 1 - 2), FForm.LoginView.Width);
  // Rotation gives new insets, which replace the old ones.
  SafeArea.SafeAreaChanged(TRectF.Empty);
  Assert.AreEqual(Single(0), FForm.LoginView.Position.Y);
  Assert.AreEqual(Single(FForm.ClientHeight), FForm.LoginView.Height);
end;

procedure TMainFormTests.ResizeToAPhoneAndBack;
begin
  FForm.ClientWidth := 390;
  FForm.ClientWidth := WidthWindow;
end;

// The names of what the Tab key goes through; a field is named after the part it is in.
function TMainFormTests.TabbedTo(Steps: Integer): string;
var
  Step: Integer;
  Current: TControl;
begin
  Result := '';
  for Step := 1 to Steps do
  begin
    Stroke(vkTab);
    Current := TControl(FForm.Focused.GetObject);
    if (Current.Name = 'Edit') or (Current.Name = 'Combo') or (Current.Name = 'TextBox') then
      Current := TControl(Current.Owner);
    Result := Result + Current.Name + ' ';
  end;
end;

procedure TMainFormTests.AppBar_BackOnTheDesktop_EndsWithTheNameAndSignOut;
var
  Home: THomeView;
begin
  SignIn;
  Home := FForm.HomeView;
  ResizeToAPhoneAndBack;
  Assert.AreEqual(Single(Home.AppBar.Width - Home.AppBar.Padding.Right),
    Single(Home.SignOutButton.Position.X + Home.SignOutButton.Width), 0.5, 'sign out');
  Assert.AreEqual(Single(Home.SignOutButton.Position.X - Home.UserNameText.Margins.Right),
    Single(Home.UserNameText.Position.X + Home.UserNameText.Width), 0.5, 'name');
end;

procedure TMainFormTests.Resize_FocusedSearch_KeepsTheFocusAndLosesTheRingWithIt;
var
  Search: TUIInput;
begin
  SignIn;
  Search := FForm.HomeView.TaskList.Toolbar.SearchInput;
  ResizeToAPhoneAndBack;
  AssertFocused(Search.Edit, 'resized');
  Assert.AreEqual(ColorPrimary, Search.Box.Stroke.Color, 'the ring of the focused field');
  Stroke(vkTab);
  Assert.AreEqual(ColorBorderStrong, Search.Box.Stroke.Color, 'left');
end;

// The panel of the phone is closed, so the select goes away with the focus.
procedure TMainFormTests.Resize_FocusedSelect_LeavesNoRingBehind;
var
  Status: TUISelect;
begin
  SignIn;
  Status := FForm.HomeView.TaskList.Toolbar.StatusSelect;
  Status.Combo.SetFocus;
  ResizeToAPhoneAndBack;
  Assert.AreEqual(ColorBorderStrong, Status.Box.Stroke.Color);
end;

procedure TMainFormTests.TabKey_OnTheDesktop_WalksTheScreenFromTheTopDown(Resized: Boolean);
begin
  SignIn;
  if Resized then
    ResizeToAPhoneAndBack;
  AssertFocused(FForm.HomeView.TaskList.Toolbar.SearchInput.Edit, 'start');
  Assert.AreEqual('StatusSelect PrioritySelect SortSelect NewButton KindSelect FromField ' +
    'ToField ReportButton ' +
    'ActionButton EditButton DeleteButton ListSegment BoardSegment SignOutButton SearchInput ',
    TabbedTo(15));
end;

initialization
  TDUnitX.RegisterTestFixture(TMainFormTests);

end.
