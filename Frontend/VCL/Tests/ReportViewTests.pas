/// <summary> The Report screen on the real main form: what is shown, where the focus is, what the
/// keys do and what fits. </summary>
unit ReportViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, Winapi.Windows,
  Winapi.Messages, Vcl.Controls, Vcl.Forms, Vcl.Graphics, Services.Http, Views.Report, Views.TaskToolbar,
  UI.Select, Fakes, MainFormTests;

type
  [TestFixture]
  TReportViewTests = class
  private
    FTransport: TFakeTransport;
    FRunner: TFakeRunner;
    FFiles: TFakeReportFiles;
    FForm: TTestMainForm;
    FReportStatus: Integer;
    FReportBody: string;
    FZonesStatus: Integer;
    FZonesBody: string;
    FIsUnreachable: Boolean;
    FRequests: Integer;
    FReportRequests: Integer;
    function Answer(const Request: THttpRequest): THttpResponse;
    function Report: TReportView;
    procedure SignIn(Width: Integer = 1366; Height: Integer = 768);
    procedure OpenReport;
    procedure PressKey(Key: Word);
    procedure PressEnterOn(Button: TWinControl);
    procedure HoldEnterOn(Control: TWinControl);
    procedure TypeInto(Control: TWinControl; const Text: string);
    procedure Choose(Select: TUISelect; Index: Integer);
    function TabStops: string;
    procedure AssertFocused(Control: TWinControl; const Message: string);
    procedure AssertPartsFit;
    procedure HoldEscape;
    procedure DropList(Select: TUISelect);
    function BorderColor(Select: TUISelect): TColor;
    procedure AssertInView(Part: TControl; const Message: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    [TestCase('design', '1366')]
    [TestCase('minimum', '900')]
    procedure Button_EndsTheSecondRow_UnderNewTask(Width: Integer);
    [Test]
    procedure Open_CoversTheTaskScreen_AndFocusesTheSearch;
    [Test]
    procedure Open_CopiesTheOptions_AndTheTextStillBeingTyped;
    [Test]
    procedure Open_FromTheBoard_StatusIsAll_AndBackReturnsToTheBoard;
    [Test]
    procedure Back_ReturnsToTheSameList_WithTheFocusOnReport;
    [Test]
    procedure Back_WhileGenerating_ReopensReady_OnTheSearch;
    [Test]
    procedure ToastClosedOverTheReport_KeepsTheFocusInIt;
    [Test]
    procedure Generate_OpensThePdf_AndShowsTheToast;
    [Test]
    procedure Generate_WhileRunning_DisablesTheFieldsAndOffersCancel;
    [Test]
    procedure Generate_Refused_ShowsTheBannerInView;
    [Test]
    procedure Generate_RefusedAtLength_ShowsWhereTheBannerStarts;
    [Test]
    procedure Generate_Unreachable_ShowsTheNetworkError;
    [Test]
    procedure Generate_FieldErrors_StandUnderTheirFields;
    [Test]
    procedure Escape_WhileGenerating_CancelsAndStays_ThenLeaves;
    [Test]
    procedure Escape_OnAnOpenList_ClosesOnlyTheList;
    [Test]
    procedure Enter_OnTheSearch_Generates;
    [Test]
    procedure Enter_OnAClosedSelect_Generates_WithoutOpeningIt;
    [Test]
    procedure HeldEnter_OnGenerate_CountsOnce;
    [Test]
    procedure HeldEnter_OnBack_DoesNotOpenTheReportAgain;
    [Test]
    procedure HeldEnter_OnReport_DoesNotGenerate;
    [Test]
    procedure Zones_AreFoundByTyping_InAListOfUsableHeight;
    [Test]
    procedure ZonesFailed_LeaveTheRestOfTheScreen;
    [Test]
    procedure SignOut_ClosesTheScreen;
    [Test]
    procedure LowWindow_KeepsEveryPartInTheWidth_AndScrollsToTheFocus;
    [Test]
    [TestCase('125%', '120')]
    [TestCase('150%', '144')]
    procedure Scaled_KeepsEveryPartInTheWidth(PPI: Integer);
    [Test]
    procedure TabKey_StaysOnTheReportScreen;
    [Test]
    procedure HeldEscape_WhileGenerating_CancelsAndStays;
    [Test]
    procedure HeldEscape_OnAnOpenList_ClosesOnlyTheList;
    [Test]
    procedure HeldEscape_InTheEditorList_KeepsWhatWasTyped;
    [Test]
    procedure Escape_AfterTheWindowWasLeft_ActsAgain;
    [Test]
    procedure OptionsChangedOnTheReport_ReachTheRequest;
    [Test]
    procedure Reopened_ShowsNoBannerErrorOrNoteOfTheLastTime;
    [Test]
    procedure ZoneSelect_IsDisabledUntilTheListArrives;
    [Test]
    procedure UnlistedDeviceZone_IsToldUnderTheSelect;
    [Test]
    procedure SelectInError_ShowsTextIconAndRedBorder_UnlessDisabled;
    [Test]
    procedure FieldError_IsScrolledIntoViewWithItsText;
    [Test]
    procedure FieldErrorBelowTheWindow_IsShownWholeWithItsText;
    [Test]
    procedure ChoosingAZone_TakesTheNoteAway;
    [Test]
    procedure Parts_AreWhereTheDesignPutsThem_AlsoAfterAScaleChange;
    [Test]
    procedure ReportButtonAndSearch_AreSetUp;
    [Test]
    procedure BothScreens_OfferTheSharedOptions;
  end;

implementation

uses
  System.StrUtils, System.IOUtils, System.Generics.Collections, Vcl.StdCtrls, UI.Button,
  Services.Background, Models.ApiFailure, Models.TaskQuery, Views.TaskEditor,
  UI.ActivationKey, UI.Texts, UI.Theme, UI.TaskLooks, UI.Drawing;

const
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';
  TaskAnswer = '{"id":%d,"description":"Task %0:d","priority":1,"status":0,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":null}';
  PageAnswer = '{"data":[%s],"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":%d}';
  ZonesAnswer = '{"data":[{"name":"America/Sao_Paulo","offset":"-03:00"},' +
    '{"name":"Europe/Lisbon","offset":"+00:00"},{"name":"UTC","offset":"+00:00"}]}';
  PdfAnswer = '%PDF-1.7 sample';
  LimitAnswer = '{"success":false,"message":"The report is limited to 1000 tasks. Use the ' +
    'search or the filters to narrow it down, and try again.","errors":[]}';
  FieldAnswer = '{"success":false,"message":"Invalid request.","errors":[' +
    '{"field":"status","message":"Invalid status."},' +
    '{"field":"timeZone","message":"Unknown time zone."}]}';
  ZoneFieldAnswer = '{"success":false,"message":"Invalid request.","errors":[' +
    '{"field":"timeZone","message":"Unknown time zone."}]}';
  TaskCount = 20;
  MinimumWidth = 900;
  MinimumHeight = 440;

function ListAnswer: string;
var
  Index: Integer;
  Items: TArray<string>;
begin
  SetLength(Items, TaskCount);
  for Index := 0 to TaskCount - 1 do
    Items[Index] := Format(TaskAnswer, [Index + 1]);
  Result := Format(PageAnswer, [string.Join(',', Items), TaskCount]);
end;

// As many zones as the API lists, sorted by name.
function ManyZones: string;
var
  Index: Integer;
  Items: TArray<string>;
begin
  SetLength(Items, 480);
  for Index := 0 to 477 do
    Items[Index] := Format('{"name":"Area/Zone%.3d","offset":"+01:00"}', [Index]);
  Items[478] := '{"name":"Europe/Lisbon","offset":"+00:00"}';
  Items[479] := '{"name":"UTC","offset":"+00:00"}';
  Result := Format('{"data":[%s]}', [string.Join(',', Items)]);
end;

procedure TReportViewTests.Setup;
begin
  TActivationKey.Release;
  FReportStatus := 200;
  FReportBody := PdfAnswer;
  FZonesStatus := 200;
  FZonesBody := ZonesAnswer;
  FIsUnreachable := False;
  FRequests := 0;
  FReportRequests := 0;
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  FRunner := TFakeRunner.Create;
  FFiles := TFakeReportFiles.Create;
  TTestMainForm.Transport := FTransport;
  TTestMainForm.Runner := FRunner;
  TTestMainForm.ReportFiles := FFiles;
  TTestMainForm.SettingsFile := TPath.Combine(TPath.GetTempPath,
    TPath.GetGUIDFileName + '.ini');
  TFile.WriteAllText(TTestMainForm.SettingsFile, '[View]'#13#10'Mode=list'#13#10);
  TTestMainForm.DeviceZone := TFakeDeviceZone.Create;
  FForm := TTestMainForm.Create(nil);
end;

procedure TReportViewTests.TearDown;
begin
  TActivationKey.Release;
  FRunner.Discard;
  FreeAndNil(FForm);
  TTestMainForm.Transport := nil;
  TTestMainForm.Runner := nil;
  TTestMainForm.ReportFiles := nil;
  TTestMainForm.DeviceZone := nil;
  TFile.Delete(TTestMainForm.SettingsFile);
end;

function TReportViewTests.Answer(const Request: THttpRequest): THttpResponse;
begin
  Inc(FRequests);
  if Request.Url.EndsWith('/auth/login') then
    Exit(Respond(200, LoginAnswer));
  if Request.Url.EndsWith('/time-zones') then
    Exit(Respond(FZonesStatus, FZonesBody));
  if Request.Url.Contains('/tasks/report') then
  begin
    Inc(FReportRequests);
    if FIsUnreachable then
      raise EApiFailure.Create(TApiFailure.Network);
    Exit(Respond(FReportStatus, FReportBody));
  end;
  if Request.Url.Contains('/auth/') then
    Exit(Respond(204));
  Result := Respond(200, ListAnswer);
end;

function TReportViewTests.Report: TReportView;
begin
  Result := FForm.HomeView.ReportScreen;
end;

// The window is not shown: OnShow is what a shown one would raise.
procedure TReportViewTests.SignIn(Width, Height: Integer);
begin
  FForm.ClientWidth := Width;
  FForm.ClientHeight := Height;
  FForm.OnShow(FForm);
  TypeInto(FForm.LoginView.UserNameInput.Edit, 'admin');
  TypeInto(FForm.LoginView.PasswordInput.Edit, 'secret');
  FForm.LoginView.SignInButton.Click;
end;

procedure TReportViewTests.OpenReport;
var
  Button: TButton;
begin
  if FForm.HomeView.Board.Visible then
    Button := TButton(FForm.HomeView.Board.Toolbar.ReportButton)
  else
    Button := TButton(FForm.HomeView.TaskList.Toolbar.ReportButton);
  FForm.ActiveControl := Button;
  Button.Click;
end;

// As Windows sends it: to what has the focus.
procedure TReportViewTests.PressKey(Key: Word);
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

procedure TReportViewTests.PressEnterOn(Button: TWinControl);
begin
  FForm.ActiveControl := Button;
  Button.Perform(CM_DIALOGKEY, VK_RETURN, 0);
  TActivationKey.Release;
end;

// Enter goes down and stays down: a repeat goes to whatever has the focus by then.
procedure TReportViewTests.HoldEnterOn(Control: TWinControl);
var
  Repeats: Integer;
  Target: TWinControl;
begin
  FForm.ActiveControl := Control;
  for Repeats := 1 to 4 do
  begin
    Target := FForm.ActiveControl;
    Target.HandleNeeded;
    if Target is TCustomButton then
      Target.Perform(CM_DIALOGKEY, VK_RETURN, 0)
    else
      Target.Perform(WM_KEYDOWN, VK_RETURN, 0);
  end;
end;

procedure TReportViewTests.TypeInto(Control: TWinControl; const Text: string);
var
  Character: Char;
begin
  Control.HandleNeeded;
  for Character in Text do
    Control.Perform(WM_CHAR, Ord(Character), 0);
end;

// As a pick from the list: the combo box tells of it when it closes.
procedure TReportViewTests.Choose(Select: TUISelect; Index: Integer);
begin
  Select.ItemIndex := Index;
  Select.Combo.OnCloseUp(Select.Combo);
end;

// The names of the controls in the order of the Tab key, with the frame of the shared parts.
function TReportViewTests.TabStops: string;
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
      if not (Control.TabStop and Control.CanFocus) then
        Continue;
      if (Control.Name = 'Edit') or (Control.Name = 'Combo') then
        Result := Result + Control.Parent.Name + ' '
      else
        Result := Result + Control.Name + ' ';
    end;
  finally
    List.Free;
  end;
end;

procedure TReportViewTests.AssertFocused(Control: TWinControl; const Message: string);
var
  Name: string;
begin
  Name := 'nothing';
  if FForm.ActiveControl <> nil then
    Name := FForm.ActiveControl.Name + ' ' + FForm.ActiveControl.ClassName;
  Assert.IsTrue(FForm.ActiveControl = Control, Message + ': the focus is on ' + Name);
end;

// No part is cut at a side or covers another.
procedure TReportViewTests.AssertPartsFit;
var
  First, Second: Integer;
  One, Other: TControl;
  Shared: TRect;
  Card: TWinControl;
begin
  Card := Report.Card;
  Assert.IsTrue((Card.Left >= 0) and (Card.BoundsRect.Right <= Report.Scroll.ClientWidth),
    'the card is cut');
  Assert.IsTrue(Report.BoundsRect = FForm.HomeView.ClientRect, 'does not cover the screen');
  for First := 0 to Card.ControlCount - 1 do
  begin
    One := Card.Controls[First];
    if not One.Visible then
      Continue;
    Assert.IsTrue((One.Left >= 0) and (One.BoundsRect.Right <= Card.Width) and
      (One.BoundsRect.Bottom <= Card.Height), One.Name + ' is cut');
    for Second := First + 1 to Card.ControlCount - 1 do
    begin
      Other := Card.Controls[Second];
      if Other.Visible and IntersectRect(Shared, One.BoundsRect, Other.BoundsRect) then
        Assert.Fail(Format('%s overlaps %s', [One.Name, Other.Name]));
    end;
  end;
end;

procedure TReportViewTests.Button_EndsTheSecondRow_UnderNewTask(Width: Integer);
var
  Toolbar: TTaskToolbarView;
begin
  SignIn(Width);
  Toolbar := FForm.HomeView.TaskList.Toolbar;
  Assert.AreEqual(STextListReport, string(Toolbar.ReportButton.Caption));
  Assert.AreEqual(136, Toolbar.ReportButton.Width);
  Assert.AreEqual(Toolbar.NewButton.BoundsRect.Right, Toolbar.ReportButton.BoundsRect.Right);
  Assert.IsTrue(Toolbar.ReportButton.Top >= Toolbar.NewButton.BoundsRect.Bottom,
    'under New task');
  Assert.AreEqual(Toolbar.ReportButton.Left - Space4, Toolbar.CountText.BoundsRect.Right);
  Assert.IsTrue(Toolbar.CountText.Left >= Toolbar.ClearButton.BoundsRect.Right,
    'count over Clear');
  Assert.IsTrue(Toolbar.ReportButton.BoundsRect.Right <= Toolbar.ClientWidth, 'cut');
end;

procedure TReportViewTests.Open_CoversTheTaskScreen_AndFocusesTheSearch;
begin
  SignIn;
  OpenReport;
  Assert.IsTrue(Report.Visible);
  Assert.IsTrue(Report.BoundsRect = FForm.HomeView.ClientRect);
  Assert.IsTrue(FForm.HomeView.TaskList.Visible, 'the task screen stays');
  Assert.IsFalse(FForm.HomeView.TaskList.Enabled);
  Assert.IsFalse(FForm.HomeView.AppBar.Enabled);
  AssertFocused(Report.SearchInput.Edit, 'opening');
  Assert.AreEqual(STextReportTitle, Report.TitleText.Caption);
  Assert.AreEqual(STextActionBack, Report.BackButton.Caption, 'accessible name');
  Assert.AreEqual(STextReportTimeZone, Report.ZoneSelect.CaptionText.Caption);
  Assert.AreEqual('America/Sao_Paulo (UTC-03:00)', Report.ZoneSelect.Combo.Text);
  Assert.IsTrue(Report.ZoneSelect.Combo.Enabled);
end;

procedure TReportViewTests.Open_CopiesTheOptions_AndTheTextStillBeingTyped;
var
  Toolbar: TTaskToolbarView;
begin
  SignIn;
  Toolbar := FForm.HomeView.TaskList.Toolbar;
  Choose(Toolbar.PrioritySelect, 3);
  Choose(Toolbar.SortSelect, 1);
  Choose(Toolbar.StatusSelect, 2);
  TypeInto(Toolbar.SearchInput.Edit, 'mil');
  OpenReport;
  Assert.AreEqual('mil', Report.SearchInput.Text);
  Assert.AreEqual(2, Report.StatusSelect.ItemIndex);
  Assert.AreEqual(3, Report.PrioritySelect.ItemIndex);
  Assert.AreEqual(1, Report.SortSelect.ItemIndex);
  Report.GenerateButton.Click;
  Assert.IsTrue(FTransport.Last.Url.Contains(
    '/tasks/report?sortBy=created&sortDirection=asc&search=mil&status=1&priority=2'),
    FTransport.Last.Url);
  Assert.IsTrue(FTransport.Last.Url.Contains('timeZone=America%2FSao_Paulo'),
    FTransport.Last.Url);
  Choose(Report.StatusSelect, 0);
  Report.BackButton.Click;
  Assert.AreEqual(2, FForm.HomeView.TaskList.Toolbar.StatusSelect.ItemIndex,
    'the list is not touched');
end;

procedure TReportViewTests.Open_FromTheBoard_StatusIsAll_AndBackReturnsToTheBoard;
begin
  SignIn;
  Choose(FForm.HomeView.TaskList.Toolbar.StatusSelect, 2);
  FForm.HomeView.BoardSegment.Click;
  OpenReport;
  Assert.AreEqual(0, Report.StatusSelect.ItemIndex);
  Assert.IsFalse(FForm.HomeView.Board.Enabled);
  Report.BackButton.Click;
  Assert.IsTrue(FForm.HomeView.Board.Visible);
  AssertFocused(FForm.HomeView.Board.Toolbar.ReportButton, 'back to the board');
end;

procedure TReportViewTests.Back_ReturnsToTheSameList_WithTheFocusOnReport;
var
  Requests, Position: Integer;
begin
  SignIn(MinimumWidth, MinimumHeight);
  FForm.HomeView.TaskList.Scroll.VertScrollBar.Position := 120;
  Position := FForm.HomeView.TaskList.Scroll.VertScrollBar.Position;
  FForm.HomeView.TaskList.Toolbar.ReportButton.Click;
  Requests := FRequests;
  Report.BackButton.Click;
  Assert.IsFalse(Report.Visible);
  Assert.IsTrue(FForm.HomeView.TaskList.Enabled);
  Assert.IsTrue(FForm.HomeView.AppBar.Enabled);
  Assert.AreEqual(Requests, FRequests, 'reloaded');
  AssertFocused(FForm.HomeView.TaskList.Toolbar.ReportButton, 'returning');
  Assert.IsTrue(Position > 0, 'nothing was scrolled');
end;

procedure TReportViewTests.Back_WhileGenerating_ReopensReady_OnTheSearch;
begin
  SignIn;
  OpenReport;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  Report.BackButton.Click;
  OpenReport;
  AssertFocused(Report.SearchInput.Edit, 'reopened');
  Assert.IsFalse(Report.CancelButton.Visible);
  Assert.AreEqual(STextReportGenerate, Report.GenerateButton.Caption);
end;

procedure TReportViewTests.ToastClosedOverTheReport_KeepsTheFocusInIt;
begin
  SignIn;
  OpenReport;
  Report.GenerateButton.Click;
  // As when the close button had the focus and nothing had it before.
  FForm.ActiveControl := nil;
  FForm.HomeView.Toast.OnFocusLost(FForm.HomeView.Toast);
  AssertFocused(Report.GenerateButton, 'toast closed');
end;

procedure TReportViewTests.Generate_OpensThePdf_AndShowsTheToast;
begin
  SignIn;
  OpenReport;
  Report.GenerateButton.Click;
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
  Assert.IsTrue(FForm.HomeView.Toast.Visible);
  Assert.AreEqual(STextToastReport, FForm.HomeView.Toast.MessageText.Caption);
  Assert.IsTrue(Report.Visible, 'the screen stays');
  AssertFocused(Report.GenerateButton, 'success');
end;

procedure TReportViewTests.Generate_WhileRunning_DisablesTheFieldsAndOffersCancel;
var
  Left: Integer;
begin
  SignIn;
  OpenReport;
  Left := Report.GenerateButton.Left;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  Assert.AreEqual(STextReportGenerating, Report.GenerateButton.Caption);
  Assert.IsFalse(Report.SearchInput.Edit.Enabled or Report.StatusSelect.Combo.Enabled or
    Report.PrioritySelect.Combo.Enabled or Report.SortSelect.Combo.Enabled or
    Report.ZoneSelect.Combo.Enabled);
  Assert.IsTrue(Report.CancelButton.Visible and Report.Spinner.Visible);
  Assert.IsFalse(Report.GenerateButton.Available);
  Assert.AreEqual(Left, Report.GenerateButton.Left, 'moved');
  AssertPartsFit;
  AssertFocused(Report.GenerateButton, 'generating');
  PressEnterOn(Report.CancelButton);
  Assert.AreEqual(STextReportGenerate, Report.GenerateButton.Caption);
  Assert.IsTrue(Report.SearchInput.Edit.Enabled and Report.ZoneSelect.Combo.Enabled);
  Assert.IsFalse(Report.CancelButton.Visible or Report.Spinner.Visible);
  AssertFocused(Report.GenerateButton, 'cancelled');
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
  Assert.IsFalse(Report.Banner.Visible);
end;

procedure TReportViewTests.Generate_Refused_ShowsTheBannerInView;
begin
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  FReportStatus := 422;
  FReportBody := LimitAnswer;
  Report.GenerateButton.Click;
  Assert.IsTrue(Report.Banner.Visible);
  Assert.IsTrue(string(Report.Banner.MessageText.Caption).StartsWith('The report is limited'));
  Assert.IsTrue((Report.Card.Top + Report.Banner.Top >= 0) and
    (Report.Card.Top + Report.Banner.BoundsRect.Bottom <= Report.Scroll.ClientHeight),
    'the banner is out of view');
  Assert.IsTrue(Report.Card.Top + Report.GenerateButton.BoundsRect.Bottom <=
    Report.Scroll.ClientHeight, 'Generate PDF is out of view');
  AssertFocused(Report.GenerateButton, 'error');
  AssertPartsFit;
  Choose(Report.PrioritySelect, 1);
  Assert.IsFalse(Report.Banner.Visible);
end;

// A message of many lines does not share the window with Generate PDF: it is read from its start.
procedure TReportViewTests.Generate_RefusedAtLength_ShowsWhereTheBannerStarts;
var
  Top: Integer;
begin
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  FReportStatus := 422;
  FReportBody := Format('{"success":false,"message":"%s"}',
    [DupeString('One reason.\n', 24)]);
  Report.GenerateButton.Click;
  Assert.IsTrue(Report.Banner.Height > Report.Scroll.ClientHeight div 2, 'the message is short');
  Top := Report.Card.Top + Report.Banner.Top;
  Assert.IsTrue((Top >= 0) and (Top < Report.Scroll.ClientHeight),
    Format('the banner starts at %d', [Top]));
end;

procedure TReportViewTests.Generate_Unreachable_ShowsTheNetworkError;
begin
  SignIn;
  OpenReport;
  FIsUnreachable := True;
  Report.GenerateButton.Click;
  Assert.AreEqual(STextErrorNetwork, Report.Banner.MessageText.Caption);
  FIsUnreachable := False;
  Report.GenerateButton.Click;
  Assert.IsFalse(Report.Banner.Visible);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Generate_FieldErrors_StandUnderTheirFields;
var
  Height: Integer;
begin
  SignIn;
  OpenReport;
  Height := Report.StatusSelect.Height;
  FReportStatus := 400;
  FReportBody := FieldAnswer;
  Report.GenerateButton.Click;
  Assert.AreEqual('Invalid status.', Report.StatusSelect.Error);
  Assert.AreEqual('Unknown time zone.', Report.ZoneSelect.Error);
  Assert.IsTrue(Report.StatusSelect.Height > Height, 'no room for the error');
  AssertFocused(Report.StatusSelect.Combo, 'the first field in error');
  AssertPartsFit;
  Choose(Report.StatusSelect, 1);
  Assert.AreEqual('', Report.ZoneSelect.Error);
  Assert.AreEqual(Height, Report.StatusSelect.Height);
end;

procedure TReportViewTests.Escape_WhileGenerating_CancelsAndStays_ThenLeaves;
begin
  SignIn;
  OpenReport;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  PressKey(VK_ESCAPE);
  Assert.IsTrue(Report.Visible);
  Assert.IsFalse(Report.CancelButton.Visible);
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Report.Visible);
  Assert.IsTrue(FForm.HomeView.TaskList.Enabled);
end;

procedure TReportViewTests.Escape_OnAnOpenList_ClosesOnlyTheList;
begin
  SignIn;
  OpenReport;
  FForm.ActiveControl := Report.ZoneSelect.Combo;
  Report.ZoneSelect.Combo.DroppedDown := True;
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Report.ZoneSelect.Combo.DroppedDown, 'the list stayed open');
  Assert.IsTrue(Report.Visible);
end;

procedure TReportViewTests.Enter_OnTheSearch_Generates;
begin
  SignIn;
  OpenReport;
  PressKey(VK_RETURN);
  Assert.AreEqual<Integer>(1, Length(FFiles.Opened));
end;

procedure TReportViewTests.Enter_OnAClosedSelect_Generates_WithoutOpeningIt;
begin
  SignIn;
  OpenReport;
  FForm.ActiveControl := Report.SortSelect.Combo;
  PressKey(VK_RETURN);
  Assert.IsFalse(Report.SortSelect.Combo.DroppedDown);
  Assert.AreEqual(1, FReportRequests);
end;

procedure TReportViewTests.HeldEnter_OnGenerate_CountsOnce;
begin
  SignIn;
  OpenReport;
  HoldEnterOn(Report.GenerateButton);
  Assert.AreEqual(1, FReportRequests);
end;

procedure TReportViewTests.HeldEnter_OnBack_DoesNotOpenTheReportAgain;
begin
  SignIn;
  OpenReport;
  HoldEnterOn(Report.BackButton);
  Assert.IsFalse(Report.Visible, 'opened again');
  AssertFocused(FForm.HomeView.TaskList.Toolbar.ReportButton, 'returned');
end;

procedure TReportViewTests.HeldEnter_OnReport_DoesNotGenerate;
begin
  SignIn;
  HoldEnterOn(FForm.HomeView.TaskList.Toolbar.ReportButton);
  Assert.IsTrue(Report.Visible);
  Assert.AreEqual(0, FReportRequests);
end;

procedure TReportViewTests.Zones_AreFoundByTyping_InAListOfUsableHeight;
begin
  FZonesBody := ManyZones;
  SignIn;
  OpenReport;
  Assert.AreEqual(480, Report.ZoneSelect.Combo.Items.Count);
  Assert.IsTrue(Report.ZoneSelect.Combo.DropDownCount >= 12, 'a short list');
  FForm.ActiveControl := Report.ZoneSelect.Combo;
  TypeInto(Report.ZoneSelect.Combo, 'europe/l');
  Assert.AreEqual('Europe/Lisbon (UTC+00:00)', Report.ZoneSelect.Combo.Text);
  Report.GenerateButton.Click;
  Assert.IsTrue(FTransport.Last.Url.Contains('timeZone=Europe%2FLisbon'), FTransport.Last.Url);
end;

procedure TReportViewTests.ZonesFailed_LeaveTheRestOfTheScreen;
begin
  FZonesStatus := 500;
  SignIn;
  OpenReport;
  Assert.IsTrue(Report.ZoneSelect.Combo.Enabled);
  Assert.IsFalse(Report.Banner.Visible);
  Assert.AreEqual(2, Report.ZoneSelect.Combo.Items.Count);
  FZonesStatus := 200;
  Report.BackButton.Click;
  OpenReport;
  Assert.AreEqual('America/Sao_Paulo (UTC-03:00)', Report.ZoneSelect.Combo.Text);
end;

procedure TReportViewTests.SignOut_ClosesTheScreen;
begin
  SignIn;
  OpenReport;
  TypeInto(Report.SearchInput.Edit, 'secret plan');
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  FForm.HomeView.SignOutButton.Click;
  Assert.IsFalse(Report.Visible);
  Assert.IsTrue(FForm.LoginView.Visible);
  Assert.AreEqual('', Report.SearchInput.Text);
  AssertFocused(FForm.LoginView.UserNameInput.Edit, 'signed out');
  FRunner.Flush;
  Assert.AreEqual<Integer>(0, Length(FFiles.Opened));
end;

procedure TReportViewTests.LowWindow_KeepsEveryPartInTheWidth_AndScrollsToTheFocus;
begin
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  AssertPartsFit;
  Assert.IsTrue(Report.Card.Width <= WidthDialog);
  Assert.IsTrue(Report.Scroll.VertScrollBar.Range > Report.Scroll.ClientHeight,
    'nothing to scroll');
  // What the focus does in a form on screen, this one not being shown.
  FForm.SetFocusedControl(Report.GenerateButton);
  Assert.IsTrue(Report.Scroll.VertScrollBar.Position > 0, 'not scrolled to the focus');
  Report.BackButton.Click;
  OpenReport;
  Assert.AreEqual(0, Report.Scroll.VertScrollBar.Position, 'opened scrolled');
end;

procedure TReportViewTests.Scaled_KeepsEveryPartInTheWidth(PPI: Integer);
var
  Toolbar: TTaskToolbarView;
begin
  SignIn;
  FForm.ScaleForPPI(PPI);
  FForm.ClientWidth := MulDiv(MinimumWidth, PPI, 96);
  FForm.ClientHeight := MulDiv(MinimumHeight, PPI, 96);
  Toolbar := FForm.HomeView.TaskList.Toolbar;
  Assert.AreEqual(MulDiv(136, PPI, 96), Toolbar.ReportButton.Width);
  Assert.IsTrue(Toolbar.ReportButton.BoundsRect.Right <= Toolbar.ClientWidth,
    'the button is cut');
  Assert.IsTrue(Toolbar.CountText.BoundsRect.Right < Toolbar.ReportButton.Left, 'count');
  OpenReport;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  AssertPartsFit;
  Assert.AreEqual(MulDiv(HeightAppBar, PPI, 96), Report.AppBar.Height);
end;

procedure TReportViewTests.TabKey_StaysOnTheReportScreen;
begin
  SignIn;
  OpenReport;
  Assert.AreEqual('BackButton SearchInput StatusSelect PrioritySelect SortSelect DateSelect ' +
    'FromPicker ToPicker ZoneSelect GenerateButton ', TabStops);
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  Assert.AreEqual('BackButton CancelButton GenerateButton ', TabStops);
end;

// The key goes down and stays down: each repeat goes to whatever has the focus by then.
procedure TReportViewTests.HoldEscape;
var
  Repeats: Integer;
  Target: TWinControl;
begin
  for Repeats := 1 to 4 do
  begin
    Target := FForm.ActiveControl;
    if Target = nil then
      Target := FForm;
    Target.HandleNeeded;
    Target.Perform(WM_KEYDOWN, VK_ESCAPE, 0);
  end;
  Target.Perform(WM_KEYUP, VK_ESCAPE, 0);
end;

procedure TReportViewTests.DropList(Select: TUISelect);
begin
  Select.Combo.HandleNeeded;
  FForm.ActiveControl := Select.Combo;
  Select.Combo.DroppedDown := True;
  Assert.IsTrue(Select.Combo.DroppedDown, 'the list did not open');
end;

// The pixel in the middle of the top edge of the closed field.
function TReportViewTests.BorderColor(Select: TUISelect): TColor;
var
  Picture: Vcl.Graphics.TBitmap;
begin
  Picture := Vcl.Graphics.TBitmap.Create;
  try
    Picture.SetSize(Select.Combo.Width, Select.Combo.Height);
    Picture.Canvas.Lock;
    Select.Combo.PaintTo(Picture.Canvas.Handle, 0, 0);
    Result := Picture.Canvas.Pixels[Picture.Width div 2, 0];
  finally
    Picture.Canvas.Unlock;
    Picture.Free;
  end;
end;

// Where a part of the card stands in the visible area of the scroll box.
procedure TReportViewTests.AssertInView(Part: TControl; const Message: string);
var
  Top: Integer;
begin
  Top := Report.Card.Top + Part.Top;
  Assert.IsTrue((Top >= 0) and (Top + Part.Height <= Report.Scroll.ClientHeight),
    Format('%s is out of view: %d..%d of %d', [Message, Top, Top + Part.Height,
    Report.Scroll.ClientHeight]));
end;

procedure TReportViewTests.HeldEscape_WhileGenerating_CancelsAndStays;
begin
  SignIn;
  OpenReport;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  HoldEscape;
  Assert.IsTrue(Report.Visible, 'the repeat left the screen');
  Assert.IsFalse(Report.CancelButton.Visible);
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Report.Visible, 'a new press');
end;

procedure TReportViewTests.HeldEscape_OnAnOpenList_ClosesOnlyTheList;
begin
  SignIn;
  OpenReport;
  DropList(Report.ZoneSelect);
  HoldEscape;
  Assert.IsFalse(Report.ZoneSelect.Combo.DroppedDown, 'the list stayed open');
  Assert.IsTrue(Report.Visible);
end;

procedure TReportViewTests.HeldEscape_InTheEditorList_KeepsWhatWasTyped;
var
  Editor: TTaskEditorView;
begin
  SignIn;
  FForm.HomeView.TaskList.Toolbar.NewButton.Click;
  Editor := FForm.HomeView.Editor;
  TypeInto(Editor.DescriptionInput.Edit, 'Half written');
  DropList(Editor.PrioritySelect);
  HoldEscape;
  Assert.IsFalse(Editor.PrioritySelect.Combo.DroppedDown, 'the list stayed open');
  Assert.IsTrue(Editor.Visible, 'the editor closed');
  Assert.AreEqual('Half written', Editor.DescriptionInput.Text);
end;

// The release of a key held while the window is left goes to another window.
procedure TReportViewTests.Escape_AfterTheWindowWasLeft_ActsAgain;
begin
  SignIn;
  OpenReport;
  FRunner.Deferred := True;
  Report.GenerateButton.Click;
  FForm.ActiveControl.Perform(WM_KEYDOWN, VK_ESCAPE, 0);
  FForm.ApplicationEvents.OnDeactivate(FForm);
  PressKey(VK_ESCAPE);
  Assert.IsFalse(Report.Visible);
end;

procedure TReportViewTests.OptionsChangedOnTheReport_ReachTheRequest;
begin
  SignIn;
  OpenReport;
  TypeInto(Report.SearchInput.Edit, 'milk');
  Choose(Report.StatusSelect, 3);
  Choose(Report.PrioritySelect, 2);
  Choose(Report.SortSelect, 1);
  Report.GenerateButton.Click;
  Assert.IsTrue(FTransport.Last.Url.Contains(
    '/tasks/report?sortBy=created&sortDirection=asc&search=milk&status=2&priority=1'),
    FTransport.Last.Url);
end;

procedure TReportViewTests.Reopened_ShowsNoBannerErrorOrNoteOfTheLastTime;
var
  Zone: TFakeDeviceZone;
begin
  Zone := TFakeDeviceZone(TTestMainForm.DeviceZone as TObject);
  Zone.Zone := 'Mars/Base';
  SignIn;
  OpenReport;
  Assert.IsTrue(Report.ZoneNoteText.Visible);
  FReportStatus := 400;
  FReportBody := FieldAnswer;
  Report.GenerateButton.Click;
  Report.BackButton.Click;
  Zone.Zone := 'America/Sao_Paulo';
  OpenReport;
  Assert.AreEqual('', Report.StatusSelect.Error);
  Assert.AreEqual('', Report.ZoneSelect.Error);
  Assert.IsFalse(Report.ZoneNoteText.Visible);
  FReportStatus := 422;
  FReportBody := LimitAnswer;
  Report.GenerateButton.Click;
  Assert.IsTrue(Report.Banner.Visible);
  Report.BackButton.Click;
  OpenReport;
  Assert.IsFalse(Report.Banner.Visible);
end;

procedure TReportViewTests.ZoneSelect_IsDisabledUntilTheListArrives;
begin
  SignIn;
  FRunner.Deferred := True;
  OpenReport;
  Assert.IsFalse(Report.ZoneSelect.Combo.Enabled, 'while the list is asked');
  Assert.AreEqual('America/Sao_Paulo', Report.ZoneSelect.Combo.Text);
  Assert.IsTrue(Report.SortSelect.Combo.Enabled);
  FRunner.Flush;
  Assert.IsTrue(Report.ZoneSelect.Combo.Enabled, 'once it came');
end;

procedure TReportViewTests.UnlistedDeviceZone_IsToldUnderTheSelect;
begin
  TFakeDeviceZone(TTestMainForm.DeviceZone as TObject).Zone := 'Mars/Base';
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  Assert.IsTrue(Report.ZoneNoteText.Visible);
  Assert.AreEqual(STextReportZoneNotFound, string(Report.ZoneNoteText.Caption));
  Assert.IsTrue(Report.ZoneNoteText.Height >= LineHeightCaption);
  Assert.IsTrue(Report.ZoneNoteText.Top >= Report.ZoneSelect.BoundsRect.Bottom);
  Assert.IsTrue(Report.ZoneNoteText.BoundsRect.Bottom < Report.GenerateButton.Top);
  AssertPartsFit;
end;

procedure TReportViewTests.SelectInError_ShowsTextIconAndRedBorder_UnlessDisabled;
var
  Select: TUISelect;
begin
  SignIn;
  OpenReport;
  Select := Report.PrioritySelect;
  Assert.IsFalse(Select.ErrorText.Visible or Select.ErrorIcon.Visible);
  Select.Error := 'Invalid priority.';
  Select.Arrange(Select.Width);
  Assert.IsTrue(Select.ErrorText.Visible and Select.ErrorIcon.Visible);
  Assert.AreEqual('Invalid priority.', string(Select.ErrorText.Caption));
  Assert.IsTrue(Select.ErrorText.Top >= Select.Combo.BoundsRect.Bottom, 'under the field');
  Assert.IsTrue(Select.ErrorText.BoundsRect.Bottom <= Select.Height, 'no room');
  Assert.IsTrue(Select.ErrorIcon.BoundsRect.Right <= Select.ErrorText.Left);
  Assert.AreEqual(Integer(ToColor(ColorDanger)), Integer(BorderColor(Select)), 'border');
  Select.Enabled := False;
  Assert.AreEqual(Integer(ToColor(ColorBorder)), Integer(BorderColor(Select)), 'disabled');
end;

procedure TReportViewTests.FieldError_IsScrolledIntoViewWithItsText;
begin
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  // The user is at the end of the card, at the button.
  Report.Scroll.ScrollInView(Report.GenerateButton);
  FReportStatus := 400;
  FReportBody := FieldAnswer;
  Report.GenerateButton.Click;
  AssertInView(Report.StatusSelect, 'the field with its error');
end;

procedure TReportViewTests.FieldErrorBelowTheWindow_IsShownWholeWithItsText;
begin
  SignIn(MinimumWidth, MinimumHeight);
  OpenReport;
  FReportStatus := 400;
  FReportBody := ZoneFieldAnswer;
  Report.GenerateButton.Click;
  AssertInView(Report.ZoneSelect, 'the field with its error');
end;

procedure TReportViewTests.ChoosingAZone_TakesTheNoteAway;
begin
  TFakeDeviceZone(TTestMainForm.DeviceZone as TObject).Zone := 'Mars/Base';
  SignIn;
  OpenReport;
  Assert.IsTrue(Report.ZoneNoteText.Visible);
  Report.ZoneSelect.ItemIndex := 1;
  Report.ZoneSelect.Combo.OnChange(Report.ZoneSelect.Combo);
  Assert.IsFalse(Report.ZoneNoteText.Visible);
end;

procedure TReportViewTests.Parts_AreWhereTheDesignPutsThem_AlsoAfterAScaleChange;

  procedure AssertPlaced(PPI: Integer);
  var
    Padding: Integer;
  begin
    Padding := MulDiv(Space5, PPI, 96);
    Assert.IsTrue(Abs((Report.Scroll.ClientWidth - Report.Card.Width) div 2 -
      Report.Card.Left) <= 1, 'the card is not centered');
    Assert.AreEqual(MulDiv(WidthDialog, PPI, 96), Report.Card.Width);
    Assert.AreEqual(Report.Card.Width - Padding, Report.GenerateButton.BoundsRect.Right);
    Assert.AreEqual(Padding, Report.SearchInput.Left);
    Assert.AreEqual(Report.GenerateButton.Left - MulDiv(Space3, PPI, 96),
      Report.CancelButton.BoundsRect.Right);
    Assert.AreEqual(MulDiv(Space2, PPI, 96), Report.BackButton.Left);
    Assert.AreEqual(MulDiv(HeightControl, PPI, 96), Report.BackButton.Width);
    Assert.AreEqual(Report.BackButton.BoundsRect.Right + MulDiv(Space2, PPI, 96),
      Report.TitleText.Left);
  end;

begin
  SignIn;
  OpenReport;
  AssertPlaced(96);
  FForm.ScaleForPPI(144);
  AssertPlaced(144);
end;

procedure TReportViewTests.ReportButtonAndSearch_AreSetUp;
begin
  SignIn;
  Assert.IsTrue(TButton(FForm.HomeView.TaskList.Toolbar.ReportButton).CountsOnce);
  Assert.IsTrue(TButton(FForm.HomeView.Board.Toolbar.ReportButton).CountsOnce);
  OpenReport;
  Assert.AreEqual(SearchMaxLength, Report.SearchInput.Edit.MaxLength);
  Assert.IsTrue(Report.GenerateButton.CountsOnce and Report.BackButton.CountsOnce);
end;

procedure TReportViewTests.BothScreens_OfferTheSharedOptions;

  procedure AssertOptions(Select: TUISelect; const Captions: TArray<string>);
  begin
    Assert.AreEqual(string.Join('|', Captions),
      string.Join('|', Select.Combo.Items.ToStringArray));
  end;

begin
  SignIn;
  OpenReport;
  AssertOptions(Report.StatusSelect, StatusFilterCaptions);
  AssertOptions(Report.PrioritySelect, PriorityFilterCaptions);
  AssertOptions(Report.SortSelect, SortCaptions);
  AssertOptions(FForm.HomeView.TaskList.Toolbar.StatusSelect, StatusFilterCaptions);
  AssertOptions(FForm.HomeView.TaskList.Toolbar.PrioritySelect, PriorityFilterCaptions);
  AssertOptions(FForm.HomeView.TaskList.Toolbar.SortSelect, SortCaptions);
end;

initialization
  TDUnitX.RegisterTestFixture(TReportViewTests);

end.
