/// <summary> Task list, design system section 4.2: a table on the desktop, cards on the phone. It
/// only shows and forwards. The .fmx holds the fixed parts; where they go depends on the width.
/// </summary>
unit Views.TaskList;

interface

uses
  System.Classes, System.Types, System.Generics.Collections, FMX.Types, FMX.Controls, FMX.Forms,
  FMX.Layouts, FMX.Objects, UI.Button, UI.StateBlock, UI.TaskItem, Views.TaskToolbar,
  Models.Task, Models.TaskQuery, Controllers.TaskList, Controllers.TaskActions,
  Controllers.TaskEditor, Views.TaskListFocus, Controllers.TaskFilters;

type
  TTaskListView = class(TFrame, ITaskListView)
    Toolbar: TTaskToolbarView;
    TableHeader: TRectangle;
    DescriptionHeader: TText;
    PriorityHeader: TText;
    StatusHeader: TText;
    CreatedHeader: TText;
    FinishedHeader: TText;
    ActionsHeader: TText;
    Scroll: TVertScrollBox;
    StateBlock: TUIStateBlock;
    Paging: TLayout;
    PreviousButton: TUIButton;
    PageText: TText;
    NextButton: TUIButton;
    BottomBar: TRectangle;
    NewBarButton: TUIButton;
    procedure NewClick(Sender: TObject);
    procedure PreviousClick(Sender: TObject);
    procedure NextClick(Sender: TObject);
  private
    FController: ITaskListController;
    FActions: ITaskActionsController;
    FEditor: ITaskEditorController;
    FItems: TList<TUITaskItem>;
    FItemCount: Integer;
    FState: TListState;
    FIsReloading: Boolean;
    FCanGoBack: Boolean;
    FCanGoForward: Boolean;
    FIsDesktop: Boolean;
    FToolbarScrolls: Boolean;
    FKeyboardHeight: Single;
    FFocus: TTaskListFocus;
    procedure ApplyTheme;
    procedure WireParts;
    procedure ApplyBreakpoint(IsDesktop: Boolean);
    procedure Arrange;
    procedure ArrangeToolbar(AvailableWidth: Single);
    procedure ArrangeTable(Left, AvailableWidth: Single);
    procedure ArrangeContent(Left, Top, AvailableWidth: Single);
    function ArrangeList(Left, Top, AvailableWidth: Single): Single;
    procedure ArrangePaging(Left, Top, AvailableWidth: Single);
    procedure ArrangeBottomBar;
    procedure EnablePaging;
    function NewItem: TUITaskItem;
    procedure ClearingFilters(Sender: TObject);
    procedure ToolbarChanged(Sender: TObject);
    procedure StateActionClick(Sender: TObject);
    procedure AdvanceClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    { ITaskListView }
    procedure ShowState(State: TListState; const Message: string);
    procedure ShowTasks(const Tasks: TArray<TTaskItem>);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowPaging(const Position: string; CanGoBack, CanGoForward: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Busy: Boolean);
    procedure ScrollToTop;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Attach(const Controller: ITaskListController;
      const Actions: ITaskActionsController; const Editor: ITaskEditorController);
    /// <summary> A new user: nothing left of the last one, and the search ready to be typed in
    /// on the desktop. </summary>
    procedure StartSession;
    /// <summary> Another view takes its place: nothing is left to be given back the focus, and
    /// it opens at the top, with the filter panel closed. </summary>
    procedure Leave;
    /// <summary> Gives the focus back when a change of the screen took it. </summary>
    procedure RestoreFocus;
    /// <summary> Keeps the end of the list above the virtual keyboard; 0 when it is hidden.
    /// </summary>
    procedure KeyboardChanged(KeyboardHeight: Single);
    /// <summary> Closes the filter panel of the phone; false when there was none open. </summary>
    function CloseFilters: Boolean;
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Math, UI.Theme, UI.Texts, UI.Controls, UI.Icons;

type
  // A disabled list stays as it looks: it is disabled only while a dialog covers it.
  TControlAccess = class(TControl);

const
  WidthPagingButton = 112;
  WidthPagingText = 140;
  HeightTableHeader = HeightControl;

constructor TTaskListView.Create(AOwner: TComponent);
begin
  inherited;
  TControlAccess(Self).DisabledOpacity := 1;
  // A shape has no TabOrder in the .fmx, and unlisted it would upset the order of the Tab key.
  // The numbers are replayed when the screen goes into a window: each part needs its own.
  TableHeader.TabOrder := Scroll.TabOrder + 1;
  BottomBar.TabOrder := TableHeader.TabOrder + 1;
  FItems := TList<TUITaskItem>.Create;
  FFocus := TTaskListFocus.Create;
  ApplyTheme;
  WireParts;
  ApplyBreakpoint(Width >= BreakpointDesktop);
  Arrange;
end;

destructor TTaskListView.Destroy;
begin
  // The frames themselves belong to this one.
  FItems.Free;
  FFocus.Free;
  inherited;
end;

function TTaskListView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TTaskListView.ApplyTheme;

  procedure StyleText(Text: TText; Size: Single; const Caption: string);
  begin
    Text.TextSettings.Font.Size := Size;
    Text.TextSettings.FontColor := ColorTextMuted;
    Text.Text := Caption;
  end;

  procedure StyleHeader(Text: TText; const Caption: string);
  begin
    StyleText(Text, FontSizeLabel, Caption);
    SetBold(Text);
  end;

begin
  NewBarButton.SetupWithIcon(btPrimary, STextListNewTask, IconAdd);
  BottomBar.Fill.Color := ColorSurface;
  BottomBar.Stroke.Color := ColorBorder;
  PageText.TextSettings.Font.Size := FontSizeLabel;
  PageText.TextSettings.FontColor := ColorTextMuted;
  PageText.Text := '';
  TableHeader.Fill.Color := ColorSurface;
  TableHeader.Stroke.Color := ColorBorder;
  StyleHeader(DescriptionHeader, STextListColumnDescription);
  StyleHeader(PriorityHeader, STextListColumnPriority);
  StyleHeader(StatusHeader, STextListColumnStatus);
  StyleHeader(CreatedHeader, STextListColumnCreated);
  StyleHeader(FinishedHeader, STextListColumnFinished);
  StyleHeader(ActionsHeader, STextListColumnActions);
end;

procedure TTaskListView.WireParts;
begin
  Toolbar.OnNewTask := NewClick;
  Toolbar.OnClearing := ClearingFilters;
  Toolbar.OnLayoutChanged := ToolbarChanged;
  StateBlock.OnAction := StateActionClick;
end;

procedure TTaskListView.Attach(const Controller: ITaskListController;
  const Actions: ITaskActionsController; const Editor: ITaskEditorController);
begin
  FController := Controller;
  FActions := Actions;
  FEditor := Editor;
  Toolbar.Attach(Controller);
end;

procedure TTaskListView.Resize;
begin
  inherited;
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (FItems = nil) then
    Exit;
  if (Width >= BreakpointDesktop) <> FIsDesktop then
    ApplyBreakpoint(not FIsDesktop);
  Arrange;
end;

// Paging has text buttons on the desktop and icons on the phone.
procedure TTaskListView.ApplyBreakpoint(IsDesktop: Boolean);
begin
  FIsDesktop := IsDesktop;
  if IsDesktop then
  begin
    PreviousButton.Setup(btSecondary, STextPagingPrevious);
    NextButton.Setup(btSecondary, STextPagingNext);
    Exit;
  end;
  PreviousButton.SetupIcon(IconChevronLeft, STextPagingPrevious);
  NextButton.SetupIcon(IconChevronRight, STextPagingNext);
end;

procedure TTaskListView.Arrange;
var
  Padding, ContentWidth, Left: Single;
begin
  if (FItems = nil) or (Width <= 0) then
    Exit;
  if FIsDesktop then
  begin
    Padding := Space5;
    ContentWidth := Min(WidthContent, Width - 2 * Padding);
  end
  else
  begin
    Padding := Space4;
    ContentWidth := Width - 2 * Padding;
  end;
  Left := (Width - ContentWidth) / 2;
  ArrangeToolbar(ContentWidth);
  if FIsDesktop then
  begin
    ArrangeTable(Left, ContentWidth);
    ArrangeContent(0, 0, ContentWidth);
  end
  else
  begin
    TableHeader.Visible := False;
    Scroll.SetBounds(0, 0, Width, Max(0, Height - Max(HeightBottomBar, FKeyboardHeight)));
    Toolbar.Position.Point := PointF(Left, Padding);
    ArrangeContent(Left, Padding + Toolbar.Height + Space4, ContentWidth);
  end;
  ArrangeBottomBar;
  Scroll.InvalidateContentSize;
  Scroll.RealignContent;
end;

// The toolbar stays put above the table and scrolls away with the cards. It changes parent only
// at the breakpoint: the move takes the focus for a moment, and on a phone that hides the keyboard.
procedure TTaskListView.ArrangeToolbar(AvailableWidth: Single);
var
  Focused: TControl;
begin
  Focused := nil;
  if FToolbarScrolls = FIsDesktop then
  begin
    FToolbarScrolls := not FIsDesktop;
    Focused := TakeFocusFrom(Root, Toolbar);
    if FToolbarScrolls then
      Toolbar.Parent := Scroll
    else
      Toolbar.Parent := Self;
    // A new parent lists it last for the Tab key.
    Toolbar.TabOrder := 0;
  end;
  Toolbar.Arrange(AvailableWidth, FIsDesktop);
  if FIsDesktop then
    Toolbar.Position.Point := PointF((Width - AvailableWidth) / 2, Space5);
  if (Focused <> nil) and Focused.ParentedVisible and Focused.AbsoluteEnabled then
    Focused.SetFocus;
end;

procedure TTaskListView.ArrangeTable(Left, AvailableWidth: Single);
var
  Top: Single;

  procedure Place(Text: TText; Column: TTaskColumn);
  var
    Bounds: TColumnBounds;
  begin
    Bounds := ColumnBounds(Column, AvailableWidth);
    Text.SetBounds(Bounds.Left, (HeightTableHeader - LineHeightLabel) / 2, Bounds.Width,
      LineHeightLabel);
  end;

begin
  Top := Toolbar.Position.Y + Toolbar.Height + Space4;
  TableHeader.Visible := FState = lsTasks;
  if TableHeader.Visible then
  begin
    TableHeader.SetBounds(Left, Top, AvailableWidth, HeightTableHeader);
    Place(DescriptionHeader, tcDescription);
    Place(PriorityHeader, tcPriority);
    Place(StatusHeader, tcStatus);
    Place(CreatedHeader, tcCreated);
    Place(FinishedHeader, tcFinished);
    Place(ActionsHeader, tcActions);
    Top := Top + HeightTableHeader;
  end;
  // The scroll bar stands in the margin of the page, clear of the rows and their focus rings.
  Scroll.SetBounds(Left, Top, AvailableWidth + WidthScrollBar,
    Max(0, Height - Top - Space5 - FKeyboardHeight));
end;

procedure TTaskListView.ArrangeContent(Left, Top, AvailableWidth: Single);
begin
  Top := ArrangeList(Left, Top, AvailableWidth);
  ArrangePaging(Left, Top, AvailableWidth);
end;

// The cards or rows, or what stands in their place. Answers where the next part goes.
function TTaskListView.ArrangeList(Left, Top, AvailableWidth: Single): Single;
var
  Index: Integer;
  Item: TUITaskItem;
  Gap: Single;
begin
  StateBlock.Visible := FState <> lsTasks;
  if StateBlock.Visible then
  begin
    StateBlock.Arrange(AvailableWidth);
    StateBlock.Position.Point := PointF(Left, Top);
    Top := Top + StateBlock.Height;
  end;
  Gap := 0;
  if not FIsDesktop then
    Gap := Space2;
  for Index := 0 to FItems.Count - 1 do
  begin
    Item := FItems[Index];
    Item.Visible := (Index < FItemCount) and (FState = lsTasks);
    if not Item.Visible then
      Continue;
    Item.Arrange(AvailableWidth, not FIsDesktop);
    Item.Position.Point := PointF(Left, Top);
    Top := Top + Item.Height + Gap;
  end;
  Result := Top;
end;

procedure TTaskListView.ArrangePaging(Left, Top, AvailableWidth: Single);
var
  ButtonWidth, Start: Single;
begin
  Paging.Visible := (PageText.Text <> '') and (FState = lsTasks);
  if not Paging.Visible then
    Exit;
  ButtonWidth := TouchTargetMin;
  if FIsDesktop then
    ButtonWidth := WidthPagingButton;
  // Room under the buttons for their focus ring, where the list can be scrolled to.
  Paging.SetBounds(Left, Top + Space4, AvailableWidth, HeightControl + FocusRingRoom);
  Start := (AvailableWidth - 2 * ButtonWidth - WidthPagingText - 2 * Space3) / 2;
  PreviousButton.SetBounds(Start, 0, ButtonWidth, HeightControl);
  PageText.SetBounds(Start + ButtonWidth + Space3, 0, WidthPagingText, HeightControl);
  NextButton.SetBounds(Start + ButtonWidth + 2 * Space3 + WidthPagingText, 0, ButtonWidth,
    HeightControl);
end;

// New task stays at hand on the phone, whatever the list shows.
procedure TTaskListView.ArrangeBottomBar;
begin
  BottomBar.Visible := not FIsDesktop;
  if FIsDesktop then
    Exit;
  PlaceBottomBar(BottomBar, NewBarButton, Width, Height);
end;

procedure TTaskListView.ShowState(State: TListState; const Message: string);
begin
  FState := State;
  // The first load has its own spinner, in the middle.
  Toolbar.ShowReloading(FIsReloading and (State <> lsLoading));
  case State of
    lsLoading:
      StateBlock.ShowLoading(STextListLoading);
    lsFailed:
      StateBlock.ShowMessage(STextLoadErrorTitle, Message, STextLoadErrorRetry, btPrimary);
    lsEmpty:
      StateBlock.ShowMessage(STextEmptyTitle, STextEmptyMessage, STextListNewTask,
        btPrimary);
    lsNoMatch:
      StateBlock.ShowMessage(STextNoResultsTitle, Message,
        STextListClearFilters, btSecondary);
  end;
  Arrange;
end;

function TTaskListView.NewItem: TUITaskItem;
begin
  Result := TUITaskItem.Create(Self);
  // Each one is loaded with the name of the .fmx, which must be free for the next.
  Result.Name := 'TaskItem' + FItems.Count.ToString;
  Result.OnAdvance := AdvanceClick;
  Result.OnEdit := EditClick;
  Result.OnDelete := DeleteClick;
  Result.Parent := Scroll;
  // The paging comes after the tasks for the Tab key too.
  Result.TabOrder := Paging.TabOrder;
  FItems.Add(Result);
end;

// The frames are reused from page to page: a page holds at most PageSize of them.
procedure TTaskListView.ShowTasks(const Tasks: TArray<TTaskItem>);
var
  Index: Integer;
begin
  FItemCount := Length(Tasks);
  while FItems.Count < FItemCount do
    NewItem;
  for Index := 0 to FItemCount - 1 do
    FItems[Index].ShowTask(Tasks[Index]);
  Arrange;
end;

procedure TTaskListView.ShowCount(const Text: string);
begin
  Toolbar.ShowCount(Text);
end;

procedure TTaskListView.ShowReloading(Value: Boolean);
begin
  FIsReloading := Value;
  Toolbar.ShowReloading(Value and (FState <> lsLoading));
  EnablePaging;
end;

procedure TTaskListView.ShowPaging(const Position: string; CanGoBack, CanGoForward: Boolean);
begin
  PageText.Text := Position;
  FCanGoBack := CanGoBack;
  FCanGoForward := CanGoForward;
  EnablePaging;
  Arrange;
end;

procedure TTaskListView.EnablePaging;
begin
  // Not disabled, so that they keep the focus.
  PreviousButton.Available := FCanGoBack and not FIsReloading;
  NextButton.Available := FCanGoForward and not FIsReloading;
end;

procedure TTaskListView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  const FiltersCaption: string; CanClear: Boolean);
begin
  Toolbar.ShowQuery(SearchText, Query, FiltersCaption, CanClear);
end;

procedure TTaskListView.ShowPeriod(const State: TPeriodState);
begin
  Toolbar.ShowPeriod(State);
end;

procedure TTaskListView.SetTaskBusy(Id: Int64; Busy: Boolean);
var
  Index: Integer;
begin
  for Index := 0 to FItemCount - 1 do
    if FItems[Index].Task.Id = Id then
      FItems[Index].ShowBusy(Busy);
end;

procedure TTaskListView.ScrollToTop;
begin
  Scroll.ViewportPosition := PointF(0, 0);
end;

procedure TTaskListView.KeyboardChanged(KeyboardHeight: Single);
begin
  FKeyboardHeight := KeyboardHeight;
  Arrange;
end;

function TTaskListView.CloseFilters: Boolean;
begin
  Result := Toolbar.CloseFilters;
end;

function TTaskListView.CloseCalendar: Boolean;
begin
  Result := Toolbar.CloseCalendar;
end;

procedure TTaskListView.StartSession;
begin
  FFocus.Forget;
  Toolbar.StopPeriodTimer;
  Toolbar.CloseCalendar;
  CloseFilters;
  // What the last user searched for is not to be undone back.
  Toolbar.SearchInput.Clear;
  if FIsDesktop and ParentedVisible then
    Toolbar.SearchInput.FocusInput;
end;

procedure TTaskListView.Leave;
begin
  FFocus.Forget;
  Toolbar.StopPeriodTimer;
  Toolbar.CloseCalendar;
  CloseFilters;
  ScrollToTop;
end;

procedure TTaskListView.RestoreFocus;
var
  NewTask: TControl;
begin
  if (Root = nil) or FIsReloading or not ParentedVisible or not AbsoluteEnabled then
    Exit;
  if FIsDesktop then
    NewTask := Toolbar.NewButton
  else
    NewTask := NewBarButton;
  FFocus.Restore(Root, FItems, NewTask);
end;

procedure TTaskListView.ClearingFilters(Sender: TObject);
begin
  FFocus.RememberNewTask(StateBlock.ActionButton);
end;

procedure TTaskListView.ToolbarChanged(Sender: TObject);
begin
  Arrange;
end;

procedure TTaskListView.StateActionClick(Sender: TObject);
begin
  case FState of
    lsNoMatch:
      Toolbar.ClearFilters;
    lsEmpty:
      NewClick(Sender);
  else
    FFocus.RememberNewTask(StateBlock.ActionButton);
    FController.Reload;
  end;
end;

procedure TTaskListView.NewClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FEditor.OpenNew;
end;

procedure TTaskListView.EditClick(Sender: TObject);
var
  Item: TUITaskItem;
begin
  Item := TUITaskItem(Sender);
  FFocus.RememberTask(taEdit, Item);
  FEditor.OpenTask(Item.Task);
end;

// The paging buttons keep the focus; New task takes it over when the pages are gone.
procedure TTaskListView.PreviousClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FController.PreviousPage;
end;

procedure TTaskListView.NextClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FController.NextPage;
end;

procedure TTaskListView.AdvanceClick(Sender: TObject);
var
  Item: TUITaskItem;
begin
  Item := TUITaskItem(Sender);
  FFocus.RememberTask(taStatus, Item);
  FActions.Advance(Item.Task);
end;

procedure TTaskListView.DeleteClick(Sender: TObject);
var
  Item: TUITaskItem;
begin
  Item := TUITaskItem(Sender);
  FFocus.RememberTask(taDelete, Item);
  FActions.AskToDelete(Item.Task);
end;

end.
