/// <summary> The period filter over the task list: the date fields, what they tell the
/// controller, and where they stand at each width. </summary>
unit PeriodViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types,
  FMX.Controls, FMX.Forms, FMX.DateTimeCtrls, Models.Period, Models.TaskQuery,
  Controllers.TaskList, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.TaskFilters, Views.Home, Views.TaskToolbar,
  Views.PeriodFilter, UI.DateField, TaskFakes,
  Controllers.BoardColumn, Controllers.TaskBoard, Models.Task,
  Models.ViewMode;

type
  [TestFixture]
  TPeriodViewTests = class
  private
    FHome: THomeView;
    FWindow: TForm;
    FList: TFakeListController;
    FListKeeper: ITaskListController;
    FActionsKeeper: ITaskActionsController;
    FEditorKeeper: ITaskEditorController;
    FCouldOpenOnRelease: Boolean;
    procedure NoteRelease(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure Show(Width: Integer);
    function Toolbar: TTaskToolbarView;
    function Period: TPeriodFilterView;
    procedure Click(Control: TControl);
    procedure SendKey(Control: TControl; Key: Word; KeyChar: WideChar = #0);
    function State(const Error: string; InvalidEnds: TPeriodEnds): TPeriodState;
    function Filled(DateFrom, DateTo: TDate): TPeriodState;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    [TestCase('1366', '1366')]
    [TestCase('1024', '1024')]
    procedure Desktop_IsASecondRowUnderTheFields(Width: Integer);
    [Test]
    [TestCase('360', '360')]
    [TestCase('390', '390')]
    [TestCase('900', '900')]
    procedure Phone_IsAtTheEndOfTheFilterPanel(Width: Integer);
    [Test]
    procedure ShowPeriod_FillsTheFields_WithoutTellingTheController;
    [Test]
    procedure TheDateToLookAt_IsToldToTheController;
    [Test]
    procedure TheDateToLookAt_IsReadWhole;
    [Test]
    procedure ADateFilledIn_IsToldAndSettledAfterThePause;
    [Test]
    procedure AFingerThatScrolled_DoesNotOpenTheCalendar;
    [Test]
    [TestCase('delete', '46')]
    [TestCase('backspace', '8')]
    procedure DeleteAndBackspace_EmptyTheDate(Key: Integer);
    [Test]
    procedure ClearButton_EmptiesTheDate_AndLeavesTheFocusOnItsField;
    [Test]
    procedure ClearButton_IsBesideTheCalendarOnTheDesktop_AndInItsPlaceOnThePhone;
    [Test]
    procedure EmptyField_ShowsTheMask_AndNoDay;
    [Test]
    procedure AWrongPeriod_IsShownUnderTheDates;
    [Test]
    procedure TheNote_IsMutedUnderTheDates;
    [Test]
    procedure Enter_AppliesWithoutOpeningTheCalendar;
    [Test]
    procedure LeavingTheListAndClearingTheFilters_StopThePause;
    [Test]
    procedure ChoosingTheDate_AndEnter_StopThePause;
    [Test]
    procedure DeleteOnAnEmptyField_KeepsTheOtherWaiting;
    [Test]
    procedure EnterOnTheDateSelect_IsLeftToTheSelect;
    [Test]
    [TestCase('list', 'False')]
    [TestCase('board', 'True')]
    procedure AndroidBack_WithTheCalendarOpen_ClosesOnlyIt(OnBoard: Boolean);
    [Test]
    [TestCase('list', 'False')]
    [TestCase('board', 'True')]
    procedure LeavingAndANewSession_CloseTheCalendar(OnBoard: Boolean);
    [Test]
    [TestCase('list', 'False')]
    [TestCase('board', 'True')]
    procedure ANewSession_StopsThePause(OnBoard: Boolean);
    [Test]
    procedure TheBoard_FillsItsFields_AndSaysWhyAColumnIsEmpty;
    [Test]
    procedure TheList_SaysWhyNothingMatched;
  end;

implementation

uses
  System.DateUtils, System.Math, UI.Theme, UI.Texts, UI.ActivationKey, UI.Controls;

type
  TControlAccess = class(TControl);

procedure TPeriodViewTests.Setup;
var
  Actions: TFakeActionsController;
  Editor: TFakeEditorController;
begin
  TActivationKey.Release;
  FHome := THomeView.Create(nil);
  FList := TFakeListController.Create;
  FListKeeper := FList;
  Actions := TFakeActionsController.Create;
  FActionsKeeper := Actions;
  Editor := TFakeEditorController.Create;
  FEditorKeeper := Editor;
  FHome.Attach(FList, Actions, Editor);
  // A real window, which is never shown, gives the view focus.
  FWindow := TForm.CreateNew(nil);
  FHome.Parent := FWindow;
end;

procedure TPeriodViewTests.TearDown;
begin
  TActivationKey.Release;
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

// Asked while the date edit handles the release, which is when it would open the calendar.
procedure TPeriodViewTests.NoteRelease(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  FCouldOpenOnRelease := TDateEdit(Sender).CanUsePicker;
end;

procedure TPeriodViewTests.Show(Width: Integer);
begin
  FHome.SetBounds(0, 0, Width, 768);
  FHome.ListView.ShowState(lsTasks, '');
  FList.Calls := '';
end;

function TPeriodViewTests.Toolbar: TTaskToolbarView;
begin
  Result := FHome.TaskList.Toolbar;
end;

function TPeriodViewTests.Period: TPeriodFilterView;
begin
  Result := Toolbar.PeriodFilter;
end;

procedure TPeriodViewTests.Click(Control: TControl);
begin
  TControlAccess(Control).Click;
end;

procedure TPeriodViewTests.SendKey(Control: TControl; Key: Word; KeyChar: WideChar);
begin
  TControlAccess(Control).KeyDown(Key, KeyChar, []);
  TActivationKey.Release;
end;

function TPeriodViewTests.State(const Error: string; InvalidEnds: TPeriodEnds): TPeriodState;
begin
  Result := Default(TPeriodState);
  Result.Error := Error;
  Result.InvalidEnds := InvalidEnds;
end;

function TPeriodViewTests.Filled(DateFrom, DateTo: TDate): TPeriodState;
begin
  Result := Default(TPeriodState);
  Result.Period.Days[peFrom] := DateFrom;
  Result.Period.Days[peTo] := DateTo;
end;

procedure TPeriodViewTests.Desktop_IsASecondRowUnderTheFields(Width: Integer);
var
  Fields: TRectF;
begin
  Show(Width);
  FHome.ListView.ShowQuery('', TTaskQuery.Initial, STextListFilters, True);
  Assert.IsTrue(Period.Visible);
  Assert.AreEqual(Single(WidthDateKind), Single(Period.KindSelect.Width), 0.5, 'select');
  Assert.AreEqual(Single(WidthDate), Single(Period.FromField.Width), 0.5, 'from');
  Assert.AreEqual(Single(WidthDate), Single(Period.ToField.Width), 0.5, 'to');
  Assert.AreEqual(Single(Period.KindSelect.Width + Space4),
    Single(Period.FromField.Position.X), 0.5, 'from left');
  Assert.AreEqual(Single(Period.FromField.BoundsRect.Right + Space4),
    Single(Period.ToField.Position.X), 0.5, 'to left');
  Assert.AreEqual(Single(Toolbar.SortSelect.BoundsRect.Bottom + Space2),
    Single(Period.Position.Y), 0.5, 'second row');
  Fields := Period.FromField.Box.AbsoluteRect;
  Assert.AreEqual(Single(Fields.Top), Single(Toolbar.ReportButton.AbsoluteRect.Top), 0.5,
    'report beside the boxes');
  Assert.AreEqual(Single(Fields.Top), Single(Toolbar.ClearButton.AbsoluteRect.Top), 0.5,
    'clear beside the boxes');
  Assert.IsTrue(Toolbar.ClearButton.Position.X >= Period.BoundsRect.Right, 'clear after To');
  Assert.IsTrue(Toolbar.CountText.Position.X >= Toolbar.ClearButton.BoundsRect.Right - 0.5,
    'count after clear');
  Assert.AreEqual(Single(Toolbar.ReportButton.Position.X - Space4),
    Single(Toolbar.CountText.BoundsRect.Right), 0.5, 'count ends before report');
  Assert.IsTrue(Toolbar.ReportButton.BoundsRect.Right <= Toolbar.Width + 0.5, 'report inside');
  Assert.AreEqual(Single(Period.BoundsRect.Bottom), Single(Toolbar.Height), 0.5, 'height');
end;

procedure TPeriodViewTests.Phone_IsAtTheEndOfTheFilterPanel(Width: Integer);
var
  Half: Single;
begin
  Show(Width);
  Assert.IsFalse(Period.Visible, 'closed panel');
  Click(Toolbar.FiltersButton);
  FHome.ListView.ShowQuery('', TTaskQuery.Initial, STextListFilters, True);
  Assert.IsTrue(Period.Visible);
  Assert.AreEqual(Single(Toolbar.Width), Single(Period.Width), 0.5, 'period');
  Assert.AreEqual(Single(Toolbar.Width), Single(Period.KindSelect.Width), 0.5, 'select');
  Half := (Toolbar.Width - Space3) / 2;
  Assert.AreEqual(Half, Single(Period.FromField.Width), 0.5, 'from');
  Assert.AreEqual(Half, Single(Period.ToField.Width), 0.5, 'to');
  Assert.AreEqual(Single(Period.FromField.Position.Y), Single(Period.ToField.Position.Y), 0.5,
    'side by side');
  Assert.IsTrue(Period.Position.Y >= Toolbar.SortSelect.BoundsRect.Bottom, 'after Sort by');
  Assert.IsTrue(Toolbar.ClearButton.Position.Y >= Period.BoundsRect.Bottom, 'before Clear');
end;

procedure TPeriodViewTests.ShowPeriod_FillsTheFields_WithoutTellingTheController;
var
  Shown: TPeriodState;
begin
  Show(1366);
  Shown := Filled(EncodeDate(2026, 12, 1), EncodeDate(2026, 12, 31));
  Shown.Period.DateField := dfFinished;
  FHome.ListView.ShowPeriod(Shown);
  Assert.AreEqual(Ord(dfFinished), Period.KindSelect.ItemIndex);
  Assert.AreEqual(EncodeDate(2026, 12, 1), Period.FromField.Day, 0.5);
  Assert.AreEqual(EncodeDate(2026, 12, 31), Period.ToField.Day, 0.5);
  FHome.ListView.ShowPeriod(Default(TPeriodState));
  Assert.AreEqual(Double(NoDate), Double(Period.FromField.Day), 0.5);
  Assert.AreEqual(Ord(dfCreated), Period.KindSelect.ItemIndex);
  Assert.AreEqual('', FList.Calls);
  Assert.IsFalse(Period.SettleTimer.Enabled);
end;

procedure TPeriodViewTests.TheDateToLookAt_IsToldToTheController;
begin
  Show(1366);
  Period.KindSelect.Combo.ItemIndex := Ord(dfFinished);
  Assert.AreEqual('dateField:1 ', FList.Calls);
end;

procedure TPeriodViewTests.TheDateToLookAt_IsReadWhole;
var
  Value: TDateField;
begin
  Show(1366);
  for Value := Low(TDateField) to High(TDateField) do
  begin
    Period.KindSelect.ItemIndex := Ord(Value);
    Assert.IsTrue(TextWidth(Period.KindSelect.ValueText) <= Period.KindSelect.ValueText.Width,
      Period.KindSelect.ValueText.Text + ' is cut off');
  end;
end;

procedure TPeriodViewTests.ADateFilledIn_IsToldAndSettledAfterThePause;
begin
  Show(1366);
  Period.ToField.Calendar.Date := EncodeDate(2026, 12, 15);
  Period.ToField.Calendar.IsEmpty := False;
  Assert.AreEqual('date:1 ', FList.Calls);
  Assert.IsTrue(Period.SettleTimer.Enabled);
  Assert.AreEqual(400, Integer(Period.SettleTimer.Interval));
  FList.Calls := '';
  Period.SettleTimer.OnTimer(Period.SettleTimer);
  Assert.AreEqual('settlePeriod ', FList.Calls);
  Assert.IsFalse(Period.SettleTimer.Enabled);
end;

procedure TPeriodViewTests.AFingerThatScrolled_DoesNotOpenTheCalendar;
var
  Edit: TControlAccess;
begin
  Show(390);
  Click(Toolbar.FiltersButton);
  Period.FromField.UsesTyping := False;
  Period.FromField.Calendar.OnMouseUp := NoteRelease;
  Edit := TControlAccess(Period.FromField.Calendar);
  Edit.MouseDown(TMouseButton.mbLeft, [ssLeft], 20, 20);
  Edit.MouseUp(TMouseButton.mbLeft, [ssLeft], 20, 120);
  Assert.IsFalse(FCouldOpenOnRelease, 'after scrolling');
  Edit.MouseDown(TMouseButton.mbLeft, [ssLeft], 20, 20);
  Edit.MouseUp(TMouseButton.mbLeft, [ssLeft], 22, 23);
  Assert.IsTrue(FCouldOpenOnRelease, 'after a tap');
  // The page scrolls under the finger, which stays on the same point of the field.
  Edit.MouseDown(TMouseButton.mbLeft, [ssLeft], 20, 20);
  Period.Position.Y := Period.Position.Y - 100;
  Edit.MouseUp(TMouseButton.mbLeft, [ssLeft], 20, 20);
  Assert.IsFalse(FCouldOpenOnRelease, 'after the field moved with the finger');
end;

procedure TPeriodViewTests.DeleteAndBackspace_EmptyTheDate(Key: Integer);
begin
  Show(1366);
  FHome.ListView.ShowPeriod(Filled(EncodeDate(2026, 12, 1), NoDate));
  SendKey(Period.FromField.Input, Key);
  Assert.AreEqual('clearDate:0 ', FList.Calls);
  Assert.AreEqual(Double(NoDate), Double(Period.FromField.Day), 0.5);
  Assert.IsFalse(Period.SettleTimer.Enabled);
end;

procedure TPeriodViewTests.ClearButton_EmptiesTheDate_AndLeavesTheFocusOnItsField;
begin
  Show(1366);
  Assert.IsFalse(Period.ToField.ClearArea.Visible, 'nothing to clear');
  FHome.ListView.ShowPeriod(Filled(NoDate, EncodeDate(2026, 12, 31)));
  Assert.IsTrue(Period.ToField.ClearArea.Visible);
  Assert.AreEqual(STextPeriodClearTo, Period.ToField.ClearArea.Hint);
  Assert.AreEqual(STextPeriodClearFrom, Period.FromField.ClearArea.Hint);
  Assert.IsFalse(Period.ToField.ClearArea.CanFocus, 'not a Tab stop');
  Click(Period.ToField.ClearArea);
  Assert.AreEqual('clearDate:1 ', FList.Calls);
  Assert.IsFalse(Period.ToField.ClearArea.Visible);
  Assert.IsTrue(Period.ToField.Input.IsFocused);
  Assert.IsFalse(Period.ToField.Calendar.IsPickerOpened);
end;

procedure TPeriodViewTests.ClearButton_IsBesideTheCalendarOnTheDesktop_AndInItsPlaceOnThePhone;
var
  Field: TUIDateField;
begin
  Show(1366);
  FHome.ListView.ShowPeriod(Filled(EncodeDate(2026, 12, 1), NoDate));
  Field := Period.FromField;
  Assert.AreEqual(Single(WidthDateClear), Single(Field.ClearArea.Width), 0.5);
  Assert.AreEqual(Single(HeightControl), Single(Field.ClearArea.Height), 0.5);
  Assert.IsTrue(Field.CalendarIcon.Visible);
  Assert.IsTrue(Field.ClearArea.BoundsRect.Right <= Field.CalendarIcon.Position.X + 0.5);
  Show(390);
  Click(Toolbar.FiltersButton);
  Assert.IsTrue(Field.CalendarIcon.Visible, 'with a keyboard the icon stays');
  Assert.AreEqual(Single(WidthDateClear), Single(Field.ClearArea.Width), 0.5,
    'and the button beside it');
  Field.UsesTyping := False;
  Assert.AreEqual(Single(TouchTargetMin), Single(Field.ClearArea.Width), 0.5);
  Assert.AreEqual(Single(TouchTargetMin), Single(Field.ClearArea.Height), 0.5);
  Assert.IsFalse(Field.CalendarIcon.Visible);
  FHome.ListView.ShowPeriod(Default(TPeriodState));
  Assert.IsTrue(Field.CalendarIcon.Visible, 'back without a date');
end;

procedure TPeriodViewTests.EmptyField_ShowsTheMask_AndNoDay;
var
  Shown: string;
begin
  Show(1366);
  Assert.AreEqual(Double(NoDate), Double(Period.FromField.Day), 0.5);
  Shown := Period.FromField.TextBox.Text;
  Assert.IsTrue(Shown.Contains('__'), 'mask: ' + Shown);
  Assert.IsFalse(Shown.Contains('20'), 'no year: ' + Shown);
  Period.FromField.UsesTyping := False;
  Shown := Period.FromField.Calendar.Text;
  if Period.FromField.Placeholder.Visible then
    Shown := Period.FromField.Placeholder.Text;
  Assert.IsTrue(Shown.Contains('__'), 'mask of a phone: ' + Shown);
end;

procedure TPeriodViewTests.AWrongPeriod_IsShownUnderTheDates;
var
  Plain: Single;
begin
  Show(1366);
  Plain := Toolbar.Height;
  FHome.ListView.ShowPeriod(State(STextValidationPeriodOrder, [peFrom, peTo]));
  Assert.IsTrue(Period.ErrorRow.Visible);
  Assert.AreEqual(STextValidationPeriodOrder, Period.ErrorText.Text);
  Assert.IsTrue(Period.FromField.Box.Stroke.Color = ColorDanger);
  Assert.IsTrue(Period.ToField.Box.Stroke.Color = ColorDanger);
  Assert.AreEqual(Single(Period.FromField.Position.X), Single(Period.ErrorRow.Position.X), 0.5);
  Assert.AreEqual(Single(Period.ToField.BoundsRect.Right),
    Single(Period.ErrorRow.BoundsRect.Right), 0.5);
  Assert.IsTrue(Toolbar.Height >= Plain + Space1 + LineHeightCaption - 0.5, 'room');
  Assert.IsTrue(FHome.TaskList.TableHeader.Position.Y >= Toolbar.BoundsRect.Bottom,
    'the list moved down');
  FHome.ListView.ShowPeriod(Default(TPeriodState));
  Assert.IsFalse(Period.ErrorRow.Visible);
  Assert.IsTrue(Period.FromField.Box.Stroke.Color = ColorBorderStrong);
  Assert.AreEqual(Plain, Single(Toolbar.Height), 0.5);
end;

procedure TPeriodViewTests.TheNote_IsMutedUnderTheDates;
var
  Shown: TPeriodState;
  Plain: Single;
begin
  Show(1366);
  Plain := Toolbar.Height;
  Shown := Default(TPeriodState);
  Shown.Note := STextPeriodUtcDays;
  FHome.ListView.ShowPeriod(Shown);
  Assert.IsTrue(Period.NoteText.Visible);
  Assert.AreEqual(STextPeriodUtcDays, Period.NoteText.Text);
  Assert.IsTrue(Period.NoteText.TextSettings.FontColor = ColorTextMuted);
  Assert.IsTrue(Period.NoteText.Position.Y >= Period.FromField.BoundsRect.Bottom);
  Assert.IsTrue(Toolbar.Height > Plain);
end;

procedure TPeriodViewTests.Enter_AppliesWithoutOpeningTheCalendar;
begin
  Show(1366);
  FHome.ListView.ShowPeriod(Filled(EncodeDate(2026, 12, 1), NoDate));
  SendKey(Period.FromField.Input, vkReturn);
  Assert.AreEqual('applyPeriodNow ', FList.Calls);
  Assert.IsFalse(Period.FromField.Calendar.IsPickerOpened);
end;

procedure TPeriodViewTests.LeavingTheListAndClearingTheFilters_StopThePause;
begin
  Show(1366);
  Period.FromField.Calendar.Date := EncodeDate(2026, 12, 1);
  Period.FromField.Calendar.IsEmpty := False;
  FHome.TaskList.Leave;
  Assert.IsFalse(Period.SettleTimer.Enabled, 'left');
  Period.FromField.Calendar.Date := EncodeDate(2026, 12, 2);
  Toolbar.ClearFilters;
  Assert.IsFalse(Period.SettleTimer.Enabled, 'cleared');
end;

procedure TPeriodViewTests.ChoosingTheDate_AndEnter_StopThePause;
begin
  Show(1366);
  Period.FromField.Input.SetFocus;
  SendKey(Period.FromField.Input, 0, '1');
  Assert.IsTrue(Period.SettleTimer.Enabled);
  Period.KindSelect.Combo.ItemIndex := Ord(dfFinished);
  Assert.IsFalse(Period.SettleTimer.Enabled, 'chosen');
  SendKey(Period.FromField.Input, 0, '1');
  SendKey(Period.FromField.Input, vkReturn);
  Assert.IsFalse(Period.SettleTimer.Enabled, 'Enter');
end;

procedure TPeriodViewTests.DeleteOnAnEmptyField_KeepsTheOtherWaiting;
begin
  Show(1366);
  Period.ToField.Input.SetFocus;
  SendKey(Period.ToField.Input, 0, '1');
  FList.Calls := '';
  Period.FromField.Input.SetFocus;
  SendKey(Period.FromField.Input, vkDelete);
  Assert.AreEqual('', FList.Calls);
  Assert.IsTrue(Period.SettleTimer.Enabled);
end;

// Where Enter does not submit, the select opens its list with it.
procedure TPeriodViewTests.EnterOnTheDateSelect_IsLeftToTheSelect;
var
  Key: Word;
  KeyChar: WideChar;
begin
  Show(1366);
  Period.KindSelect.Combo.SetFocus;
  Key := vkReturn;
  KeyChar := #0;
  Period.KindSelect.Combo.OnKeyDown(Period.KindSelect.Combo, Key, KeyChar, []);
  Assert.AreEqual(Integer(vkReturn), Integer(Key));
  Assert.AreEqual('', FList.Calls);
end;

procedure TPeriodViewTests.AndroidBack_WithTheCalendarOpen_ClosesOnlyIt(OnBoard: Boolean);
var
  Shown: TTaskToolbarView;
  Field: TUIDateField;
begin
  // A calendar opens only for a field inside the window.
  FWindow.ClientWidth := 390;
  FWindow.ClientHeight := 768;
  Show(390);
  Shown := Toolbar;
  if OnBoard then
  begin
    FHome.ScreenView.ShowViewMode(vmBoard);
    Shown := FHome.Board.Toolbar;
  end;
  Click(Shown.FiltersButton);
  Field := Shown.PeriodFilter.FromField;
  Assert.IsTrue(Shown.PeriodFilter.Visible, 'panel open');
  Field.Calendar.OpenPicker;
  Assert.IsTrue(Field.Calendar.IsPickerOpened, 'opened');
  Assert.IsTrue(FHome.HandleBack, 'back is taken');
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'calendar');
  Assert.IsTrue(Shown.PeriodFilter.Visible, 'the filter panel stays');
end;

procedure TPeriodViewTests.LeavingAndANewSession_CloseTheCalendar(OnBoard: Boolean);
var
  Field: TUIDateField;

  procedure Open;
  begin
    Field.Calendar.OpenPicker;
    Assert.IsTrue(Field.Calendar.IsPickerOpened);
  end;

begin
  Show(1366);
  if OnBoard then
    Field := FHome.Board.Toolbar.PeriodFilter.FromField
  else
    Field := Period.FromField;
  Open;
  if OnBoard then
    FHome.Board.Leave
  else
    FHome.TaskList.Leave;
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'left');
  Open;
  if OnBoard then
    FHome.Board.StartSession
  else
    FHome.TaskList.StartSession;
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'new session');
end;

// Nothing the last user was typing is applied for the next one.
procedure TPeriodViewTests.ANewSession_StopsThePause(OnBoard: Boolean);
var
  Shown: TPeriodFilterView;
begin
  Show(1366);
  Shown := Period;
  if OnBoard then
    Shown := FHome.Board.Toolbar.PeriodFilter;
  Shown.FromField.Calendar.Date := EncodeDate(2026, 12, 1);
  Shown.FromField.Calendar.IsEmpty := False;
  Assert.IsTrue(Shown.SettleTimer.Enabled, 'waiting');
  if OnBoard then
    FHome.Board.StartSession
  else
    FHome.TaskList.StartSession;
  Assert.IsFalse(Shown.SettleTimer.Enabled, 'new session');
end;

procedure TPeriodViewTests.TheBoard_FillsItsFields_AndSaysWhyAColumnIsEmpty;
var
  Column: TColumnState;
begin
  Show(1366);
  FHome.BoardView.ShowPeriod(Filled(EncodeDate(2026, 12, 1), NoDate));
  Assert.AreEqual(EncodeDate(2026, 12, 1), FHome.Board.Toolbar.PeriodFilter.FromField.Day, 0.5);
  Column := Default(TColumnState);
  Column.Phase := cpEmpty;
  Column.EmptyText := STextPeriodOnlyDone;
  FHome.BoardView.ShowColumn(tsTodo, Column);
  Assert.AreEqual(STextPeriodOnlyDone, FHome.Board.TodoColumn.EmptyText.Text);
end;

procedure TPeriodViewTests.TheList_SaysWhyNothingMatched;
begin
  Show(1366);
  FHome.ListView.ShowState(lsNoMatch, STextPeriodOnlyDone);
  Assert.AreEqual(STextPeriodOnlyDone, FHome.TaskList.StateBlock.MessageText.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TPeriodViewTests);

end.
