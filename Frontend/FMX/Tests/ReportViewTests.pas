/// <summary> The Report screen on the real main form: what is shown, where the focus is and what
/// the keys do. </summary>
unit ReportViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types,
  FMX.Controls, FMX.Forms, Services.Http, Services.PdfFile, Fakes, MainFormTests, UI.DateField,
  FMX.ListBox, Models.Period, Views.PeriodFilter;

type
  [TestFixture]
  TReportViewTests = class
  private
    FTransport: TFakeTransport;
    FFiles: TFakeReportFiles;
    FForm: TTestMainForm;
    FReportStatus: Integer;
    FReportBody: string;
    FZonesStatus: Integer;
    FZonesBody: string;
    procedure RefuseFields(const Errors: string);
    function Answer(const Request: THttpRequest): THttpResponse;
    procedure SignIn(Width: Integer);
    procedure Press(Control: TControl);
    procedure OpenReport;
    procedure TypeDay(Field: TUIDateField; Day: TDate);
    procedure TypeKeys(Field: TUIDateField; const Keys: string);
    procedure AssertEmptyWithoutError(Filter: TPeriodFilterView);
    procedure SendKey(Key: Word);
    procedure HoldEscape;
    function Focused: TObject;
    procedure AssertFocused(Control: TControl; const Message: string);
    procedure AssertInside(Control, Container: TControl; const Message: string);
    function Tabbed(Steps: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Button_Desktop_EndsTheSecondRowAfterTheCount;
    [Test]
    [TestCase('360', '360')]
    [TestCase('390', '390')]
    procedure Button_Phone_IsAnIconBesideFilters(Width: Integer);
    [Test]
    procedure Open_Desktop_CoversTheTaskScreen_AndFocusesTheSearch;
    [Test]
    procedure Open_Phone_FocusesBack;
    [Test]
    procedure Open_CopiesTheOptions_AndTheTextStillBeingTyped;
    [Test]
    procedure Open_FromTheBoard_StatusIsAll;
    [Test]
    procedure Back_ReturnsToTheSameList_WithTheFocusOnReport;
    [Test]
    procedure Generate_OpensThePdf_AndShowsTheToast;
    [Test]
    procedure Generate_WhileRunning_DisablesTheFieldsAndOffersCancel;
    [Test]
    procedure Generate_Refused_ShowsTheBannerInView;
    [Test]
    procedure EscapeAndAndroidBack_WhileGenerating_CancelAndStay;
    [Test]
    procedure Selects_OfferTheSharedOptions;
    [Test]
    procedure HeldEscape_WhileGenerating_CancelsAndStays;
    [Test]
    procedure HeldEscape_OnAnOpenList_ClosesOnlyTheList;
    [Test]
    procedure Escape_AfterTheWindowWasLeft_ActsAgain;
    [Test]
    [TestCase('escape', '27')]
    [TestCase('android back', '137')]
    procedure EscapeAndAndroidBack_Ready_ReturnToTheList(Key: Integer);
    [Test]
    procedure Enter_OnTheSearch_Generates;
    [Test]
    procedure SignOut_ClosesTheScreen;
    [Test]
    procedure ZonesFailed_LeaveTheRestOfTheScreen;
    [Test]
    [TestCase('360', '360')]
    [TestCase('1024', '1024')]
    [TestCase('desktop', '1366')]
    procedure Parts_FitInTheWidth(Width: Integer);
    [Test]
    procedure TabKey_WalksTheScreenInOrder;
    [Test]
    [TestCase('360', '360')]
    [TestCase('1366', '1366')]
    procedure Period_IsBetweenSortAndTimeZone(Width: Integer);
    [Test]
    procedure Period_OpensWithWhatTheListHas;
    [Test]
    procedure Period_EnterOnADate_Generates;
    [Test]
    procedure Period_WrongOrder_FocusesFromAndIsNotSent;
    [Test]
    procedure Period_ApiError_IsShownUnderTheDates;
    [Test]
    procedure Period_WhileGenerating_IsDisabled;
    [Test]
    procedure Period_SpaceOpensTheCalendar_AndEscapeClosesOnlyIt;
    [Test]
    procedure Period_TheDateToLookAt_GoesWithTheReport;
    [Test]
    procedure Period_EnterOnTheDateSelect_Generates;
    [Test]
    procedure Period_TheWaitEnding_ShowsAWrongOrder_AndMakesRoom;
    [Test]
    procedure Period_Clearing_TakesTheErrorAway;
    [Test]
    [TestCase('date field', 'dateField')]
    [TestCase('start date', 'dateFrom')]
    procedure Period_ApiError_OfTheOtherFields_IsShownAndFocused(const ApiField: string);
    [Test]
    procedure Period_Phone_GivesTheClearButtonTheRoomOfAFinger;
    [Test]
    procedure Period_AHalfTypedDate_IsEmptiedByGenerate_AndNotSent;
    [Test]
    procedure Period_AHalfTypedDateOfTheList_DoesNotReachTheReport;
    [Test]
    [TestCase('fresh', 'False')]
    [TestCase('after an earlier date', 'True')]
    procedure Period_AnImpossibleDateOfTheList_DoesNotReachTheReport(AfterAnEarlierDate: Boolean);
    [Test]
    [TestCase('impossible', '31022026,False')]
    [TestCase('impossible, after a date', '31022026,True')]
    [TestCase('half typed', '16,False')]
    procedure Period_ADateTheBoardCannotShow_IsDroppedOnTheSwitch(const Keys: string;
      AfterAnEarlierDate: Boolean);
    [Test]
    procedure Period_AndroidBack_WithTheCalendarOpen_ClosesOnlyIt;
    [Test]
    procedure Back_WhileGenerating_ReopensReady_OnTheSearch;
    [Test]
    procedure FieldError_OfASelect_ShowsTextBorderAndHeight;
    [Test]
    procedure Reopen_ForgetsTheBannerAndTheFieldErrors;
    [Test]
    procedure Enter_OnTheZoneSelect_Generates;
    [Test]
    procedure Keyboard_LiftsTheScreenAndTheToast;
    [Test]
    procedure Toast_OverTheReportOnAPhone_IsNotRaisedForTheBarOfTheList;
    [Test]
    procedure HeldEnter_OnBack_DoesNotOpenTheReportAgain;
    [Test]
    procedure Failure_WithTheFocusOnCancel_FocusesGenerate;
    [Test]
    procedure Zones_DeviceZoneNotListed_KeepsTheNoteOnEveryOpening;
  end;

implementation

uses
  UI.Button, UI.Input, UI.Select, UI.Theme, UI.Texts, UI.ActivationKey, UI.TaskLooks, Views.Report;

type
  TControlAccess = class(TControl);

const
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';
  ListAnswer = '{"data":[{"id":5,"description":"Buy milk","priority":1,"status":0,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}],' +
    '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}';
  ZonesAnswer = '{"data":[{"name":"America/Sao_Paulo","offset":"-03:00"},' +
    '{"name":"UTC","offset":"+00:00"}]}';
  PdfAnswer = '%PDF-1.7 sample';

procedure TReportViewTests.Setup;
begin
  TActivationKey.Release;
  FReportStatus := 200;
  FReportBody := PdfAnswer;
  FZonesStatus := 200;
  FZonesBody := ZonesAnswer;
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  FFiles := TFakeReportFiles.Create;
  TTestMainForm.Transport := FTransport;
  TTestMainForm.ReportFiles := FFiles;
  TTestMainForm.KeyboardOpen := False;
  TTestMainForm.Departures := 0;
  FForm := TTestMainForm.Create(nil);
end;

procedure TReportViewTests.TearDown;
begin
  TActivationKey.Release;
  if TTestMainForm.Runner <> nil then
    TTestMainForm.Runner.Discard;
  FForm.Focused := nil;
  FForm.Free;
  // The styles are let go by a queued call, which the tests do not pump.
  CheckSynchronize;
  TTestMainForm.Transport := nil;
  TTestMainForm.ReportFiles := nil;
end;

function TReportViewTests.Answer(const Request: THttpRequest): THttpResponse;
begin
  if Request.Url.EndsWith('/auth/login') then
    Exit(Respond(200, LoginAnswer));
  if Request.Url.EndsWith('/time-zones') then
    Exit(Respond(FZonesStatus, FZonesBody));
  if Request.Url.Contains('/tasks/report') then
    Exit(Respond(FReportStatus, FReportBody));
  if Request.Url.Contains('/auth/') then
    Exit(Respond(204));
  Result := Respond(200, ListAnswer);
end;

procedure TReportViewTests.SignIn(Width: Integer);
begin
  FForm.ClientWidth := Width;
  FForm.OnShow(FForm);
  FForm.LoginView.UserNameInput.Text := 'admin';
  FForm.LoginView.PasswordInput.Text := 'secret';
  Press(FForm.LoginView.SignInButton);
  StyleScrollBoxes(FForm);
end;

procedure TReportViewTests.Press(Control: TControl);
begin
  Control.SetFocus;
  TControlAccess(Control).Click;
end;

procedure TReportViewTests.OpenReport;
begin
  if FForm.HomeView.Board.Visible then
  begin
    if FForm.ClientWidth >= BreakpointDesktop then
      Press(FForm.HomeView.Board.Toolbar.ReportButton)
    else
      Press(FForm.HomeView.Board.Toolbar.ReportIconButton);
  end
  else if FForm.ClientWidth >= BreakpointDesktop then
    Press(FForm.HomeView.TaskList.Toolbar.ReportButton)
  else
    Press(FForm.HomeView.TaskList.Toolbar.ReportIconButton);
  StyleScrollBoxes(FForm);
end;

// What the date edit does when the user has filled the date in.
procedure TReportViewTests.TypeDay(Field: TUIDateField; Day: TDate);
begin
  Field.Calendar.Date := Day;
  Field.Calendar.IsEmpty := False;
end;

procedure TReportViewTests.TypeKeys(Field: TUIDateField; const Keys: string);
var
  Key: Word;
  KeyChar, Typed: WideChar;
begin
  // Entering again starts at the first part.
  FForm.Focused := nil;
  Field.Input.SetFocus;
  for Typed in Keys do
  begin
    Key := 0;
    KeyChar := Typed;
    FForm.KeyDown(Key, KeyChar, []);
  end;
end;

procedure TReportViewTests.AssertEmptyWithoutError(Filter: TPeriodFilterView);
begin
  Assert.AreEqual(Double(NoDate), Double(Filter.FromField.Day), 0.5, 'no day');
  Assert.IsFalse(Filter.FromField.ClearArea.Visible, 'nothing to clear');
  Assert.IsFalse(Filter.FromField.HasError, 'not red');
  Assert.IsFalse(Filter.ErrorRow.Visible, 'no error');
end;

// As the platform does: down to what has the focus, then up to the form.
procedure TReportViewTests.SendKey(Key: Word);
var
  Down, Up: Word;
  KeyChar: WideChar;
begin
  Down := Key;
  KeyChar := #0;
  if Key <> vkHardwareBack then
    FForm.KeyDown(Down, KeyChar, []);
  Up := Key;
  KeyChar := #0;
  FForm.KeyUp(Up, KeyChar, []);
end;

// The system repeats the key-down while the key is held, and sends one key-up.
procedure TReportViewTests.HoldEscape;
var
  Key: Word;
  KeyChar: WideChar;
  Repeats: Integer;
begin
  for Repeats := 1 to 3 do
  begin
    Key := vkEscape;
    KeyChar := #0;
    FForm.KeyDown(Key, KeyChar, []);
  end;
  Key := vkEscape;
  KeyChar := #0;
  FForm.KeyUp(Key, KeyChar, []);
end;

function TReportViewTests.Focused: TObject;
begin
  Result := nil;
  if FForm.Focused <> nil then
    Result := FForm.Focused.GetObject;
end;

procedure TReportViewTests.AssertFocused(Control: TControl; const Message: string);
var
  Name: string;
begin
  Name := 'nothing';
  if Focused <> nil then
    Name := TFmxObject(Focused).GetNamePath + ' ' + Focused.ClassName;
  Assert.IsTrue(Focused = Control, Message + ': the focus is on ' + Name);
end;

procedure TReportViewTests.AssertInside(Control, Container: TControl; const Message: string);
var
  Part, Whole: TRectF;
begin
  Part := Control.AbsoluteRect;
  Whole := Container.AbsoluteRect;
  Assert.IsTrue((Part.Left >= Whole.Left - 0.5) and (Part.Right <= Whole.Right + 0.5),
    Format('%s: %g..%g outside %g..%g', [Message, Part.Left, Part.Right, Whole.Left,
    Whole.Right]));
end;

procedure TReportViewTests.Button_Desktop_EndsTheSecondRowAfterTheCount;
begin
  SignIn(1024);
  with FForm.HomeView.TaskList.Toolbar do
  begin
    Assert.IsTrue(ReportButton.Visible);
    Assert.IsFalse(ReportIconButton.Visible);
    Assert.AreEqual(Single(136), Single(ReportButton.Width), 0.5);
    Assert.AreEqual(Single(NewButton.BoundsRect.Right), Single(ReportButton.BoundsRect.Right),
      0.5, 'right edge');
    Assert.IsTrue(ReportButton.Position.Y >= NewButton.BoundsRect.Bottom, 'under New task');
    Assert.AreEqual(Single(ReportButton.Position.X - Space4),
      Single(CountText.BoundsRect.Right), 0.5, 'count');
  end;
end;

procedure TReportViewTests.Button_Phone_IsAnIconBesideFilters(Width: Integer);
begin
  SignIn(Width);
  with FForm.HomeView.TaskList.Toolbar do
  begin
    Assert.IsFalse(ReportButton.Visible);
    Assert.IsTrue(ReportIconButton.Visible);
    Assert.AreEqual(STextListReport, ReportIconButton.Hint);
    Assert.AreEqual(Single(TouchTargetMin), Single(ReportIconButton.Width), 0.5);
    Assert.AreEqual(Single(FiltersButton.BoundsRect.Right + Space3),
      Single(ReportIconButton.Position.X), 0.5);
    Assert.IsTrue(CountText.Position.X >= ReportIconButton.BoundsRect.Right, 'covered');
    AssertInside(CountText, FForm.HomeView, 'count');
  end;
end;

procedure TReportViewTests.Open_Desktop_CoversTheTaskScreen_AndFocusesTheSearch;
begin
  SignIn(1366);
  OpenReport;
  Assert.IsTrue(FForm.HomeView.ReportScreen.Visible);
  Assert.IsFalse(FForm.HomeView.TaskList.Enabled);
  Assert.IsFalse(FForm.HomeView.AppBar.Enabled);
  AssertFocused(FForm.HomeView.ReportScreen.SearchInput.Edit, 'opening');
  Assert.AreEqual('America/Sao_Paulo (UTC-03:00)',
    FForm.HomeView.ReportScreen.ZoneSelect.ValueText.Text);
  Assert.IsTrue(FForm.HomeView.ReportScreen.ZoneSelect.Enabled);
end;

procedure TReportViewTests.Open_Phone_FocusesBack;
begin
  SignIn(390);
  OpenReport;
  AssertFocused(FForm.HomeView.ReportScreen.BackButton, 'opening');
end;

procedure TReportViewTests.Open_CopiesTheOptions_AndTheTextStillBeingTyped;
var
  Report: TReportView;
begin
  SignIn(1366);
  with FForm.HomeView.TaskList.Toolbar do
  begin
    PrioritySelect.ItemIndex := 3;
    SortSelect.ItemIndex := 1;
    StatusSelect.ItemIndex := 2;
    SearchInput.Text := 'mil';
  end;
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Assert.AreEqual('mil', Report.SearchInput.Text);
  Assert.AreEqual(2, Report.StatusSelect.ItemIndex);
  Assert.AreEqual(3, Report.PrioritySelect.ItemIndex);
  Assert.AreEqual(1, Report.SortSelect.ItemIndex);
  Press(Report.GenerateButton);
  Assert.IsTrue(FTransport.Last.Url.Contains(
    '/tasks/report?sortBy=created&sortDirection=asc&search=mil&status=1&priority=2'),
    FTransport.Last.Url);
  Report.StatusSelect.ItemIndex := 0;
  Press(Report.BackButton);
  Assert.AreEqual(2, FForm.HomeView.TaskList.Toolbar.StatusSelect.ItemIndex,
    'the list is not touched');
end;

procedure TReportViewTests.Open_FromTheBoard_StatusIsAll;
begin
  SignIn(1366);
  FForm.HomeView.TaskList.Toolbar.StatusSelect.ItemIndex := 2;
  Press(FForm.HomeView.BoardSegment);
  StyleScrollBoxes(FForm);
  OpenReport;
  Assert.AreEqual(0, FForm.HomeView.ReportScreen.StatusSelect.ItemIndex);
  Press(FForm.HomeView.ReportScreen.BackButton);
  Assert.IsTrue(FForm.HomeView.Board.Visible);
  AssertFocused(FForm.HomeView.Board.Toolbar.ReportButton, 'back to the board');
end;

procedure TReportViewTests.Back_ReturnsToTheSameList_WithTheFocusOnReport;
var
  Requests: Integer;
begin
  SignIn(390);
  OpenReport;
  Requests := FTransport.Count('pageSize=20');
  Press(FForm.HomeView.ReportScreen.BackButton);
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible);
  Assert.IsTrue(FForm.HomeView.TaskList.Enabled);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.ReportIconButton, 'returning');
  Assert.AreEqual(Requests, FTransport.Count('pageSize=20'), 'reloaded');
end;

procedure TReportViewTests.Generate_OpensThePdf_AndShowsTheToast;
begin
  SignIn(390);
  OpenReport;
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
  Assert.IsTrue(FForm.HomeView.Toast.Visible);
  Assert.AreEqual(STextToastReport, FForm.HomeView.Toast.MessageText.Text);
  Assert.IsTrue(FForm.HomeView.ReportScreen.Visible, 'the screen stays');
  AssertFocused(FForm.HomeView.ReportScreen.GenerateButton, 'success');
end;

procedure TReportViewTests.Generate_WhileRunning_DisablesTheFieldsAndOffersCancel;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  Press(Report.GenerateButton);
  Assert.AreEqual(STextReportGenerating, Report.GenerateButton.Text);
  Assert.IsFalse(Report.SearchInput.Enabled or Report.StatusSelect.Enabled or
    Report.PrioritySelect.Enabled or Report.SortSelect.Enabled or Report.ZoneSelect.Enabled);
  Assert.IsTrue(Report.CancelButton.Visible and Report.Spinner.Visible);
  AssertFocused(Report.GenerateButton, 'generating');
  Press(Report.CancelButton);
  Assert.AreEqual(STextReportGenerate, Report.GenerateButton.Text);
  Assert.IsTrue(Report.SearchInput.Enabled and Report.ZoneSelect.Enabled);
  Assert.IsFalse(Report.CancelButton.Visible);
  AssertFocused(Report.GenerateButton, 'cancelled');
  TTestMainForm.Runner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
end;

procedure TReportViewTests.Generate_Refused_ShowsTheBannerInView;
var
  Report: TReportView;
begin
  SignIn(360);
  FForm.ClientHeight := 500;
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  FReportStatus := 422;
  FReportBody := '{"success":false,"message":"The report is limited to 1000 tasks. Use the ' +
    'search or the filters to narrow it down, and try again.","errors":[]}';
  Press(Report.GenerateButton);
  Assert.IsTrue(Report.Banner.Visible);
  Assert.IsTrue(Report.Banner.MessageText.Text.StartsWith('The report is limited'));
  Assert.IsTrue(Report.Banner.AbsoluteRect.Bottom <= Report.Scroll.AbsoluteRect.Bottom + 0.5,
    'out of view');
  Report.PrioritySelect.ItemIndex := 1;
  Assert.IsFalse(Report.Banner.Visible);
end;

procedure TReportViewTests.EscapeAndAndroidBack_WhileGenerating_CancelAndStay;
var
  Report: TReportView;
begin
  SignIn(390);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  Press(Report.GenerateButton);
  SendKey(vkEscape);
  Assert.IsTrue(Report.Visible);
  Assert.IsFalse(Report.CancelButton.Visible);
  Press(Report.GenerateButton);
  SendKey(vkHardwareBack);
  Assert.IsTrue(Report.Visible);
  Assert.IsFalse(Report.CancelButton.Visible);
  Assert.AreEqual(0, TTestMainForm.Departures);
end;

procedure TReportViewTests.Selects_OfferTheSharedOptions;

  procedure AssertOptions(Select: TUISelect; const Captions: TArray<string>);
  begin
    Assert.AreEqual(string.Join('|', Captions),
      string.Join('|', Select.Combo.Items.ToStringArray));
  end;

begin
  SignIn(1366);
  OpenReport;
  AssertOptions(FForm.HomeView.ReportScreen.StatusSelect, StatusFilterCaptions);
  AssertOptions(FForm.HomeView.ReportScreen.PrioritySelect, PriorityFilterCaptions);
  AssertOptions(FForm.HomeView.ReportScreen.SortSelect, SortCaptions);
end;

procedure TReportViewTests.HeldEscape_WhileGenerating_CancelsAndStays;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  Press(Report.GenerateButton);
  HoldEscape;
  Assert.IsTrue(Report.Visible, 'the repeat left the screen');
  Assert.IsFalse(Report.CancelButton.Visible);
  SendKey(vkEscape);
  Assert.IsFalse(Report.Visible, 'the next press was not heard');
end;

procedure TReportViewTests.HeldEscape_OnAnOpenList_ClosesOnlyTheList;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Report.StatusSelect.Combo.SetFocus;
  Report.StatusSelect.Combo.DropDown;
  Assert.IsTrue(Report.StatusSelect.Combo.DroppedDown, 'the list did not open');
  HoldEscape;
  Assert.IsFalse(Report.StatusSelect.Combo.DroppedDown);
  Assert.IsTrue(Report.Visible, 'the repeat left the screen');
  SendKey(vkEscape);
  Assert.IsFalse(Report.Visible);
end;

// The key-up of a key held while the window is left goes to another window.
procedure TReportViewTests.Escape_AfterTheWindowWasLeft_ActsAgain;
var
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn(1366);
  OpenReport;
  TTestMainForm.Runner.Deferred := True;
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Key := vkEscape;
  KeyChar := #0;
  FForm.KeyDown(Key, KeyChar, []);
  FForm.OnDeactivate(FForm);
  SendKey(vkEscape);
  SendKey(vkEscape);
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible);
end;

procedure TReportViewTests.EscapeAndAndroidBack_Ready_ReturnToTheList(Key: Integer);
begin
  SignIn(390);
  OpenReport;
  SendKey(Key);
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible);
  Assert.AreEqual(0, TTestMainForm.Departures);
end;

procedure TReportViewTests.Enter_OnTheSearch_Generates;
var
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn(1366);
  OpenReport;
  Key := vkReturn;
  KeyChar := #13;
  FForm.KeyDown(Key, KeyChar, []);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.SignOut_ClosesTheScreen;
begin
  SignIn(1366);
  OpenReport;
  TTestMainForm.Runner.Deferred := True;
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  TControlAccess(FForm.HomeView.SignOutButton).Click;
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible);
  Assert.IsTrue(FForm.LoginView.Visible);
  TTestMainForm.Runner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Saved));
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
end;

procedure TReportViewTests.ZonesFailed_LeaveTheRestOfTheScreen;
var
  Report: TReportView;
begin
  FZonesStatus := 500;
  SignIn(390);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Assert.IsTrue(Report.ZoneSelect.Enabled and Report.GenerateButton.Visible);
  Assert.IsFalse(Report.Banner.Visible);
  Assert.AreEqual<Integer>(2, Report.ZoneSelect.Combo.Items.Count);
  FZonesStatus := 200;
  Press(Report.BackButton);
  OpenReport;
  Assert.AreEqual('America/Sao_Paulo (UTC-03:00)', Report.ZoneSelect.ValueText.Text);
end;

procedure TReportViewTests.Parts_FitInTheWidth(Width: Integer);
var
  Report: TReportView;
  Part: TControl;
begin
  SignIn(Width);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  Press(Report.GenerateButton);
  for Part in [TControl(Report.BackButton), Report.TitleText, Report.HintText,
    Report.SearchInput, Report.StatusSelect, Report.PrioritySelect, Report.SortSelect,
    Report.ZoneSelect, Report.Spinner, Report.CancelButton, Report.GenerateButton] do
    AssertInside(Part, Report, Part.Name);
  Assert.IsTrue(Report.Spinner.Position.X >= 0);
  Assert.IsTrue(Report.CancelButton.BoundsRect.Right < Report.GenerateButton.Position.X);
  if Width >= BreakpointDesktop then
    Assert.IsTrue(Report.Card.Width <= WidthDialog, 'the card is wider than its limit')
  else
    Assert.AreEqual(Single(Width), Single(Report.Card.Width), 0.5, 'the card of the phone');
end;

function TReportViewTests.Tabbed(Steps: Integer): string;
var
  Step: Integer;
  Key: Word;
  KeyChar: WideChar;
  Part: TControl;
begin
  Result := '';
  for Step := 1 to Steps do
  begin
    Key := vkTab;
    KeyChar := #0;
    FForm.KeyDown(Key, KeyChar, []);
    Part := TControl(Focused);
    while (Part <> nil) and not ((Part is TUIButton) or (Part is TUIInput) or
      (Part is TUISelect) or (Part is TUIDateField)) do
      Part := Part.ParentControl;
    Assert.IsTrue(Part <> nil, 'the focus left the parts');
    Result := Result + Part.Name + ' ';
  end;
end;

procedure TReportViewTests.TabKey_WalksTheScreenInOrder;
begin
  SignIn(1366);
  OpenReport;
  FForm.HomeView.ReportScreen.BackButton.SetFocus;
  Assert.AreEqual('SearchInput StatusSelect PrioritySelect SortSelect KindSelect FromField ' +
    'ToField ZoneSelect GenerateButton BackButton ', Tabbed(10));
end;

procedure TReportViewTests.Period_IsBetweenSortAndTimeZone(Width: Integer);
var
  Report: TReportView;
  Period: TPeriodFilterView;
begin
  SignIn(Width);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Period := Report.PeriodFilter;
  Assert.IsTrue(Period.Position.Y >= Report.SortSelect.BoundsRect.Bottom, 'after Sort by');
  Assert.IsTrue(Report.ZoneSelect.Position.Y >= Period.BoundsRect.Bottom, 'before the zone');
  Assert.AreEqual(Single(Report.SortSelect.Width), Single(Period.KindSelect.Width), 0.5);
  Assert.AreEqual(Single((Period.Width - Space4) / 2), Single(Period.FromField.Width), 0.5);
  Assert.AreEqual(Single(Period.FromField.Width), Single(Period.ToField.Width), 0.5);
  AssertInside(Period.ToField, Report, 'to');
end;

procedure TReportViewTests.Period_OpensWithWhatTheListHas;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  TypeDay(FForm.HomeView.TaskList.Toolbar.PeriodFilter.FromField, EncodeDate(2026, 12, 1));
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  Assert.AreEqual(EncodeDate(2026, 12, 1), Period.FromField.Day, 0.5);
end;

procedure TReportViewTests.Period_EnterOnADate_Generates;
begin
  SignIn(1366);
  OpenReport;
  TypeDay(FForm.HomeView.ReportScreen.PeriodFilter.FromField, EncodeDate(2026, 12, 1));
  FForm.HomeView.ReportScreen.PeriodFilter.FromField.Input.SetFocus;
  SendKey(vkReturn);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Period_WrongOrder_FocusesFromAndIsNotSent;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  TypeDay(Period.FromField, EncodeDate(2026, 12, 31));
  TypeDay(Period.ToField, EncodeDate(2026, 12, 1));
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.AreEqual(STextValidationPeriodOrder, Period.ErrorText.Text);
  AssertFocused(Period.FromField.Input, 'the first wrong date');
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
end;

procedure TReportViewTests.Period_ApiError_IsShownUnderTheDates;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  RefuseFields('{"field":"dateTo","message":"Bad end."}');
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.AreEqual('Bad end.', Period.ErrorText.Text);
  Assert.IsTrue(Period.ToField.HasError);
  Assert.IsFalse(Period.FromField.HasError);
  AssertFocused(Period.ToField.Input, 'the refused date');
  Assert.IsTrue(FForm.HomeView.ReportScreen.ZoneSelect.Position.Y >=
    Period.BoundsRect.Bottom, 'covered');
end;

procedure TReportViewTests.Period_SpaceOpensTheCalendar_AndEscapeClosesOnlyIt;
var
  Field: TUIDateField;
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn(1366);
  OpenReport;
  Field := FForm.HomeView.ReportScreen.PeriodFilter.FromField;
  Field.Input.SetFocus;
  Key := 0;
  KeyChar := ' ';
  FForm.KeyDown(Key, KeyChar, []);
  Assert.IsTrue(Field.Calendar.IsPickerOpened, 'Space');
  SendKey(vkEscape);
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'Escape');
  Assert.IsTrue(FForm.HomeView.ReportScreen.Visible, 'the screen stays');
  SendKey(vkEscape);
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible, 'the next one leaves');
end;

procedure TReportViewTests.Period_AndroidBack_WithTheCalendarOpen_ClosesOnlyIt;
var
  Field: TUIDateField;
begin
  SignIn(390);
  OpenReport;
  Field := FForm.HomeView.ReportScreen.PeriodFilter.FromField;
  Field.Calendar.OpenPicker;
  Assert.IsTrue(Field.Calendar.IsPickerOpened);
  SendKey(vkHardwareBack);
  Assert.IsFalse(Field.Calendar.IsPickerOpened);
  Assert.IsTrue(FForm.HomeView.ReportScreen.Visible);
end;

procedure TReportViewTests.Period_WhileGenerating_IsDisabled;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  TTestMainForm.Runner.Deferred := True;
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.IsFalse(Period.KindSelect.Enabled);
  Assert.IsFalse(Period.FromField.Enabled);
  Assert.IsFalse(Period.ToField.Enabled);
end;

procedure TReportViewTests.Period_TheDateToLookAt_GoesWithTheReport;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  Period.KindSelect.Combo.ItemIndex := Ord(dfFinished);
  TypeDay(Period.FromField, EncodeDate(2026, 12, 1));
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.IsTrue(FTransport.Last.Url.Contains('dateField=finished'), FTransport.Last.Url);
end;

procedure TReportViewTests.Period_EnterOnTheDateSelect_Generates;
var
  Key: Word;
  KeyChar: WideChar;
  Combo: TComboBox;
begin
  SignIn(1366);
  OpenReport;
  Combo := FForm.HomeView.ReportScreen.PeriodFilter.KindSelect.Combo;
  Combo.SetFocus;
  Key := vkReturn;
  KeyChar := #0;
  Combo.OnKeyDown(Combo, Key, KeyChar, []);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Period_TheWaitEnding_ShowsAWrongOrder_AndMakesRoom;
var
  Report: TReportView;
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Period := Report.PeriodFilter;
  TypeDay(Period.FromField, EncodeDate(2026, 12, 31));
  TypeDay(Period.ToField, EncodeDate(2026, 12, 1));
  Assert.AreEqual('', Period.ErrorText.Text, 'still waiting');
  Period.SettleTimer.OnTimer(Period.SettleTimer);
  Assert.AreEqual(STextValidationPeriodOrder, Period.ErrorText.Text);
  Assert.IsTrue(Report.ZoneSelect.Position.Y >= Period.BoundsRect.Bottom, 'covered');
end;

procedure TReportViewTests.Period_Clearing_TakesTheErrorAway;
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  TypeDay(Period.FromField, EncodeDate(2026, 12, 31));
  TypeDay(Period.ToField, EncodeDate(2026, 12, 1));
  Period.SettleTimer.OnTimer(Period.SettleTimer);
  Press(Period.ToField.ClearArea);
  Assert.AreEqual('', Period.ErrorText.Text);
  Assert.IsFalse(Period.FromField.HasError);
end;

procedure TReportViewTests.Period_ApiError_OfTheOtherFields_IsShownAndFocused(
  const ApiField: string);
var
  Period: TPeriodFilterView;
begin
  SignIn(1366);
  OpenReport;
  Period := FForm.HomeView.ReportScreen.PeriodFilter;
  RefuseFields('{"field":"' + ApiField + '","message":"Bad value."}');
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  if ApiField = 'dateField' then
  begin
    Assert.AreEqual('Bad value.', Period.KindSelect.Error);
    AssertFocused(Period.KindSelect.Combo, 'the refused select');
  end
  else
  begin
    Assert.AreEqual('Bad value.', Period.ErrorText.Text);
    Assert.IsTrue(Period.FromField.HasError);
    AssertFocused(Period.FromField.Input, 'the refused date');
  end;
end;

procedure TReportViewTests.Period_Phone_GivesTheClearButtonTheRoomOfAFinger;
var
  Field: TUIDateField;
begin
  SignIn(390);
  OpenReport;
  Field := FForm.HomeView.ReportScreen.PeriodFilter.FromField;
  Field.UsesTyping := False;
  TypeDay(Field, EncodeDate(2026, 12, 1));
  Assert.AreEqual(Single(TouchTargetMin), Single(Field.ClearArea.Width), 0.5);
  Assert.IsFalse(Field.CalendarIcon.Visible);
end;

procedure TReportViewTests.Period_AHalfTypedDate_IsEmptiedByGenerate_AndNotSent;
var
  Field: TUIDateField;
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn(1366);
  OpenReport;
  Field := FForm.HomeView.ReportScreen.PeriodFilter.FromField;
  Field.Input.SetFocus;
  Key := 0;
  KeyChar := '1';
  FForm.KeyDown(Key, KeyChar, []);
  Assert.IsTrue(Field.ClearArea.Visible, 'typed');
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.IsFalse(Field.ClearArea.Visible, 'emptied');
  Assert.IsFalse(Field.TextBox.Text.Contains('1'), Field.TextBox.Text);
  Assert.IsFalse(FTransport.Last.Url.Contains('dateFrom'), FTransport.Last.Url);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Period_AHalfTypedDateOfTheList_DoesNotReachTheReport;
var
  Field: TUIDateField;
  Key: Word;
  KeyChar: WideChar;
begin
  SignIn(1366);
  Field := FForm.HomeView.TaskList.Toolbar.PeriodFilter.FromField;
  Field.Input.SetFocus;
  Key := 0;
  KeyChar := '1';
  FForm.KeyDown(Key, KeyChar, []);
  OpenReport;
  Field := FForm.HomeView.ReportScreen.PeriodFilter.FromField;
  Assert.IsFalse(Field.ClearArea.Visible);
  Assert.IsFalse(Field.TextBox.Text.Contains('1'), Field.TextBox.Text);
end;

procedure TReportViewTests.Period_AnImpossibleDateOfTheList_DoesNotReachTheReport(
  AfterAnEarlierDate: Boolean);
var
  List: TUIDateField;
begin
  SignIn(1366);
  List := FForm.HomeView.TaskList.Toolbar.PeriodFilter.FromField;
  if AfterAnEarlierDate then
  begin
    TypeDay(List, EncodeDate(2026, 12, 10));
    OpenReport;
    SendKey(vkEscape);
  end;
  TypeKeys(List, '31022026');
  OpenReport;
  AssertEmptyWithoutError(FForm.HomeView.ReportScreen.PeriodFilter);
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened), 'not blocked');
  Assert.IsFalse(FTransport.Last.Url.Contains('dateFrom'), FTransport.Last.Url);
end;

procedure TReportViewTests.Period_ADateTheBoardCannotShow_IsDroppedOnTheSwitch(
  const Keys: string; AfterAnEarlierDate: Boolean);
var
  List: TUIDateField;
  Board: TPeriodFilterView;
begin
  SignIn(1366);
  List := FForm.HomeView.TaskList.Toolbar.PeriodFilter.FromField;
  Board := FForm.HomeView.Board.Toolbar.PeriodFilter;
  if AfterAnEarlierDate then
  begin
    TypeDay(List, EncodeDate(2026, 12, 10));
    Press(FForm.HomeView.BoardSegment);
    Press(FForm.HomeView.ListSegment);
  end;
  TypeKeys(List, Keys);
  Press(FForm.HomeView.BoardSegment);
  StyleScrollBoxes(FForm);
  AssertEmptyWithoutError(Board);
  TypeKeys(Board.ToField, '31122026');
  Board.SettleTimer.OnTimer(Board.SettleTimer);
  Assert.IsTrue(FTransport.Last.Url.Contains('dateTo=2026-12-31'), FTransport.Last.Url);
  Assert.IsFalse(FTransport.Last.Url.Contains('dateFrom'), FTransport.Last.Url);
end;

procedure TReportViewTests.RefuseFields(const Errors: string);
begin
  FReportStatus := 400;
  FReportBody := '{"success":false,"message":"Validation failed.","errors":[' + Errors + ']}';
end;

// The fields were disabled when the screen was left.
procedure TReportViewTests.Back_WhileGenerating_ReopensReady_OnTheSearch;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  Press(Report.GenerateButton);
  Press(Report.BackButton);
  OpenReport;
  Assert.IsTrue(Report.SearchInput.Enabled);
  Assert.IsFalse(Report.CancelButton.Visible);
  AssertFocused(Report.SearchInput.Edit, 'reopened');
end;

procedure TReportViewTests.FieldError_OfASelect_ShowsTextBorderAndHeight;
const
  Message = 'Status must be one of the listed values, and this text is long enough to wrap.';
var
  Report: TReportView;
  Plain: Single;
begin
  SignIn(360);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  Plain := Report.StatusSelect.Height;
  RefuseFields('{"field":"status","message":"' + Message + '"}');
  Press(Report.GenerateButton);
  Assert.AreEqual(Message, Report.StatusSelect.ErrorText.Text);
  Assert.IsTrue(Report.StatusSelect.ErrorRow.Visible);
  Assert.IsTrue(Report.StatusSelect.Box.Stroke.Color = ColorDanger, 'border colour');
  Assert.AreEqual(Single(FocusWidth), Single(Report.StatusSelect.Box.Stroke.Thickness), 0.01);
  Assert.IsTrue(Report.StatusSelect.ErrorRow.Height > 2 * LineHeightCaption - 1, 'wrapped');
  Assert.IsTrue(Report.StatusSelect.Height >= Plain + Report.StatusSelect.ErrorRow.Height,
    'no room for the error');
  Assert.IsTrue(Report.SortSelect.Position.Y >= Report.StatusSelect.BoundsRect.Bottom,
    'covered');
end;

procedure TReportViewTests.Reopen_ForgetsTheBannerAndTheFieldErrors;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  RefuseFields('{"field":"status","message":"Bad status."}');
  Press(Report.GenerateButton);
  Press(Report.BackButton);
  OpenReport;
  Assert.AreEqual('', Report.StatusSelect.Error);
  Assert.IsFalse(Report.StatusSelect.ErrorRow.Visible);
  FReportStatus := 500;
  Press(Report.GenerateButton);
  Assert.IsTrue(Report.Banner.Visible);
  Press(Report.BackButton);
  OpenReport;
  Assert.IsFalse(Report.Banner.Visible);
end;

procedure TReportViewTests.Enter_OnTheZoneSelect_Generates;
begin
  SignIn(1366);
  OpenReport;
  FForm.HomeView.ReportScreen.ZoneSelect.Combo.SetFocus;
  SendKey(vkReturn);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Keyboard_LiftsTheScreenAndTheToast;
const
  KeyboardHeight = 300;
begin
  SignIn(390);
  OpenReport;
  FForm.OnVirtualKeyboardShown(FForm, True, Rect(0, 0, 0, KeyboardHeight));
  Assert.AreEqual(Single(KeyboardHeight),
    Single(FForm.HomeView.ReportScreen.Scroll.Margins.Bottom), 0.5);
  Assert.AreEqual(Single(KeyboardHeight), Single(FForm.HomeView.Toast.BottomInset), 0.5);
  FForm.OnVirtualKeyboardHidden(FForm, False, Rect(0, 0, 0, 0));
  Assert.AreEqual(Single(0),
    Single(FForm.HomeView.ReportScreen.Scroll.Margins.Bottom), 0.5);
end;

procedure TReportViewTests.Toast_OverTheReportOnAPhone_IsNotRaisedForTheBarOfTheList;
begin
  SignIn(390);
  Assert.AreEqual(Single(HeightBottomBar), Single(FForm.HomeView.Toast.BottomInset), 0.5);
  OpenReport;
  Press(FForm.HomeView.ReportScreen.GenerateButton);
  Assert.AreEqual(Single(0), Single(FForm.HomeView.Toast.BottomInset), 0.5);
  Press(FForm.HomeView.ReportScreen.BackButton);
  Assert.AreEqual(Single(HeightBottomBar), Single(FForm.HomeView.Toast.BottomInset), 0.5);
end;

// The focus goes back to Report while the key is still down.
procedure TReportViewTests.HeldEnter_OnBack_DoesNotOpenTheReportAgain;
var
  Key: Word;
  KeyChar: WideChar;
  Repeats: Integer;
begin
  SignIn(1366);
  OpenReport;
  FForm.HomeView.ReportScreen.BackButton.SetFocus;
  for Repeats := 1 to 3 do
  begin
    Key := vkReturn;
    KeyChar := #13;
    FForm.KeyDown(Key, KeyChar, []);
  end;
  Assert.IsFalse(FForm.HomeView.ReportScreen.Visible);
  AssertFocused(FForm.HomeView.TaskList.Toolbar.ReportButton, 'returned');
end;

procedure TReportViewTests.Failure_WithTheFocusOnCancel_FocusesGenerate;
var
  Report: TReportView;
begin
  SignIn(1366);
  OpenReport;
  Report := FForm.HomeView.ReportScreen;
  TTestMainForm.Runner.Deferred := True;
  FReportStatus := 500;
  Press(Report.GenerateButton);
  Report.CancelButton.SetFocus;
  TTestMainForm.Runner.Flush;
  AssertFocused(Report.GenerateButton, 'failed');
end;

// Filling the select reports a choice that is not one, which would take the note away.
procedure TReportViewTests.Zones_DeviceZoneNotListed_KeepsTheNoteOnEveryOpening;
var
  Report: TReportView;
  Opening: Integer;
begin
  FZonesBody := '{"data":[{"name":"Europe/Paris","offset":"+01:00"},' +
    '{"name":"UTC","offset":"+00:00"}]}';
  SignIn(1366);
  Report := FForm.HomeView.ReportScreen;
  for Opening := 1 to 2 do
  begin
    OpenReport;
    Assert.IsTrue(Report.ZoneNoteText.Visible, 'note, opening ' + Opening.ToString);
    Assert.AreEqual('UTC (UTC+00:00)', Report.ZoneSelect.ValueText.Text);
    Press(Report.GenerateButton);
    Assert.IsTrue(FTransport.Last.Url.EndsWith('timeZone=UTC'), FTransport.Last.Url);
    Press(Report.BackButton);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TReportViewTests);

end.
