/// <summary> The period filter: the date it looks at, From, To, and what is said under them,
/// design system sections 4.10 and 4.12. It only shows and forwards, and counts the pause after
/// the last key. </summary>
unit Views.PeriodFilter;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.Objects,
  UI.Select, UI.DateField, Models.Period, Controllers.TaskFilters;

type
  /// <summary> In a row, the three fields stand side by side at their own widths; stacked, From
  /// and To share the width under the select. </summary>
  TPeriodArrangement = (paRow, paStacked);

  TPeriodDayEvent = procedure(PeriodEnd: TPeriodEnd; Day: TDate) of object;
  TPeriodEndEvent = procedure(PeriodEnd: TPeriodEnd) of object;
  TDateFieldEvent = procedure(Value: TDateField) of object;

  TPeriodFilterView = class(TFrame)
    KindSelect: TUISelect;
    FromField: TUIDateField;
    ToField: TUIDateField;
    ErrorRow: TLayout;
    ErrorIcon: TPath;
    ErrorText: TText;
    NoteText: TText;
    SettleTimer: TTimer;
    procedure SettleTimerElapsed(Sender: TObject);
  private
    FFields: array[TPeriodEnd] of TUIDateField;
    FState: TPeriodState;
    FApiErrors: array[TPeriodEnd] of string;
    FArrangement: TPeriodArrangement;
    FAvailableWidth: Single;
    FGap: Single;
    FIsTouch: Boolean;
    FIsShowing: Boolean;
    FOnDateFieldChosen: TDateFieldEvent;
    FOnTyped: TPeriodDayEvent;
    FOnCleared: TPeriodEndEvent;
    FOnSettle: TNotifyEvent;
    FOnSubmit: TNotifyEvent;
    FOnLayoutChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure SetOnKindSubmit(Value: TNotifyEvent);
    procedure WireParts;
    function EndOf(Field: TObject): TPeriodEnd;
    procedure ShowMessages;
    function ShownError: string;
    procedure PlaceParts;
    function ArrangeFields: Single;
    function ArrangeMessages(Top: Single): Single;
    procedure Rearrange;
    procedure KindChanged(Sender: TObject);
    procedure DayTyped(Sender: TObject);
    procedure DayCleared(Sender: TObject);
    procedure DaySubmitted(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    /// <summary> Places the parts and takes the size they need. A row has its own width.
    /// </summary>
    procedure Arrange(Arrangement: TPeriodArrangement; AvailableWidth, Gap: Single;
      IsTouch: Boolean);
    /// <summary> Fills the fields, which is not told back. </summary>
    procedure ShowState(const State: TPeriodState);
    /// <summary> What the API said of one of the days; an empty text takes it away. </summary>
    procedure ShowDayError(PeriodEnd: TPeriodEnd; const Text: string);
    procedure StopTimer;
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
    procedure SetEditable(Value: Boolean);
    property OnDateFieldChosen: TDateFieldEvent read FOnDateFieldChosen
      write FOnDateFieldChosen;
    property OnTyped: TPeriodDayEvent read FOnTyped write FOnTyped;
    property OnCleared: TPeriodEndEvent read FOnCleared write FOnCleared;
    /// <summary> The pause after the last key ended. </summary>
    property OnSettle: TNotifyEvent read FOnSettle write FOnSettle;
    /// <summary> Enter on From or To. </summary>
    property OnSubmit: TNotifyEvent read FOnSubmit write FOnSubmit;
    /// <summary> Enter on the date select, on a screen it submits. Elsewhere it opens the
    /// list, as on the other selects. </summary>
    property OnKindSubmit: TNotifyEvent write SetOnKindSubmit;
    /// <summary> The height changed with what is said under the dates. </summary>
    property OnLayoutChanged: TNotifyEvent read FOnLayoutChanged write FOnLayoutChanged;
  end;

implementation

{$R *.fmx}

uses
  System.Types, System.Math, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls;

constructor TPeriodFilterView.Create(AOwner: TComponent);
begin
  inherited;
  FFields[peFrom] := FromField;
  FFields[peTo] := ToField;
  ApplyTheme;
  WireParts;
end;

function TPeriodFilterView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TPeriodFilterView.ApplyTheme;
begin
  // The name of the group of fields, for assistive technology.
  Hint := STextPeriodLabel;
  KindSelect.Setup(STextPeriodField, DateFieldCaptions);
  KindSelect.ItemIndex := Ord(dfCreated);
  // The narrowest of the selects: the room the others keep free before the chevron would cut
  // the longest option off.
  KindSelect.ValueText.Margins.Right := Space2;
  FromField.Setup(STextPeriodFrom, STextPeriodClearFrom);
  ToField.Setup(STextPeriodTo, STextPeriodClearTo);
  StyleFieldError(ErrorIcon, ErrorText);
  ErrorText.Text := '';
  NoteText.TextSettings.Font.Size := FontSizeCaption;
  NoteText.TextSettings.FontColor := ColorTextMuted;
  NoteText.Text := '';
end;

procedure TPeriodFilterView.WireParts;
var
  Field: TUIDateField;
begin
  KindSelect.OnChanged := KindChanged;
  for Field in FFields do
  begin
    Field.OnTyped := DayTyped;
    Field.OnCleared := DayCleared;
    Field.OnSubmitKey := DaySubmitted;
  end;
end;

procedure TPeriodFilterView.SetOnKindSubmit(Value: TNotifyEvent);
begin
  KindSelect.OnSubmitKey := Value;
end;

function TPeriodFilterView.EndOf(Field: TObject): TPeriodEnd;
begin
  if Field = ToField then
    Result := peTo
  else
    Result := peFrom;
end;

procedure TPeriodFilterView.ShowState(const State: TPeriodState);
var
  PeriodEnd: TPeriodEnd;
begin
  FState := State;
  FIsShowing := True;
  try
    KindSelect.ItemIndex := Ord(State.Period.DateField);
    for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
      FFields[PeriodEnd].Day := State.Period.Days[PeriodEnd];
  finally
    FIsShowing := False;
  end;
  ShowMessages;
end;

procedure TPeriodFilterView.ShowDayError(PeriodEnd: TPeriodEnd; const Text: string);
begin
  FApiErrors[PeriodEnd] := Text;
  ShowMessages;
end;

// What the screen found wrong and what the API did, a line each.
function TPeriodFilterView.ShownError: string;
var
  ApiError: string;
begin
  Result := FState.Error;
  for ApiError in FApiErrors do
    if ApiError <> '' then
    begin
      if Result <> '' then
        Result := Result + sLineBreak;
      Result := Result + ApiError;
    end;
end;

procedure TPeriodFilterView.ShowMessages;
var
  PeriodEnd: TPeriodEnd;
begin
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    FFields[PeriodEnd].HasError := (PeriodEnd in FState.InvalidEnds) or
      (FApiErrors[PeriodEnd] <> '');
  ShowFieldErrorText(ErrorRow, ErrorText, ShownError);
  NoteText.Text := FState.Note;
  NoteText.Visible := FState.Note <> '';
  Rearrange;
end;

procedure TPeriodFilterView.Rearrange;
var
  HeightBefore: Single;
begin
  HeightBefore := Height;
  PlaceParts;
  if not SameValue(HeightBefore, Height, 0.5) and Assigned(FOnLayoutChanged) then
    FOnLayoutChanged(Self);
end;

procedure TPeriodFilterView.Arrange(Arrangement: TPeriodArrangement;
  AvailableWidth, Gap: Single; IsTouch: Boolean);
begin
  FArrangement := Arrangement;
  FAvailableWidth := AvailableWidth;
  if Arrangement = paRow then
    FAvailableWidth := WidthDateKind + 2 * WidthDate + 2 * Gap;
  FGap := Gap;
  FIsTouch := IsTouch;
  PlaceParts;
end;

procedure TPeriodFilterView.PlaceParts;
var
  Bottom: Single;
begin
  // Not arranged yet.
  if FAvailableWidth <= 0 then
    Exit;
  Bottom := ArrangeMessages(ArrangeFields);
  SetBounds(Position.X, Position.Y, FAvailableWidth, Bottom);
end;

// Answers where the messages start.
function TPeriodFilterView.ArrangeFields: Single;
var
  DayWidth, DaysTop: Single;
begin
  if FArrangement = paRow then
  begin
    KindSelect.Arrange(WidthDateKind);
    DaysTop := 0;
    DayWidth := WidthDate;
    FromField.Position.Point := PointF(WidthDateKind + FGap, DaysTop);
  end
  else
  begin
    KindSelect.Arrange(FAvailableWidth);
    DaysTop := KindSelect.Height + FGap;
    DayWidth := (FAvailableWidth - FGap) / 2;
    FromField.Position.Point := PointF(0, DaysTop);
  end;
  KindSelect.Position.Point := PointF(0, 0);
  FromField.Arrange(DayWidth, FIsTouch);
  ToField.Arrange(DayWidth, FIsTouch);
  ToField.Position.Point := PointF(FromField.Position.X + DayWidth + FGap, DaysTop);
  Result := Max(KindSelect.Height, FromField.Position.Y + FromField.Height);
end;

// Under the two dates: from From to the end of To. Answers the bottom of the last one.
function TPeriodFilterView.ArrangeMessages(Top: Single): Single;
var
  Left, MessageWidth, ErrorHeight, NoteHeight: Single;
begin
  Left := FromField.Position.X;
  MessageWidth := ToField.Position.X + ToField.Width - Left;
  Result := Top;
  ErrorHeight := ArrangeFieldError(ErrorRow, ErrorText, MessageWidth);
  if ErrorHeight > 0 then
  begin
    ErrorRow.SetBounds(Left, Result + ErrorRow.Margins.Top, MessageWidth, ErrorRow.Height);
    Result := Result + ErrorHeight;
  end;
  if NoteText.Text = '' then
    Exit;
  NoteHeight := Max(LineHeightCaption,
    WrappedHeight(NoteText.Text, FontSizeCaption, MessageWidth));
  NoteText.SetBounds(Left, Result + Space1, MessageWidth, NoteHeight);
  Result := Result + Space1 + NoteHeight;
end;

procedure TPeriodFilterView.StopTimer;
begin
  SettleTimer.Enabled := False;
end;

function TPeriodFilterView.CloseCalendar: Boolean;
begin
  Result := FromField.CloseCalendar or ToField.CloseCalendar;
end;

procedure TPeriodFilterView.SetEditable(Value: Boolean);
begin
  KindSelect.Enabled := Value;
  FromField.Enabled := Value;
  ToField.Enabled := Value;
end;

procedure TPeriodFilterView.KindChanged(Sender: TObject);
begin
  if FIsShowing then
    Exit;
  // Applies at once, with what was still waiting.
  StopTimer;
  if Assigned(FOnDateFieldChosen) then
    FOnDateFieldChosen(TDateField(KindSelect.ItemIndex));
end;

procedure TPeriodFilterView.DayTyped(Sender: TObject);
begin
  if Assigned(FOnTyped) then
    FOnTyped(EndOf(Sender), TUIDateField(Sender).Day);
  // Each key starts the wait again.
  SettleTimer.Enabled := False;
  SettleTimer.Enabled := True;
end;

procedure TPeriodFilterView.DayCleared(Sender: TObject);
begin
  StopTimer;
  if Assigned(FOnCleared) then
    FOnCleared(EndOf(Sender));
end;

procedure TPeriodFilterView.DaySubmitted(Sender: TObject);
begin
  StopTimer;
  if Assigned(FOnSubmit) then
    FOnSubmit(Self);
end;

procedure TPeriodFilterView.SettleTimerElapsed(Sender: TObject);
begin
  StopTimer;
  if Assigned(FOnSettle) then
    FOnSettle(Self);
end;

end.
