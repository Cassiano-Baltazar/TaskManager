/// <summary> The three fields of the period, design system section 4.12: Date, From and To, with
/// the error and the note under the two dates. In one row over the tasks, stacked on the Report
/// screen. It only shows and forwards, and waits for the dates to settle. </summary>
unit UI.PeriodFields;

interface

uses
  System.Classes, Winapi.Windows, Winapi.Messages, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.WinXCalendars, UI.WrapLabel, UI.Select, UI.DatePicker, Models.Period,
  Controllers.TaskFilters;

type
  TDateFieldChosenEvent = procedure(Value: TDateField) of object;
  TDayPickedEvent = procedure(PeriodEnd: TPeriodEnd; Day: TDate) of object;
  TDayClearedEvent = procedure(PeriodEnd: TPeriodEnd) of object;

  TUIPeriodFields = class(TFrame)
    DateSelect: TUISelect;
    FromCaption: TStaticText;
    FromPicker: TCalendarPicker;
    ToCaption: TStaticText;
    ToPicker: TCalendarPicker;
    ErrorIcon: TPaintBox;
    ErrorText: TLabel;
    NoteText: TLabel;
    ApplyTimer: TTimer;
    procedure ApplyTimerTimer(Sender: TObject);
    procedure ErrorIconPaint(Sender: TObject);
  private
    FState: TPeriodState;
    FRefusals: array[TPeriodEnd] of string;
    FIsStacked: Boolean;
    FOnDateFieldChosen: TDateFieldChosenEvent;
    FOnDayPicked: TDayPickedEvent;
    FOnDayCleared: TDayClearedEvent;
    FOnSettle: TNotifyEvent;
    FOnSubmit: TNotifyEvent;
    FOnResized: TNotifyEvent;
    procedure ApplyTheme;
    procedure WireParts;
    function Picker(PeriodEnd: TPeriodEnd): TCalendarPicker;
    function EndOf(Sender: TObject): TPeriodEnd;
    function ErrorCaption: string;
    procedure ShowMessages;
    procedure Rearrange;
    procedure Place(AvailableWidth: Integer);
    procedure PlaceDate(PeriodEnd: TPeriodEnd; Left, Top, FieldWidth: Integer);
    function PlaceError(Top: Integer): Integer;
    function PlaceNote(Top: Integer): Integer;
    procedure DateFieldChanged(Sender: TObject);
    procedure DayPicked(Sender: TObject);
    procedure DayCleared(Sender: TObject);
    procedure Submitted(Sender: TObject);
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The frame must be on a window: the options go to the combo box itself.
    /// </summary>
    procedure Setup;
    /// <summary> Date, From and To side by side, at their own widths. </summary>
    procedure ArrangeRow;
    /// <summary> Date over From and To, which share the width. </summary>
    procedure ArrangeStacked(AvailableWidth: Integer);
    /// <summary> Fills the fields, which tells nothing back. </summary>
    procedure ShowState(const State: TPeriodState);
    /// <summary> What the API refused about one day; empty takes it back. </summary>
    procedure ShowRefusal(PeriodEnd: TPeriodEnd; const Text: string);
    /// <summary> Gives up a wait for the dates to settle. </summary>
    procedure StopWaiting;
    property OnDateFieldChosen: TDateFieldChosenEvent read FOnDateFieldChosen
      write FOnDateFieldChosen;
    property OnDayPicked: TDayPickedEvent read FOnDayPicked write FOnDayPicked;
    property OnDayCleared: TDayClearedEvent read FOnDayCleared write FOnDayCleared;
    /// <summary> The wait after a picked day ended. </summary>
    property OnSettle: TNotifyEvent read FOnSettle write FOnSettle;
    /// <summary> Enter on one of the two dates. </summary>
    property OnSubmit: TNotifyEvent read FOnSubmit write FOnSubmit;
    /// <summary> A message came or went, and the height with it. </summary>
    property OnResized: TNotifyEvent read FOnResized write FOnResized;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.Math, Vcl.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing,
  UI.Controls, UI.Icons;

const
  HeightFields = LineHeightLabel + Space1 + HeightControl;

constructor TUIPeriodFields.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
  WireParts;
end;

procedure TUIPeriodFields.ApplyTheme;

  procedure StyleText(Text: TLabel; Size: Integer; Color: TColor);
  begin
    Text.Font.Height := -ScaleValue(Size);
    Text.Font.Color := Color;
  end;

begin
  // The name of the group for a screen reader.
  Text := STextPeriodLabel;
  FromCaption.Caption := STextPeriodFrom;
  ToCaption.Caption := STextPeriodTo;
  FromCaption.Font.Height := -ScaleValue(FontSizeLabel);
  FromCaption.Font.Color := ToColor(ColorText);
  ToCaption.Font.Height := FromCaption.Font.Height;
  ToCaption.Font.Color := FromCaption.Font.Color;
  StyleText(ErrorText, FontSizeCaption, ToColor(ColorDanger));
  StyleText(NoteText, FontSizeCaption, ToColor(ColorTextMuted));
  FromPicker.Setup(STextPeriodFrom, STextPeriodClearFrom);
  ToPicker.Setup(STextPeriodTo, STextPeriodClearTo);
end;

procedure TUIPeriodFields.WireParts;
var
  PeriodEnd: TPeriodEnd;
begin
  DateSelect.OnChanged := DateFieldChanged;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
  begin
    Picker(PeriodEnd).OnDayPicked := DayPicked;
    Picker(PeriodEnd).OnCleared := DayCleared;
    Picker(PeriodEnd).OnSubmitKey := Submitted;
  end;
end;

procedure TUIPeriodFields.Setup;
begin
  DateSelect.Setup(STextPeriodField, DateFieldCaptions);
end;

function TUIPeriodFields.Picker(PeriodEnd: TPeriodEnd): TCalendarPicker;
begin
  if PeriodEnd = peFrom then
    Result := FromPicker
  else
    Result := ToPicker;
end;

function TUIPeriodFields.EndOf(Sender: TObject): TPeriodEnd;
begin
  if Sender = FromPicker then
    Result := peFrom
  else
    Result := peTo;
end;

procedure TUIPeriodFields.ArrangeRow;
begin
  FIsStacked := False;
  Place(ScaleValue(WidthDateKind + Space4 + WidthDate + Space4 + WidthDate));
end;

procedure TUIPeriodFields.ArrangeStacked(AvailableWidth: Integer);
begin
  FIsStacked := True;
  Place(AvailableWidth);
end;

procedure TUIPeriodFields.Rearrange;
var
  OldHeight: Integer;
begin
  OldHeight := Height;
  Place(Width);
  if (Height <> OldHeight) and Assigned(FOnResized) then
    FOnResized(Self);
end;

procedure TUIPeriodFields.Place(AvailableWidth: Integer);
var
  Gap, DatesLeft, DatesTop, DateWidth, Bottom: Integer;
begin
  Gap := ScaleValue(Space4);
  if FIsStacked then
  begin
    DateSelect.Arrange(AvailableWidth);
    DateSelect.SetBounds(0, 0, AvailableWidth, DateSelect.Height);
    DatesLeft := 0;
    DatesTop := DateSelect.Height + Gap;
    DateWidth := (AvailableWidth - Gap) div 2;
  end
  else
  begin
    DateSelect.Arrange(ScaleValue(WidthDateKind));
    DateSelect.SetBounds(0, 0, DateSelect.Width, DateSelect.Height);
    DatesLeft := DateSelect.Width + Gap;
    DatesTop := 0;
    DateWidth := ScaleValue(WidthDate);
  end;
  PlaceDate(peFrom, DatesLeft, DatesTop, DateWidth);
  PlaceDate(peTo, DatesLeft + DateWidth + Gap, DatesTop, DateWidth);
  Bottom := PlaceNote(PlaceError(DatesTop + ScaleValue(HeightFields)));
  SetBounds(Left, Top, AvailableWidth, Bottom);
end;

procedure TUIPeriodFields.PlaceDate(PeriodEnd: TPeriodEnd; Left, Top, FieldWidth: Integer);
var
  Caption: TStaticText;
begin
  if PeriodEnd = peFrom then
    Caption := FromCaption
  else
    Caption := ToCaption;
  Caption.SetBounds(Left, Top, FieldWidth, ScaleValue(LineHeightLabel));
  Picker(PeriodEnd).SetBounds(Left, Top + ScaleValue(LineHeightLabel + Space1), FieldWidth,
    ScaleValue(HeightControl));
end;

// From the start of From to the end of To. Answers where the next part goes.
function TUIPeriodFields.PlaceError(Top: Integer): Integer;
var
  Height: Integer;
begin
  Result := Top;
  if not ErrorText.Visible then
    Exit;
  Inc(Result, ScaleValue(Space1));
  Height := ArrangeFieldError(ErrorIcon, ErrorText, Result,
    ToPicker.BoundsRect.Right - FromPicker.Left, 0);
  ErrorIcon.Left := ErrorIcon.Left + FromPicker.Left;
  ErrorText.Left := ErrorText.Left + FromPicker.Left;
  Inc(Result, Height);
end;

function TUIPeriodFields.PlaceNote(Top: Integer): Integer;
var
  NoteWidth, Height: Integer;
begin
  Result := Top;
  if not NoteText.Visible then
    Exit;
  Inc(Result, ScaleValue(Space1));
  NoteWidth := ToPicker.BoundsRect.Right - FromPicker.Left;
  Height := Max(ScaleValue(LineHeightCaption),
    WrappedHeight(NoteText.Caption, NoteText.Font, NoteWidth));
  NoteText.SetBounds(FromPicker.Left, Result, NoteWidth, Height);
  Inc(Result, Height);
end;

// An error of the dates themselves comes before what the API said of them.
function TUIPeriodFields.ErrorCaption: string;
var
  Refusal: string;
begin
  Result := FState.Error;
  if Result <> '' then
    Exit;
  for Refusal in FRefusals do
  begin
    if (Refusal = '') or (Refusal = Result) then
      Continue;
    if Result <> '' then
      Result := Result + sLineBreak;
    Result := Result + Refusal;
  end;
end;

procedure TUIPeriodFields.ShowMessages;
var
  PeriodEnd: TPeriodEnd;
begin
  ErrorText.Caption := ErrorCaption;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    if (PeriodEnd in FState.InvalidEnds) or (FRefusals[PeriodEnd] <> '') then
      Picker(PeriodEnd).Error := ErrorText.Caption
    else
      Picker(PeriodEnd).Error := '';
  ErrorText.Visible := ErrorText.Caption <> '';
  ErrorIcon.Visible := ErrorText.Visible;
  NoteText.Caption := FState.Note;
  NoteText.Visible := FState.Note <> '';
  Rearrange;
end;

procedure TUIPeriodFields.ShowState(const State: TPeriodState);
var
  PeriodEnd: TPeriodEnd;
begin
  FState := State;
  if DateSelect.ItemIndex <> Ord(State.Period.DateField) then
    DateSelect.ItemIndex := Ord(State.Period.DateField);
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    Picker(PeriodEnd).Day := State.Period.Days[PeriodEnd];
  ShowMessages;
end;

procedure TUIPeriodFields.ShowRefusal(PeriodEnd: TPeriodEnd; const Text: string);
begin
  FRefusals[PeriodEnd] := Text;
  ShowMessages;
end;

procedure TUIPeriodFields.StopWaiting;
begin
  ApplyTimer.Enabled := False;
end;

// The list also tells when it closes on the option it had, which must not give up a wait.
procedure TUIPeriodFields.DateFieldChanged(Sender: TObject);
var
  Chosen: TDateField;
begin
  Chosen := TDateField(DateSelect.ItemIndex);
  if Chosen = FState.Period.DateField then
    Exit;
  FState.Period.DateField := Chosen;
  StopWaiting;
  if Assigned(FOnDateFieldChosen) then
    FOnDateFieldChosen(Chosen);
end;

procedure TUIPeriodFields.DayPicked(Sender: TObject);
begin
  if Assigned(FOnDayPicked) then
    FOnDayPicked(EndOf(Sender), TCalendarPicker(Sender).Day);
  // Each pick starts the wait again.
  ApplyTimer.Enabled := False;
  ApplyTimer.Enabled := True;
end;

procedure TUIPeriodFields.DayCleared(Sender: TObject);
begin
  StopWaiting;
  if Assigned(FOnDayCleared) then
    FOnDayCleared(EndOf(Sender));
end;

procedure TUIPeriodFields.Submitted(Sender: TObject);
begin
  StopWaiting;
  if Assigned(FOnSubmit) then
    FOnSubmit(Self);
end;

procedure TUIPeriodFields.ApplyTimerTimer(Sender: TObject);
begin
  StopWaiting;
  if Assigned(FOnSettle) then
    FOnSettle(Self);
end;

procedure TUIPeriodFields.ErrorIconPaint(Sender: TObject);
begin
  DrawIcon(ErrorIcon.Canvas.Handle, ErrorIcon.ClientRect, IconError, ColorDanger);
end;

// Or the parts would be painted as usable under a disabled frame.
procedure TUIPeriodFields.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  DateSelect.Enabled := Enabled;
  FromCaption.Enabled := Enabled;
  FromPicker.Enabled := Enabled;
  ToCaption.Enabled := Enabled;
  ToPicker.Enabled := Enabled;
end;

end.
