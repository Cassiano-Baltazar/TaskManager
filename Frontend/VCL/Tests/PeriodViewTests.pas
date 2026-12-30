/// <summary> The period filter on the task screens and on the Report screen, design system
/// sections 3.16 and 4.12: the date field, what the three fields tell the controller, and where
/// they stand. </summary>
unit PeriodViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, Winapi.Windows,
  Winapi.Messages, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.WinXCalendars, Vcl.Graphics,
  Services.Http, Models.Task, Models.TaskQuery, Models.Period, Controllers.TaskList,
  Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.TaskFilters, Views.TaskList, Views.TaskToolbar,
  Views.Report, UI.PeriodFields, UI.DatePicker, UI.Button, Fakes, TaskFakes, MainFormTests;

type
  /// <summary> The toolbar of the list, with a controller that writes down what it is asked.
  /// </summary>
  [TestFixture]
  TPeriodToolbarTests = class
  private
    FForm: TForm;
    FList: TTaskListView;
    FController: TFakeListController;
    FControllerHold: ITaskListController;
    FActionsHold: ITaskActionsController;
    FEditorHold: ITaskEditorController;
    function Toolbar: TTaskToolbarView;
    function Fields: TUIPeriodFields;
    function ListView: ITaskListView;
    procedure Show(Width: Integer = 1366);
    procedure ShowState(const State: TPeriodState);
    procedure Press(Picker: UI.DatePicker.TCalendarPicker; Key: Word);
    procedure PressWithoutRelease(Target: TWinControl; Key: Word);
    procedure PickByKeys(Picker: UI.DatePicker.TCalendarPicker; Key: Word);
    function CountCalls(const Call: string): Integer;
    function BorderPixel(Target: TWinControl): TColor;
    function DarkestOfTheValue(Target: TWinControl): Integer;
    function Painted(Target: TWinControl): TBitmap;
    function ScreenReaderText(Target: TWinControl): string;
    procedure AssertNoOverlap;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Date_OffersCreatedAndFinished;
    [Test]
    procedure Date_Chosen_TellsOnlyTheDateField;
    [Test]
    procedure PickedDay_TellsOnlyItsOwnEnd_AndWaits;
    [Test]
    procedure WaitEnded_SettlesThePeriodOnce;
    [Test]
    procedure Enter_AppliesAtOnce_WithoutOpeningTheCalendar;
    [Test]
    procedure HeldKey_ActsOnce;
    [Test]
    [TestCase('left', '37')]
    [TestCase('up', '38')]
    [TestCase('right', '39')]
    [TestCase('down', '40')]
    procedure Arrows_OnTheClosedField_KeepTheFocus(Key: Integer);
    [Test]
    procedure Calendar_OpenedAgain_StartsOnTheChosenDay;
    [Test]
    procedure Calendar_OpenedAgainWithoutADay_StartsAtToday;
    [Test]
    procedure Calendar_LeftOnItsHeader_GivesTheKeysToTheDaysAgain;
    [Test]
    procedure Calendar_OpenedByTheMouse_StartsOnTheChosenDay;
    [Test]
    procedure Calendar_IsClosedWhenTheFieldIsDisabled;
    [Test]
    procedure ClearingByCode_WithTheCalendarOpen_HidesTheClearButton;
    [Test]
    procedure PickerWithoutACalendar_IsToldClearly;
    [Test]
    procedure DateList_ClosedOnTheSameOption_KeepsTheWaitingDay;
    [Test]
    procedure DateChosen_WithADayWaiting_GivesUpTheWait;
    [Test]
    procedure DisabledFields_DisableTheirLabelsToo;
    [Test]
    procedure Field_InError_HasTheBorderOfTheSelectInError;
    [Test]
    procedure Field_Disabled_LooksLikeTheSelectDisabled;
    [Test]
    [TestCase('Delete', '46')]
    [TestCase('Backspace', '8')]
    procedure Key_EmptiesTheField_AndClearsAtOnce(Key: Integer);
    [Test]
    procedure ClearButton_EmptiesAndLeavesTheFocusOnTheField;
    [Test]
    procedure ClearButton_IsShownOnlyWithADay_AndIsNoTabStop;
    [Test]
    procedure ShowPeriod_FillsTheFields_WithoutTellingBack;
    [Test]
    procedure Field_ShowsTheShortDateFormatOfTheMachine;
    [Test]
    procedure Field_LimitsTheCalendarToTheYearsOfTheContract;
    [Test]
    procedure Field_IsAsHighAsTheInputs;
    [Test]
    procedure Space_OpensTheCalendar_AndEscapeClosesOnlyIt;
    [Test]
    procedure AltDown_OpensTheCalendar;
    [Test]
    procedure Calendar_PicksByTheKeys;
    [Test]
    procedure Calendar_ChosenDayPickedAgain_IsKept;
    [Test]
    procedure Error_StandsUnderTheDates_AndMovesTheListDown;
    [Test]
    procedure Note_StandsUnderTheDates;
    [Test]
    [TestCase('minimum', '900')]
    [TestCase('breakpoint', '1024')]
    [TestCase('design', '1366')]
    procedure Widths_LeaveNoOverlap(Width: Integer);
    [Test]
    procedure TabKey_FollowsTheReadingOrder;
    [Test]
    procedure LeavingTheView_StopsTheWait;
    [Test]
    procedure Field_IsNamedByItsLabel;
    [Test]
    procedure ScreenReader_HearsTheDateAndTheError;
  end;

  /// <summary> The fields on the real screens, against what is sent to the API. </summary>
  [TestFixture]
  TPeriodScreenTests = class
  private
    FTransport: TFakeTransport;
    FRunner: TFakeRunner;
    FForm: TTestMainForm;
    FListBody: string;
    FReportAnswer: string;
    FReportStatus: Integer;
    FListStatus: Integer;
    FListUrl: string;
    FReportUrl: string;
    function Answer(const Request: THttpRequest): THttpResponse;
    function ListFields: TUIPeriodFields;
    function Report: TReportView;
    procedure SignIn(Width: Integer = 1366);
    procedure OpenReport;
    procedure Pick(Picker: UI.DatePicker.TCalendarPicker; Year, Month, Day: Word);
    procedure Press(Target: TWinControl; Key: Word);
    procedure Wait(Fields: TUIPeriodFields);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PickedDays_ReachTheListAfterTheWait;
    [Test]
    procedure WrongOrder_IsToldAndNotAsked;
    [Test]
    procedure FinishedPeriodWithNothing_SaysOnlyDoneHaveADate;
    [Test]
    procedure Board_EmptyColumnByFinished_WrapsItsText;
    [Test]
    procedure Report_CopiesThePeriod_AndEnterOnADateGenerates;
    [Test]
    procedure Report_WrongPeriod_MakesNoRequestAndFocusesFrom;
    [Test]
    procedure Report_HeldEscapeOnTheCalendar_ClosesOnlyTheCalendar;
    [Test]
    procedure Report_Parts_AreStackedInTheCard;
    [Test]
    procedure Report_ApiFieldError_StandsUnderTheDates;
    [Test]
    procedure Report_Generating_DisablesThePeriod;
    [Test]
    [TestCase('125%', '120')]
    [TestCase('150%', '144')]
    procedure Scaled_KeepsThePeriodInPlace(PPI: Integer);
    [Test]
    procedure Enter_OnADate_RetriesAFailedLoad;
    [Test]
    procedure Board_WrongPeriod_IsShownAndMovesTheColumnsDown;
    [Test]
    procedure Board_Left_GivesUpTheWait;
    [Test]
    procedure Report_EnterOnTheDateSelect_Generates;
    [Test]
    procedure Report_DateChosen_IsSent;
    [Test]
    procedure Report_ClearedDay_IsNotSent;
    [Test]
    procedure Report_AfterTheWait_TellsAWrongPeriodAndMovesTheFieldsBelow;
    [Test]
    procedure Report_ApiRefusalOfFrom_MarksAndFocusesFrom;
    [Test]
    procedure Report_ApiRefusalOfDate_MarksAndFocusesTheSelect;
    [Test]
    procedure Report_Generating_GivesUpTheWait;
    [Test]
    procedure Report_Left_GivesUpTheWait;
  end;

implementation

uses
  System.StrUtils, System.IOUtils, System.DateUtils, System.Math, UI.Theme, UI.Texts,
  UI.ActivationKey;

type
  TPickerAccess = class(UI.DatePicker.TCalendarPicker);

const
  AltIsDown = 1 shl 29;
  LoginAnswer =
    '{"token":"access-1","refreshToken":"refresh-1","user":{"id":1,"userName":"admin"}}';
  TaskAnswer = '{"data":[{"id":1,"description":"Task 1","priority":1,"status":2,' +
    '"created":"2026-12-26T12:00:00.000Z","finished":"2026-12-27T12:00:00.000Z"}],' +
    '"pageIndex":1,"pageSize":20,"totalPages":1,"totalResults":1}';
  NoTasksAnswer = '{"data":[],"pageIndex":1,"pageSize":20,"totalPages":0,"totalResults":0}';
  FieldAnswer = '{"success":false,"message":"Invalid request.","errors":[' +
    '{"field":"dateTo","message":"Invalid date."}]}';

function Day(Year, Month, DayOfMonth: Word): TDate;
begin
  Result := EncodeDate(Year, Month, DayOfMonth);
end;

function ScreenBounds(Control: TControl): TRect;
begin
  Result := TRect.Create(Control.ClientToScreen(Point(0, 0)), Control.Width, Control.Height);
end;

{ TPeriodToolbarTests }

procedure TPeriodToolbarTests.Setup;
begin
  TActivationKey.Release;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1366, 700);
  FList := TTaskListView.Create(FForm);
  FList.Parent := FForm;
  FList.Align := alClient;
  FController := TFakeListController.Create;
  FControllerHold := FController;
  FActionsHold := TFakeActionsController.Create;
  FEditorHold := TFakeEditorController.Create;
  FList.Attach(FControllerHold, FActionsHold, FEditorHold);
  Show;
end;

procedure TPeriodToolbarTests.TearDown;
begin
  TActivationKey.Release;
  FForm.Free;
  FControllerHold := nil;
  FActionsHold := nil;
  FEditorHold := nil;
end;

function TPeriodToolbarTests.Toolbar: TTaskToolbarView;
begin
  Result := FList.Toolbar;
end;

function TPeriodToolbarTests.Fields: TUIPeriodFields;
begin
  Result := Toolbar.PeriodFields;
end;

function TPeriodToolbarTests.ListView: ITaskListView;
begin
  Result := FList;
end;

procedure TPeriodToolbarTests.Show(Width: Integer);
begin
  FForm.ClientWidth := Width;
  FForm.ClientHeight := 700;
  ListView.ShowState(lsTasks, '');
end;

procedure TPeriodToolbarTests.ShowState(const State: TPeriodState);
begin
  ListView.ShowPeriod(State);
end;

// As Windows sends it to what has the focus.
procedure TPeriodToolbarTests.Press(Picker: UI.DatePicker.TCalendarPicker; Key: Word);
begin
  FForm.ActiveControl := Picker;
  Picker.Perform(CN_KEYDOWN, Key, 0);
  Picker.Perform(WM_KEYDOWN, Key, 0);
  TActivationKey.Release;
end;

procedure TPeriodToolbarTests.PressWithoutRelease(Target: TWinControl; Key: Word);
begin
  Target.Perform(CN_KEYDOWN, Key, 0);
  Target.Perform(WM_KEYDOWN, Key, 0);
end;

// Opens, moves by one key and picks.
procedure TPeriodToolbarTests.PickByKeys(Picker: UI.DatePicker.TCalendarPicker; Key: Word);
begin
  Press(Picker, VK_SPACE);
  Press(Picker, Key);
  Press(Picker, VK_RETURN);
end;

function TPeriodToolbarTests.CountCalls(const Call: string): Integer;
begin
  Result := Length(FController.Calls.Split([Call])) - 1;
end;

// The control as it paints itself, for the caller to free.
function TPeriodToolbarTests.Painted(Target: TWinControl): TBitmap;
begin
  Target.HandleNeeded;
  Result := TBitmap.Create;
  try
    Result.SetSize(Target.Width, Target.Height);
    // Or a control that paints through a bitmap of its own takes the context away.
    Result.Canvas.Lock;
    try
      Target.Perform(WM_PAINT, Result.Canvas.Handle, 0);
    finally
      Result.Canvas.Unlock;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// The middle of the left edge, where only the border is.
function TPeriodToolbarTests.BorderPixel(Target: TWinControl): TColor;
var
  Image: TBitmap;
begin
  Image := Painted(Target);
  try
    Result := Image.Canvas.Pixels[0, Target.Height div 2];
  finally
    Image.Free;
  end;
end;

// The brightness of the darkest point where the date is written.
function TPeriodToolbarTests.DarkestOfTheValue(Target: TWinControl): Integer;
var
  Image: TBitmap;
  Across, Down: Integer;
  Point: TColor;
begin
  Image := Painted(Target);
  try
    Result := 3 * High(Byte);
    for Across := Space2 to Target.Width div 2 do
      for Down := Space2 to Target.Height - Space2 do
      begin
        Point := Image.Canvas.Pixels[Across, Down];
        Result := Min(Result, GetRValue(Point) + GetGValue(Point) + GetBValue(Point));
      end;
  finally
    Image.Free;
  end;
end;

function TPeriodToolbarTests.ScreenReaderText(Target: TWinControl): string;
var
  Name: array[0..255] of Char;
begin
  Target.HandleNeeded;
  GetWindowText(Target.Handle, Name, Length(Name));
  Result := Name;
end;

procedure TPeriodToolbarTests.AssertNoOverlap;
var
  Parts: TArray<TControl>;
  First, Second: Integer;
  Shared: TRect;
begin
  Parts := [Fields.DateSelect, Fields.FromPicker, Fields.ToPicker, Toolbar.ClearButton,
    Toolbar.CountText, Toolbar.ReportButton];
  for First := 0 to High(Parts) do
  begin
    Assert.IsTrue(ScreenBounds(Parts[First]).Right <= ScreenBounds(Toolbar).Right,
      Parts[First].Name + ' leaves the toolbar');
    for Second := First + 1 to High(Parts) do
      Assert.IsFalse(IntersectRect(Shared, ScreenBounds(Parts[First]),
        ScreenBounds(Parts[Second])), Parts[First].Name + ' overlaps ' + Parts[Second].Name);
  end;
end;

procedure TPeriodToolbarTests.Date_OffersCreatedAndFinished;
begin
  Assert.AreEqual(STextPeriodField, Fields.DateSelect.CaptionText.Caption);
  Assert.AreEqual(2, Integer(Fields.DateSelect.Combo.Items.Count));
  Assert.AreEqual(STextListColumnCreated, Fields.DateSelect.Combo.Items[0]);
  Assert.AreEqual(STextListColumnFinished, Fields.DateSelect.Combo.Items[1]);
  Assert.AreEqual(STextPeriodFrom, Fields.FromCaption.Caption);
  Assert.AreEqual(STextPeriodTo, Fields.ToCaption.Caption);
end;

procedure TPeriodToolbarTests.Date_Chosen_TellsOnlyTheDateField;
begin
  Fields.DateSelect.Combo.HandleNeeded;
  Fields.DateSelect.Combo.ItemIndex := 1;
  Fields.DateSelect.Combo.Perform(CN_COMMAND, MakeWParam(0, CBN_SELCHANGE),
    Fields.DateSelect.Combo.Handle);
  Assert.AreEqual('dateField:1', FController.Calls.Trim([',', ';', ' ', #13, #10]));
  // Changed back before the screen showed anything again: told too.
  FController.Calls := '';
  Fields.DateSelect.Combo.ItemIndex := 0;
  Fields.DateSelect.Combo.Perform(CN_COMMAND, MakeWParam(0, CBN_SELCHANGE),
    Fields.DateSelect.Combo.Handle);
  Assert.AreEqual('dateField:0', FController.Calls.Trim([',', ';', ' ', #13, #10]));
end;

procedure TPeriodToolbarTests.PickedDay_TellsOnlyItsOwnEnd_AndWaits;
begin
  Fields.ToPicker.Date := Day(2026, 12, 31);
  Assert.Contains(FController.Calls, 'date:1');
  Assert.IsFalse(FController.Calls.Contains('date:0'));
  Assert.IsFalse(FController.Calls.Contains('settlePeriod'));
  Assert.IsTrue(Fields.ApplyTimer.Enabled);
  Assert.AreEqual(400, Integer(Fields.ApplyTimer.Interval));
end;

procedure TPeriodToolbarTests.WaitEnded_SettlesThePeriodOnce;
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Fields.ApplyTimer.OnTimer(Fields.ApplyTimer);
  Assert.AreEqual(1, CountCalls('settlePeriod'));
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodToolbarTests.Enter_AppliesAtOnce_WithoutOpeningTheCalendar;
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Press(Fields.FromPicker, VK_RETURN);
  Assert.Contains(FController.Calls, 'applyPeriodNow');
  Assert.IsFalse(Fields.FromPicker.IsCalendarOpen);
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodToolbarTests.Key_EmptiesTheField_AndClearsAtOnce(Key: Integer);
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  FController.Calls := '';
  FForm.ActiveControl := Fields.FromPicker;
  Fields.FromPicker.Perform(WM_KEYDOWN, Key, 0);
  Assert.AreEqual<TDate>(NoDate, Fields.FromPicker.Day);
  Assert.AreEqual('clearDate:0', FController.Calls.Trim([',', ';', ' ', #13, #10]));
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
  // Nothing left to clear, so nothing to tell.
  FController.Calls := '';
  Fields.FromPicker.Perform(WM_KEYDOWN, Key, 0);
  Assert.AreEqual('', FController.Calls);
end;

procedure TPeriodToolbarTests.ClearButton_EmptiesAndLeavesTheFocusOnTheField;
begin
  Fields.ToPicker.Date := Day(2026, 12, 31);
  FController.Calls := '';
  FForm.ActiveControl := Fields.ToPicker;
  FForm.ActiveControl := Toolbar.SearchInput.Edit;
  Fields.ToPicker.ClearButton.Click;
  Assert.AreEqual<TDate>(NoDate, Fields.ToPicker.Day);
  Assert.AreEqual('clearDate:1', FController.Calls.Trim([',', ';', ' ', #13, #10]));
  Assert.IsTrue(FForm.ActiveControl = Fields.ToPicker);
  Assert.IsFalse(Fields.ToPicker.IsCalendarOpen);
end;

procedure TPeriodToolbarTests.ClearButton_IsShownOnlyWithADay_AndIsNoTabStop;
begin
  Assert.IsFalse(Fields.FromPicker.ClearButton.Visible);
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Assert.IsTrue(Fields.FromPicker.ClearButton.Visible);
  Assert.IsFalse(Fields.FromPicker.ClearButton.TabStop);
  Assert.AreEqual(STextPeriodClearFrom, Fields.FromPicker.ClearButton.Caption);
  Assert.AreEqual(STextPeriodClearFrom, Fields.FromPicker.ClearButton.Hint);
  Assert.AreEqual(STextPeriodClearTo, Fields.ToPicker.ClearButton.Caption);
  Assert.AreEqual(WidthDateClear, Fields.FromPicker.ClearButton.Width);
end;

procedure TPeriodToolbarTests.ShowPeriod_FillsTheFields_WithoutTellingBack;
var
  State: TPeriodState;
begin
  State := Default(TPeriodState);
  State.Period.DateField := dfFinished;
  State.Period.Days[peFrom] := Day(2026, 12, 1);
  State.Period.Days[peTo] := Day(2026, 12, 31);
  ShowState(State);
  Assert.AreEqual(1, Fields.DateSelect.ItemIndex);
  Assert.AreEqual<TDate>(Day(2026, 12, 1), Fields.FromPicker.Day);
  Assert.AreEqual<TDate>(Day(2026, 12, 31), Fields.ToPicker.Day);
  ShowState(Default(TPeriodState));
  Assert.AreEqual(0, Fields.DateSelect.ItemIndex);
  Assert.AreEqual<TDate>(NoDate, Fields.FromPicker.Day);
  Assert.AreEqual<TDate>(NoDate, Fields.ToPicker.Day);
  Assert.AreEqual('', FController.Calls);
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodToolbarTests.Field_ShowsTheShortDateFormatOfTheMachine;
begin
  Assert.AreEqual('', Fields.FromPicker.DisplayText);
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Assert.AreEqual(FormatDateTime(FormatSettings.ShortDateFormat, Day(2026, 12, 1)),
    Fields.FromPicker.DisplayText);
end;

procedure TPeriodToolbarTests.Field_LimitsTheCalendarToTheYearsOfTheContract;
begin
  Assert.AreEqual(YearOf(FirstPeriodDay), Word(TPickerAccess(Fields.FromPicker).MinYear));
  Assert.AreEqual(YearOf(LastPeriodDay), Word(TPickerAccess(Fields.FromPicker).MaxYear));
  Assert.AreEqual(YearOf(FirstPeriodDay), Word(TPickerAccess(Fields.ToPicker).MinYear));
  Assert.AreEqual(YearOf(FirstPeriodDay), Word(TPickerAccess(Fields.FromPicker).FirstYear));
  Assert.AreEqual(YearOf(LastPeriodDay), Word(TPickerAccess(Fields.FromPicker).LastYear));
end;

procedure TPeriodToolbarTests.Field_IsAsHighAsTheInputs;
begin
  Assert.AreEqual(HeightControl, Fields.FromPicker.Height);
  Assert.AreEqual(WidthDate, Fields.FromPicker.Width);
  Assert.AreEqual(WidthDateKind, Fields.DateSelect.Width);
  Assert.AreEqual(ScreenBounds(Toolbar.SearchInput).Left, ScreenBounds(Fields.DateSelect).Left);
end;

procedure TPeriodToolbarTests.Space_OpensTheCalendar_AndEscapeClosesOnlyIt;
begin
  Press(Fields.FromPicker, VK_SPACE);
  Assert.IsTrue(Fields.FromPicker.IsCalendarOpen, 'open');
  Press(Fields.FromPicker, VK_ESCAPE);
  Assert.IsFalse(Fields.FromPicker.IsCalendarOpen, 'closed');
  Assert.AreEqual<TDate>(NoDate, Fields.FromPicker.Day);
end;

procedure TPeriodToolbarTests.AltDown_OpensTheCalendar;
begin
  FForm.ActiveControl := Fields.ToPicker;
  Fields.ToPicker.Perform(WM_SYSKEYDOWN, VK_DOWN, AltIsDown);
  Assert.IsTrue(Fields.ToPicker.IsCalendarOpen);
  Fields.ToPicker.Perform(WM_SYSKEYDOWN, VK_DOWN, AltIsDown);
  Assert.IsFalse(Fields.ToPicker.IsCalendarOpen);
  // The keys start on the chosen day.
  Fields.ToPicker.Day := Day(2027, 3, 10);
  Fields.ToPicker.Perform(WM_SYSKEYDOWN, VK_DOWN, AltIsDown);
  Press(Fields.ToPicker, VK_RIGHT);
  Press(Fields.ToPicker, VK_RETURN);
  Assert.AreEqual<TDate>(Day(2027, 3, 11), Fields.ToPicker.Day);
end;

procedure TPeriodToolbarTests.Calendar_PicksByTheKeys;
begin
  Fields.FromPicker.Date := Day(2026, 12, 15);
  FController.Calls := '';
  Press(Fields.FromPicker, VK_SPACE);
  Press(Fields.FromPicker, VK_RIGHT);
  Press(Fields.FromPicker, VK_RETURN);
  Assert.IsFalse(Fields.FromPicker.IsCalendarOpen);
  // The keys start on the chosen day.
  Assert.AreEqual<TDate>(Day(2026, 12, 16), Fields.FromPicker.Day);
  Assert.Contains(FController.Calls, 'date:0');
  Assert.IsFalse(FController.Calls.Contains('applyPeriodNow'), 'the Enter that picked');
  // Also with a day that came from the screen, not from the calendar.
  Fields.ToPicker.Day := Day(2027, 3, 10);
  Press(Fields.ToPicker, VK_SPACE);
  Press(Fields.ToPicker, VK_DOWN);
  Press(Fields.ToPicker, VK_RETURN);
  Assert.AreEqual<TDate>(Day(2027, 3, 17), Fields.ToPicker.Day);
end;

// The stock control takes a second pick of the chosen day for no day at all, and keeps it to
// itself.
procedure TPeriodToolbarTests.Calendar_ChosenDayPickedAgain_IsKept;
begin
  Fields.FromPicker.Date := Day(2026, 12, 15);
  Press(Fields.FromPicker, VK_SPACE);
  Press(Fields.FromPicker, VK_RIGHT);
  Press(Fields.FromPicker, VK_LEFT);
  FController.Calls := '';
  Press(Fields.FromPicker, VK_RETURN);
  Assert.IsFalse(Fields.FromPicker.IsCalendarOpen);
  Assert.AreEqual<TDate>(Day(2026, 12, 15), Fields.FromPicker.Day);
  Assert.AreEqual('', FController.Calls);
end;

procedure TPeriodToolbarTests.Error_StandsUnderTheDates_AndMovesTheListDown;
var
  State: TPeriodState;
  HeaderTop, ToolbarHeight: Integer;
begin
  HeaderTop := FList.TableHeader.Top;
  ToolbarHeight := Toolbar.Height;
  State := Default(TPeriodState);
  State.Period.Days[peFrom] := Day(2026, 12, 20);
  State.Period.Days[peTo] := Day(2026, 12, 1);
  State.InvalidEnds := [peFrom, peTo];
  State.Error := STextValidationPeriodOrder;
  ShowState(State);
  Assert.IsTrue(Fields.ErrorText.Visible);
  Assert.IsTrue(Fields.ErrorIcon.Visible);
  Assert.AreEqual(STextValidationPeriodOrder, Fields.ErrorText.Caption);
  Assert.IsTrue(Fields.FromPicker.HasError);
  Assert.IsTrue(Fields.ToPicker.HasError);
  Assert.AreEqual(Fields.FromPicker.Left, Fields.ErrorIcon.Left);
  Assert.IsTrue(Fields.ErrorText.BoundsRect.Right <= Fields.ToPicker.BoundsRect.Right);
  Assert.AreEqual(ToolbarHeight + Space1 + LineHeightCaption, Toolbar.Height);
  Assert.AreEqual(HeaderTop + Space1 + LineHeightCaption, FList.TableHeader.Top);
  ShowState(Default(TPeriodState));
  Assert.IsFalse(Fields.ErrorText.Visible);
  Assert.IsFalse(Fields.FromPicker.HasError);
  Assert.AreEqual(HeaderTop, FList.TableHeader.Top);
end;

procedure TPeriodToolbarTests.Note_StandsUnderTheDates;
var
  State: TPeriodState;
begin
  State := Default(TPeriodState);
  State.Note := STextPeriodUtcDays;
  ShowState(State);
  Assert.IsTrue(Fields.NoteText.Visible);
  Assert.AreEqual(STextPeriodUtcDays, Fields.NoteText.Caption);
  Assert.IsTrue(Fields.NoteText.Top >= Fields.FromPicker.BoundsRect.Bottom);
  Assert.IsTrue(Fields.Height >= Fields.NoteText.BoundsRect.Bottom);
  ShowState(Default(TPeriodState));
  Assert.IsFalse(Fields.NoteText.Visible);
end;

procedure TPeriodToolbarTests.Widths_LeaveNoOverlap(Width: Integer);
var
  State: TPeriodState;
begin
  Show(Width);
  State := Default(TPeriodState);
  State.Period.Days[peFrom] := Day(2026, 12, 1);
  ShowState(State);
  Toolbar.ShowQuery('', TTaskQuery.Initial, True);
  ListView.ShowCount('1000 tasks');
  AssertNoOverlap;
  Assert.IsTrue(Toolbar.ClearButton.Left >= Fields.BoundsRect.Right + Space4);
  Assert.AreEqual(Toolbar.ReportButton.Left - Space4, Toolbar.CountText.BoundsRect.Right);
end;

procedure TPeriodToolbarTests.TabKey_FollowsTheReadingOrder;
var
  Order: TStringBuilder;
  Stops: TList;
  Index: Integer;
  Control: TWinControl;
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Toolbar.ShowQuery('', TTaskQuery.Initial, True);
  Order := TStringBuilder.Create;
  Stops := TList.Create;
  try
    Toolbar.GetTabOrderList(Stops);
    for Index := 0 to Stops.Count - 1 do
    begin
      Control := TWinControl(Stops[Index]);
      if not Control.TabStop or not Control.CanFocus then
        Continue;
      if Control = Toolbar.SearchInput.Edit then
        Order.Append('search ')
      else if Control = Toolbar.NewButton then
        Order.Append('new ')
      else if Control = Fields.DateSelect.Combo then
        Order.Append('date ')
      else if Control = Fields.FromPicker then
        Order.Append('from ')
      else if Control = Fields.ToPicker then
        Order.Append('to ')
      else if Control = Toolbar.ClearButton then
        Order.Append('clear ')
      else if Control = Toolbar.ReportButton then
        Order.Append('report ')
      else if Control is TCustomCombo then
        Order.Append('select ')
      else
        Order.Append(Control.Name + ' ');
    end;
    Assert.AreEqual('search select select select new date from to clear report',
      Order.ToString.Trim);
  finally
    Stops.Free;
    Order.Free;
  end;
end;

procedure TPeriodToolbarTests.LeavingTheView_StopsTheWait;
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  FList.Leave;
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodToolbarTests.Field_IsNamedByItsLabel;
var
  Name: array[0..63] of Char;
begin
  Fields.FromPicker.HandleNeeded;
  GetWindowText(Fields.FromPicker.Handle, Name, Length(Name));
  Assert.AreEqual(STextPeriodFrom, string(Name));
  GetWindowText(Fields.ToPicker.Handle, Name, Length(Name));
  Assert.AreEqual(STextPeriodTo, string(Name));
  Fields.HandleNeeded;
  GetWindowText(Fields.Handle, Name, Length(Name));
  Assert.AreEqual(STextPeriodLabel, string(Name));
end;

procedure TPeriodToolbarTests.HeldKey_ActsOnce;
begin
  FForm.ActiveControl := Fields.FromPicker;
  PressWithoutRelease(Fields.FromPicker, VK_RETURN);
  PressWithoutRelease(Fields.FromPicker, VK_RETURN);
  Assert.AreEqual(1, CountCalls('applyPeriodNow'));
  TActivationKey.Release;
  PressWithoutRelease(Fields.FromPicker, VK_SPACE);
  PressWithoutRelease(Fields.FromPicker, VK_SPACE);
  Assert.IsTrue(Fields.FromPicker.IsCalendarOpen, 'the held key picks nothing');
  Assert.AreEqual<TDate>(NoDate, Fields.FromPicker.Day);
end;

procedure TPeriodToolbarTests.Arrows_OnTheClosedField_KeepTheFocus(Key: Integer);
begin
  Press(Fields.FromPicker, Key);
  Assert.IsTrue(FForm.ActiveControl = Fields.FromPicker);
end;

procedure TPeriodToolbarTests.Calendar_OpenedAgain_StartsOnTheChosenDay;
begin
  Fields.FromPicker.Date := Day(2026, 12, 15);
  Press(Fields.FromPicker, VK_SPACE);
  Press(Fields.FromPicker, VK_RIGHT);
  Press(Fields.FromPicker, VK_ESCAPE);
  PickByKeys(Fields.FromPicker, VK_RIGHT);
  Assert.AreEqual<TDate>(Day(2026, 12, 16), Fields.FromPicker.Day);
end;

procedure TPeriodToolbarTests.Calendar_OpenedAgainWithoutADay_StartsAtToday;
begin
  Press(Fields.FromPicker, VK_SPACE);
  Press(Fields.FromPicker, VK_DOWN);
  Press(Fields.FromPicker, VK_DOWN);
  Press(Fields.FromPicker, VK_ESCAPE);
  PickByKeys(Fields.FromPicker, VK_RIGHT);
  Assert.AreEqual<TDate>(Date + 1, Fields.FromPicker.Day);
end;

procedure TPeriodToolbarTests.Calendar_LeftOnItsHeader_GivesTheKeysToTheDaysAgain;
var
  Tabs, Stop: Integer;
begin
  Fields.FromPicker.Date := Day(2026, 12, 15);
  // Each of the stops of the header the keys may be left on.
  for Tabs := 1 to 3 do
  begin
    Fields.FromPicker.Day := Day(2026, 12, 15);
    Press(Fields.FromPicker, VK_SPACE);
    for Stop := 1 to Tabs do
      Press(Fields.FromPicker, VK_TAB);
    Press(Fields.FromPicker, VK_ESCAPE);
    PickByKeys(Fields.FromPicker, VK_RIGHT);
    Assert.IsFalse(Fields.FromPicker.IsCalendarOpen, 'after ' + Tabs.ToString);
    Assert.AreEqual<TDate>(Day(2026, 12, 16), Fields.FromPicker.Day, 'after ' + Tabs.ToString);
  end;
end;

procedure TPeriodToolbarTests.Calendar_OpenedByTheMouse_StartsOnTheChosenDay;
begin
  Fields.FromPicker.Date := Day(2026, 12, 15);
  FForm.ActiveControl := Fields.FromPicker;
  // What the button down leaves for the button up: the one of the control would ask for the
  // focus of a window that is not on screen.
  Fields.FromPicker.ControlState := Fields.FromPicker.ControlState + [csClicked];
  Fields.FromPicker.Perform(WM_LBUTTONUP, 0, MakeLParam(10, 10));
  Assert.IsTrue(Fields.FromPicker.IsCalendarOpen);
  Press(Fields.FromPicker, VK_RIGHT);
  Press(Fields.FromPicker, VK_RETURN);
  Assert.AreEqual<TDate>(Day(2026, 12, 16), Fields.FromPicker.Day);
end;

procedure TPeriodToolbarTests.Calendar_IsClosedWhenTheFieldIsDisabled;
begin
  Press(Fields.FromPicker, VK_SPACE);
  Fields.FromPicker.Enabled := False;
  Assert.IsFalse(Fields.FromPicker.IsCalendarOpen);
end;

procedure TPeriodToolbarTests.ClearingByCode_WithTheCalendarOpen_HidesTheClearButton;
begin
  Fields.FromPicker.Day := Day(2026, 12, 15);
  Press(Fields.FromPicker, VK_SPACE);
  Fields.FromPicker.Day := NoDate;
  Assert.AreEqual<TDate>(NoDate, Fields.FromPicker.Day);
  Assert.IsFalse(Fields.FromPicker.ClearButton.Visible);
  Assert.AreEqual(STextPeriodFrom, ScreenReaderText(Fields.FromPicker));
end;

procedure TPeriodToolbarTests.PickerWithoutACalendar_IsToldClearly;
var
  Empty: TComponent;
begin
  Empty := TComponent.Create(nil);
  try
    Assert.WillRaise(
      procedure
      begin
        UI.DatePicker.TCalendarPicker.CalendarOwnedBy(Empty);
      end, EInvalidOperation);
  finally
    Empty.Free;
  end;
end;

procedure TPeriodToolbarTests.DateList_ClosedOnTheSameOption_KeepsTheWaitingDay;
var
  State: TPeriodState;
begin
  State := Default(TPeriodState);
  State.Period.DateField := dfFinished;
  ShowState(State);
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Fields.DateSelect.Combo.OnCloseUp(Fields.DateSelect.Combo);
  Assert.IsTrue(Fields.ApplyTimer.Enabled);
  Assert.AreEqual(0, CountCalls('dateField'));
end;

procedure TPeriodToolbarTests.DateChosen_WithADayWaiting_GivesUpTheWait;
begin
  Fields.FromPicker.Date := Day(2026, 12, 1);
  Fields.DateSelect.Combo.ItemIndex := 1;
  Fields.DateSelect.Combo.OnCloseUp(Fields.DateSelect.Combo);
  Assert.AreEqual(1, CountCalls('dateField:1'));
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodToolbarTests.DisabledFields_DisableTheirLabelsToo;
begin
  Fields.Enabled := False;
  Assert.IsFalse(Fields.FromCaption.Enabled);
  Assert.IsFalse(Fields.ToCaption.Enabled);
end;

procedure TPeriodToolbarTests.Field_InError_HasTheBorderOfTheSelectInError;
var
  Usual: TColor;
begin
  Usual := BorderPixel(Fields.FromPicker);
  Fields.FromPicker.Error := STextValidationPeriodStart;
  Fields.DateSelect.Combo.HasError := True;
  Assert.AreNotEqual(Usual, BorderPixel(Fields.FromPicker));
  Assert.AreEqual(BorderPixel(Fields.DateSelect.Combo), BorderPixel(Fields.FromPicker));
end;

procedure TPeriodToolbarTests.Field_Disabled_LooksLikeTheSelectDisabled;
var
  Usual: Integer;
begin
  Fields.FromPicker.Day := Day(2026, 12, 1);
  Usual := DarkestOfTheValue(Fields.FromPicker);
  Fields.Enabled := False;
  Assert.IsTrue(DarkestOfTheValue(Fields.FromPicker) > Usual, 'the date is muted');
  Assert.AreEqual(BorderPixel(Fields.DateSelect.Combo), BorderPixel(Fields.FromPicker));
  // In error or not.
  Fields.FromPicker.Error := STextValidationPeriodStart;
  Assert.AreEqual(BorderPixel(Fields.DateSelect.Combo), BorderPixel(Fields.FromPicker));
end;

procedure TPeriodToolbarTests.ScreenReader_HearsTheDateAndTheError;
var
  State: TPeriodState;
  Heard: string;
begin
  State := Default(TPeriodState);
  State.Period.Days[peFrom] := Day(2026, 12, 20);
  ShowState(State);
  Heard := STextPeriodFrom + ', ' + Fields.FromPicker.DisplayText;
  Assert.AreEqual(Heard, ScreenReaderText(Fields.FromPicker));
  State.InvalidEnds := [peFrom];
  State.Error := STextValidationPeriodStart + sLineBreak + STextValidationPeriodEnd;
  ShowState(State);
  Assert.AreEqual(Heard + ', ' + STextValidationPeriodStart + ' ' + STextValidationPeriodEnd,
    ScreenReaderText(Fields.FromPicker));
  Assert.AreEqual(STextPeriodTo, ScreenReaderText(Fields.ToPicker));
  ShowState(Default(TPeriodState));
  Assert.AreEqual(STextPeriodFrom, ScreenReaderText(Fields.FromPicker));
end;

{ TPeriodScreenTests }

procedure TPeriodScreenTests.Setup;
begin
  TActivationKey.Release;
  FListBody := TaskAnswer;
  FReportAnswer := '%PDF-1.7 sample';
  FReportStatus := 200;
  FListStatus := 200;
  FListUrl := '';
  FReportUrl := '';
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      Result := Answer(Request);
    end;
  FRunner := TFakeRunner.Create;
  TTestMainForm.Transport := FTransport;
  TTestMainForm.Runner := FRunner;
  TTestMainForm.SettingsFile := TPath.Combine(TPath.GetTempPath,
    TPath.GetGUIDFileName + '.ini');
  TFile.WriteAllText(TTestMainForm.SettingsFile, '[View]'#13#10'Mode=list'#13#10);
  TTestMainForm.DeviceZone := TFakeDeviceZone.Create;
  FForm := TTestMainForm.Create(nil);
end;

procedure TPeriodScreenTests.TearDown;
begin
  TActivationKey.Release;
  FRunner.Discard;
  FreeAndNil(FForm);
  TTestMainForm.Transport := nil;
  TTestMainForm.Runner := nil;
  TTestMainForm.DeviceZone := nil;
  TFile.Delete(TTestMainForm.SettingsFile);
end;

function TPeriodScreenTests.Answer(const Request: THttpRequest): THttpResponse;
begin
  if Request.Url.EndsWith('/auth/login') then
    Exit(Respond(200, LoginAnswer));
  if Request.Url.EndsWith('/time-zones') then
    Exit(Respond(200, '{"data":[{"name":"UTC","offset":"+00:00"}]}'));
  if Request.Url.Contains('/tasks/report') then
  begin
    FReportUrl := Request.Url;
    Exit(Respond(FReportStatus, FReportAnswer));
  end;
  if Request.Url.Contains('/auth/') then
    Exit(Respond(204));
  FListUrl := Request.Url;
  Result := Respond(FListStatus, FListBody);
end;

function TPeriodScreenTests.ListFields: TUIPeriodFields;
begin
  Result := FForm.HomeView.TaskList.Toolbar.PeriodFields;
end;

function TPeriodScreenTests.Report: TReportView;
begin
  Result := FForm.HomeView.ReportScreen;
end;

procedure TPeriodScreenTests.SignIn(Width: Integer);
begin
  FForm.ClientWidth := Width;
  FForm.ClientHeight := 768;
  FForm.OnShow(FForm);
  FForm.LoginView.UserNameInput.Text := 'admin';
  FForm.LoginView.PasswordInput.Text := 'secret';
  FForm.LoginView.SignInButton.Click;
end;

procedure TPeriodScreenTests.OpenReport;
var
  Button: TWinControl;
begin
  Button := FForm.HomeView.TaskList.Toolbar.ReportButton;
  FForm.ActiveControl := Button;
  TButton(Button).Click;
end;

procedure TPeriodScreenTests.Pick(Picker: UI.DatePicker.TCalendarPicker; Year, Month, Day: Word);
begin
  Picker.Date := EncodeDate(Year, Month, Day);
end;

procedure TPeriodScreenTests.Press(Target: TWinControl; Key: Word);
begin
  FForm.ActiveControl := Target;
  Target.Perform(CN_KEYDOWN, Key, 0);
  TActivationKey.Release;
end;

procedure TPeriodScreenTests.Wait(Fields: TUIPeriodFields);
begin
  Fields.ApplyTimer.OnTimer(Fields.ApplyTimer);
end;

procedure TPeriodScreenTests.PickedDays_ReachTheListAfterTheWait;
begin
  SignIn;
  FListUrl := '';
  Pick(ListFields.FromPicker, 2026, 12, 1);
  Pick(ListFields.ToPicker, 2026, 12, 31);
  Assert.AreEqual('', FListUrl, 'before the wait ends');
  Wait(ListFields);
  Assert.Contains(FListUrl, 'dateField=created');
  Assert.Contains(FListUrl, 'dateFrom=2026-12-01');
  Assert.Contains(FListUrl, 'dateTo=2026-12-31');
  ListFields.ToPicker.ClearButton.Click;
  Assert.IsFalse(FListUrl.Contains('dateTo='), 'cleared at once');
end;

procedure TPeriodScreenTests.WrongOrder_IsToldAndNotAsked;
begin
  SignIn;
  Pick(ListFields.FromPicker, 2026, 12, 20);
  Wait(ListFields);
  FListUrl := '';
  Pick(ListFields.ToPicker, 2026, 12, 1);
  Wait(ListFields);
  Assert.AreEqual('', FListUrl);
  Assert.AreEqual(STextValidationPeriodOrder, ListFields.ErrorText.Caption);
  Pick(ListFields.ToPicker, 2026, 12, 21);
  Assert.IsFalse(ListFields.ErrorText.Visible, 'goes as soon as the two agree');
end;

procedure TPeriodScreenTests.FinishedPeriodWithNothing_SaysOnlyDoneHaveADate;
var
  List: TTaskListView;
begin
  SignIn;
  List := FForm.HomeView.TaskList;
  List.Toolbar.StatusSelect.Combo.HandleNeeded;
  List.Toolbar.StatusSelect.Combo.ItemIndex := 1;
  List.Toolbar.StatusSelect.Combo.OnChange(List.Toolbar.StatusSelect.Combo);
  ListFields.DateSelect.Combo.ItemIndex := 1;
  ListFields.DateSelect.Combo.OnChange(ListFields.DateSelect.Combo);
  FListBody := NoTasksAnswer;
  Pick(ListFields.FromPicker, 2026, 12, 1);
  Wait(ListFields);
  Assert.AreEqual(STextPeriodOnlyDone, List.StateBlock.MessageText.Caption);
end;

procedure TPeriodScreenTests.Board_EmptyColumnByFinished_WrapsItsText;
var
  Fields: TUIPeriodFields;
  Column: TControl;
begin
  SignIn(900);
  FForm.HomeView.BoardSegment.Click;
  Fields := FForm.HomeView.Board.Toolbar.PeriodFields;
  Fields.DateSelect.Combo.HandleNeeded;
  Fields.DateSelect.Combo.ItemIndex := 1;
  Fields.DateSelect.Combo.OnChange(Fields.DateSelect.Combo);
  FListBody := NoTasksAnswer;
  Pick(Fields.FromPicker, 2026, 12, 1);
  Wait(Fields);
  Column := FForm.HomeView.Board.TodoColumn.EmptyText;
  Assert.IsTrue(Column.Visible);
  Assert.AreEqual(STextPeriodOnlyDone, TLabel(Column).Caption);
  Assert.IsTrue(TLabel(Column).WordWrap);
end;

procedure TPeriodScreenTests.Report_CopiesThePeriod_AndEnterOnADateGenerates;
begin
  SignIn;
  Pick(ListFields.FromPicker, 2026, 12, 1);
  OpenReport;
  Assert.AreEqual<TDate>(Day(2026, 12, 1), Report.PeriodFields.FromPicker.Day);
  Assert.IsFalse(Report.PeriodFields.ApplyTimer.Enabled, 'filling tells nothing back');
  Press(Report.PeriodFields.FromPicker, VK_RETURN);
  Assert.Contains(FReportUrl, 'dateFrom=2026-12-01');
  Assert.IsFalse(Report.PeriodFields.FromPicker.IsCalendarOpen);
end;

procedure TPeriodScreenTests.Report_WrongPeriod_MakesNoRequestAndFocusesFrom;
begin
  SignIn;
  Pick(ListFields.FromPicker, 2026, 12, 20);
  Pick(ListFields.ToPicker, 2026, 12, 1);
  OpenReport;
  Assert.IsTrue(Report.PeriodFields.ErrorText.Visible, 'on opening');
  Report.GenerateButton.Click;
  Assert.AreEqual('', FReportUrl);
  Assert.IsTrue(FForm.ActiveControl = Report.PeriodFields.FromPicker);
end;

// As Windows gives a key: first as a dialog key, then to the control if nothing took it. The key
// stays down until its key up.
procedure TPeriodScreenTests.Report_HeldEscapeOnTheCalendar_ClosesOnlyTheCalendar;
var
  Picker: UI.DatePicker.TCalendarPicker;

  procedure PressEscape;
  begin
    if Picker.Perform(CN_KEYDOWN, VK_ESCAPE, 0) = 0 then
      Picker.Perform(WM_KEYDOWN, VK_ESCAPE, 0);
  end;

begin
  SignIn;
  OpenReport;
  Picker := Report.PeriodFields.FromPicker;
  FForm.ActiveControl := Picker;
  Picker.Perform(CN_KEYDOWN, VK_SPACE, 0);
  TActivationKey.Release;
  Assert.IsTrue(Picker.IsCalendarOpen);
  PressEscape;
  Assert.IsFalse(Picker.IsCalendarOpen);
  PressEscape;
  Assert.IsTrue(Report.Visible, 'the held key');
  Picker.Perform(WM_KEYUP, VK_ESCAPE, 0);
  PressEscape;
  Assert.IsFalse(Report.Visible);
end;

procedure TPeriodScreenTests.Report_Parts_AreStackedInTheCard;
var
  Fields: TUIPeriodFields;
begin
  SignIn;
  OpenReport;
  Fields := Report.PeriodFields;
  Assert.AreEqual(Report.SortSelect.BoundsRect.Bottom + Space4, Fields.Top);
  Assert.AreEqual(Report.SortSelect.Width, Fields.Width);
  Assert.AreEqual(Fields.Width, Fields.DateSelect.Width);
  Assert.AreEqual((Fields.Width - Space4) div 2, Fields.FromPicker.Width);
  Assert.AreEqual(Fields.FromPicker.Width, Fields.ToPicker.Width);
  Assert.AreEqual(Fields.FromPicker.Top, Fields.ToPicker.Top);
  Assert.AreEqual(Fields.BoundsRect.Bottom + Space4, Report.ZoneSelect.Top);
end;

procedure TPeriodScreenTests.Report_ApiFieldError_StandsUnderTheDates;
begin
  SignIn;
  OpenReport;
  FReportStatus := 400;
  FReportAnswer := FieldAnswer;
  Report.GenerateButton.Click;
  Assert.AreEqual('Invalid date.', Report.PeriodFields.ErrorText.Caption);
  Assert.IsTrue(Report.PeriodFields.ToPicker.HasError);
  Assert.IsFalse(Report.PeriodFields.FromPicker.HasError);
  Assert.IsTrue(FForm.ActiveControl = Report.PeriodFields.ToPicker);
  Assert.IsTrue(Report.ZoneSelect.Top >= Report.PeriodFields.BoundsRect.Bottom);
  Pick(Report.PeriodFields.ToPicker, 2026, 12, 31);
  Assert.IsFalse(Report.PeriodFields.ErrorText.Visible);
end;

procedure TPeriodScreenTests.Report_Generating_DisablesThePeriod;
begin
  SignIn;
  OpenReport;
  FRunner.HoldAnswers := True;
  Report.GenerateButton.Click;
  Assert.IsFalse(Report.PeriodFields.DateSelect.Combo.Enabled);
  Assert.IsFalse(Report.PeriodFields.FromPicker.Enabled);
  Assert.IsFalse(Report.PeriodFields.ToPicker.Enabled);
end;

procedure TPeriodScreenTests.Scaled_KeepsThePeriodInPlace(PPI: Integer);
var
  Fields: TUIPeriodFields;
  Toolbar: TTaskToolbarView;
begin
  SignIn(1024);
  Pick(ListFields.FromPicker, 2026, 12, 1);
  FForm.ScaleForPPI(PPI);
  Toolbar := FForm.HomeView.TaskList.Toolbar;
  Fields := Toolbar.PeriodFields;
  Assert.AreEqual(MulDiv(HeightControl, PPI, 96), Fields.FromPicker.Height);
  Assert.AreEqual(MulDiv(WidthDate, PPI, 96), Fields.FromPicker.Width);
  Assert.AreEqual(MulDiv(WidthDateClear, PPI, 96), Fields.FromPicker.ClearButton.Width);
  Assert.IsTrue(Fields.FromPicker.ClearButton.BoundsRect.Right < Fields.FromPicker.Width);
  Assert.IsTrue(Toolbar.ClearButton.Left >= Fields.BoundsRect.Right);
  Assert.IsTrue(Fields.ToPicker.BoundsRect.Right <= Fields.Width);
end;

procedure TPeriodScreenTests.Enter_OnADate_RetriesAFailedLoad;
begin
  SignIn;
  FListStatus := 500;
  Pick(ListFields.FromPicker, 2026, 12, 1);
  Wait(ListFields);
  FListStatus := 200;
  FListUrl := '';
  Press(ListFields.FromPicker, VK_RETURN);
  Assert.Contains(FListUrl, 'dateFrom=2026-12-01');
end;

procedure TPeriodScreenTests.Board_WrongPeriod_IsShownAndMovesTheColumnsDown;
var
  Fields: TUIPeriodFields;
  Column: TControl;
  Top: Integer;
begin
  SignIn;
  FForm.HomeView.BoardSegment.Click;
  Fields := FForm.HomeView.Board.Toolbar.PeriodFields;
  Column := FForm.HomeView.Board.TodoColumn;
  Top := ScreenBounds(Column).Top;
  Pick(Fields.FromPicker, 2026, 12, 20);
  Pick(Fields.ToPicker, 2026, 12, 1);
  Wait(Fields);
  Assert.AreEqual(STextValidationPeriodOrder, Fields.ErrorText.Caption);
  Assert.AreEqual(Top + Space1 + LineHeightCaption, Integer(ScreenBounds(Column).Top));
end;

procedure TPeriodScreenTests.Board_Left_GivesUpTheWait;
var
  Fields: TUIPeriodFields;
begin
  SignIn;
  FForm.HomeView.BoardSegment.Click;
  Fields := FForm.HomeView.Board.Toolbar.PeriodFields;
  Pick(Fields.FromPicker, 2026, 12, 1);
  FForm.HomeView.ListSegment.Click;
  Assert.IsFalse(Fields.ApplyTimer.Enabled);
end;

procedure TPeriodScreenTests.Report_EnterOnTheDateSelect_Generates;
begin
  SignIn;
  OpenReport;
  Press(Report.PeriodFields.DateSelect.Combo, VK_RETURN);
  Report.PeriodFields.DateSelect.Combo.Perform(WM_KEYDOWN, VK_RETURN, 0);
  Assert.Contains(FReportUrl, '/tasks/report');
end;

procedure TPeriodScreenTests.Report_DateChosen_IsSent;
var
  Combo: TComboBox;
begin
  SignIn;
  OpenReport;
  Combo := Report.PeriodFields.DateSelect.Combo;
  Combo.ItemIndex := 1;
  Combo.OnCloseUp(Combo);
  Pick(Report.PeriodFields.FromPicker, 2026, 12, 1);
  Report.GenerateButton.Click;
  Assert.Contains(FReportUrl, 'dateField=finished');
end;

procedure TPeriodScreenTests.Report_ClearedDay_IsNotSent;
begin
  SignIn;
  Pick(ListFields.FromPicker, 2026, 12, 1);
  Pick(ListFields.ToPicker, 2026, 12, 31);
  OpenReport;
  Report.PeriodFields.ToPicker.ClearButton.Click;
  Report.GenerateButton.Click;
  Assert.Contains(FReportUrl, 'dateFrom=2026-12-01');
  Assert.IsFalse(FReportUrl.Contains('dateTo='));
end;

procedure TPeriodScreenTests.Report_AfterTheWait_TellsAWrongPeriodAndMovesTheFieldsBelow;
begin
  SignIn;
  OpenReport;
  Pick(Report.PeriodFields.FromPicker, 2026, 12, 20);
  Pick(Report.PeriodFields.ToPicker, 2026, 12, 1);
  Wait(Report.PeriodFields);
  Assert.AreEqual(STextValidationPeriodOrder, Report.PeriodFields.ErrorText.Caption);
  Assert.AreEqual(Report.PeriodFields.BoundsRect.Bottom + Space4, Report.ZoneSelect.Top);
end;

procedure TPeriodScreenTests.Report_ApiRefusalOfFrom_MarksAndFocusesFrom;
begin
  SignIn;
  OpenReport;
  FReportStatus := 400;
  FReportAnswer := FieldAnswer.Replace('dateTo', 'dateFrom');
  Report.GenerateButton.Click;
  Assert.AreEqual('Invalid date.', Report.PeriodFields.ErrorText.Caption);
  Assert.IsTrue(Report.PeriodFields.FromPicker.HasError);
  Assert.IsFalse(Report.PeriodFields.ToPicker.HasError);
  Assert.IsTrue(FForm.ActiveControl = Report.PeriodFields.FromPicker);
end;

procedure TPeriodScreenTests.Report_ApiRefusalOfDate_MarksAndFocusesTheSelect;
begin
  SignIn;
  OpenReport;
  FReportStatus := 400;
  FReportAnswer := FieldAnswer.Replace('dateTo', 'dateField');
  Report.GenerateButton.Click;
  Assert.AreEqual('Invalid date.', Report.PeriodFields.DateSelect.Error);
  Assert.IsTrue(FForm.ActiveControl = Report.PeriodFields.DateSelect.Combo);
end;

procedure TPeriodScreenTests.Report_Generating_GivesUpTheWait;
begin
  SignIn;
  OpenReport;
  Pick(Report.PeriodFields.FromPicker, 2026, 12, 1);
  FRunner.HoldAnswers := True;
  Report.GenerateButton.Click;
  Assert.IsFalse(Report.PeriodFields.ApplyTimer.Enabled);
end;

procedure TPeriodScreenTests.Report_Left_GivesUpTheWait;
begin
  SignIn;
  OpenReport;
  Pick(Report.PeriodFields.FromPicker, 2026, 12, 1);
  Report.BackButton.Click;
  Assert.IsFalse(Report.PeriodFields.ApplyTimer.Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TPeriodToolbarTests);
  TDUnitX.RegisterTestFixture(TPeriodScreenTests);

end.
