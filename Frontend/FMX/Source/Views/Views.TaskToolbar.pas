/// <summary> What stands over the task list: search, filters, sorting, New task and the number of
/// tasks, design system sections 4.2 and 4.3. It only shows and forwards. </summary>
unit Views.TaskToolbar;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, FMX.StdCtrls, UI.Input,
  UI.Select, UI.Button, Views.PeriodFilter, Models.TaskQuery, Models.Period,
  Controllers.TaskChanges, Controllers.TaskFilters;

type
  TTaskToolbarView = class(TFrame)
    SearchInput: TUIInput;
    FiltersButton: TUIButton;
    StatusSelect: TUISelect;
    PrioritySelect: TUISelect;
    SortSelect: TUISelect;
    PeriodFilter: TPeriodFilterView;
    ClearButton: TUIButton;
    NewButton: TUIButton;
    ReportButton: TUIButton;
    ReportIconButton: TUIButton;
    CountText: TText;
    ReloadIndicator: TAniIndicator;
    SearchTimer: TTimer;
    procedure SearchTimerElapsed(Sender: TObject);
    procedure FiltersClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure ReportClick(Sender: TObject);
  private
    FController: ITaskViewController;
    FHasStatusFilter: Boolean;
    FCanClear: Boolean;
    FFiltersOpen: Boolean;
    FIsDesktop: Boolean;
    FOnNewTask: TNotifyEvent;
    FOnReport: TNotifyEvent;
    FOnClearing: TNotifyEvent;
    FOnLayoutChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure WireParts;
    procedure ArrangeDesktop(AvailableWidth: Single);
    procedure ArrangePeriodRow(AvailableWidth, Top: Single);
    procedure ArrangePhone(AvailableWidth: Single);
    procedure PlaceCount(Top, Left, Right: Single);
    procedure PlaceSpinner;
    procedure LayoutChanged;
    procedure SearchChanged(Sender: TObject);
    procedure SearchSubmitted(Sender: TObject);
    procedure StatusChanged(Sender: TObject);
    procedure PriorityChanged(Sender: TObject);
    procedure SortChanged(Sender: TObject);
    procedure DateFieldChosen(Value: TDateField);
    procedure DayTyped(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure DayCleared(PeriodEnd: TPeriodEnd);
    procedure PeriodSettled(Sender: TObject);
    procedure PeriodSubmitted(Sender: TObject);
    procedure PeriodResized(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Attach(const Controller: ITaskViewController);
    /// <summary> False on the board, whose columns are the statuses: Search takes its room.
    /// </summary>
    property HasStatusFilter: Boolean read FHasStatusFilter write FHasStatusFilter;
    /// <summary> Places the parts for this width and takes the height they need. </summary>
    procedure Arrange(AvailableWidth: Single; IsDesktop: Boolean);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    /// <summary> Forgets the pause after the last key of a date. </summary>
    procedure StopPeriodTimer;
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
    procedure ClearFilters;
    /// <summary> Closes the filter panel of the phone; false when there was none open. </summary>
    function CloseFilters: Boolean;
    /// <summary> Where the focus returns from the Report screen. </summary>
    procedure FocusReport;
    property OnReport: TNotifyEvent read FOnReport write FOnReport;
    property OnNewTask: TNotifyEvent read FOnNewTask write FOnNewTask;
    /// <summary> Before the filters are cleared. </summary>
    property OnClearing: TNotifyEvent read FOnClearing write FOnClearing;
    /// <summary> The parts have to be placed again. </summary>
    property OnLayoutChanged: TNotifyEvent read FOnLayoutChanged write FOnLayoutChanged;
  end;

implementation

{$R *.fmx}

uses
  System.Types, System.Math, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls, UI.Icons;

const
  WidthFilterSelect = 160;
  WidthSortSelect = 220;
  WidthFiltersButton = 136;
  WidthNewButton = 136;
  WidthCount = 140;
  SelectHeight = LineHeightLabel + Space1 + HeightControl;

constructor TTaskToolbarView.Create(AOwner: TComponent);
begin
  inherited;
  FHasStatusFilter := True;
  ApplyTheme;
  WireParts;
end;

function TTaskToolbarView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TTaskToolbarView.ApplyTheme;
begin
  SearchInput.Setup(STextListSearch, SearchMaxLength);
  SearchInput.Edit.TextPrompt := STextListSearchHint;
  StatusSelect.Setup(STextListStatus, StatusFilterCaptions);
  PrioritySelect.Setup(STextListPriority, PriorityFilterCaptions);
  SortSelect.Setup(STextListSort, SortCaptions);
  ClearButton.Setup(btLink, STextListClearFilters);
  FiltersButton.SetupWithIcon(btSecondary, STextListFilters, IconFilterList);
  NewButton.SetupWithIcon(btPrimary, STextListNewTask, IconAdd);
  ReportButton.SetupWithIcon(btSecondary, STextListReport, IconDescription);
  ReportIconButton.SetupIcon(IconDescription, STextListReport);
  CountText.TextSettings.Font.Size := FontSizeLabel;
  CountText.TextSettings.FontColor := ColorTextMuted;
  CountText.TextSettings.HorzAlign := TTextAlign.Trailing;
  CountText.Text := '';
end;

procedure TTaskToolbarView.WireParts;
begin
  SearchInput.OnChanged := SearchChanged;
  SearchInput.OnSubmitKey := SearchSubmitted;
  StatusSelect.OnChanged := StatusChanged;
  PrioritySelect.OnChanged := PriorityChanged;
  SortSelect.OnChanged := SortChanged;
  PeriodFilter.OnDateFieldChosen := DateFieldChosen;
  PeriodFilter.OnTyped := DayTyped;
  PeriodFilter.OnCleared := DayCleared;
  // Enter applies what the pause would.
  PeriodFilter.OnSettle := PeriodSettled;
  PeriodFilter.OnSubmit := PeriodSubmitted;
  PeriodFilter.OnLayoutChanged := PeriodResized;
end;

procedure TTaskToolbarView.Attach(const Controller: ITaskViewController);
begin
  FController := Controller;
end;

procedure TTaskToolbarView.Arrange(AvailableWidth: Single; IsDesktop: Boolean);
begin
  // The panel of the phone starts closed.
  if IsDesktop <> FIsDesktop then
    FFiltersOpen := False;
  FIsDesktop := IsDesktop;
  if IsDesktop then
    ArrangeDesktop(AvailableWidth)
  else
    ArrangePhone(AvailableWidth);
end;

// New task ends the first row. The second one has the period, Clear filters, the count and
// Report, the last three beside the boxes of the dates.
procedure TTaskToolbarView.ArrangeDesktop(AvailableWidth: Single);
var
  SearchWidth, Left: Single;

  procedure Place(Control: TControl; ControlWidth, Top, ControlHeight: Single);
  begin
    Control.Visible := True;
    Control.SetBounds(Left, Top, ControlWidth, ControlHeight);
    Left := Left + ControlWidth + Space4;
  end;

begin
  FiltersButton.Visible := False;
  SearchWidth := AvailableWidth - WidthFilterSelect - WidthSortSelect - WidthNewButton -
    3 * Space4;
  if FHasStatusFilter then
    SearchWidth := SearchWidth - WidthFilterSelect - Space4;
  SearchInput.Arrange(SearchWidth);
  SearchInput.Position.Point := PointF(0, 0);
  Left := SearchWidth + Space4;
  // Not hidden and shown again, which would take the focus and close an open list.
  if not FHasStatusFilter then
    StatusSelect.Visible := False
  else
    Place(StatusSelect, WidthFilterSelect, 0, SelectHeight);
  Place(PrioritySelect, WidthFilterSelect, 0, SelectHeight);
  Place(SortSelect, WidthSortSelect, 0, SelectHeight);
  Place(NewButton, WidthNewButton, SelectHeight - HeightControl, HeightControl);
  ArrangePeriodRow(AvailableWidth, SelectHeight + Space2);
end;

// Under the fields: the period, then clearing, the count and the report beside its boxes.
procedure TTaskToolbarView.ArrangePeriodRow(AvailableWidth, Top: Single);
var
  BoxTop, ClearWidth, CountLeft: Single;
begin
  PeriodFilter.Visible := True;
  PeriodFilter.Arrange(paRow, AvailableWidth, Space4, False);
  PeriodFilter.Position.Point := PointF(0, Top);
  BoxTop := Top + SelectHeight - HeightControl;
  ClearWidth := TextWidth(ClearButton.CaptionText) + 2 * Space3;
  ClearButton.Visible := FCanClear;
  ClearButton.SetBounds(PeriodFilter.Width + Space4, BoxTop, ClearWidth, HeightControl);
  CountLeft := PeriodFilter.Width + Space4;
  if FCanClear then
    CountLeft := CountLeft + ClearWidth + Space4;
  ReportIconButton.Visible := False;
  ReportButton.Visible := True;
  ReportButton.SetBounds(AvailableWidth - WidthNewButton, BoxTop, WidthNewButton,
    HeightControl);
  PlaceCount(BoxTop + (HeightControl - LineHeightLabel) / 2, CountLeft,
    ReportButton.Position.X - Space4);
  Size.Size := TSizeF.Create(AvailableWidth, Top + PeriodFilter.Height);
end;

procedure TTaskToolbarView.ArrangePhone(AvailableWidth: Single);
var
  Top: Single;

  procedure Stack(Control: TControl; Shown: Boolean; ControlHeight: Single);
  begin
    Control.Visible := Shown;
    if not Shown then
      Exit;
    Control.SetBounds(0, Top, AvailableWidth, ControlHeight);
    Top := Top + ControlHeight + Space3;
  end;

begin
  SearchInput.Arrange(AvailableWidth);
  SearchInput.Position.Point := PointF(0, 0);
  Top := SearchInput.Height + Space3;
  NewButton.Visible := False;
  FiltersButton.Visible := True;
  FiltersButton.SetBounds(0, Top, WidthFiltersButton, HeightControl);
  ReportButton.Visible := False;
  ReportIconButton.Visible := True;
  ReportIconButton.SetBounds(WidthFiltersButton + Space3, Top, TouchTargetMin, HeightControl);
  PlaceCount(Top + (HeightControl - LineHeightLabel) / 2,
    ReportIconButton.Position.X + TouchTargetMin + Space3, AvailableWidth);
  Top := Top + HeightControl + Space3;
  Stack(StatusSelect, FFiltersOpen and FHasStatusFilter, SelectHeight);
  Stack(PrioritySelect, FFiltersOpen, SelectHeight);
  Stack(SortSelect, FFiltersOpen, SelectHeight);
  PeriodFilter.Arrange(paStacked, AvailableWidth, Space3, True);
  Stack(PeriodFilter, FFiltersOpen, PeriodFilter.Height);
  Stack(ClearButton, FFiltersOpen and FCanClear, HeightControl);
  Size.Size := TSizeF.Create(AvailableWidth, Top - Space3);
end;

// The count ends at the right of its room, with the spinner before it.
procedure TTaskToolbarView.PlaceCount(Top, Left, Right: Single);
var
  Width: Single;
begin
  Width := Min(WidthCount, Right - Left);
  CountText.SetBounds(Right - Width, Top, Width, LineHeightLabel);
  PlaceSpinner;
end;

procedure TTaskToolbarView.PlaceSpinner;
begin
  ReloadIndicator.SetBounds(CountText.Position.X + CountText.Width - TextWidth(CountText) -
    Space2 - SizeIcon, CountText.Position.Y, SizeIcon, SizeIcon);
end;

procedure TTaskToolbarView.ShowCount(const Text: string);
begin
  CountText.Text := Text;
  PlaceSpinner;
end;

procedure TTaskToolbarView.ShowReloading(Value: Boolean);
begin
  ReloadIndicator.Visible := Value;
  ReloadIndicator.Enabled := Value;
end;

// Setting a select calls back the controller, which ignores the value it already has.
procedure TTaskToolbarView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  const FiltersCaption: string; CanClear: Boolean);
begin
  if SearchInput.Text <> SearchText then
    SearchInput.Text := SearchText;
  StatusSelect.ItemIndex := Query.Status - NoFilter;
  PrioritySelect.ItemIndex := Query.Priority - NoFilter;
  SortSelect.ItemIndex := Ord(Query.Sort);
  FiltersButton.Text := FiltersCaption;
  if FCanClear = CanClear then
    Exit;
  FCanClear := CanClear;
  LayoutChanged;
end;

procedure TTaskToolbarView.LayoutChanged;
begin
  if Assigned(FOnLayoutChanged) then
    FOnLayoutChanged(Self);
end;

function TTaskToolbarView.CloseFilters: Boolean;
begin
  Result := FFiltersOpen;
  if not Result then
    Exit;
  FFiltersOpen := False;
  LayoutChanged;
end;

procedure TTaskToolbarView.ClearFilters;
begin
  if Assigned(FOnClearing) then
    FOnClearing(Self);
  SearchTimer.Enabled := False;
  StopPeriodTimer;
  FController.ClearFilters;
end;

procedure TTaskToolbarView.ShowPeriod(const State: TPeriodState);
begin
  PeriodFilter.ShowState(State);
end;

procedure TTaskToolbarView.StopPeriodTimer;
begin
  PeriodFilter.StopTimer;
end;

function TTaskToolbarView.CloseCalendar: Boolean;
begin
  Result := PeriodFilter.CloseCalendar;
end;

procedure TTaskToolbarView.DateFieldChosen(Value: TDateField);
begin
  if FController <> nil then
    FController.SetDateField(Value);
end;

procedure TTaskToolbarView.DayTyped(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  if FController <> nil then
    FController.TypeDate(PeriodEnd, Day);
end;

procedure TTaskToolbarView.DayCleared(PeriodEnd: TPeriodEnd);
begin
  if FController <> nil then
    FController.ClearDate(PeriodEnd);
end;

procedure TTaskToolbarView.PeriodSettled(Sender: TObject);
begin
  if FController <> nil then
    FController.SettlePeriod;
end;

// Enter asks again also for the period already applied, which may have failed to load.
procedure TTaskToolbarView.PeriodSubmitted(Sender: TObject);
begin
  if FController <> nil then
    FController.ApplyPeriodNow;
end;

procedure TTaskToolbarView.PeriodResized(Sender: TObject);
begin
  LayoutChanged;
end;

procedure TTaskToolbarView.SearchChanged(Sender: TObject);
begin
  if FController = nil then
    Exit;
  FController.TypeSearch(SearchInput.Text);
  // Each key starts the wait again.
  SearchTimer.Enabled := False;
  SearchTimer.Enabled := True;
end;

procedure TTaskToolbarView.SearchSubmitted(Sender: TObject);
begin
  SearchTimer.Enabled := False;
  FController.TypeSearch(SearchInput.Text);
  FController.SearchNow;
end;

procedure TTaskToolbarView.SearchTimerElapsed(Sender: TObject);
begin
  SearchTimer.Enabled := False;
  FController.SettleSearch;
end;

procedure TTaskToolbarView.StatusChanged(Sender: TObject);
begin
  if FController <> nil then
    FController.SetStatusFilter(StatusSelect.ItemIndex + NoFilter);
end;

procedure TTaskToolbarView.PriorityChanged(Sender: TObject);
begin
  if FController <> nil then
    FController.SetPriorityFilter(PrioritySelect.ItemIndex + NoFilter);
end;

procedure TTaskToolbarView.SortChanged(Sender: TObject);
begin
  if FController <> nil then
    FController.SetSort(TSortOption(SortSelect.ItemIndex));
end;

procedure TTaskToolbarView.FiltersClick(Sender: TObject);
begin
  FFiltersOpen := not FFiltersOpen;
  LayoutChanged;
end;

procedure TTaskToolbarView.ClearClick(Sender: TObject);
begin
  ClearFilters;
end;

procedure TTaskToolbarView.FocusReport;
begin
  if FIsDesktop then
    ReportButton.SetFocus
  else
    ReportIconButton.SetFocus;
end;

procedure TTaskToolbarView.ReportClick(Sender: TObject);
begin
  if Assigned(FOnReport) then
    FOnReport(Self);
end;

procedure TTaskToolbarView.NewClick(Sender: TObject);
begin
  if Assigned(FOnNewTask) then
    FOnNewTask(Self);
end;

end.
