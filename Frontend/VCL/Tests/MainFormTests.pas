/// <summary> The main form as it is streamed from its .dfm, with the real controllers and services
/// and only what reaches outside the app replaced. </summary>
unit MainFormTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, Winapi.Windows,
  Winapi.Messages, Vcl.Controls, Vcl.Forms, App.Composition, Services.Http, Services.Background,
  Views.Main, Views.TaskEditor, Services.PdfFile,
  Services.TimeZone, UI.Input, UI.TaskRow,
  UI.DeleteDialog, Fakes;

type
  /// <summary> Reads no file of the user's and calls no server. </summary>
  TTestMainForm = class(TMainForm)
  public
    class var Transport: IHttpTransport;
    class var Runner: IBackgroundRunner;
    class var SettingsFile: string;
    /// <summary> Set by a test that looks at the reports; else each form has its own.
    /// </summary>
    class var ReportFiles: IReportFiles;
    class var DeviceZone: IDeviceTimeZone;
  protected
    function CreateServices: TAppServices; override;
  end;

  [TestFixture]
  TMainFormTests = class
  private
    FTransport: TFakeTransport;
    FForm: TTestMainForm;
    FLoginStatus: Integer;
    FListStatus: Integer;
    FListBody: string;
    FStatusChanges: Integer;
    FUserName: string;
    FTaskStatus: Integer;
    FWriteStatus: Integer;
    function Editor: TTaskEditorView;
    function Dialog: TUIDeleteDialog;
    procedure PressKey(Key: Word);
    procedure PressEnterOn(Button: TWinControl);
    procedure AssertCovered(Value: Boolean);
    procedure StartSignedIn(TaskCount: Integer);
    function Focused: string;
    procedure GiveWindowsFocus(Control: TWinControl);
    procedure ClickWithThePointer(Control: TWinControl);
    procedure PressEnterWithTheKeysOn(Control: TWinControl);
    function IndexOf(Control: TControl): Integer;
    function Answer(const Request: THttpRequest): THttpResponse;
    procedure Start;
    procedure TypeInto(Input: TUIInput; const Text: string);
    procedure SignIn;
    function Row(Index: Integer): TUITaskRow;
    function TabStops: string;
    procedure PressEnterOnSignIn;
    procedure AssertNoOverlap(Parent: TWinControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Shown_StartsAtTheLoginOnTheUserName;
    [Test]
    procedure SignInAndOut_ShowTheHomeAndTheLogin;
    [Test]
    procedure WrongPassword_KeepsTheLoginAndForgetsThePassword;
    [Test]
    procedure ExpiredSession_ReturnsToTheLoginWithItsBanner;
    [Test]
    procedure ListThatFails_CanBeTriedAgain;
    [Test]
    procedure HeldEnter_SubmitsOnceUntilReleased;
    [Test]
    procedure ServerSettings_RefuseAnAddressThatIsNotOne;
    [Test]
    procedure ScaledTo150Percent_NothingOverlaps;
    [Test]
    procedure StatusChange_IsSentAndToldWithTheFocusOnTheSameTask;
    [Test]
    procedure StatusChange_ByAHeldEnterIsSentOnce;
    [Test]
    procedure TabKey_GoesFromTheAppBarThroughTheToolbarToTheRows;
    [Test]
    procedure LowWindow_ScrollsTheFocusedRowIntoViewAndFollowsTheWheel;
    [Test]
    procedure EveryForm_HoldsOnlyStandardClassesAndOwnFrames;
    [Test]
    procedure NewTask_IsSavedByEnterAndTheFocusReturns;
    [Test]
    procedure NewTaskOfAnEmptyList_EscapeLeavesTheFocusOnNewTask;
    [Test]
    procedure Edit_SavesTheChangeAndTheFocusStaysOnEdit;
    [Test]
    procedure MoveBack_LeavesTheFocusOnTheStatusAction;
    [Test]
    procedure Delete_Confirmed_MovesTheFocusToNewTask;
    [Test]
    procedure Delete_Escaped_LeavesTheTaskAndTheFocus;
    [Test]
    procedure Delete_EscapeHeld_ClosesOnlyTheDialog;
    [Test]
    procedure Delete_Failed_ClosesTheDialogAndTellsWhy;
    [Test]
    procedure Overlay_CoversTheScreenFromThePointerAndTheTabKey;
    [Test]
    procedure EscapeOnAnOpenList_LeavesTheEditorOpen;
    [Test]
    procedure HeldEnter_DoesNotSubmitTheScreenItOpened;
    [Test]
    procedure SessionThatEndsInTheEditor_LeavesNothingCovered;
    [Test]
    procedure ToastClosedByThePointer_LeavesTheFocusWhereItWas;
    [Test]
    procedure ToastClosedByTheKeys_GivesTheFocusBack;
    [Test]
    procedure ToastClosedAfterLeavingTheWindow_GivesTheFocusBack;
    [Test]
    procedure ToastClosedOverTheEditor_KeepsTheFocusInIt;
    [Test]
    procedure ToastClosedOverTheEditorWithNothingFocused_FocusesCancel;
    [Test]
    procedure NextUser_SeesNothingOfTheLastOne;
    [Test]
    procedure NextUser_CannotUndoToTheLastSearch;
    [Test]
    procedure Wheel_ScrollsTheEditorOfALowWindow;
  end;

implementation

uses
  System.IOUtils, System.RegularExpressions, System.Generics.Collections, Vcl.StdCtrls,
  Services.Session, Services.Settings,
  UI.ActivationKey, UI.Texts;

const
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"%s"}}';
  ListAnswer = '{"data":[{"id":5,"description":"Buy milk","priority":1,"status":0,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}],' +
    '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}';

  TaskAnswer = '{"id":1,"description":"Task 1","priority":1,"status":%d,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}';

function TTestMainForm.CreateServices: TAppServices;
begin
  Result.Transport := Transport;
  Result.Settings := TIniSettings.Create(SettingsFile);
  Result.Store := TSessionStore.Create;
  Result.Runner := Runner;
  Result.ReportFiles := ReportFiles;
  if Result.ReportFiles = nil then
    Result.ReportFiles := TFakeReportFiles.Create;
  Result.DeviceZone := DeviceZone;
  if Result.DeviceZone = nil then
    Result.DeviceZone := TFakeDeviceZone.Create;
end;

procedure TMainFormTests.Setup;
begin
  TActivationKey.Release;
  FLoginStatus := 200;
  FListStatus := 200;
  FListBody := ListAnswer;
  FStatusChanges := 0;
  FUserName := 'admin';
  FTaskStatus := 0;
  FWriteStatus := 204;
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  TTestMainForm.Transport := FTransport;
  TTestMainForm.Runner := TFakeRunner.Create;
  TTestMainForm.SettingsFile := TPath.Combine(TPath.GetTempPath,
    TPath.GetGUIDFileName + '.ini');
  TFile.WriteAllText(TTestMainForm.SettingsFile, '[View]'#13#10'Mode=list'#13#10);
end;

procedure TMainFormTests.TearDown;
begin
  FreeAndNil(FForm);
  TTestMainForm.Transport := nil;
  TTestMainForm.Runner := nil;
  TFile.Delete(TTestMainForm.SettingsFile);
end;

function TMainFormTests.Answer(const Request: THttpRequest): THttpResponse;
begin
  if Request.Url.EndsWith('/auth/login') then
    Exit(Respond(FLoginStatus, Format(LoginAnswer, [FUserName])));
  if Request.Url.EndsWith('/status') then
  begin
    Inc(FStatusChanges);
    Exit(Respond(FWriteStatus));
  end;
  if (Request.Method <> 'GET') and Request.Url.Contains('/tasks') then
    Exit(Respond(FWriteStatus));
  if TRegEx.IsMatch(Request.Url, '/tasks/\d+$') then
    Exit(Respond(200, Format(TaskAnswer, [FTaskStatus])));
  if Request.Url.Contains('/tasks') then
    Exit(Respond(FListStatus, FListBody));
  Result := Respond(401);
end;

// The window is not shown: OnShow is what a shown one would raise.
procedure TMainFormTests.Start;
begin
  FForm := TTestMainForm.Create(nil);
  FForm.OnShow(FForm);
end;

procedure TMainFormTests.TypeInto(Input: TUIInput; const Text: string);
var
  Character: Char;
begin
  Input.Edit.HandleNeeded;
  for Character in Text do
    Input.Edit.Perform(WM_CHAR, Ord(Character), 0);
end;

procedure TMainFormTests.SignIn;
begin
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  TypeInto(FForm.LoginView.PasswordInput, 'secret');
  FForm.LoginView.SignInButton.Click;
end;

procedure TMainFormTests.PressEnterOnSignIn;
begin
  FForm.ActiveControl := FForm.LoginView.SignInButton;
  FForm.LoginView.SignInButton.Perform(CM_DIALOGKEY, VK_RETURN, 0);
end;

// The rows are the frames that the list created, in the order they stand.
function TMainFormTests.Row(Index: Integer): TUITaskRow;
var
  Content: TWinControl;
  Child, Found: Integer;
begin
  Content := FForm.HomeView.TaskList.Content;
  Found := 0;
  for Child := 0 to Content.ControlCount - 1 do
    if Content.Controls[Child] is TUITaskRow then
    begin
      if Found = Index then
        Exit(TUITaskRow(Content.Controls[Child]));
      Inc(Found);
    end;
  Result := nil;
end;

// The names of the controls in the order of the Tab key.
function TMainFormTests.TabStops: string;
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
      if Control.TabStop and Control.CanFocus then
        Result := Result + Control.Name + ' ';
    end;
  finally
    List.Free;
  end;
end;

// A page of so many tasks, all to do.
function ListOf(Count: Integer): string;
var
  Index: Integer;
  Items: TArray<string>;
begin
  SetLength(Items, Count);
  for Index := 0 to Count - 1 do
    Items[Index] := Format('{"id":%d,"description":"Task %0:d","priority":1,"status":0,' +
      '"created":"2026-12-26T12:00:00.000Z","finished":null}', [Index + 1]);
  Result := Format('{"data":[%s],"pageIndex":1,"pageSize":20,"totalPages":1,' +
    '"totalResults":%d}', [string.Join(',', Items), Count]);
end;

function TMainFormTests.Editor: TTaskEditorView;
begin
  Result := FForm.HomeView.Editor;
end;

function TMainFormTests.Dialog: TUIDeleteDialog;
begin
  Result := FForm.HomeView.DeleteDialog;
end;

// As Windows sends it: to what has the focus, or to the window.
procedure TMainFormTests.PressKey(Key: Word);
var
  Target: TWinControl;
begin
  Target := FForm.ActiveControl;
  if Target = nil then
    Target := FForm;
  Target.HandleNeeded;
  Target.Perform(WM_KEYDOWN, Key, 0);
  Target.Perform(WM_KEYUP, Key, 0);
end;

procedure TMainFormTests.PressEnterOn(Button: TWinControl);
begin
  FForm.ActiveControl := Button;
  Button.Perform(CM_DIALOGKEY, VK_RETURN, 0);
end;

procedure TMainFormTests.AssertCovered(Value: Boolean);
begin
  Assert.AreEqual(Value, FForm.HomeView.Scrim.Visible, 'scrim');
  Assert.AreEqual(not Value, FForm.HomeView.AppBar.Enabled, 'app bar');
  Assert.AreEqual(not Value, FForm.HomeView.TaskList.Enabled, 'list');
end;

procedure TMainFormTests.StartSignedIn(TaskCount: Integer);
begin
  FListBody := ListOf(TaskCount);
  Start;
  SignIn;
end;

procedure TMainFormTests.Shown_StartsAtTheLoginOnTheUserName;
begin
  Start;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(FForm.HomeView.Visible);
  Assert.IsTrue(FForm.ActiveControl = FForm.LoginView.UserNameInput.Edit);
end;

procedure TMainFormTests.SignInAndOut_ShowTheHomeAndTheLogin;
begin
  Start;
  SignIn;
  Assert.IsTrue(FForm.HomeView.Visible);
  Assert.IsFalse(FForm.LoginView.Visible);
  Assert.AreEqual('admin', FForm.HomeView.UserNameText.Caption);
  Assert.AreEqual(STextListCountOne, FForm.HomeView.TaskList.Toolbar.CountText.Caption);
  FForm.HomeView.SignOutButton.Click;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(FForm.HomeView.Visible);
  Assert.AreEqual('', FForm.LoginView.UserNameInput.Text);
  Assert.AreEqual('', FForm.LoginView.PasswordInput.Text);
  Assert.IsFalse(FForm.LoginView.Banner.Visible);
end;

procedure TMainFormTests.WrongPassword_KeepsTheLoginAndForgetsThePassword;
begin
  FLoginStatus := 401;
  Start;
  SignIn;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsTrue(FForm.LoginView.Banner.Visible);
  Assert.AreEqual('admin', FForm.LoginView.UserNameInput.Text);
  Assert.AreEqual('', FForm.LoginView.PasswordInput.Text);
  Assert.AreEqual(0, Integer(FForm.LoginView.PasswordInput.Edit.Perform(EM_CANUNDO, 0, 0)));
  Assert.IsTrue(FForm.ActiveControl = FForm.LoginView.PasswordInput.Edit);
end;

// The list answers 401, and so does the renewal.
procedure TMainFormTests.ExpiredSession_ReturnsToTheLoginWithItsBanner;
begin
  FListStatus := 401;
  Start;
  SignIn;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsTrue(FForm.LoginView.Banner.Visible);
  Assert.AreEqual(STextLoginSessionExpired, FForm.LoginView.Banner.MessageText.Caption);
end;

procedure TMainFormTests.ListThatFails_CanBeTriedAgain;
begin
  FListStatus := 500;
  Start;
  SignIn;
  Assert.AreEqual(STextLoadErrorTitle,
    FForm.HomeView.TaskList.StateBlock.TitleText.Caption);
  FListStatus := 200;
  FForm.HomeView.TaskList.StateBlock.ActionButton.Click;
  Assert.IsFalse(FForm.HomeView.TaskList.StateBlock.Visible);
  Assert.AreEqual(STextListCountOne, FForm.HomeView.TaskList.Toolbar.CountText.Caption);
end;

procedure TMainFormTests.HeldEnter_SubmitsOnceUntilReleased;
begin
  FLoginStatus := 401;
  Start;
  TypeInto(FForm.LoginView.UserNameInput, 'admin');
  TypeInto(FForm.LoginView.PasswordInput, 'wrong');
  PressEnterOnSignIn;
  TypeInto(FForm.LoginView.PasswordInput, 'wrong');
  PressEnterOnSignIn;
  Assert.AreEqual(1, FTransport.Count('/auth/login'));
  FForm.LoginView.SignInButton.Perform(WM_KEYUP, VK_RETURN, 0);
  PressEnterOnSignIn;
  Assert.AreEqual(2, FTransport.Count('/auth/login'));
end;

procedure TMainFormTests.ServerSettings_RefuseAnAddressThatIsNotOne;
begin
  Start;
  FForm.LoginView.SettingsLink.Click;
  Assert.IsTrue(FForm.LoginView.AddressInput.Visible);
  FForm.LoginView.AddressInput.Text := 'not an address';
  SignIn;
  Assert.AreEqual(STextValidationServerAddress, FForm.LoginView.AddressInput.Error);
  Assert.AreEqual(0, FTransport.Count('/auth/login'));
end;

procedure TMainFormTests.AssertNoOverlap(Parent: TWinControl);
var
  First, Second: Integer;
  One, Other: TControl;
  Shared: TRect;
begin
  for First := 0 to Parent.ControlCount - 1 do
  begin
    One := Parent.Controls[First];
    if not One.Visible then
      Continue;
    for Second := First + 1 to Parent.ControlCount - 1 do
    begin
      Other := Parent.Controls[Second];
      if Other.Visible and IntersectRect(Shared, One.BoundsRect, Other.BoundsRect) then
        Assert.Fail(Format('%s overlaps %s', [One.Name, Other.Name]));
    end;
    Assert.IsTrue(One.BoundsRect.Right <= Parent.Width, One.Name + ' is cut at the right');
  end;
end;

procedure TMainFormTests.ScaledTo150Percent_NothingOverlaps;
begin
  Start;
  FForm.LoginView.SettingsLink.Click;
  FForm.ScaleForPPI(144);
  FForm.ClientWidth := 1365;
  FForm.ClientHeight := 768;
  Assert.AreEqual(540, FForm.LoginView.Card.Width);
  Assert.AreEqual(66, FForm.LoginView.SignInButton.Height);
  AssertNoOverlap(FForm.LoginView.Card);
  SignIn;
  Assert.AreEqual(84, FForm.HomeView.AppBar.Height);
  AssertNoOverlap(FForm.HomeView.AppBar);
  AssertNoOverlap(FForm.HomeView.TaskList);
  AssertNoOverlap(FForm.HomeView.TaskList.Toolbar);
  AssertNoOverlap(Row(0).Surface);
  Row(0).EditButton.Click;
  Assert.AreEqual(720, Editor.Width);
  Assert.AreEqual(66, Editor.SaveButton.Height);
  Assert.IsTrue(Editor.BoundsRect.Bottom <= FForm.HomeView.Height);
end;

procedure TMainFormTests.StatusChange_IsSentAndToldWithTheFocusOnTheSameTask;
begin
  FListBody := ListOf(3);
  Start;
  SignIn;
  FForm.ActiveControl := Row(1).ActionButton;
  Row(1).ActionButton.Click;
  Assert.AreEqual(1, FStatusChanges);
  Assert.IsTrue(FForm.HomeView.Toast.Visible);
  Assert.AreEqual(STextToastStatus.Replace('{status}', STextStatusDoing),
    FForm.HomeView.Toast.MessageText.Caption);
  Assert.IsTrue(Row(1).ActionButton.Enabled, 'still busy');
  Assert.IsTrue(FForm.ActiveControl = Row(1).ActionButton, FForm.ActiveControl.Name);
end;

procedure TMainFormTests.StatusChange_ByAHeldEnterIsSentOnce;
begin
  Start;
  SignIn;
  FForm.ActiveControl := Row(0).ActionButton;
  Row(0).ActionButton.Perform(CM_DIALOGKEY, VK_RETURN, 0);
  Row(0).ActionButton.Perform(CM_DIALOGKEY, VK_RETURN, 0);
  Assert.AreEqual(1, FStatusChanges);
end;

procedure TMainFormTests.TabKey_GoesFromTheAppBarThroughTheToolbarToTheRows;
begin
  Start;
  SignIn;
  Assert.IsTrue(FForm.ActiveControl = FForm.HomeView.TaskList.Toolbar.SearchInput.Edit);
  Assert.AreEqual('ListSegment BoardSegment SignOutButton Edit Combo Combo Combo NewButton ' +
    'Combo FromPicker ToPicker ReportButton ActionButton EditButton ' +
    'DeleteButton ', TabStops);
end;

procedure TMainFormTests.LowWindow_ScrollsTheFocusedRowIntoViewAndFollowsTheWheel;
var
  Scroll: TScrollBox;
  Position: Integer;
begin
  FListBody := ListOf(20);
  Start;
  FForm.ClientWidth := 900;
  FForm.ClientHeight := 440;
  SignIn;
  Scroll := FForm.HomeView.TaskList.Scroll;
  Assert.IsTrue(Scroll.VertScrollBar.Range > Scroll.ClientHeight, 'nothing to scroll');
  // What the focus does in a form on screen, this one not being shown.
  FForm.SetFocusedControl(Row(19).ActionButton);
  Position := Scroll.VertScrollBar.Position;
  Assert.IsTrue(Position > 0, 'the focused row is out of view');
  Assert.IsTrue(Scroll.ScreenToClient(Row(19).ActionButton.ClientToScreen(
    Point(0, Row(19).ActionButton.Height))).Y <= Scroll.ClientHeight, 'below the list');
  Scroll.Perform(WM_MOUSEWHEEL, MakeWParam(0, Word(WHEEL_DELTA)), 0);
  Assert.IsTrue(Scroll.VertScrollBar.Position < Position, 'the wheel does not scroll');
end;

procedure TMainFormTests.EveryForm_HoldsOnlyStandardClassesAndOwnFrames;
const
  Forms: array[0..17] of string = ('TMAINFORM', 'TLOGINVIEW', 'THOMEVIEW', 'TTASKLISTVIEW',
    'TUIINPUT', 'TUIBANNER', 'TUITOAST', 'TUISTATEBLOCK', 'TUISELECT', 'TUITASKROW',
    'TTASKTOOLBARVIEW', 'TTASKEDITORVIEW', 'TUIDELETEDIALOG', 'TTASKBOARDVIEW',
    'TBOARDCOLUMNVIEW', 'TUIBOARDCARD', 'TREPORTVIEW', 'TUIPERIODFIELDS');
  Allowed: array[0..29] of string = ('TMainForm', 'TLoginView', 'THomeView', 'TTaskListView',
    'TUIInput', 'TUIBanner', 'TUIToast', 'TUIStateBlock', 'TApplicationEvents', 'TScrollBox',
    'TPanel', 'TLabel', 'TButton', 'TPaintBox', 'TEdit', 'TStaticText', 'TTimer',
    'TActivityIndicator', 'TTaskToolbarView', 'TUISelect', 'TUITaskRow', 'TComboBox',
    'TTaskEditorView', 'TUIDeleteDialog', 'TTaskBoardView', 'TBoardColumnView', 'TUIBoardCard',
    'TReportView', 'TUIPeriodFields', 'TCalendarPicker');
var
  Name: string;
  Resource: TResourceStream;
  Text: TStringStream;
  Match: TMatch;
  Known: TList<string>;
begin
  Known := TList<string>.Create(Allowed);
  Text := TStringStream.Create;
  try
    for Name in Forms do
    begin
      Resource := TResourceStream.Create(HInstance, Name, RT_RCDATA);
      try
        ObjectBinaryToText(Resource, Text);
      finally
        Resource.Free;
      end;
    end;
    for Match in TRegEx.Matches(Text.DataString, '(?m)^\s*(object|inline|inherited) \w+: (\w+)') do
      Assert.IsTrue(Known.Contains(Match.Groups[2].Value), Match.Groups[2].Value);
  finally
    Text.Free;
    Known.Free;
  end;
end;

procedure TMainFormTests.NewTask_IsSavedByEnterAndTheFocusReturns;
var
  NewButton: TWinControl;
begin
  StartSignedIn(1);
  NewButton := FForm.HomeView.TaskList.Toolbar.NewButton;
  FForm.ActiveControl := NewButton;
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  Assert.IsTrue(Editor.Visible);
  AssertCovered(True);
  Assert.IsTrue(FForm.ActiveControl = Editor.DescriptionInput.Edit);
  TypeInto(Editor.DescriptionInput, 'Buy bread');
  Assert.AreEqual('9/100', Editor.CounterText.Caption);
  PressKey(VK_RETURN);
  Assert.IsTrue(FTransport.Last.Url.Contains('/tasks?'), 'no reload');
  Assert.IsFalse(Editor.Visible);
  AssertCovered(False);
  Assert.AreEqual(STextToastCreated, FForm.HomeView.Toast.MessageText.Caption);
  Assert.IsTrue(FForm.ActiveControl = NewButton);
end;

procedure TMainFormTests.NewTaskOfAnEmptyList_EscapeLeavesTheFocusOnNewTask;
begin
  StartSignedIn(0);
  FForm.HomeView.TaskList.StateBlock.ActionButton.Click;
  Assert.IsTrue(Editor.Visible);
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Editor.Visible);
  AssertCovered(False);
  Assert.IsTrue(FForm.ActiveControl = FForm.HomeView.TaskList.Toolbar.NewButton);
end;

procedure TMainFormTests.Edit_SavesTheChangeAndTheFocusStaysOnEdit;
begin
  StartSignedIn(2);
  FForm.ActiveControl := Row(0).EditButton;
  Row(0).EditButton.Click;
  Assert.AreEqual('Task 1', Editor.DescriptionInput.Text);
  TypeInto(Editor.DescriptionInput, '!');
  Assert.AreEqual('Task 1!', Editor.DescriptionInput.Text, 'the caret is not at the end');
  Editor.SaveButton.Click;
  Assert.AreEqual(1, FTransport.Count('/tasks/1') - 1, 'get and put');
  Assert.IsFalse(Editor.Visible);
  Assert.AreEqual(STextToastUpdated, FForm.HomeView.Toast.MessageText.Caption);
  Assert.IsTrue(FForm.ActiveControl = Row(0).EditButton);
end;

procedure TMainFormTests.MoveBack_LeavesTheFocusOnTheStatusAction;
begin
  FTaskStatus := 1;
  FListBody := ListOf(1).Replace('"status":0', '"status":1');
  Start;
  SignIn;
  FForm.ActiveControl := Row(0).EditButton;
  Row(0).EditButton.Click;
  Assert.IsTrue(Editor.MoveBackButton.Visible);
  FListBody := ListOf(1);
  Editor.MoveBackButton.Click;
  Assert.AreEqual(1, FStatusChanges);
  Assert.IsFalse(Editor.Visible);
  Assert.IsTrue(FForm.ActiveControl = Row(0).ActionButton);
end;

procedure TMainFormTests.Delete_Confirmed_MovesTheFocusToNewTask;
begin
  StartSignedIn(2);
  FForm.ActiveControl := Row(1).DeleteButton;
  Row(1).DeleteButton.Click;
  Assert.IsTrue(Dialog.Visible);
  AssertCovered(True);
  Assert.AreEqual(STextDeleteMessage.Replace('{description}', 'Task 2'),
    Dialog.MessageText.Caption);
  FListBody := ListOf(1);
  Dialog.DeleteButton.Click;
  Assert.IsFalse(Dialog.Visible);
  AssertCovered(False);
  Assert.AreEqual(STextToastDeleted, FForm.HomeView.Toast.MessageText.Caption);
  Assert.IsTrue(FForm.ActiveControl = FForm.HomeView.TaskList.Toolbar.NewButton);
end;

procedure TMainFormTests.Delete_Escaped_LeavesTheTaskAndTheFocus;
begin
  StartSignedIn(2);
  FForm.ActiveControl := Row(1).DeleteButton;
  Row(1).DeleteButton.Click;
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Dialog.Visible);
  AssertCovered(False);
  Assert.AreEqual(0, FTransport.Count('/tasks/2'));
  Assert.IsTrue(FForm.ActiveControl = Row(1).DeleteButton);
end;

procedure TMainFormTests.Delete_EscapeHeld_ClosesOnlyTheDialog;
var
  Repeats: Integer;
begin
  StartSignedIn(2);
  FForm.ActiveControl := Row(1).DeleteButton;
  Row(1).DeleteButton.Click;
  // Each repeat goes to whatever has the focus by then.
  for Repeats := 1 to 3 do
  begin
    FForm.ActiveControl.HandleNeeded;
    FForm.ActiveControl.Perform(WM_KEYDOWN, VK_ESCAPE, 0);
  end;
  FForm.ActiveControl.Perform(WM_KEYUP, VK_ESCAPE, 0);
  Assert.IsFalse(Dialog.Visible);
  AssertCovered(False);
  Assert.AreEqual(0, FTransport.Count('/tasks/2'));
  Assert.IsTrue(FForm.ActiveControl = Row(1).DeleteButton);
  Row(1).DeleteButton.Click;
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Dialog.Visible, 'the next press was not heard');
end;

procedure TMainFormTests.Delete_Failed_ClosesTheDialogAndTellsWhy;
begin
  StartSignedIn(2);
  FWriteStatus := 500;
  FForm.ActiveControl := Row(1).DeleteButton;
  Row(1).DeleteButton.Click;
  Dialog.DeleteButton.Click;
  Assert.IsFalse(Dialog.Visible);
  AssertCovered(False);
  Assert.IsTrue(FForm.HomeView.Toast.CloseButton.Visible, 'no error toast');
  Assert.IsTrue(Row(1).DeleteButton.Enabled);
  Assert.IsTrue(FForm.ActiveControl = Row(1).DeleteButton);
end;

procedure TMainFormTests.Overlay_CoversTheScreenFromThePointerAndTheTabKey;
var
  Style: NativeInt;
  Alpha: Byte;
  Key, Flags: DWORD;
begin
  StartSignedIn(1);
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  Assert.AreEqual('Edit Combo CancelButton SaveButton ', TabStops);
  FForm.HandleNeeded;
  FForm.HomeView.Scrim.HandleNeeded;
  Assert.IsFalse(IsWindowEnabled(FForm.HomeView.AppBar.Handle));
  Assert.IsFalse(IsWindowEnabled(FForm.HomeView.TaskList.Handle));
  Style := GetWindowLong(FForm.HomeView.Scrim.Handle, GWL_EXSTYLE);
  Assert.IsTrue(Style and WS_EX_LAYERED <> 0, 'opaque scrim');
  Assert.IsTrue(GetLayeredWindowAttributes(FForm.HomeView.Scrim.Handle, Key, Alpha, Flags));
  Assert.AreEqual(128, Integer(Alpha));
  Assert.AreEqual(FForm.HomeView.ClientWidth, FForm.HomeView.Scrim.Width);
  Assert.AreEqual(480, Editor.Width);
  Assert.IsTrue(FForm.HomeView.ControlCount - 1 = IndexOf(FForm.HomeView.Toast),
    'the toast is not on top');
  Assert.IsTrue(IndexOf(FForm.HomeView.Scrim) < IndexOf(Editor));
  Assert.IsTrue(IndexOf(Editor) < IndexOf(Dialog));
end;

// The order of the controls of a parent is the order they are stacked in.
function TMainFormTests.IndexOf(Control: TControl): Integer;
begin
  Result := Control.Parent.ControlCount - 1;
  while (Result >= 0) and (Control.Parent.Controls[Result] <> Control) do
    Dec(Result);
end;

procedure TMainFormTests.EscapeOnAnOpenList_LeavesTheEditorOpen;
begin
  StartSignedIn(1);
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  Editor.PrioritySelect.Combo.HandleNeeded;
  FForm.ActiveControl := Editor.PrioritySelect.Combo;
  Editor.PrioritySelect.Combo.DroppedDown := True;
  Assert.IsTrue(Editor.PrioritySelect.Combo.DroppedDown, 'the list did not open');
  PressKey(VK_ESCAPE);
  Assert.IsTrue(Editor.Visible);
  Editor.PrioritySelect.Combo.DroppedDown := False;
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Editor.Visible);
end;

procedure TMainFormTests.HeldEnter_DoesNotSubmitTheScreenItOpened;
var
  NewButton: TWinControl;
begin
  StartSignedIn(1);
  NewButton := FForm.HomeView.TaskList.Toolbar.NewButton;
  PressEnterOn(NewButton);
  Assert.IsTrue(Editor.Visible);
  Editor.DescriptionInput.Edit.HandleNeeded;
  Editor.DescriptionInput.Edit.Perform(WM_KEYDOWN, VK_RETURN, 0);
  Assert.AreEqual('', Editor.DescriptionInput.Error, 'the held key saved');
  Editor.DescriptionInput.Edit.Perform(WM_KEYUP, VK_RETURN, 0);
  PressKey(VK_RETURN);
  Assert.AreEqual(STextValidationDescriptionRequired, Editor.DescriptionInput.Error);
end;

procedure TMainFormTests.SessionThatEndsInTheEditor_LeavesNothingCovered;
begin
  StartSignedIn(1);
  Row(0).EditButton.Click;
  FWriteStatus := 401;
  Editor.SaveButton.Click;
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.IsFalse(Editor.Visible);
  AssertCovered(False);
end;

function TMainFormTests.Focused: string;
begin
  if FForm.ActiveControl = nil then
    Exit('nothing has the focus');
  Result := FForm.ActiveControl.Name;
end;

// What Windows does for a window on screen when the focus goes to a control.
procedure TMainFormTests.GiveWindowsFocus(Control: TWinControl);
begin
  Control.HandleNeeded;
  Winapi.Windows.SetFocus(Control.Handle);
  Assert.IsTrue(GetFocus = Control.Handle, 'no focus for ' + Control.Name);
end;

procedure TMainFormTests.ClickWithThePointer(Control: TWinControl);
begin
  Control.HandleNeeded;
  Control.Perform(WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(5, 5));
  Control.Perform(WM_LBUTTONUP, 0, MakeLParam(5, 5));
end;

// Tab goes to the button, Enter presses it.
procedure TMainFormTests.PressEnterWithTheKeysOn(Control: TWinControl);
begin
  GiveWindowsFocus(Control);
  Control.Perform(CM_DIALOGKEY, VK_RETURN, 0);
  TActivationKey.Release;
end;

procedure TMainFormTests.ToastClosedByThePointer_LeavesTheFocusWhereItWas;
var
  Search: TWinControl;
begin
  StartSignedIn(2);
  Search := FForm.HomeView.TaskList.Toolbar.SearchInput.Edit;
  GiveWindowsFocus(Search);
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  ClickWithThePointer(FForm.HomeView.Toast.CloseButton);
  Assert.IsFalse(FForm.HomeView.Toast.Visible);
  Assert.IsTrue(FForm.ActiveControl = Search, Focused);
end;

procedure TMainFormTests.ToastClosedByTheKeys_GivesTheFocusBack;
begin
  StartSignedIn(2);
  GiveWindowsFocus(Row(1).EditButton);
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  PressEnterWithTheKeysOn(FForm.HomeView.Toast.CloseButton);
  Assert.IsFalse(FForm.HomeView.Toast.Visible);
  Assert.IsTrue(FForm.ActiveControl = Row(1).EditButton, Focused);
end;

// Back from another window, Windows gives the button the focus from the form.
procedure TMainFormTests.ToastClosedAfterLeavingTheWindow_GivesTheFocusBack;
var
  Search: TWinControl;
begin
  StartSignedIn(2);
  Search := FForm.HomeView.TaskList.Toolbar.SearchInput.Edit;
  GiveWindowsFocus(Search);
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  GiveWindowsFocus(FForm.HomeView.Toast.CloseButton);
  FForm.HomeView.Toast.CloseButton.Perform(WM_SETFOCUS, FForm.Handle, 0);
  FForm.HomeView.Toast.CloseButton.Click;
  Assert.IsTrue(FForm.ActiveControl = Search, Focused);
end;

procedure TMainFormTests.ToastClosedOverTheEditor_KeepsTheFocusInIt;
begin
  StartSignedIn(1);
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  GiveWindowsFocus(Editor.DescriptionInput.Edit);
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  ClickWithThePointer(FForm.HomeView.Toast.CloseButton);
  Assert.IsTrue(FForm.ActiveControl = Editor.DescriptionInput.Edit, 'pointer');
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  PressEnterWithTheKeysOn(FForm.HomeView.Toast.CloseButton);
  Assert.IsTrue(FForm.ActiveControl = Editor.DescriptionInput.Edit, 'keys');
end;

// A click outside the controls of the editor can leave nothing focused.
procedure TMainFormTests.ToastClosedOverTheEditorWithNothingFocused_FocusesCancel;
begin
  StartSignedIn(1);
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  FForm.ActiveControl := nil;
  Winapi.Windows.SetFocus(0);
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  ClickWithThePointer(FForm.HomeView.Toast.CloseButton);
  Assert.IsTrue(FForm.ActiveControl = Editor.CancelButton);
end;

procedure TMainFormTests.NextUser_CannotUndoToTheLastSearch;
var
  Search: TUIInput;
begin
  StartSignedIn(1);
  Search := FForm.HomeView.TaskList.Toolbar.SearchInput;
  TypeInto(Search, 'secret plan');
  Search.Edit.SelectAll;
  Search.Edit.Perform(EM_REPLACESEL, WPARAM(True), LPARAM(PChar('')));
  Assert.AreNotEqual(0, Integer(Search.Edit.Perform(EM_CANUNDO, 0, 0)), 'nothing to undo');
  FForm.HomeView.SignOutButton.Click;
  SignIn;
  Assert.AreEqual(0, Integer(Search.Edit.Perform(EM_CANUNDO, 0, 0)));
end;

procedure TMainFormTests.NextUser_SeesNothingOfTheLastOne;
var
  Search: TUIInput;
begin
  StartSignedIn(3);
  Search := FForm.HomeView.TaskList.Toolbar.SearchInput;
  TypeInto(Search, 'secret plan');
  FForm.HomeView.Notifier.Error(STextErrorNetwork);
  FForm.HomeView.SignOutButton.Click;
  FListBody := ListOf(0);
  FUserName := 'bob';
  SignIn;
  Assert.AreEqual('bob', FForm.HomeView.UserNameText.Caption);
  Assert.IsTrue((Row(0) = nil) or not Row(0).Visible, 'a task of the last user');
  Assert.IsTrue((Row(1) = nil) or not Row(1).Visible);
  Assert.AreEqual('', Search.Text);
  Assert.AreEqual(0, Integer(Search.Edit.Perform(EM_CANUNDO, 0, 0)));
  Assert.IsFalse(FForm.HomeView.Toast.Visible);
end;

procedure TMainFormTests.Wheel_ScrollsTheEditorOfALowWindow;
var
  Down: WPARAM;
begin
  FTaskStatus := 1;
  StartSignedIn(1);
  FForm.ClientWidth := 900;
  FForm.ClientHeight := 440;
  Row(0).EditButton.Click;
  Assert.IsTrue(Editor.Scroll.VertScrollBar.Range > Editor.Scroll.ClientHeight,
    'nothing to scroll');
  Down := MakeWParam(0, Word(-WHEEL_DELTA));
  Editor.DescriptionInput.Edit.HandleNeeded;
  Editor.DescriptionInput.Edit.Perform(WM_MOUSEWHEEL, Down, 0);
  Assert.IsTrue(Editor.Scroll.VertScrollBar.Position > 0, 'the wheel does not scroll');
end;

initialization
  TDUnitX.RegisterTestFixture(TMainFormTests);

end.
