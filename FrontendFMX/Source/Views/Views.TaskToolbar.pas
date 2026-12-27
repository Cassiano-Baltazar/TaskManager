/// <summary> What stands over the task list: search, filters, sorting, New task and the number of
/// tasks, design system sections 4.2 and 4.3. It only shows and forwards. </summary>
unit Views.TaskToolbar;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, FMX.StdCtrls, UI.Input,
  UI.Select, UI.Button, Models.TaskQuery, Controllers.TaskChanges;

type
  TTaskToolbarView = class(TFrame)
    SearchInput: TUIInput;
    FiltersButton: TUIButton;
    StatusSelect: TUISelect;
    PrioritySelect: TUISelect;
    SortSelect: TUISelect;
    ClearButton: TUIButton;
    NewButton: TUIButton;
    CountText: TText;
    ReloadIndicator: TAniIndicator;
    SearchTimer: TTimer;
    procedure SearchTimerElapsed(Sender: TObject);
    procedure FiltersClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
  private
    FController: ITaskViewController;
    FHasStatusFilter: Boolean;
    FCanClear: Boolean;
    FFiltersOpen: Boolean;
    FIsDesktop: Boolean;
    FOnNewTask: TNotifyEvent;
    FOnClearing: TNotifyEvent;
    FOnLayoutChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure WireParts;
    procedure ArrangeDesktop(AvailableWidth: Single);
    procedure ArrangePhone(AvailableWidth: Single);
    procedure PlaceCount(Top, AvailableWidth: Single);
    procedure PlaceSpinner;
    procedure LayoutChanged;
    procedure SearchChanged(Sender: TObject);
    procedure SearchSubmitted(Sender: TObject);
    procedure StatusChanged(Sender: TObject);
    procedure PriorityChanged(Sender: TObject);
    procedure SortChanged(Sender: TObject);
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
    procedure ClearFilters;
    /// <summary> Closes the filter panel of the phone; false when there was none open. </summary>
    function CloseFilters: Boolean;
    property OnNewTask: TNotifyEvent read FOnNewTask write FOnNewTask;
    /// <summary> Before the filters are cleared. </summary>
    property OnClearing: TNotifyEvent read FOnClearing write FOnClearing;
    /// <summary> The parts have to be placed again. </summary>
    property OnLayoutChanged: TNotifyEvent read FOnLayoutChanged write FOnLayoutChanged;
  end;

implementation

{$R *.fmx}

uses
  System.Types, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls, UI.Icons;

const
  WidthFilterSelect = 160;
  WidthSortSelect = 220;
  WidthClearButton = 120;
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
  StatusSelect.Setup(STextListStatus, [STextListAll, STextStatusTodo, STextStatusDoing,
    STextStatusDone]);
  PrioritySelect.Setup(STextListPriority, [STextListAll, STextPriorityLow,
    STextPriorityMedium, STextPriorityHigh]);
  SortSelect.Setup(STextListSort, [SortCaption(soNewest), SortCaption(soOldest),
    SortCaption(soPriorityHigh), SortCaption(soPriorityLow), SortCaption(soDescription)]);
  ClearButton.Setup(btLink, STextListClearFilters);
  FiltersButton.SetupWithIcon(btSecondary, STextListFilters, IconFilterList);
  NewButton.SetupWithIcon(btPrimary, STextListNewTask, IconAdd);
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

// New task ends the first row; Clear filters starts the second one, and the count ends it.
procedure TTaskToolbarView.ArrangeDesktop(AvailableWidth: Single);
var
  SearchWidth, Left, CountTop: Single;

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
  CountTop := SelectHeight + Space2;
  ClearButton.Visible := FCanClear;
  ClearButton.SetBounds(0, CountTop, WidthClearButton, HeightControl);
  PlaceCount(CountTop + (HeightControl - LineHeightLabel) / 2, AvailableWidth);
  Size.Size := TSizeF.Create(AvailableWidth, CountTop + HeightControl);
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
  PlaceCount(Top + (HeightControl - LineHeightLabel) / 2, AvailableWidth);
  Top := Top + HeightControl + Space3;
  Stack(StatusSelect, FFiltersOpen and FHasStatusFilter, SelectHeight);
  Stack(PrioritySelect, FFiltersOpen, SelectHeight);
  Stack(SortSelect, FFiltersOpen, SelectHeight);
  Stack(ClearButton, FFiltersOpen and FCanClear, HeightControl);
  Size.Size := TSizeF.Create(AvailableWidth, Top - Space3);
end;

// The count ends at the right edge, with the spinner before it.
procedure TTaskToolbarView.PlaceCount(Top, AvailableWidth: Single);
begin
  CountText.SetBounds(AvailableWidth - WidthCount, Top, WidthCount, LineHeightLabel);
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

procedure TTaskToolbarView.NewClick(Sender: TObject);
begin
  if Assigned(FOnNewTask) then
    FOnNewTask(Self);
end;

end.
