/// <summary> The Report screen, design system section 4.10: a card on the desktop, the whole
/// screen on the phone. It only shows and forwards. The .fmx holds the parts; where they go
/// depends on the width. </summary>
unit Views.Report;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.Objects, FMX.StdCtrls, UI.Input, UI.Select, UI.Button, UI.Banner, Views.PeriodFilter,
  Models.TaskQuery, Models.Period, Controllers.TaskReport, Controllers.TaskFilters;

type
  TReportView = class(TFrame, IReportView)
    Background: TRectangle;
    AppBar: TRectangle;
    BackButton: TUIButton;
    TitleText: TText;
    Scroll: TVertScrollBox;
    Card: TRectangle;
    HintText: TText;
    SearchInput: TUIInput;
    StatusSelect: TUISelect;
    PrioritySelect: TUISelect;
    SortSelect: TUISelect;
    PeriodFilter: TPeriodFilterView;
    ZoneSelect: TUISelect;
    ZoneNoteText: TText;
    Banner: TUIBanner;
    Spinner: TAniIndicator;
    CancelButton: TUIButton;
    GenerateButton: TUIButton;
    PageEnd: TLayout;
    procedure BackClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  private
    FController: ITaskReportController;
    FOnShownChanged: TNotifyEvent;
    FKeyboardHeight: Single;
    FIsGenerating: Boolean;
    FZonesEnabled: Boolean;
    procedure ApplyTheme;
    procedure WireParts;
    function IsDesktop: Boolean;
    procedure Arrange;
    procedure ArrangeHeader;
    procedure ArrangeCard;
    function ArrangeFields(Left, Top, AvailableWidth: Single): Single;
    procedure ArrangeActions(Left, Top, AvailableWidth: Single);
    procedure EnableFields;
    procedure SetShown(Value: Boolean);
    procedure SearchChanged(Sender: TObject);
    procedure SelectChanged(Sender: TObject);
    procedure SubmitPressed(Sender: TObject);
    procedure DateFieldChosen(Value: TDateField);
    procedure DayTyped(PeriodEnd: TPeriodEnd; Day: TDate);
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
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Attach(const Controller: ITaskReportController);
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
    /// <summary> Keeps the screen above the virtual keyboard; 0 when it is hidden. </summary>
    procedure KeyboardChanged(KeyboardHeight: Single);
    /// <summary> The screen came up or went away. </summary>
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.fmx}

uses
  System.Math, FMX.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls, UI.Icons;

const
  WidthGenerateButton = 160;
  WidthCancelButton = 100;

constructor TReportView.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide its parts from the Tab key.
  AppBar.TabOrder := 0;
  Scroll.TabOrder := 1;
  Card.TabOrder := 0;
  ApplyTheme;
  WireParts;
end;

function TReportView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TReportView.ApplyTheme;

  procedure StyleText(Text: TText; Size: Single; Color: TAlphaColor);
  begin
    Text.TextSettings.Font.Size := Size;
    Text.TextSettings.FontColor := Color;
  end;

begin
  AppBar.Fill.Color := ColorSurface;
  AppBar.Stroke.Color := ColorBorder;
  Card.Stroke.Color := ColorBorder;
  Card.Stroke.Thickness := ElevationFlatBorder;
  StyleText(TitleText, FontSizeTitle, ColorText);
  SetBold(TitleText);
  TitleText.Text := STextReportTitle;
  StyleText(HintText, FontSizeLabel, ColorTextMuted);
  HintText.Text := STextReportHint;
  StyleText(ZoneNoteText, FontSizeCaption, ColorTextMuted);
  BackButton.SetupIcon(IconArrowBack, STextActionBack);
  SearchInput.Setup(STextListSearch, SearchMaxLength);
  SearchInput.Edit.TextPrompt := STextListSearchHint;
  StatusSelect.Setup(STextListStatus, StatusFilterCaptions);
  PrioritySelect.Setup(STextListPriority, PriorityFilterCaptions);
  SortSelect.Setup(STextListSort, SortCaptions);
  CancelButton.Setup(btSecondary, STextReportCancel);
  GenerateButton.Setup(btPrimary, STextReportGenerate);
  GenerateButton.CountsOnce := True;
end;

procedure TReportView.WireParts;
begin
  GenerateButton.OnClick := SubmitPressed;
  SearchInput.OnChanged := SearchChanged;
  SearchInput.OnSubmitKey := SubmitPressed;
  StatusSelect.OnChanged := SelectChanged;
  StatusSelect.OnSubmitKey := SubmitPressed;
  PrioritySelect.OnChanged := SelectChanged;
  PrioritySelect.OnSubmitKey := SubmitPressed;
  SortSelect.OnChanged := SelectChanged;
  SortSelect.OnSubmitKey := SubmitPressed;
  ZoneSelect.OnChanged := SelectChanged;
  ZoneSelect.OnSubmitKey := SubmitPressed;
  PeriodFilter.OnDateFieldChosen := DateFieldChosen;
  PeriodFilter.OnTyped := DayTyped;
  PeriodFilter.OnCleared := DayCleared;
  PeriodFilter.OnSettle := PeriodSettled;
  PeriodFilter.OnSubmit := SubmitPressed;
  PeriodFilter.OnKindSubmit := SubmitPressed;
  PeriodFilter.OnLayoutChanged := PeriodResized;
end;

procedure TReportView.Attach(const Controller: ITaskReportController);
begin
  FController := Controller;
end;

function TReportView.IsDesktop: Boolean;
begin
  Result := Width >= BreakpointDesktop;
end;

procedure TReportView.Resize;
begin
  inherited;
  Arrange;
end;

procedure TReportView.Arrange;
begin
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (GenerateButton = nil) or (Width <= 0) then
    Exit;
  Scroll.Margins.Bottom := FKeyboardHeight;
  ArrangeHeader;
  ArrangeCard;
  Scroll.InvalidateContentSize;
  Scroll.RealignContent;
end;

procedure TReportView.ArrangeHeader;
var
  TitleLeft: Single;
begin
  BackButton.SetBounds(Space2, (HeightAppBar - HeightControl) / 2, TouchTargetMin,
    HeightControl);
  TitleLeft := Space2 + TouchTargetMin + Space2;
  TitleText.SetBounds(TitleLeft, (HeightAppBar - LineHeightDisplay) / 2,
    Max(0, Width - TitleLeft - Space4), LineHeightDisplay);
end;

// One column in both layouts: in a card on the desktop, on the bare screen on the phone.
procedure TReportView.ArrangeCard;
var
  CardWidth, CardTop, Padding, Bottom: Single;
begin
  if IsDesktop then
  begin
    Background.Fill.Color := ColorBackground;
    Card.Fill.Kind := TBrushKind.Solid;
    Card.Fill.Color := ColorSurface;
    Card.Stroke.Kind := TBrushKind.Solid;
    Card.XRadius := RadiusLg;
    CardWidth := Min(WidthDialog, Width - 2 * Space4);
    CardTop := Space5;
    Padding := Space5;
  end
  else
  begin
    Background.Fill.Color := ColorSurface;
    Card.Fill.Kind := TBrushKind.None;
    Card.Stroke.Kind := TBrushKind.None;
    Card.XRadius := 0;
    CardWidth := Width;
    CardTop := 0;
    Padding := Space4;
  end;
  Card.YRadius := Card.XRadius;
  Bottom := ArrangeFields(Padding, Padding, CardWidth - 2 * Padding);
  ArrangeActions(Padding, Bottom, CardWidth - 2 * Padding);
  Card.SetBounds((Width - CardWidth) / 2, CardTop, CardWidth, Bottom + HeightControl + Padding);
  // Room under the card, where the body can be scrolled to.
  PageEnd.SetBounds(0, Card.Position.Y + Card.Height, 1, CardTop);
end;

// The fields, one under the other. Answers where the actions start.
function TReportView.ArrangeFields(Left, Top, AvailableWidth: Single): Single;
var
  HalfWidth, TextHeight: Single;

  procedure PlaceSelect(Select: TUISelect; SelectLeft, SelectWidth: Single);
  begin
    Select.Arrange(SelectWidth);
    Select.Position.Point := PointF(SelectLeft, Top);
  end;

begin
  TextHeight := Max(LineHeightLabel,
    WrappedHeight(HintText.Text, FontSizeLabel, AvailableWidth));
  HintText.SetBounds(Left, Top, AvailableWidth, TextHeight);
  Top := Top + TextHeight + Space4;
  SearchInput.Arrange(AvailableWidth);
  SearchInput.Position.Point := PointF(Left, Top);
  Top := Top + SearchInput.Height + Space4;
  HalfWidth := (AvailableWidth - Space4) / 2;
  PlaceSelect(StatusSelect, Left, HalfWidth);
  PlaceSelect(PrioritySelect, Left + HalfWidth + Space4, HalfWidth);
  Top := Top + Max(StatusSelect.Height, PrioritySelect.Height) + Space4;
  PlaceSelect(SortSelect, Left, AvailableWidth);
  Top := Top + SortSelect.Height + Space4;
  PeriodFilter.Arrange(paStacked, AvailableWidth, Space4, not IsDesktop);
  PeriodFilter.Position.Point := PointF(Left, Top);
  Top := Top + PeriodFilter.Height + Space4;
  PlaceSelect(ZoneSelect, Left, AvailableWidth);
  Top := Top + ZoneSelect.Height;
  if ZoneNoteText.Visible then
  begin
    TextHeight := Max(LineHeightCaption,
      WrappedHeight(ZoneNoteText.Text, FontSizeCaption, AvailableWidth));
    ZoneNoteText.SetBounds(Left, Top + Space1, AvailableWidth, TextHeight);
    Top := Top + Space1 + TextHeight;
  end;
  Top := Top + Space4;
  if Banner.Visible then
  begin
    Banner.Arrange(AvailableWidth);
    Banner.Position.Point := PointF(Left, Top);
    Top := Top + Banner.Height + Space4;
  end;
  Result := Top;
end;

// Right aligned; Cancel and the spinner come to the left, so nothing moves under the pointer.
procedure TReportView.ArrangeActions(Left, Top, AvailableWidth: Single);
begin
  GenerateButton.SetBounds(Left + AvailableWidth - WidthGenerateButton, Top,
    WidthGenerateButton, HeightControl);
  CancelButton.SetBounds(GenerateButton.Position.X - Space3 - WidthCancelButton, Top,
    WidthCancelButton, HeightControl);
  Spinner.SetBounds(CancelButton.Position.X - Space2 - SizeIcon,
    Top + (HeightControl - SizeIcon) / 2, SizeIcon, SizeIcon);
end;

procedure TReportView.SetShown(Value: Boolean);
begin
  Visible := Value;
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TReportView.Present(const SearchText: string; const Query: TTaskQuery);
var
  Field: TReportField;
begin
  Banner.Visible := False;
  ZoneNoteText.Visible := False;
  for Field := Low(TReportField) to High(TReportField) do
    ShowFieldError(Field, '');
  SearchInput.Text := SearchText;
  StatusSelect.ItemIndex := Query.Status - NoFilter;
  PrioritySelect.ItemIndex := Query.Priority - NoFilter;
  SortSelect.ItemIndex := Ord(Query.Sort);
  Scroll.ViewportPosition := PointF(0, 0);
  SetShown(True);
  Arrange;
  // On the phone, not a field: the keyboard would open.
  if IsDesktop then
    SearchInput.FocusInput
  else
    BackButton.SetFocus;
end;

procedure TReportView.ShowPeriod(const State: TPeriodState);
begin
  PeriodFilter.ShowState(State);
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
  ZoneNoteText.Text := Text;
  ZoneNoteText.Visible := Text <> '';
  Arrange;
end;

procedure TReportView.EnableFields;
begin
  SearchInput.Enabled := not FIsGenerating;
  StatusSelect.Enabled := not FIsGenerating;
  PrioritySelect.Enabled := not FIsGenerating;
  SortSelect.Enabled := not FIsGenerating;
  ZoneSelect.Enabled := FZonesEnabled and not FIsGenerating;
  PeriodFilter.SetEditable(not FIsGenerating);
end;

procedure TReportView.ShowGenerating(Value: Boolean);
begin
  FIsGenerating := Value;
  CancelButton.Visible := Value;
  Spinner.Visible := Value;
  Spinner.Enabled := Value;
  GenerateButton.Available := not Value;
  if Value then
    GenerateButton.Text := STextReportGenerating
  else
    GenerateButton.Text := STextReportGenerate;
  EnableFields;
end;

procedure TReportView.ShowBanner(const Text: string);
begin
  if Text = '' then
    Banner.Visible := False
  else
    Banner.ShowError(Text);
  Arrange;
  if Banner.Visible then
    ScrollIntoView(Banner);
end;

procedure TReportView.ShowFieldError(Field: TReportField; const Text: string);
begin
  case Field of
    rfSearch:
      SearchInput.Error := Text;
    rfStatus:
      StatusSelect.Error := Text;
    rfPriority:
      PrioritySelect.Error := Text;
    rfSort:
      SortSelect.Error := Text;
    rfTimeZone:
      ZoneSelect.Error := Text;
    rfDateField:
      PeriodFilter.KindSelect.Error := Text;
    rfDateFrom:
      PeriodFilter.ShowDayError(peFrom, Text);
    rfDateTo:
      PeriodFilter.ShowDayError(peTo, Text);
  end;
  Arrange;
end;

procedure TReportView.FocusField(Field: TReportField);
var
  Target: TControl;
begin
  case Field of
    rfSearch:
      Target := SearchInput.Edit;
    rfStatus:
      Target := StatusSelect.Combo;
    rfPriority:
      Target := PrioritySelect.Combo;
    rfSort:
      Target := SortSelect.Combo;
    rfDateField:
      Target := PeriodFilter.KindSelect.Combo;
    rfDateFrom:
      Target := PeriodFilter.FromField.Input;
    rfDateTo:
      Target := PeriodFilter.ToField.Input;
  else
    Target := ZoneSelect.Combo;
  end;
  Target.SetFocus;
  ScrollIntoView(Target);
end;

procedure TReportView.FocusGenerate;
begin
  GenerateButton.SetFocus;
end;

procedure TReportView.Dismiss;
begin
  PeriodFilter.StopTimer;
  PeriodFilter.CloseCalendar;
  SetShown(False);
  // Nothing typed stays to be undone back, for this user or the next.
  SearchInput.Clear;
end;

function TReportView.CloseCalendar: Boolean;
begin
  Result := PeriodFilter.CloseCalendar;
end;

procedure TReportView.DateFieldChosen(Value: TDateField);
begin
  if FController <> nil then
    FController.SetDateField(Value);
end;

procedure TReportView.DayTyped(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  if FController <> nil then
    FController.TypeDate(PeriodEnd, Day);
end;

procedure TReportView.DayCleared(PeriodEnd: TPeriodEnd);
begin
  if FController <> nil then
    FController.ClearDate(PeriodEnd);
end;

procedure TReportView.PeriodSettled(Sender: TObject);
begin
  if FController <> nil then
    FController.SettlePeriod;
end;

procedure TReportView.PeriodResized(Sender: TObject);
begin
  Arrange;
end;

procedure TReportView.KeyboardChanged(KeyboardHeight: Single);
begin
  FKeyboardHeight := KeyboardHeight;
  Arrange;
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

procedure TReportView.BackClick(Sender: TObject);
begin
  FController.Back;
end;

procedure TReportView.CancelClick(Sender: TObject);
begin
  FController.Cancel;
end;

end.
