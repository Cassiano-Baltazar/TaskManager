/// <summary> What stands over the task list: search, filters, sorting, New task, Report and the
/// number of tasks, design system sections 3.15, 4.2 and 4.3. It only shows and forwards.
/// </summary>
unit Views.TaskToolbar;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.WinXCtrls, UI.Button,
  Vcl.WinXCalendars, UI.Input, UI.Select, UI.DatePicker, UI.PeriodFields, Models.TaskQuery,
  Models.Period, Controllers.TaskChanges, Controllers.TaskFilters;

type
  TTaskToolbarView = class(TFrame)
    SearchInput: TUIInput;
    StatusSelect: TUISelect;
    PrioritySelect: TUISelect;
    SortSelect: TUISelect;
    PeriodFields: TUIPeriodFields;
    NewButton: TButton;
    ReportButton: TButton;
    ClearButton: TButton;
    CountText: TLabel;
    ReloadIndicator: TActivityIndicator;
    SearchTimer: TTimer;
    procedure SearchTimerTimer(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure ReportClick(Sender: TObject);
  private
    FController: ITaskViewController;
    FOnClearing: TNotifyEvent;
    FOnNewTask: TNotifyEvent;
    FOnReport: TNotifyEvent;
    FOnHeightChanged: TNotifyEvent;
    FHasStatusFilter: Boolean;
    procedure SetHasStatusFilter(Value: Boolean);
    procedure ApplyTheme;
    procedure WireParts;
    procedure SetupSelects;
    procedure PlaceFirstRow(AvailableWidth: Integer);
    procedure PlaceSecondRow(AvailableWidth: Integer);
    procedure PlaceSpinner;
    procedure SearchChanged(Sender: TObject);
    procedure SearchSubmitted(Sender: TObject);
    procedure StatusChanged(Sender: TObject);
    procedure PriorityChanged(Sender: TObject);
    procedure SortChanged(Sender: TObject);
    procedure DateFieldChosen(Value: TDateField);
    procedure DayPicked(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure DayCleared(PeriodEnd: TPeriodEnd);
    procedure PeriodSettled(Sender: TObject);
    procedure PeriodSubmitted(Sender: TObject);
    procedure PeriodResized(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The frame must be on a window by now. </summary>
    procedure Attach(const Controller: ITaskViewController);
    /// <summary> Places the parts for this width and takes the height they need. </summary>
    procedure Arrange(AvailableWidth: Integer);
    /// <summary> Nothing of the last user is left in the search field. </summary>
    procedure ClearSearch;
    /// <summary> Gives up the waits for the search and for the period. </summary>
    procedure StopWaiting;
    procedure ShowPeriod(const State: TPeriodState);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery; CanClear: Boolean);
    procedure ClearFilters;
    /// <summary> The board has none: its columns are the statuses. </summary>
    property HasStatusFilter: Boolean write SetHasStatusFilter;
    /// <summary> Before the filters are cleared. </summary>
    property OnClearing: TNotifyEvent read FOnClearing write FOnClearing;
    property OnNewTask: TNotifyEvent read FOnNewTask write FOnNewTask;
    property OnReport: TNotifyEvent read FOnReport write FOnReport;
    /// <summary> A message of the period came or went: what is below has to move. </summary>
    property OnHeightChanged: TNotifyEvent read FOnHeightChanged write FOnHeightChanged;
  end;

implementation

{$R *.dfm}

uses
  UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing, UI.Controls, UI.Icons;

const
  WidthFilterSelect = 160;
  WidthSortSelect = 220;
  WidthClearButton = 96;
  WidthNewButton = 136;
  HeightSelect = LineHeightLabel + Space1 + HeightControl;

constructor TTaskToolbarView.Create(AOwner: TComponent);
begin
  inherited;
  FHasStatusFilter := True;
  ApplyTheme;
  WireParts;
end;

procedure TTaskToolbarView.SetHasStatusFilter(Value: Boolean);
begin
  FHasStatusFilter := Value;
  StatusSelect.Visible := Value;
end;

procedure TTaskToolbarView.ApplyTheme;
begin
  SearchInput.Setup(STextListSearch, SearchMaxLength);
  SearchInput.Edit.TextHint := STextListSearchHint;
  ClearButton.Setup(btLink, STextListClearFilters);
  NewButton.SetupWithIcon(btPrimary, STextListNewTask, IconAdd);
  ReportButton.SetupWithIcon(btSecondary, STextListReport, IconDescription);
  // Or a second click would act on the screen that the first one opened.
  ReportButton.CountsOnce := True;
  CountText.Font.Height := -ScaleValue(FontSizeLabel);
  CountText.Font.Color := ToColor(ColorTextMuted);
  CountText.Caption := '';
  ReloadIndicator.Visible := False;
end;

procedure TTaskToolbarView.WireParts;
begin
  SearchInput.OnChanged := SearchChanged;
  SearchInput.OnSubmitKey := SearchSubmitted;
  StatusSelect.OnChanged := StatusChanged;
  PrioritySelect.OnChanged := PriorityChanged;
  SortSelect.OnChanged := SortChanged;
  PeriodFields.OnDateFieldChosen := DateFieldChosen;
  PeriodFields.OnDayPicked := DayPicked;
  PeriodFields.OnDayCleared := DayCleared;
  PeriodFields.OnSettle := PeriodSettled;
  PeriodFields.OnSubmit := PeriodSubmitted;
  PeriodFields.OnResized := PeriodResized;
end;

procedure TTaskToolbarView.SetupSelects;
begin
  StatusSelect.Setup(STextListStatus, StatusFilterCaptions);
  PrioritySelect.Setup(STextListPriority, PriorityFilterCaptions);
  SortSelect.Setup(STextListSort, SortCaptions);
  PeriodFields.Setup;
end;

procedure TTaskToolbarView.Attach(const Controller: ITaskViewController);
begin
  SetupSelects;
  FController := Controller;
end;

// Search takes what the selects and New task leave.
procedure TTaskToolbarView.PlaceFirstRow(AvailableWidth: Integer);
var
  Left, Gap, SearchWidth: Integer;

  procedure PlaceSelect(Select: TUISelect; SelectWidth: Integer);
  begin
    Select.Arrange(ScaleValue(SelectWidth));
    Select.SetBounds(Left, 0, Select.Width, Select.Height);
    Inc(Left, Select.Width + Gap);
  end;

begin
  Gap := ScaleValue(Space4);
  SearchWidth := AvailableWidth - ScaleValue(WidthFilterSelect) -
    ScaleValue(WidthSortSelect) - ScaleValue(WidthNewButton) - 3 * Gap;
  if FHasStatusFilter then
    Dec(SearchWidth, ScaleValue(WidthFilterSelect) + Gap);
  SearchInput.Arrange(SearchWidth);
  SearchInput.SetBounds(0, 0, SearchInput.Width, SearchInput.Height);
  Left := SearchInput.Width + Gap;
  if FHasStatusFilter then
    PlaceSelect(StatusSelect, WidthFilterSelect);
  PlaceSelect(PrioritySelect, WidthFilterSelect);
  PlaceSelect(SortSelect, WidthSortSelect);
  NewButton.SetBounds(Left, ScaleValue(HeightSelect - HeightControl),
    ScaleValue(WidthNewButton), ScaleValue(HeightControl));
end;

// The period starts the second row, and Clear filters follows it; Report ends the row, under New
// task, after the count. The buttons stand level with the boxes of the period.
procedure TTaskToolbarView.PlaceSecondRow(AvailableWidth: Integer);
var
  Top, CountLeft: Integer;
begin
  Top := ScaleValue(HeightSelect + Space2);
  PeriodFields.ArrangeRow;
  PeriodFields.SetBounds(0, Top, PeriodFields.Width, PeriodFields.Height);
  Inc(Top, ScaleValue(HeightSelect - HeightControl));
  ClearButton.SetBounds(PeriodFields.BoundsRect.Right + ScaleValue(Space4), Top,
    ScaleValue(WidthClearButton), ScaleValue(HeightControl));
  ReportButton.SetBounds(AvailableWidth - ScaleValue(WidthNewButton), Top,
    ScaleValue(WidthNewButton), ScaleValue(HeightControl));
  CountLeft := ClearButton.BoundsRect.Right + ScaleValue(Space4);
  CountText.SetBounds(CountLeft, Top + ScaleValue((HeightControl - LineHeightLabel) div 2),
    ReportButton.Left - ScaleValue(Space4) - CountLeft, ScaleValue(LineHeightLabel));
  PlaceSpinner;
end;

// The spinner stands before the text of the count.
procedure TTaskToolbarView.PlaceSpinner;
var
  TextWidth, Size: Integer;
begin
  Size := ScaleValue(SizeIcon);
  TextWidth := 0;
  if CountText.Caption <> '' then
    TextWidth := WidthOfText(CountText.Caption, CountText.Font);
  ReloadIndicator.SetBounds(CountText.BoundsRect.Right - TextWidth - ScaleValue(Space2) - Size,
    CountText.Top, Size, Size);
end;

procedure TTaskToolbarView.Arrange(AvailableWidth: Integer);
begin
  Width := AvailableWidth;
  PlaceFirstRow(AvailableWidth);
  PlaceSecondRow(AvailableWidth);
  Height := PeriodFields.BoundsRect.Bottom;
end;

procedure TTaskToolbarView.ClearSearch;
begin
  SearchInput.Clear;
  StopWaiting;
end;

procedure TTaskToolbarView.StopWaiting;
begin
  SearchTimer.Enabled := False;
  PeriodFields.StopWaiting;
end;

procedure TTaskToolbarView.ShowPeriod(const State: TPeriodState);
begin
  PeriodFields.ShowState(State);
end;

procedure TTaskToolbarView.ShowCount(const Text: string);
begin
  CountText.Caption := Text;
  PlaceSpinner;
end;

procedure TTaskToolbarView.ShowReloading(Value: Boolean);
begin
  ShowSpinning(ReloadIndicator, Value);
end;

procedure TTaskToolbarView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  CanClear: Boolean);
begin
  if SearchInput.Text <> SearchText then
    SearchInput.Text := SearchText;
  StatusSelect.ItemIndex := Query.Status - NoFilter;
  PrioritySelect.ItemIndex := Query.Priority - NoFilter;
  SortSelect.ItemIndex := Ord(Query.Sort);
  ClearButton.Visible := CanClear;
end;

procedure TTaskToolbarView.ClearFilters;
begin
  if Assigned(FOnClearing) then
    FOnClearing(Self);
  StopWaiting;
  FController.ClearFilters;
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

procedure TTaskToolbarView.SearchTimerTimer(Sender: TObject);
begin
  SearchTimer.Enabled := False;
  FController.SettleSearch;
end;

procedure TTaskToolbarView.StatusChanged(Sender: TObject);
begin
  FController.SetStatusFilter(StatusSelect.ItemIndex + NoFilter);
end;

procedure TTaskToolbarView.PriorityChanged(Sender: TObject);
begin
  FController.SetPriorityFilter(PrioritySelect.ItemIndex + NoFilter);
end;

procedure TTaskToolbarView.SortChanged(Sender: TObject);
begin
  FController.SetSort(TSortOption(SortSelect.ItemIndex));
end;

procedure TTaskToolbarView.DateFieldChosen(Value: TDateField);
begin
  FController.SetDateField(Value);
end;

procedure TTaskToolbarView.DayPicked(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  FController.TypeDate(PeriodEnd, Day);
end;

procedure TTaskToolbarView.DayCleared(PeriodEnd: TPeriodEnd);
begin
  FController.ClearDate(PeriodEnd);
end;

procedure TTaskToolbarView.PeriodSettled(Sender: TObject);
begin
  FController.SettlePeriod;
end;

procedure TTaskToolbarView.PeriodSubmitted(Sender: TObject);
begin
  FController.ApplyPeriodNow;
end;

procedure TTaskToolbarView.PeriodResized(Sender: TObject);
begin
  Height := PeriodFields.BoundsRect.Bottom;
  if Assigned(FOnHeightChanged) then
    FOnHeightChanged(Self);
end;

procedure TTaskToolbarView.ClearClick(Sender: TObject);
begin
  ClearFilters;
end;

procedure TTaskToolbarView.NewClick(Sender: TObject);
begin
  if Assigned(FOnNewTask) then
    FOnNewTask(Self);
end;

procedure TTaskToolbarView.ReportClick(Sender: TObject);
begin
  if Assigned(FOnReport) then
    FOnReport(Self);
end;

end.
