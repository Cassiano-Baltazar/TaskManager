/// <summary> The Report screen, design system section 4.10, desktop layout: a card under its own
/// app bar, over the task screen. It only shows and forwards. </summary>
unit Views.Report;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.WinXCtrls,
  Vcl.WinXCalendars, UI.WrapLabel, UI.Button, UI.Surface, UI.Input, UI.Select, UI.Banner,
  UI.DatePicker, UI.PeriodFields, Models.TaskQuery, Models.Period, Controllers.TaskReport,
  Controllers.TaskFilters;

type
  TReportView = class(TFrame, IReportView)
    AppBar: TPanel;
    BackButton: TButton;
    TitleText: TLabel;
    Scroll: TScrollBox;
    Card: TPanel;
    HintText: TLabel;
    SearchInput: TUIInput;
    StatusSelect: TUISelect;
    PrioritySelect: TUISelect;
    SortSelect: TUISelect;
    PeriodFields: TUIPeriodFields;
    ZoneSelect: TUISelect;
    ZoneNoteText: TLabel;
    Banner: TUIBanner;
    Spinner: TActivityIndicator;
    CancelButton: TButton;
    GenerateButton: TButton;
    procedure BackClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  private
    FController: ITaskReportController;
    FOnShownChanged: TNotifyEvent;
    FIsGenerating: Boolean;
    FZonesEnabled: Boolean;
    procedure ApplyTheme;
    procedure WireParts;
    procedure SetupSelects;
    procedure ArrangeHeader;
    procedure ArrangeCard;
    function ArrangeFields(Left, Top, AvailableWidth: Integer): Integer;
    procedure ArrangeActions(Left, Top, AvailableWidth: Integer);
    procedure EnableFields;
    procedure ClearFieldErrors;
    procedure NotifyShownChanged;
    procedure FocusAndReveal(Control: TWinControl);
    procedure SearchChanged(Sender: TObject);
    procedure SelectChanged(Sender: TObject);
    procedure SubmitPressed(Sender: TObject);
    procedure DateFieldChosen(Value: TDateField);
    procedure DayPicked(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure DayCleared(PeriodEnd: TPeriodEnd);
    procedure PeriodSettled(Sender: TObject);
    procedure PeriodResized(Sender: TObject);
    { IReportView }
    procedure Present(const SearchText: string; const Query: TTaskQuery);
    procedure ShowPeriod(const State: TPeriodState);
    procedure ShowTimeZones(const Captions: TArray<string>; Selected: Integer;
      Enabled: Boolean);
    procedure ShowZoneNote(const Text: string);
    procedure ShowGenerating(Value: Boolean);
    procedure ShowBanner(const Text: string);
    procedure ShowFieldError(Field: TReportField; const Text: string);
    procedure FocusField(Field: TReportField);
    procedure FocusGenerate;
    procedure Dismiss;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The frame must be on a window by now. </summary>
    procedure Attach(const Controller: ITaskReportController);
    /// <summary> Places the parts for the size of the screen. </summary>
    procedure Arrange;
    /// <summary> The screen came up or went away. </summary>
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.dfm}

uses
  System.Math, Vcl.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing, UI.Controls,
  UI.Icons;

const
  WidthGenerateButton = 160;
  WidthCancelButton = 100;
  // There are some 480 zones: more than the eight lines a list opens with.
  ZoneListLines = 14;

constructor TReportView.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
  WireParts;
end;

procedure TReportView.ApplyTheme;

  procedure StyleText(Text: TLabel; Size: Integer; IsMuted: Boolean);
  begin
    Text.Font.Height := -ScaleValue(Size);
    if IsMuted then
      Text.Font.Color := ToColor(ColorTextMuted)
    else
      Text.Font.Color := ToColor(ColorText);
  end;

begin
  Color := ToColor(ColorBackground);
  AppBar.SetupBar(ColorSurface, ColorBorder);
  Card.SetupCard(ColorSurface, ColorBorder, RadiusLg);
  StyleText(TitleText, FontSizeTitle, False);
  TitleText.Font.Style := [fsBold];
  TitleText.Caption := STextReportTitle;
  StyleText(HintText, FontSizeLabel, True);
  HintText.Caption := STextReportHint;
  StyleText(ZoneNoteText, FontSizeCaption, True);
  BackButton.SetupIcon(btIcon, IconArrowBack, STextActionBack, STextActionBack);
  BackButton.CountsOnce := True;
  SearchInput.Setup(STextListSearch, SearchMaxLength);
  SearchInput.Edit.TextHint := STextListSearchHint;
  CancelButton.Setup(btSecondary, STextReportCancel);
  GenerateButton.Setup(btPrimary, STextReportGenerate);
  GenerateButton.CountsOnce := True;
  Spinner.Visible := False;
end;

procedure TReportView.WireParts;
var
  Select: TUISelect;
begin
  SearchInput.OnChanged := SearchChanged;
  SearchInput.OnSubmitKey := SubmitPressed;
  GenerateButton.OnClick := SubmitPressed;
  for Select in [StatusSelect, PrioritySelect, SortSelect, ZoneSelect] do
  begin
    Select.OnChanged := SelectChanged;
    Select.OnSubmitKey := SubmitPressed;
  end;
  PeriodFields.DateSelect.OnSubmitKey := SubmitPressed;
  PeriodFields.OnSubmit := SubmitPressed;
  PeriodFields.OnDateFieldChosen := DateFieldChosen;
  PeriodFields.OnDayPicked := DayPicked;
  PeriodFields.OnDayCleared := DayCleared;
  PeriodFields.OnSettle := PeriodSettled;
  PeriodFields.OnResized := PeriodResized;
end;

procedure TReportView.SetupSelects;
begin
  StatusSelect.Setup(STextListStatus, StatusFilterCaptions);
  PrioritySelect.Setup(STextListPriority, PriorityFilterCaptions);
  SortSelect.Setup(STextListSort, SortCaptions);
  ZoneSelect.Combo.DropDownCount := ZoneListLines;
  PeriodFields.Setup;
end;

procedure TReportView.Attach(const Controller: ITaskReportController);
begin
  SetupSelects;
  FController := Controller;
end;

procedure TReportView.Resize;
begin
  inherited;
  Arrange;
end;

procedure TReportView.Arrange;
begin
  // A resize can arrive while the screen is still being loaded or has no window to measure.
  if (csLoading in ComponentState) or (Parent = nil) or (GenerateButton = nil) then
    Exit;
  ArrangeHeader;
  ArrangeCard;
end;

procedure TReportView.ArrangeHeader;
var
  TitleLeft: Integer;
begin
  BackButton.SetBounds(ScaleValue(Space2), ScaleValue((HeightAppBar - HeightControl) div 2),
    ScaleValue(HeightControl), ScaleValue(HeightControl));
  TitleLeft := BackButton.BoundsRect.Right + ScaleValue(Space2);
  TitleText.SetBounds(TitleLeft, ScaleValue((HeightAppBar - LineHeightDisplay) div 2),
    Max(0, ClientWidth - TitleLeft - ScaleValue(Space4)), ScaleValue(LineHeightDisplay));
end;

// A centered card, which scrolls in a window too low for it.
procedure TReportView.ArrangeCard;
var
  CardWidth, Padding, Margin, ActionsTop: Integer;
begin
  Margin := ScaleValue(Space5);
  Padding := ScaleValue(Space5);
  CardWidth := Min(ScaleValue(WidthDialog), ClientWidth - 2 * ScaleValue(Space4));
  ActionsTop := ArrangeFields(Padding, Padding, CardWidth - 2 * Padding);
  ArrangeActions(Padding, ActionsTop, CardWidth - 2 * Padding);
  Card.SetBounds((Scroll.ClientWidth - CardWidth) div 2,
    Margin - Scroll.VertScrollBar.Position, CardWidth,
    ActionsTop + ScaleValue(HeightControl) + Padding);
  Scroll.VertScrollBar.Margin := Margin;
end;

// The fields, one under the other. Answers where the actions start.
function TReportView.ArrangeFields(Left, Top, AvailableWidth: Integer): Integer;
var
  Column: TColumnStack;
  Gap, HalfWidth: Integer;

  procedure PlaceHalf(Select: TUISelect; SelectLeft: Integer);
  begin
    Select.Arrange(HalfWidth);
    Select.SetBounds(SelectLeft, Column.Bottom + Gap, HalfWidth, Select.Height);
  end;

begin
  Gap := ScaleValue(Space4);
  Column := TColumnStack.Create(Left, Top, AvailableWidth);
  Column.Add(HintText, Max(ScaleValue(LineHeightLabel),
    WrappedHeight(HintText.Caption, HintText.Font, AvailableWidth)), Gap);
  SearchInput.Arrange(AvailableWidth);
  Column.Add(SearchInput, SearchInput.Height, Gap);
  HalfWidth := (AvailableWidth - Gap) div 2;
  PlaceHalf(StatusSelect, Left);
  PlaceHalf(PrioritySelect, Left + HalfWidth + Gap);
  Column := TColumnStack.Create(Left,
    Max(StatusSelect.BoundsRect.Bottom, PrioritySelect.BoundsRect.Bottom) + Gap,
    AvailableWidth);
  SortSelect.Arrange(AvailableWidth);
  Column.Add(SortSelect, SortSelect.Height, Gap);
  PeriodFields.ArrangeStacked(AvailableWidth);
  Column.Add(PeriodFields, PeriodFields.Height, Gap);
  ZoneSelect.Arrange(AvailableWidth);
  Column.Add(ZoneSelect, ZoneSelect.Height, ScaleValue(Space1));
  if ZoneNoteText.Visible then
    Column.Add(ZoneNoteText, Max(ScaleValue(LineHeightCaption),
      WrappedHeight(ZoneNoteText.Caption, ZoneNoteText.Font, AvailableWidth)), 0);
  Result := Column.Bottom + Gap;
  if Banner.Visible then
  begin
    Banner.Arrange(AvailableWidth);
    Banner.SetBounds(Left, Result, AvailableWidth, Banner.Height);
    Result := Banner.BoundsRect.Bottom + Gap;
  end;
end;

// Right aligned; Cancel and the spinner come to the left, so nothing moves under the pointer.
procedure TReportView.ArrangeActions(Left, Top, AvailableWidth: Integer);
var
  Size: Integer;
begin
  GenerateButton.SetBounds(Left + AvailableWidth - ScaleValue(WidthGenerateButton), Top,
    ScaleValue(WidthGenerateButton), ScaleValue(HeightControl));
  CancelButton.SetBounds(GenerateButton.Left - ScaleValue(Space3 + WidthCancelButton), Top,
    ScaleValue(WidthCancelButton), ScaleValue(HeightControl));
  Size := ScaleValue(SizeIcon);
  Spinner.SetBounds(CancelButton.Left - ScaleValue(Space2) - Size,
    Top + (ScaleValue(HeightControl) - Size) div 2, Size, Size);
end;

procedure TReportView.NotifyShownChanged;
begin
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TReportView.ClearFieldErrors;
var
  Field: TReportField;
begin
  for Field := Low(TReportField) to High(TReportField) do
    ShowFieldError(Field, '');
end;

procedure TReportView.Present(const SearchText: string; const Query: TTaskQuery);
begin
  Banner.Visible := False;
  ClearFieldErrors;
  SearchInput.Text := SearchText;
  StatusSelect.ItemIndex := Query.Status - NoFilter;
  PrioritySelect.ItemIndex := Query.Priority - NoFilter;
  SortSelect.ItemIndex := Ord(Query.Sort);
  Scroll.VertScrollBar.Position := 0;
  Visible := True;
  Arrange;
  NotifyShownChanged;
  SearchInput.FocusInput;
end;

procedure TReportView.ShowPeriod(const State: TPeriodState);
begin
  PeriodFields.ShowState(State);
end;

procedure TReportView.ShowTimeZones(const Captions: TArray<string>; Selected: Integer;
  Enabled: Boolean);
begin
  FZonesEnabled := Enabled;
  ZoneSelect.Setup(STextReportTimeZone, Captions);
  ZoneSelect.ItemIndex := Selected;
  EnableFields;
end;

procedure TReportView.ShowZoneNote(const Text: string);
begin
  ZoneNoteText.Caption := Text;
  ZoneNoteText.Visible := Text <> '';
  Arrange;
end;

procedure TReportView.EnableFields;
begin
  SearchInput.Enabled := not FIsGenerating;
  StatusSelect.Enabled := not FIsGenerating;
  PrioritySelect.Enabled := not FIsGenerating;
  SortSelect.Enabled := not FIsGenerating;
  PeriodFields.Enabled := not FIsGenerating;
  ZoneSelect.Enabled := FZonesEnabled and not FIsGenerating;
end;

procedure TReportView.ShowGenerating(Value: Boolean);
begin
  FIsGenerating := Value;
  if Value then
    PeriodFields.StopWaiting;
  CancelButton.Visible := Value;
  ShowSpinning(Spinner, Value);
  GenerateButton.Available := not Value;
  if Value then
    GenerateButton.Caption := STextReportGenerating
  else
    GenerateButton.Caption := STextReportGenerate;
  EnableFields;
end;

procedure TReportView.ShowBanner(const Text: string);
begin
  if Text = '' then
    Banner.Visible := False
  else
    Banner.ShowError(Text);
  Arrange;
  if not Banner.Visible then
    Exit;
  // The button to try again too, where the window has room for both.
  Scroll.ScrollInView(GenerateButton);
  Scroll.ScrollInView(Banner);
end;

procedure TReportView.ShowFieldError(Field: TReportField; const Text: string);
var
  Selects: array[rfStatus..rfTimeZone] of TUISelect;
begin
  case Field of
    rfSearch:
      SearchInput.Error := Text;
    rfDateFrom:
      PeriodFields.ShowRefusal(peFrom, Text);
    rfDateTo:
      PeriodFields.ShowRefusal(peTo, Text);
    rfDateField:
      PeriodFields.DateSelect.Error := Text;
  else
    Selects[rfStatus] := StatusSelect;
    Selects[rfPriority] := PrioritySelect;
    Selects[rfSort] := SortSelect;
    Selects[rfTimeZone] := ZoneSelect;
    Selects[Field].Error := Text;
  end;
  Arrange;
end;

procedure TReportView.FocusAndReveal(Control: TWinControl);
begin
  FocusIfPossible(Control);
  Scroll.ScrollInView(Control);
end;

procedure TReportView.FocusField(Field: TReportField);
var
  Targets: array[TReportField] of TWinControl;
begin
  Targets[rfSearch] := SearchInput.Edit;
  Targets[rfStatus] := StatusSelect.Combo;
  Targets[rfPriority] := PrioritySelect.Combo;
  Targets[rfSort] := SortSelect.Combo;
  Targets[rfTimeZone] := ZoneSelect.Combo;
  Targets[rfDateField] := PeriodFields.DateSelect.Combo;
  Targets[rfDateFrom] := PeriodFields.FromPicker;
  Targets[rfDateTo] := PeriodFields.ToPicker;
  FocusAndReveal(Targets[Field]);
end;

procedure TReportView.FocusGenerate;
begin
  FocusIfPossible(GenerateButton);
end;

procedure TReportView.Dismiss;
begin
  Visible := False;
  // Nothing typed stays to be undone back, for this user or the next.
  SearchInput.Clear;
  PeriodFields.StopWaiting;
  NotifyShownChanged;
end;

procedure TReportView.SearchChanged(Sender: TObject);
begin
  if FController <> nil then
    FController.TypeSearch(SearchInput.Text);
end;

// Each select forwards its own value; the controller ignores the one it already has.
procedure TReportView.SelectChanged(Sender: TObject);
begin
  if FController = nil then
    Exit;
  if Sender = StatusSelect then
    FController.SetStatusFilter(StatusSelect.ItemIndex + NoFilter)
  else if Sender = PrioritySelect then
    FController.SetPriorityFilter(PrioritySelect.ItemIndex + NoFilter)
  else if Sender = SortSelect then
    FController.SetSort(TSortOption(SortSelect.ItemIndex))
  else
    FController.SelectTimeZone(ZoneSelect.ItemIndex);
end;

// Generate PDF, and Enter in Search or on a closed select.
procedure TReportView.SubmitPressed(Sender: TObject);
begin
  FController.Generate;
end;

procedure TReportView.DateFieldChosen(Value: TDateField);
begin
  FController.SetDateField(Value);
end;

procedure TReportView.DayPicked(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  FController.TypeDate(PeriodEnd, Day);
end;

procedure TReportView.DayCleared(PeriodEnd: TPeriodEnd);
begin
  FController.ClearDate(PeriodEnd);
end;

procedure TReportView.PeriodSettled(Sender: TObject);
begin
  FController.SettlePeriod;
end;

procedure TReportView.PeriodResized(Sender: TObject);
begin
  Arrange;
end;

procedure TReportView.BackClick(Sender: TObject);
begin
  FController.Back;
end;

procedure TReportView.CancelClick(Sender: TObject);
begin
  FController.Cancel;
end;

end.
