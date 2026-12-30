/// <summary> The date field of design system section 3.16: the standard calendar picker, painted
/// as our fields, with a clear button and our keys. The calendar that opens is the standard one.
/// </summary>
unit UI.DatePicker;

// The class has the name of the VCL one: a .dfm holds a plain TCalendarPicker, which the IDE opens
// without a package, and at run time this one is created. In a uses clause this unit must come
// after Vcl.WinXCalendars, or the VCL class is the one seen.

interface

uses
  System.Classes, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.Graphics, Vcl.WinXCalendars, UI.Button;

type
  TCalendarPicker = class(Vcl.WinXCalendars.TCalendarPicker)
  private
    FClearButton: TButton;
    FCalendar: TCustomCalendarView;
    FStandardCalendarChanged: TNotifyEvent;
    FAccessibleName: string;
    FError: string;
    FIsShowingDay: Boolean;
    FOnDayPicked: TNotifyEvent;
    FOnCleared: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    procedure HookCalendar;
    procedure CreateClearButton;
    procedure CalendarChanged(Sender: TObject);
    procedure FocusChosenDay;
    procedure DayChanged(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure ClearByUser;
    procedure PlaceClearButton;
    procedure ShowDayParts;
    procedure NameForScreenReader;
    procedure SetError(const Value: string);
    function GetDay: TDate;
    procedure SetDay(Value: TDate);
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
    procedure WMLButtonUp(var Message: TWMLButtonUp); message WM_LBUTTONUP;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure WMSize(var Message: TWMSize); message WM_SIZE;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The names a screen reader hears: of the field, followed by its date and its
    /// error, and of its clear button. </summary>
    procedure Setup(const AccessibleName, ClearName: string);
    /// <summary> The calendar a picker drops down, which it owns. </summary>
    class function CalendarOwnedBy(Owner: TComponent): TCustomCalendarView;
    function IsCalendarOpen: Boolean;
    /// <summary> As the field writes it: the short date of the machine, empty without a day.
    /// </summary>
    function DisplayText: string;
    /// <summary> NoDate when empty. Setting it tells nothing. </summary>
    property Day: TDate read GetDay write SetDay;
    /// <summary> Draws the field as one in error; empty takes it back. </summary>
    property Error: string read FError write SetError;
    function HasError: Boolean;
    property ClearButton: TButton read FClearButton;
    /// <summary> The user chose a day of the calendar. </summary>
    property OnDayPicked: TNotifyEvent read FOnDayPicked write FOnDayPicked;
    /// <summary> The user emptied the field, by its button or by the keys. </summary>
    property OnCleared: TNotifyEvent read FOnCleared write FOnCleared;
    /// <summary> Enter on the closed field, which does not open it. </summary>
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, Models.Period, UI.Theme, UI.Drawing, UI.Controls, UI.Icons,
  UI.ActivationKey;

type
  TControlAccess = class(TControl);
  TCalendarViewAccess = class(TCustomCalendarView);

const
  // The header text, its two arrows and the days.
  CalendarStops = 4;

constructor TCalendarPicker.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crHandPoint;
  DoubleBuffered := True;
  // What the button paints around itself.
  TControlAccess(Self).Color := ToColor(ColorSurface);
  TextHint := '';
  MinYear := YearOf(FirstPeriodDay);
  MaxYear := YearOf(LastPeriodDay);
  // The first two limit what is picked, these what is shown.
  FirstYear := MinYear;
  LastYear := MaxYear;
  OnChange := DayChanged;
  HookCalendar;
  CreateClearButton;
end;

class function TCalendarPicker.CalendarOwnedBy(Owner: TComponent): TCustomCalendarView;
var
  Index: Integer;
begin
  for Index := 0 to Owner.ComponentCount - 1 do
    if Owner.Components[Index] is TCustomCalendarView then
      Exit(TCustomCalendarView(Owner.Components[Index]));
  raise EInvalidOperation.Create('The calendar of the date picker was not found.');
end;

// The picker hears of the choice on the calendar before we do.
procedure TCalendarPicker.HookCalendar;
begin
  FCalendar := CalendarOwnedBy(Self);
  FStandardCalendarChanged := TCalendarViewAccess(FCalendar).OnChange;
  TCalendarViewAccess(FCalendar).OnChange := CalendarChanged;
end;

procedure TCalendarPicker.CreateClearButton;
begin
  FClearButton := TButton.Create(Self);
  FClearButton.Parent := Self;
  FClearButton.TabStop := False;
  FClearButton.Visible := False;
  FClearButton.OnClick := ClearClick;
end;

procedure TCalendarPicker.Setup(const AccessibleName, ClearName: string);
begin
  FAccessibleName := AccessibleName;
  NameForScreenReader;
  FClearButton.SetupIcon(btIcon, IconClose, ClearName, ClearName);
  FClearButton.IconSize := SizeIconDateClear;
end;

// The standard calendar takes a second pick of the chosen day for no day, and leaves the picker
// empty without a word. The day is put back, which also closes the calendar.
procedure TCalendarPicker.CalendarChanged(Sender: TObject);
begin
  if IsCalendarOpen and (TCalendarViewAccess(FCalendar).SelectionCount = 0) and not IsEmpty then
    TCalendarViewAccess(FCalendar).Date := Date
  else
    FStandardCalendarChanged(Sender);
end;

// The arrows of the standard calendar start at the first day of the grid until it is told that
// it has the focus, and then at the day or header they were left on in an earlier opening.
procedure TCalendarPicker.FocusChosenDay;
var
  Grid: TCalendarViewViewInfoBase;
  Stop: Integer;
begin
  if not IsCalendarOpen then
    Exit;
  Grid := FCalendar.NeedCurrentViewInfo;
  if IsEmpty then
    Grid.FocusedDate := System.SysUtils.Date
  else
    Grid.FocusedDate := Date;
  FCalendar.Perform(CM_FOCUSCHANGED, 0, LPARAM(FCalendar));
  // Tab is the only way the calendar offers from its header back to the days.
  for Stop := 2 to CalendarStops do
    if not Grid.CellsInfo.Focused then
      FCalendar.Perform(CN_KEYDOWN, VK_TAB, 0);
end;

// A click opens the calendar.
procedure TCalendarPicker.WMLButtonUp(var Message: TWMLButtonUp);
begin
  inherited;
  FocusChosenDay;
end;

function TCalendarPicker.IsCalendarOpen: Boolean;
begin
  Result := FCalendar.HandleAllocated and IsWindowVisible(FCalendar.Handle);
end;

procedure TCalendarPicker.DayChanged(Sender: TObject);
begin
  ShowDayParts;
  if not FIsShowingDay and not IsEmpty and Assigned(FOnDayPicked) then
    FOnDayPicked(Self);
end;

function TCalendarPicker.GetDay: TDate;
begin
  if IsEmpty then
    Result := NoDate
  else
    Result := Date;
end;

procedure TCalendarPicker.SetDay(Value: TDate);
begin
  if Value = Day then
    Exit;
  FIsShowingDay := True;
  try
    if Value = NoDate then
      IsEmpty := True
    else
      Date := Value;
  finally
    FIsShowingDay := False;
  end;
  // The standard control tells no change when it empties with its calendar open.
  ShowDayParts;
end;

procedure TCalendarPicker.ShowDayParts;
begin
  PlaceClearButton;
  NameForScreenReader;
end;

// The window text is the accessible name of a control with no role of its own.
procedure TCalendarPicker.NameForScreenReader;
var
  Heard: string;
begin
  Heard := FAccessibleName;
  if not IsEmpty then
    Heard := Heard + ', ' + DisplayText;
  if HasError then
    Heard := Heard + ', ' + FError.Replace(sLineBreak, ' ');
  Text := Heard;
end;

procedure TCalendarPicker.ClearByUser;
begin
  CloseUp(False);
  if IsEmpty then
    Exit;
  Day := NoDate;
  if Assigned(FOnCleared) then
    FOnCleared(Self);
end;

procedure TCalendarPicker.ClearClick(Sender: TObject);
begin
  // Before the button goes away with the focus on it.
  FocusIfPossible(Self);
  ClearByUser;
end;

procedure TCalendarPicker.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) or (Key = VK_BACK) then
  begin
    Key := 0;
    ClearByUser;
  end
  else if (Key = VK_ESCAPE) and IsCalendarOpen then
  begin
    Key := 0;
    CloseUp(False);
  end
  else
  begin
    inherited;
    // Alt+Down opens.
    if ssAlt in Shift then
      FocusChosenDay;
  end;
end;

// Enter submits where the standard control opens the calendar. A held key acts once, also the one
// that picked a day and closed the calendar. The Escape of an open calendar is left to go on as a
// plain key: the form has to see it, to know that it is held.
procedure TCalendarPicker.CNKeyDown(var Message: TWMKeyDown);
var
  WasOpen, IsNewPress: Boolean;
begin
  if (Message.CharCode = VK_ESCAPE) and IsCalendarOpen then
    Exit;
  if (Message.CharCode <> VK_RETURN) and (Message.CharCode <> VK_SPACE) then
  begin
    inherited;
    Exit;
  end;
  WasOpen := IsCalendarOpen;
  IsNewPress := TActivationKey.Press;
  Message.Result := 1;
  if not IsNewPress then
    Exit;
  if (Message.CharCode = VK_RETURN) and not WasOpen then
  begin
    if Assigned(FOnSubmitKey) then
      FOnSubmitKey(Self);
  end
  else
  begin
    inherited;
    if not WasOpen then
      FocusChosenDay;
  end;
  Message.Result := 1;
end;

procedure TCalendarPicker.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  if not Enabled then
    CloseUp(False);
  FClearButton.Enabled := Enabled;
  Invalidate;
end;

function TCalendarPicker.HasError: Boolean;
begin
  Result := FError <> '';
end;

procedure TCalendarPicker.SetError(const Value: string);
begin
  FError := Value;
  NameForScreenReader;
  Invalidate;
end;

// Beside the calendar icon, inside the border.
procedure TCalendarPicker.PlaceClearButton;
var
  Edge, ButtonWidth: Integer;
begin
  if FClearButton = nil then
    Exit;
  Edge := ScaleValue(FocusWidth);
  ButtonWidth := ScaleValue(WidthDateClear);
  FClearButton.SetBounds(Width - ScaleValue(Space2 + SizeIcon) - ButtonWidth, Edge, ButtonWidth,
    Height - 2 * Edge);
  FClearButton.Visible := not IsEmpty;
  Invalidate;
end;

procedure TCalendarPicker.WMSize(var Message: TWMSize);
begin
  inherited;
  PlaceClearButton;
end;

procedure TCalendarPicker.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

function TCalendarPicker.DisplayText: string;
begin
  if IsEmpty then
    Result := ''
  else
    DateTimeToString(Result, DateFormat, Date);
end;

procedure TCalendarPicker.Paint;
var
  Area: TRect;
  Border: TAlphaColor;
  BorderSize, IconSize: Integer;
  Value: string;
begin
  Area := ClientRect;
  Canvas.Brush.Color := TControlAccess(Parent).Color;
  Canvas.FillRect(Area);
  Border := ColorBorderStrong;
  if not Enabled then
    Border := ColorBorder;
  BorderSize := UI.Theme.BorderWidth;
  if Focused then
  begin
    Border := ColorPrimary;
    BorderSize := FocusWidth;
  end;
  // A disabled field looks disabled, in error or not, as the selects do.
  if HasError and Enabled then
  begin
    Border := ColorDanger;
    BorderSize := FocusWidth;
  end;
  DrawSurface(Canvas.Handle, Area, ScaleValue(RadiusMd), ColorSurface, Border,
    ScaleValue(BorderSize));
  IconSize := ScaleValue(SizeIcon);
  DrawIcon(Canvas.Handle, Bounds(Area.Right - IconSize - ScaleValue(Space2),
    (Area.Height - IconSize) div 2, IconSize, IconSize), IconEvent, ColorTextMuted);
  Inc(Area.Left, ScaleValue(Space2));
  Dec(Area.Right, IconSize + ScaleValue(Space2 + WidthDateClear));
  Value := DisplayText;
  Canvas.Font := Font;
  Canvas.Font.Height := -ScaleValue(FontSizeBody);
  Canvas.Font.Color := ToColor(ColorText);
  if not Enabled then
    Canvas.Font.Color := ToColor(ColorTextMuted);
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(Value), Length(Value), Area,
    DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TCalendarPicker.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  // Or the arrows of the closed field would take the focus to another control.
  Message.Result := Message.Result or DLGC_WANTARROWS;
end;

end.
