/// <summary> A date that may be left empty, with its label: design system section 3.16. With a
/// keyboard it is typed part by part on a text of its own, and the date edit of the platform
/// only shows the calendar; on a phone the date edit is the field. </summary>
unit UI.DateField;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Controls.Presentation,
  FMX.Forms, FMX.Layouts, FMX.DateTimeCtrls, FMX.Edit, FMX.Objects, FMX.StdCtrls, UI.DateTyping;

type
  /// <summary> The date edit opens its calendar when the finger lifts, also at the end of a
  /// scroll that began on it. This one opens only after a tap. It keeps the name of the class
  /// it extends, which is the one the .fmx asks for. </summary>
  TDateEdit = class(FMX.DateTimeCtrls.TDateEdit)
  private
    FPressedAt: TPointF;
    FHasScrolled: Boolean;
  protected
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
  public
    function CanUsePicker: Boolean; override;
  end;

  TUIDateField = class(TFrame)
    CaptionText: TText;
    Box: TRectangle;
    Calendar: TDateEdit;
    TextBox: TEdit;
    Placeholder: TText;
    CalendarIcon: TPath;
    CalendarArea: TLayout;
    ClearArea: TLayout;
    ClearIcon: TPath;
    procedure CalendarStyled(Sender: TObject);
    procedure CalendarChanged(Sender: TObject);
    procedure TextBoxStyled(Sender: TObject);
    procedure TextBoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Single);
    procedure InputEntered(Sender: TObject);
    procedure InputExited(Sender: TObject);
    procedure InputKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
    procedure CalendarAreaMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Single);
    procedure CalendarAreaClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
  private
    FTyping: TDateTyping;
    FToday: TDate;
    FUsesTyping: Boolean;
    FWasCalendarOpen: Boolean;
    FHasError: Boolean;
    FHasFocus: Boolean;
    FIsSetting: Boolean;
    FIsTouch: Boolean;
    FOnTyped: TNotifyEvent;
    FOnCleared: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    procedure ApplyTheme;
    procedure HideStyleParts(Control: TStyledControl; const Names: array of string);
    procedure ClearByUser;
    procedure PasteByUser;
    procedure SubmitByUser;
    procedure OpenCalendar;
    procedure ToggleCalendar;
    function TypeKey(Key: Word; KeyChar: WideChar): Boolean;
    procedure NotifyTyped;
    procedure ShowParts;
    procedure ShowOnCalendar;
    procedure ShowOnTextBox;
    procedure PlaceParts;
    procedure UpdateBorder;
    function CurrentDay: TDate;
    function GetInput: TControl;
    function GetDay: TDate;
    procedure SetDay(Value: TDate);
    procedure SetHasError(Value: Boolean);
    procedure SetUsesTyping(Value: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Setup(const Caption, ClearName: string);
    /// <summary> Takes this width. Where a tap opens the calendar, a narrow screen gives the
    /// clear button the room of a finger, in the place of the calendar icon. </summary>
    procedure Arrange(AvailableWidth: Single; IsTouch: Boolean);
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
    /// <summary> What takes the focus of the field. </summary>
    property Input: TControl read GetInput;
    /// <summary> NoDate when empty; see Models.Period for a date half typed or impossible.
    /// Setting it is not told back, and one of those two empties a field that holds another.
    /// </summary>
    property Day: TDate read GetDay write SetDay;
    /// <summary> Where the calendar of an empty field opens. Zero is the day of the machine.
    /// </summary>
    property Today: TDate read FToday write FToday;
    /// <summary> Set by the platform: false where there is no keyboard to type on. </summary>
    property UsesTyping: Boolean read FUsesTyping write SetUsesTyping;
    property HasError: Boolean read FHasError write SetHasError;
    /// <summary> The user typed, stepped or picked: once for each key. </summary>
    property OnTyped: TNotifyEvent read FOnTyped write FOnTyped;
    property OnCleared: TNotifyEvent read FOnCleared write FOnCleared;
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.DateUtils, System.Character, FMX.Graphics, FMX.Platform, FMX.Clipboard,
  Models.Period, UI.Theme, UI.Icons, UI.Controls, UI.ActivationKey;

const
  // How far a finger may move and still be tapping.
  TapSlop = 8;
  HasKeyboard = {$IF DEFINED(ANDROID) OR DEFINED(IOS)}False{$ELSE}True{$ENDIF};

// Measured on the form: the field moves with the finger while the page scrolls.
procedure TDateEdit.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FPressedAt := LocalToAbsolute(PointF(X, Y));
  inherited;
end;

procedure TDateEdit.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FHasScrolled := FPressedAt.Distance(LocalToAbsolute(PointF(X, Y))) > TapSlop;
  try
    inherited;
  finally
    FHasScrolled := False;
  end;
end;

function TDateEdit.CanUsePicker: Boolean;
begin
  Result := not FHasScrolled and inherited;
end;

constructor TUIDateField.Create(AOwner: TComponent);
begin
  inherited;
  FTyping := TDateTyping.Create(FormatSettings.ShortDateFormat, FormatSettings.DateSeparator);
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the input from the Tab key.
  Box.TabOrder := 0;
  ApplyTheme;
  SetUsesTyping(HasKeyboard);
end;

destructor TUIDateField.Destroy;
begin
  FTyping.Free;
  inherited;
end;

function TUIDateField.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIDateField.ApplyTheme;
begin
  DisabledOpacity := UI.Theme.DisabledOpacity;
  CaptionText.TextSettings.Font.Size := FontSizeLabel;
  CaptionText.TextSettings.FontColor := ColorText;
  Box.Fill.Color := ColorSurface;
  Calendar.StyledSettings := Calendar.StyledSettings -
    [TStyledSetting.Size, TStyledSetting.FontColor];
  Calendar.TextSettings.Font.Size := FontSizeBody;
  TextBox.StyledSettings := TextBox.StyledSettings -
    [TStyledSetting.Size, TStyledSetting.FontColor];
  TextBox.TextSettings.Font.Size := FontSizeBody;
  Placeholder.TextSettings.Font.Size := FontSizeBody;
  Placeholder.TextSettings.FontColor := ColorTextMuted;
  Placeholder.Text := FTyping.Text;
  SetIcon(CalendarIcon, IconEvent, ColorTextMuted);
  SetIcon(ClearIcon, IconClose, ColorTextMuted);
  UpdateBorder;
end;

procedure TUIDateField.Setup(const Caption, ClearName: string);
begin
  CaptionText.Text := Caption;
  Calendar.Hint := Caption;
  TextBox.Hint := Caption;
  ClearArea.Hint := ClearName;
  ClearArea.ShowHint := True;
end;

// Typed, the date edit stays under the text: its calendar opens where the field is.
procedure TUIDateField.SetUsesTyping(Value: Boolean);
begin
  FUsesTyping := Value;
  TextBox.Visible := Value;
  CalendarArea.Visible := Value;
  Calendar.HitTest := not Value;
  Calendar.CanFocus := not Value;
  Calendar.TabStop := not Value;
  if Value then
    Calendar.TextSettings.FontColor := TAlphaColors.Null
  else
    Calendar.TextSettings.FontColor := ColorText;
  ShowParts;
end;

procedure TUIDateField.Arrange(AvailableWidth: Single; IsTouch: Boolean);
begin
  FIsTouch := IsTouch;
  SetBounds(Position.X, Position.Y, AvailableWidth, CaptionText.Height + Box.Margins.Top +
    Box.Height);
  ShowParts;
end;

procedure TUIDateField.PlaceParts;
var
  IconLeft: Single;
begin
  IconLeft := Width - Space2 - SizeIcon;
  CalendarIcon.SetBounds(IconLeft, (Box.Height - SizeIcon) / 2, SizeIcon, SizeIcon);
  CalendarArea.SetBounds(IconLeft - Space1, 0, Width - IconLeft + Space1, Box.Height);
  if FIsTouch and not FUsesTyping then
    ClearArea.SetBounds(Width - TouchTargetMin, 0, TouchTargetMin, Box.Height)
  else
    ClearArea.SetBounds(IconLeft - WidthDateClear, 0, WidthDateClear, Box.Height);
  ClearIcon.SetBounds((ClearArea.Width - SizeIconDateClear) / 2,
    (ClearArea.Height - SizeIconDateClear) / 2, SizeIconDateClear, SizeIconDateClear);
end;

// What depends on what was typed or picked.
procedure TUIDateField.ShowParts;
begin
  ShowOnCalendar;
  ShowOnTextBox;
  ClearArea.Visible := not FTyping.IsEmpty;
  CalendarIcon.Visible := FUsesTyping or not (FIsTouch and ClearArea.Visible);
  Placeholder.Visible := not FUsesTyping and Calendar.IsEmpty and (Calendar.Text = '');
  PlaceParts;
end;

procedure TUIDateField.ShowOnCalendar;
var
  Shown: TDate;
begin
  Shown := Day;
  FIsSetting := True;
  try
    if IsCalendarDay(Shown) then
      Calendar.Date := Shown
    else
      Calendar.Date := CurrentDay;
    // The same date as the one it had changes nothing by itself.
    Calendar.IsEmpty := not IsCalendarDay(Shown);
  finally
    FIsSetting := False;
  end;
end;

procedure TUIDateField.ShowOnTextBox;
begin
  TextBox.Text := FTyping.Text;
  if FTyping.IsEmpty then
    TextBox.TextSettings.FontColor := ColorTextMuted
  else
    TextBox.TextSettings.FontColor := ColorText;
  if not FHasFocus then
    Exit;
  TextBox.SelStart := FTyping.SelectionStart;
  TextBox.SelLength := FTyping.SelectionLength;
end;

procedure TUIDateField.UpdateBorder;
begin
  ShowFieldBorder(Box, FHasFocus, FHasError);
end;

function TUIDateField.CurrentDay: TDate;
begin
  if FToday = 0 then
    Result := System.SysUtils.Date
  else
    Result := FToday;
end;

function TUIDateField.GetInput: TControl;
begin
  if FUsesTyping then
    Result := TextBox
  else
    Result := Calendar;
end;

function TUIDateField.GetDay: TDate;
begin
  Result := FTyping.Day(CurrentDay);
end;

// The same day keeps what is typed, which may say more than the day does.
procedure TUIDateField.SetDay(Value: TDate);
begin
  if Value = Day then
    Exit;
  // A day the field cannot show empties it: an older date is never left on screen.
  if IsCalendarDay(Value) then
    FTyping.SetDate(Value)
  else
    FTyping.Clear;
  ShowParts;
end;

procedure TUIDateField.SetHasError(Value: Boolean);
begin
  FHasError := Value;
  UpdateBorder;
end;

procedure TUIDateField.NotifyTyped;
begin
  if Assigned(FOnTyped) then
    FOnTyped(Self);
end;

// Nothing to clear tells nothing, so what another field is waiting to apply still waits.
procedure TUIDateField.ClearByUser;
begin
  if FTyping.IsEmpty then
    Exit;
  FTyping.Clear;
  ShowParts;
  if Assigned(FOnCleared) then
    FOnCleared(Self);
end;

// Only a date written as the field writes it; the field stays as it is for any other text.
// Only text is asked for: an image would come as a surface to free.
procedure TUIDateField.PasteByUser;
var
  Clipboard: IFMXExtendedClipboardService;
begin
  if not TPlatformServices.Current.SupportsPlatformService(IFMXExtendedClipboardService,
    Clipboard) or not Clipboard.HasText or
    not FTyping.TryPaste(Clipboard.GetText, CurrentDay) then
    Exit;
  ShowParts;
  NotifyTyped;
end;

// The pointer does not give the focus to the clear button: it goes to the field. On a phone
// nothing opens with that.
procedure TUIDateField.ClearClick(Sender: TObject);
begin
  Input.SetFocus;
  ClearByUser;
end;

function TUIDateField.CloseCalendar: Boolean;
begin
  Result := Calendar.IsPickerOpened;
  if Result then
    Calendar.ClosePicker;
end;

// An empty field opens on the day it is now.
procedure TUIDateField.OpenCalendar;
begin
  ShowOnCalendar;
  Calendar.OpenPicker;
end;

procedure TUIDateField.ToggleCalendar;
begin
  if not CloseCalendar then
    OpenCalendar;
end;

// The pointer closes an open calendar by itself, which may happen before the click is heard.
procedure TUIDateField.CalendarAreaMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  FWasCalendarOpen := Calendar.IsPickerOpened;
end;

procedure TUIDateField.CalendarAreaClick(Sender: TObject);
begin
  Input.SetFocus;
  if FWasCalendarOpen then
    CloseCalendar
  else
    OpenCalendar;
  FWasCalendarOpen := False;
end;

procedure TUIDateField.HideStyleParts(Control: TStyledControl; const Names: array of string);
var
  Name: string;
  Part: TControl;
begin
  for Name in Names do
    if Control.FindStyleResource<TControl>(Name, Part) then
      Part.Visible := False;
end;

// The box is the border of this field, and the calendar icon stands for the arrow.
procedure TUIDateField.CalendarStyled(Sender: TObject);
begin
  HideStyleParts(Calendar, ['background', 'arrow']);
end;

procedure TUIDateField.TextBoxStyled(Sender: TObject);
begin
  HideStyleParts(TextBox, ['background']);
end;

procedure TUIDateField.CalendarChanged(Sender: TObject);
begin
  if FIsSetting or Calendar.IsEmpty or (DateOf(Calendar.Date) = Day) then
    Exit;
  FTyping.SetDate(DateOf(Calendar.Date));
  ShowParts;
  NotifyTyped;
end;

// An empty field is typed from its first part wherever it was clicked. Heard at the release,
// after the edit has placed its own caret and selection, which the click comes before.
procedure TUIDateField.TextBoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  if FTyping.IsEmpty then
    FTyping.GoToStart
  else
    FTyping.GoToChar(TextBox.CaretPosition);
  ShowOnTextBox;
end;

procedure TUIDateField.InputEntered(Sender: TObject);
begin
  FHasFocus := True;
  FTyping.GoToStart;
  ShowOnTextBox;
  UpdateBorder;
end;

procedure TUIDateField.InputExited(Sender: TObject);
begin
  FHasFocus := False;
  FTyping.Commit;
  ShowOnTextBox;
  UpdateBorder;
  CloseCalendar;
end;

procedure TUIDateField.SubmitByUser;
begin
  FTyping.Commit;
  ShowOnTextBox;
  CloseCalendar;
  if TActivationKey.Press and Assigned(FOnSubmitKey) then
    FOnSubmitKey(Self);
end;

// The keys that write on the text. False for the others, such as Tab.
function TUIDateField.TypeKey(Key: Word; KeyChar: WideChar): Boolean;
begin
  Result := True;
  if KeyChar.IsDigit then
    FTyping.TypeDigit(KeyChar)
  else if (KeyChar > ' ') and not KeyChar.IsLetter then
    FTyping.TypeSeparator
  else
    case Key of
      vkLeft: FTyping.Move(-1);
      vkRight: FTyping.Move(1);
      vkHome: FTyping.GoToStart;
      vkEnd: FTyping.GoToEnd;
      vkUp: FTyping.Step(1, CurrentDay);
      vkDown: FTyping.Step(-1, CurrentDay);
    else
      Result := False;
    end;
  if not Result then
    Exit;
  ShowParts;
  // Each digit and each step starts the wait again, also when the day is the same.
  if KeyChar.IsDigit or (Key = vkUp) or (Key = vkDown) then
    NotifyTyped;
end;

// Heard before the control itself handles the key.
procedure TUIDateField.InputKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if (Key = vkDelete) or (Key = vkBack) then
    ClearByUser
  else if FUsesTyping and (Key = vkV) and (Shift = [ssCtrl]) then
    PasteByUser
  else if KeyChar = ' ' then
  begin
    if TActivationKey.Press then
      ToggleCalendar;
  end
  // Key stays for the control, which ends what it was doing with it.
  else if Key = vkReturn then
  begin
    SubmitByUser;
    KeyChar := #0;
    Exit;
  end
  else if Key = vkEscape then
  begin
    if not CloseCalendar then
      Exit;
  end
  // Nothing else is written on the field.
  else if not (FUsesTyping and TypeKey(Key, KeyChar)) and (KeyChar < ' ') then
    Exit;
  Key := 0;
  KeyChar := #0;
end;

end.
