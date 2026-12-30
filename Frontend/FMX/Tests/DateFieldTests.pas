/// <summary> Typing on the date fields of the period filter: whatever the field went through
/// before, the keys give the date they spell, or one that is said to be wrong. </summary>
unit DateFieldTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types,
  FMX.Controls, FMX.Forms, FMX.Platform, System.Rtti, Models.Period, Controllers.TaskFilters,
  Views.PeriodFilter, UI.DateField, FMX.Clipboard, FMX.Surfaces;

type
  /// <summary> What happened to the field before the date was typed. </summary>
  TFieldHistory = (fhFresh, fhDeleted, fhClearButton, fhClearFilters, fhClickedStart,
    fhClickedMiddle, fhClickedEnd, fhLeftHalfTyped, fhAlreadyFull);

  [TestFixture]
  TDateFieldTests = class
  private
    FWindow: TForm;
    FView: TPeriodFilterView;
    FSettings: TFormatSettings;
    FReported: TDate;
    procedure NoteTyped(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure NoteCleared(PeriodEnd: TPeriodEnd);
    procedure Open(const Format: string; Today: TDate);
    procedure Close;
    function Field: TUIDateField;
    procedure SendKey(Key: Word; KeyChar: WideChar = #0);
    procedure TypeText(const Keys: string);
    procedure ClickAt(X: Single);
    procedure CheckSelection(SelStart, SelLength: Integer; const Text, Step: string);
    procedure Paste(const Value: string);
    procedure PasteFrom(const Clipboard: IFMXExtendedClipboardService);
    procedure CheckBackgroundIsHidden(Control: TStyledControl; const Part: string);
    procedure Undergo(History: TFieldHistory);
    procedure CheckEntry(const Keys: string; History: TFieldHistory; const Expected: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary> An empty Expected stands for an impossible date. </summary>
    [Test]
    [TestCase('full', 'dd/MM/yyyy,16/04/2025,2025-04-16')]
    [TestCase('no separators', 'dd/MM/yyyy,16042025,2025-04-16')]
    [TestCase('day 31', 'dd/MM/yyyy,31/12/2026,2026-12-31')]
    [TestCase('leap day', 'dd/MM/yyyy,29/02/2028,2028-02-29')]
    [TestCase('leap day, no separators', 'dd/MM/yyyy,29022028,2028-02-29')]
    [TestCase('the day of today', 'dd/MM/yyyy,5/1/2026,2026-01-05')]
    [TestCase('single digits', 'dd/MM/yyyy,1/2/2026,2026-02-01')]
    [TestCase('no such day', 'dd/MM/yyyy,31/02/2026,')]
    [TestCase('no leap day', 'dd/MM/yyyy,29/02/2027,')]
    [TestCase('month first', 'MM/dd/yyyy,04/16/2025,2025-04-16')]
    [TestCase('month first, no separators', 'MM/dd/yyyy,04162025,2025-04-16')]
    [TestCase('month first, day 31', 'MM/dd/yyyy,12/31/2026,2026-12-31')]
    [TestCase('month first, leap day', 'MM/dd/yyyy,02/29/2028,2028-02-29')]
    [TestCase('month first, single digits', 'MM/dd/yyyy,1/2/2026,2026-01-02')]
    [TestCase('month first, no such day', 'MM/dd/yyyy,02/31/2026,')]
    [TestCase('year first', 'yyyy-MM-dd,2025-04-16,2025-04-16')]
    [TestCase('year first, no separators', 'yyyy-MM-dd,20250416,2025-04-16')]
    [TestCase('year first, day 31', 'yyyy-MM-dd,2026-12-31,2026-12-31')]
    [TestCase('year first, leap day', 'yyyy-MM-dd,2028-02-29,2028-02-29')]
    [TestCase('year first, single digits', 'yyyy-MM-dd,2026-1-2,2026-01-02')]
    [TestCase('year first, no such day', 'yyyy-MM-dd,2026-02-31,')]
    procedure Keys_GiveTheDateTheySpell(const Format, Keys, Expected: string);
    [Test]
    procedure AHalfTypedDate_IsNoDateToApply;
    [Test]
    procedure OnePartOfAFullDate_IsChangedByDigitsAndArrows;
    [Test]
    procedure ThePartBeingTyped_IsSelected;
    [Test]
    [TestCase('empty, left', '6,0')]
    [TestCase('empty, middle', '45,0')]
    [TestCase('empty, right', '95,0')]
    procedure AClickOnAnEmptyField_SelectsItsFirstPart(X, SelStart: Integer);
    [Test]
    [TestCase('day', '8,0,2')]
    [TestCase('month', '35,3,2')]
    [TestCase('year', '70,6,4')]
    procedure AClickOnAFullDate_SelectsThePartClicked(X, SelStart, SelLength: Integer);
    [Test]
    procedure TheArrows_GoAroundAtTheLargestValues;
    [Test]
    procedure ThereIsNoDayAndNoMonthZero;
    [Test]
    procedure APastedDateOfTheFormatOfTheField_IsTaken;
    [Test]
    [TestCase('other format', '2026-04-16')]
    [TestCase('no such day', '31/02/2026')]
    [TestCase('year missing', '16/04')]
    [TestCase('words', '16/04/2026 at noon')]
    [TestCase('two dates', '16/04/2026 17/04/2026')]
    [TestCase('nothing', '')]
    procedure AnyOtherPastedText_ChangesNothing(const Pasted: string);
    [Test]
    procedure APastedImage_IsLeftOnTheClipboard;
    [Test]
    procedure ARefusedPaste_LetsThePartBeingTypedGoOn;
    [Test]
    procedure ARefusedPaste_KeepsASeparatorAlreadyObeyed;
    [Test]
    procedure QuotedWordsOfTheFormat_ArePassedOver;
    [Test]
    procedure TheBoxOfTheFieldIsTheOnlyBackground;
    [Test]
    [TestCase('impossible', '1000-01-01')]
    [TestCase('half typed', '0001-01-01')]
    procedure ADayItCannotShow_LeavesNoOlderDate(const Entry: string);
    [Test]
    procedure EachKey_StartsTheWaitAgain;
    [Test]
    procedure TheIcon_OpensTheCalendar_AndClosesIt;
    [Test]
    procedure TheCalendarOfAnEmptyField_OpensOnToday;
    [Test]
    procedure Enter_ClosesAnOpenCalendar;
    [Test]
    procedure TheFocus_IsShownOnTheBorder;
    [Test]
    procedure AYearOfTwoDigits_IsTypedInThisCentury_AndPickedWhole;
  end;

implementation

uses
  System.DateUtils, System.TypInfo, System.Math, DUnitX.Exceptions, UI.ActivationKey, UI.Theme;

type
  TControlAccess = class(TControl);

  /// <summary> Holds a text, or an image when HoldsImage: a surface asked for is one the
  /// caller would have to free. </summary>
  TFakeClipboard = class(TInterfacedObject, IFMXClipboardService, IFMXExtendedClipboardService)
  private
    FLent: TBitmapSurface;
  public
    Content: string;
    HoldsImage: Boolean;
    destructor Destroy; override;
    function HandedASurface: Boolean;
    function GetClipboard: TValue;
    procedure SetClipboard(Value: TValue);
    function HasText: Boolean;
    function GetText: string;
    procedure SetText(const Value: string; IsSensitive: Boolean = False);
    function HasImage: Boolean;
    function GetImage: TBitmapSurface;
    procedure SetImage(const Value: TBitmapSurface);
    procedure RegisterCustomFormat(const AFormatName: string);
    function IsCustomFormatRegistered(const AFormatName: string): Boolean;
    procedure UnregisterCustomFormat(const AFormatName: string);
    function HasCustomFormat(const AFormatName: string): Boolean;
    function GetCustomFormat(const AFormatName: string; const AStream: TStream): Boolean;
    procedure SetCustomFormat(const AFormatName: string; const AStream: TStream);
  end;

  /// <summary> Counts the timers asked to the platform: a timer that starts again is a new
  /// one. </summary>
  TCountingTimers = class(TInterfacedObject, IFMXTimerService)
  public
    Started: Integer;
    function CreateTimer(Interval: Integer; TimerFunc: TTimerProc): TFmxHandle;
    function DestroyTimer(Timer: TFmxHandle): Boolean;
    function GetTick: Double;
  end;

function TCountingTimers.CreateTimer(Interval: Integer; TimerFunc: TTimerProc): TFmxHandle;
begin
  Inc(Started);
  Result := Started;
end;

function TCountingTimers.DestroyTimer(Timer: TFmxHandle): Boolean;
begin
  Result := True;
end;

function TCountingTimers.GetTick: Double;
begin
  Result := 0;
end;

destructor TFakeClipboard.Destroy;
begin
  FLent.Free;
  inherited;
end;

function TFakeClipboard.HandedASurface: Boolean;
begin
  Result := FLent <> nil;
end;

function TFakeClipboard.GetClipboard: TValue;
begin
  if not HoldsImage then
    Exit(Content);
  FreeAndNil(FLent);
  FLent := TBitmapSurface.Create;
  Result := FLent;
end;

procedure TFakeClipboard.SetClipboard(Value: TValue);
begin
  Content := Value.ToString;
end;

function TFakeClipboard.HasText: Boolean;
begin
  Result := not HoldsImage and (Content <> '');
end;

function TFakeClipboard.GetText: string;
begin
  Result := Content;
end;

procedure TFakeClipboard.SetText(const Value: string; IsSensitive: Boolean);
begin
  Content := Value;
end;

function TFakeClipboard.HasImage: Boolean;
begin
  Result := HoldsImage;
end;

function TFakeClipboard.GetImage: TBitmapSurface;
begin
  Result := GetClipboard.AsType<TBitmapSurface>;
end;

procedure TFakeClipboard.SetImage(const Value: TBitmapSurface);
begin
  HoldsImage := True;
end;

procedure TFakeClipboard.RegisterCustomFormat(const AFormatName: string);
begin
end;

function TFakeClipboard.IsCustomFormatRegistered(const AFormatName: string): Boolean;
begin
  Result := False;
end;

procedure TFakeClipboard.UnregisterCustomFormat(const AFormatName: string);
begin
end;

function TFakeClipboard.HasCustomFormat(const AFormatName: string): Boolean;
begin
  Result := False;
end;

function TFakeClipboard.GetCustomFormat(const AFormatName: string;
  const AStream: TStream): Boolean;
begin
  Result := False;
end;

procedure TFakeClipboard.SetCustomFormat(const AFormatName: string; const AStream: TStream);
begin
end;

// The focus of the field is on this control.
function InputOf(Field: TUIDateField): TControl;
begin
  Result := Field.Input;
end;

procedure SetToday(Field: TUIDateField; Today: TDate);
begin
  Field.Today := Today;
end;

function IsoText(Day: TDate): string;
begin
  if Day = NoDate then
    Result := 'no date'
  else
    Result := FormatDateTime('yyyy"-"mm"-"dd', Day);
end;

procedure TDateFieldTests.Setup;
begin
  FSettings := FormatSettings;
  TActivationKey.Release;
end;

procedure TDateFieldTests.TearDown;
begin
  Close;
  FormatSettings := FSettings;
  TActivationKey.Release;
end;

procedure TDateFieldTests.NoteTyped(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  FReported := Day;
end;

procedure TDateFieldTests.NoteCleared(PeriodEnd: TPeriodEnd);
begin
  FReported := NoDate;
end;

procedure TDateFieldTests.Open(const Format: string; Today: TDate);
var
  PeriodEnd: TPeriodEnd;
  Each: TUIDateField;
begin
  Close;
  // The fields read the format of the machine when they are created.
  FormatSettings.ShortDateFormat := Format;
  if Format.Contains('-') then
    FormatSettings.DateSeparator := '-'
  else
    FormatSettings.DateSeparator := '/';
  FReported := NoDate;
  // A real window, which is never shown, gives the fields focus.
  FWindow := TForm.CreateNew(nil);
  // The pointer reaches only what is inside the window.
  FWindow.ClientWidth := 600;
  FWindow.ClientHeight := 400;
  FView := TPeriodFilterView.Create(nil);
  FView.Parent := FWindow;
  FView.Arrange(paRow, 0, 16, False);
  FView.OnTyped := NoteTyped;
  FView.OnCleared := NoteCleared;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
  begin
    Each := FView.FromField;
    if PeriodEnd = peTo then
      Each := FView.ToField;
    SetToday(Each, Today);
    // A window that is not shown styles a control only when asked to.
    TStyledControl(InputOf(Each)).ApplyStyleLookup;
  end;
end;

procedure TDateFieldTests.Close;
begin
  if FWindow = nil then
    Exit;
  FWindow.Focused := nil;
  FView.Parent := nil;
  FreeAndNil(FView);
  FreeAndNil(FWindow);
  // The styles are let go by a queued call, which the tests do not pump.
  CheckSynchronize;
end;

function TDateFieldTests.Field: TUIDateField;
begin
  Result := FView.FromField;
end;

procedure TDateFieldTests.SendKey(Key: Word; KeyChar: WideChar);
begin
  TControlAccess(InputOf(Field)).KeyDown(Key, KeyChar, []);
  TActivationKey.Release;
end;

procedure TDateFieldTests.TypeText(const Keys: string);
var
  Digit: Char;
begin
  for Digit in Keys do
    SendKey(0, Digit);
end;

// Through the window, so that the events come in the order of a real click.
procedure TDateFieldTests.ClickAt(X: Single);
var
  Point: TPointF;
begin
  Point := InputOf(Field).LocalToAbsolute(PointF(X, InputOf(Field).Height / 2));
  FWindow.MouseDown(TMouseButton.mbLeft, [ssLeft], Point.X, Point.Y);
  FWindow.MouseUp(TMouseButton.mbLeft, [], Point.X, Point.Y);
end;

procedure TDateFieldTests.CheckSelection(SelStart, SelLength: Integer; const Text, Step: string);
begin
  Assert.AreEqual(Text, Field.TextBox.Text, Step);
  Assert.AreEqual(SelStart, Field.TextBox.SelStart, 'start, ' + Step);
  Assert.AreEqual(SelLength, Field.TextBox.SelLength, 'length, ' + Step);
end;

procedure TDateFieldTests.Paste(const Value: string);
var
  Clipboard: TFakeClipboard;
  Holding: IFMXExtendedClipboardService;
begin
  Clipboard := TFakeClipboard.Create;
  Holding := Clipboard;
  Clipboard.Content := Value;
  PasteFrom(Holding);
end;

// The clipboard of the user is never touched.
procedure TDateFieldTests.PasteFrom(const Clipboard: IFMXExtendedClipboardService);
var
  Plain: IFMXClipboardService;
  Extended: IFMXExtendedClipboardService;
  Key: Word;
  KeyChar: WideChar;
begin
  Assert.IsTrue(TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService, Plain));
  Assert.IsTrue(TPlatformServices.Current.SupportsPlatformService(IFMXExtendedClipboardService,
    Extended));
  TPlatformServices.Current.RemovePlatformService(IFMXClipboardService);
  TPlatformServices.Current.RemovePlatformService(IFMXExtendedClipboardService);
  TPlatformServices.Current.AddPlatformService(IFMXClipboardService,
    Clipboard as IFMXClipboardService);
  TPlatformServices.Current.AddPlatformService(IFMXExtendedClipboardService, Clipboard);
  try
    Key := vkV;
    KeyChar := #0;
    TControlAccess(InputOf(Field)).KeyDown(Key, KeyChar, [ssCtrl]);
  finally
    TPlatformServices.Current.RemovePlatformService(IFMXClipboardService);
    TPlatformServices.Current.RemovePlatformService(IFMXExtendedClipboardService);
    TPlatformServices.Current.AddPlatformService(IFMXClipboardService, Plain);
    TPlatformServices.Current.AddPlatformService(IFMXExtendedClipboardService, Extended);
  end;
end;

// Asked for an image, the platform hands a new surface that nothing here would free.
procedure TDateFieldTests.APastedImage_IsLeftOnTheClipboard;
var
  Clipboard: TFakeClipboard;
  Holding: IFMXExtendedClipboardService;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  Clipboard := TFakeClipboard.Create;
  Holding := Clipboard;
  Clipboard.HoldsImage := True;
  PasteFrom(Holding);
  Assert.IsFalse(Clipboard.HandedASurface);
  Assert.AreEqual('__/__/____', Field.TextBox.Text);
end;

procedure TDateFieldTests.ARefusedPaste_LetsThePartBeingTypedGoOn;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('1');
  Paste('tomorrow');
  TypeText('6');
  Assert.AreEqual('16/__/____', Field.TextBox.Text);
end;

procedure TDateFieldTests.ARefusedPaste_KeepsASeparatorAlreadyObeyed;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('10112026');
  InputOf(FView.ToField).SetFocus;
  Field.Input.SetFocus;
  TypeText('16');
  Paste('tomorrow');
  TypeText('/04');
  Assert.AreEqual('16/04/2026', Field.TextBox.Text);
end;

// A quoted word holds letters of the format, which are not parts of the date.
procedure TDateFieldTests.QuotedWordsOfTheFormat_ArePassedOver;
begin
  Open('dd ''de'' MM ''de'' yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  Assert.AreEqual('__  __  ____', Field.TextBox.Text);
  TypeText('16042026');
  Assert.AreEqual('2026-04-16', IsoText(Field.Day));
  Assert.AreEqual('16  04  2026', Field.TextBox.Text);
end;

procedure TDateFieldTests.CheckBackgroundIsHidden(Control: TStyledControl; const Part: string);
var
  Found: TControl;
begin
  Assert.IsTrue(Control.FindStyleResource<TControl>(Part, Found), Control.Name + ' has ' + Part);
  Assert.IsFalse(Found.Visible, Control.Name + ': ' + Part);
end;

procedure TDateFieldTests.Undergo(History: TFieldHistory);
var
  State: TPeriodState;
begin
  if History in [fhClickedStart, fhClickedMiddle, fhClickedEnd] then
  begin
    case History of
      fhClickedStart: ClickAt(10);
      fhClickedMiddle: ClickAt(45);
    else
      ClickAt(95);
    end;
    Exit;
  end;
  InputOf(Field).SetFocus;
  case History of
    fhAlreadyFull:
      begin
        State := Default(TPeriodState);
        State.Period.Days[peFrom] := EncodeDate(2025, 11, 23);
        FView.ShowState(State);
      end;
    fhDeleted:
      begin
        TypeText('1');
        SendKey(vkDelete);
      end;
    fhClearButton:
      begin
        TypeText('2511');
        TControlAccess(Field.ClearArea).Click;
      end;
    fhClearFilters:
      begin
        TypeText('2511');
        FView.ShowState(Default(TPeriodState));
        FReported := NoDate;
      end;
    fhLeftHalfTyped:
      begin
        TypeText('2');
        InputOf(FView.ToField).SetFocus;
        InputOf(Field).SetFocus;
      end;
  end;
end;

procedure TDateFieldTests.CheckEntry(const Keys: string; History: TFieldHistory;
  const Expected: string);
var
  Context: string;
  Day: TDate;
begin
  Undergo(History);
  TypeText(Keys);
  Day := Field.Day;
  Context := Format('%s after %s: %s', [Keys,
    GetEnumName(TypeInfo(TFieldHistory), Ord(History)), IsoText(Day)]);
  if Expected <> '' then
    Assert.AreEqual(Expected, IsoText(Day), Context)
  else
    // Said to be wrong by the screen: a whole date, which no period takes.
    Assert.IsTrue((Day <> NoDate) and (YearOf(Day) >= 1000) and
      ((Day < FirstPeriodDay) or (Day > LastPeriodDay)), 'impossible date, ' + Context);
  Assert.AreEqual(IsoText(Day), IsoText(FReported), 'told, ' + Context);
end;

procedure TDateFieldTests.Keys_GiveTheDateTheySpell(const Format, Keys, Expected: string);
var
  Today: TDate;
  History: TFieldHistory;
  Failures: string;
begin
  Failures := '';
  for Today in TArray<TDate>.Create(EncodeDate(2026, 2, 10), EncodeDate(2026, 4, 10),
    EncodeDate(2026, 1, 5)) do
    for History := Low(TFieldHistory) to High(TFieldHistory) do
    begin
      Open(Format, Today);
      try
        CheckEntry(Keys, History, Expected);
      except
        on Failure: ETestFailure do
          if not Failures.Contains(Failure.Message) then
            Failures := Failures + Failure.Message + '; ';
      end;
    end;
  Assert.AreEqual('', Failures);
end;

procedure TDateFieldTests.AHalfTypedDate_IsNoDateToApply;
const
  // Also whole years below 1000, whatever day and month they come with.
  Entries: array[0..6] of string = ('1', '16', '16/04', '16/04/2', '16/04/202', '16/04/0999',
    '35/12/0999');
var
  Entry: string;
  Period: TPeriod;
begin
  for Entry in Entries do
  begin
    Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
    Undergo(fhFresh);
    TypeText(Entry);
    Period := Default(TPeriod);
    Period.Days[peFrom] := Field.Day;
    Assert.IsTrue((Field.Day = NoDate) or Period.IsHalfTyped, Entry + ': ' + IsoText(Field.Day));
    Period.Days[peFrom] := FReported;
    Assert.IsTrue((FReported = NoDate) or Period.IsHalfTyped, 'told after ' + Entry);
  end;
end;

procedure TDateFieldTests.OnePartOfAFullDate_IsChangedByDigitsAndArrows;
var
  State: TPeriodState;

  procedure Check(const Expected, Step: string);
  begin
    Assert.AreEqual(Expected, IsoText(Field.Day), Step);
    Assert.AreEqual(Expected, IsoText(FReported), 'told, ' + Step);
  end;

begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  State := Default(TPeriodState);
  State.Period.Days[peFrom] := EncodeDate(2026, 12, 15);
  FView.ShowState(State);
  InputOf(Field).SetFocus;
  TypeText('20');
  Check('2026-12-20', 'day typed');
  TypeText('03');
  Check('2026-03-20', 'month typed, the next part');
  TypeText('2027');
  Check('2027-03-20', 'year typed');
  SendKey(vkDown);
  Check('2026-03-20', 'year down');
  SendKey(vkLeft);
  SendKey(vkUp);
  Check('2026-04-20', 'month up');
  SendKey(vkLeft);
  SendKey(vkDown);
  Check('2026-04-19', 'day down');
  TypeText('51');
  SendKey(vkRight);
  Check('2026-01-05', 'single digits, then arrows');
  SendKey(vkLeft);
  SendKey(vkDown);
  Check('2026-12-05', 'month down, around');
  SendKey(vkLeft);
  TypeText('31');
  SendKey(vkLeft);
  SendKey(vkLeft);
  SendKey(vkRight);
  SendKey(vkDown);
  Check('2026-11-30', 'the month arrows keep the day inside the month');
end;

procedure TDateFieldTests.ThePartBeingTyped_IsSelected;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  CheckSelection(0, 2, '__/__/____', 'focused');
  TypeText('1');
  CheckSelection(0, 2, '1_/__/____', 'one digit');
  TypeText('6');
  CheckSelection(3, 2, '16/__/____', 'day done');
  TypeText('/04/20');
  CheckSelection(6, 4, '16/04/20__', 'year half typed');
  InputOf(FView.ToField).SetFocus;
  ClickAt(35);
  CheckSelection(3, 2, '16/04/20__', 'month clicked');
end;

procedure TDateFieldTests.AClickOnAnEmptyField_SelectsItsFirstPart(X, SelStart: Integer);
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  ClickAt(X);
  Assert.IsTrue(Field.Input.IsFocused);
  CheckSelection(SelStart, 2, '__/__/____', 'clicked');
  // Again with the focus already there.
  ClickAt(X);
  CheckSelection(SelStart, 2, '__/__/____', 'clicked again');
end;

procedure TDateFieldTests.AClickOnAFullDate_SelectsThePartClicked(X, SelStart, SelLength: Integer);
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('16042026');
  InputOf(FView.ToField).SetFocus;
  ClickAt(X);
  CheckSelection(SelStart, SelLength, '16/04/2026', 'clicked');
end;

procedure TDateFieldTests.TheArrows_GoAroundAtTheLargestValues;

  procedure Up(const Expected: string);
  begin
    SendKey(vkUp);
    Assert.AreEqual(Expected, Field.TextBox.Text);
  end;

begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('31129999');
  SendKey(vkHome);
  Up('01/12/9999');
  SendKey(vkRight);
  Up('01/01/9999');
  SendKey(vkRight);
  Up('01/01/0001');
end;

procedure TDateFieldTests.ThereIsNoDayAndNoMonthZero;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('00');
  Assert.AreEqual('0_/__/____', Field.TextBox.Text, 'day');
  TypeText('500');
  Assert.AreEqual('05/0_/____', Field.TextBox.Text, 'month');
end;

procedure TDateFieldTests.APastedDateOfTheFormatOfTheField_IsTaken;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  Paste(' 16/04/2025'#13#10);
  Assert.AreEqual('2025-04-16', IsoText(Field.Day));
  Assert.AreEqual('2025-04-16', IsoText(FReported), 'told');
  Assert.AreEqual('16/04/2025', Field.TextBox.Text);
end;

procedure TDateFieldTests.AnyOtherPastedText_ChangesNothing(const Pasted: string);
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('1011');
  FReported := NoDate;
  Paste(Pasted);
  Assert.AreEqual('10/11/____', Field.TextBox.Text);
  Assert.AreEqual('no date', IsoText(FReported), 'nothing told');
  // What was typed is still there to be finished.
  TypeText('2026');
  Assert.AreEqual('2026-11-10', IsoText(Field.Day), 'finished');
end;

procedure TDateFieldTests.TheBoxOfTheFieldIsTheOnlyBackground;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Calendar.ApplyStyleLookup;
  CheckBackgroundIsHidden(Field.TextBox, 'background');
  CheckBackgroundIsHidden(Field.Calendar, 'background');
  CheckBackgroundIsHidden(Field.Calendar, 'arrow');
end;

procedure TDateFieldTests.EachKey_StartsTheWaitAgain;
var
  Platform: IFMXTimerService;
  Counting: TCountingTimers;
  Fake: IFMXTimerService;
  Digit: Char;
  Before: Integer;
begin
  Assert.IsTrue(TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, Platform));
  Counting := TCountingTimers.Create;
  Fake := Counting;
  TPlatformServices.Current.RemovePlatformService(IFMXTimerService);
  TPlatformServices.Current.AddPlatformService(IFMXTimerService, Fake);
  try
    Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
    Field.Input.SetFocus;
    for Digit in '16042026' do
    begin
      Before := Counting.Started;
      TypeText(Digit);
      Assert.AreEqual(Before + 1, Counting.Started, 'digit ' + Digit);
    end;
    Before := Counting.Started;
    SendKey(vkUp);
    Assert.AreEqual(Before + 1, Counting.Started, 'arrow');
    Close;
  finally
    TPlatformServices.Current.RemovePlatformService(IFMXTimerService);
    TPlatformServices.Current.AddPlatformService(IFMXTimerService, Platform);
  end;
end;

procedure TDateFieldTests.TheIcon_OpensTheCalendar_AndClosesIt;

  procedure Press;
  begin
    Field.CalendarArea.OnMouseDown(Field.CalendarArea, TMouseButton.mbLeft, [ssLeft], 4, 4);
  end;

  procedure Release;
  begin
    TControlAccess(Field.CalendarArea).Click;
  end;

begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Assert.IsTrue(Field.CalendarArea.HitTest and Field.CalendarArea.Visible);
  Press;
  Release;
  Assert.IsTrue(Field.Calendar.IsPickerOpened, 'first click');
  Assert.IsTrue(Field.Input.IsFocused);
  Press;
  Release;
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'second click');
  // The platform may close the calendar between the press and the release.
  Press;
  Release;
  Press;
  Field.Calendar.ClosePicker;
  Release;
  Assert.IsFalse(Field.Calendar.IsPickerOpened, 'not opened again');
end;

procedure TDateFieldTests.TheCalendarOfAnEmptyField_OpensOnToday;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  SendKey(0, ' ');
  Assert.IsTrue(Field.Calendar.IsPickerOpened);
  Assert.AreEqual('2026-04-10', IsoText(Field.Calendar.Date));
  Assert.AreEqual('no date', IsoText(Field.Day), 'nothing chosen');
end;

procedure TDateFieldTests.Enter_ClosesAnOpenCalendar;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  Field.Calendar.OpenPicker;
  Assert.IsTrue(Field.Calendar.IsPickerOpened);
  SendKey(vkReturn);
  Assert.IsFalse(Field.Calendar.IsPickerOpened);
end;

procedure TDateFieldTests.TheFocus_IsShownOnTheBorder;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  Assert.IsTrue(Field.Box.Stroke.Color = ColorBorderStrong, 'before');
  Field.Input.SetFocus;
  Assert.IsTrue(Field.Box.Stroke.Color = ColorPrimary, 'entered');
  InputOf(FView.ToField).SetFocus;
  Assert.IsTrue(Field.Box.Stroke.Color = ColorBorderStrong, 'left');
end;

// The calendar of a phone has no first day, and its format may show two digits of the year.
procedure TDateFieldTests.AYearOfTwoDigits_IsTypedInThisCentury_AndPickedWhole;
begin
  Open('dd/MM/yy', EncodeDate(2026, 4, 10));
  Field.Input.SetFocus;
  TypeText('160425');
  Assert.AreEqual('2025-04-16', IsoText(Field.Day), 'typed');
  Field.Calendar.Date := EncodeDate(1998, 5, 10);
  Assert.AreEqual('1998-05-10', IsoText(Field.Day), 'picked');
  Assert.AreEqual('1998-05-10', IsoText(FReported), 'told');
  Assert.AreEqual('10/05/98', Field.TextBox.Text);
  InputOf(FView.ToField).SetFocus;
  Field.Input.SetFocus;
  SendKey(vkRight);
  SendKey(vkRight);
  SendKey(vkUp);
  Assert.AreEqual('1999-05-10', IsoText(Field.Day), 'year up');
end;

procedure TDateFieldTests.ADayItCannotShow_LeavesNoOlderDate(const Entry: string);
var
  State: TPeriodState;
  Given: TFormatSettings;
begin
  Open('dd/MM/yyyy', EncodeDate(2026, 4, 10));
  State := Default(TPeriodState);
  State.Period.Days[peFrom] := EncodeDate(2026, 12, 10);
  FView.ShowState(State);
  Given := TFormatSettings.Invariant;
  Given.DateSeparator := '-';
  Given.ShortDateFormat := 'yyyy-MM-dd';
  State.Period.Days[peFrom] := StrToDate(Entry, Given);
  FView.ShowState(State);
  Assert.AreEqual('__/__/____', Field.TextBox.Text);
  Assert.IsFalse(Field.ClearArea.Visible);
end;

initialization
  TDUnitX.RegisterTestFixture(TDateFieldTests);

end.
