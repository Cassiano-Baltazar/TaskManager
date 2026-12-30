/// <summary> Board, design system sections 3.12 to 4.9: three columns side by side on the
/// desktop, one at a time under tabs on the phone. It only shows and forwards; a card can be
/// dragged to another column on the desktop of Windows. The .fmx holds the fixed parts; where
/// they go depends on the width. </summary>
unit Views.TaskBoard;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.Objects, UI.Button, UI.BoardCard, Views.TaskToolbar, Views.BoardColumn,
  Views.TaskBoardFocus, Views.TaskBoardDrag, Models.Task, Models.TaskQuery, Controllers.BoardColumn,
  Controllers.TaskBoard, Controllers.TaskActions, Controllers.TaskEditor,
  Controllers.TaskFilters;

type
  TTaskBoardView = class(TFrame, ITaskBoardView)
    Scroll: TVertScrollBox;
    Toolbar: TTaskToolbarView;
    TodoTab: TUIButton;
    DoingTab: TUIButton;
    DoneTab: TUIButton;
    TodoColumn: TBoardColumnView;
    DoingColumn: TBoardColumnView;
    DoneColumn: TBoardColumnView;
    PageEnd: TLayout;
    BottomBar: TRectangle;
    NewBarButton: TUIButton;
    GhostImage: TImage;
    GhostBorder: TRectangle;
    procedure NewClick(Sender: TObject);
    procedure TabClick(Sender: TObject);
  private
    FController: ITaskBoardController;
    FActions: ITaskActionsController;
    FEditor: ITaskEditorController;
    FColumns: TBoardColumns;
    FTabs: array[TTaskStatus] of TUIButton;
    FTotals: array[TTaskStatus] of Integer;
    FTab: TTaskStatus;
    FFocus: TTaskBoardFocus;
    FIsDesktop: Boolean;
    FIsReloading: Boolean;
    FIsArranging: Boolean;
    FKeyboardHeight: Single;
    FDrag: TTaskBoardDrag;
    procedure ApplyTheme;
    procedure WireParts;
    procedure WireCard(Card: TUIBoardCard);
    procedure Arrange;
    procedure ArrangeDesktop(Left, Top, AvailableWidth: Single);
    procedure ArrangePhone(Left, Top, AvailableWidth: Single);
    procedure ShowTabCaption(Status: TTaskStatus);
    function StatusOf(Sender: TObject): TTaskStatus;
    function NewTaskButton: TControl;
    function FocusedPart: TControl;
    procedure KeepFocus(Part: TControl);
    procedure ClearingFilters(Sender: TObject);
    procedure ToolbarChanged(Sender: TObject);
    procedure ColumnHeightChanged(Sender: TObject);
    procedure RetryClick(Sender: TObject);
    procedure LoadMoreClick(Sender: TObject);
    procedure AdvanceClick(Sender: TObject);
    procedure MoveBackClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    { ITaskBoardView }
    procedure ShowColumn(Status: TTaskStatus; const State: TColumnState);
    procedure ShowTab(Status: TTaskStatus);
    procedure ShowCount(const Text: string);
    procedure ShowReloading(Value: Boolean);
    procedure ShowQuery(const SearchText: string; const Query: TTaskQuery;
      const FiltersCaption: string; CanClear: Boolean);
    procedure ShowPeriod(const State: TPeriodState);
    procedure SetTaskBusy(Id: Int64; Busy: Boolean);
    procedure RefreshDragCursors;
    procedure ScrollColumnToTop(Status: TTaskStatus);
    procedure EndDrag;
    procedure MoveRolledBack(Id: Int64);
    procedure ShowConflict(Id: Int64);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Attach(const Controller: ITaskBoardController;
      const Actions: ITaskActionsController; const Editor: ITaskEditorController);
    /// <summary> A new user: nothing left of the last one, and the search ready to be typed in
    /// on the desktop. </summary>
    procedure StartSession;
    /// <summary> Another view takes its place: nothing is left to be given back the focus, and
    /// it opens at the top, with the filter panel closed. </summary>
    procedure Leave;
    /// <summary> Gives the focus back when a change of the screen took it. </summary>
    procedure RestoreFocus;
    procedure KeyboardChanged(KeyboardHeight: Single);
    function CloseFilters: Boolean;
    /// <summary> False when there was no calendar open. </summary>
    function CloseCalendar: Boolean;
    function IsDragging: Boolean;
    /// <summary> Escape, or the window left: the card returns. </summary>
    procedure CancelDrag;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Math, FMX.Graphics, UI.Theme, UI.Texts, UI.Controls, UI.Icons,
  UI.TaskLooks;

type
  // A disabled board stays as it looks.
  TControlAccess = class(TControl);

const
  ColumnGap = Space4;
  MinColumnHeight = Space2 + HeightColumnHeader + Space2 + HeightCard + Space2;

constructor TTaskBoardView.Create(AOwner: TComponent);
var
  Status: TTaskStatus;
begin
  inherited;
  TControlAccess(Self).DisabledOpacity := 1;
  // A shape has no TabOrder in the .fmx, and unlisted it would upset the order of the Tab key.
  BottomBar.TabOrder := Scroll.TabOrder + 1;
  FFocus := TTaskBoardFocus.Create;
  FColumns[tsTodo] := TodoColumn;
  FColumns[tsDoing] := DoingColumn;
  FColumns[tsDone] := DoneColumn;
  FTabs[tsTodo] := TodoTab;
  FTabs[tsDoing] := DoingTab;
  FTabs[tsDone] := DoneTab;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FTotals[Status] := UnknownTotal;
    FColumns[Status].SetStatus(Status);
  end;
  FIsDesktop := Width >= BreakpointDesktop;
  FDrag := TTaskBoardDrag.Create(Self, GhostImage, GhostBorder, FColumns, FFocus);
  FDrag.CanDragHere := FIsDesktop;
  ApplyTheme;
  WireParts;
  ShowTab(tsTodo);
end;

destructor TTaskBoardView.Destroy;
begin
  FDrag.Free;
  FFocus.Free;
  inherited;
end;

function TTaskBoardView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TTaskBoardView.ApplyTheme;
var
  Status: TTaskStatus;
begin
  NewBarButton.SetupWithIcon(btPrimary, STextListNewTask, IconAdd);
  BottomBar.Fill.Color := ColorSurface;
  BottomBar.Stroke.Color := ColorBorder;
  GhostBorder.Fill.Kind := TBrushKind.None;
  GhostBorder.Stroke.Color := ColorPrimary;
  GhostBorder.Stroke.Thickness := FocusWidth;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FTabs[Status].Setup(btTab, '');
    ShowTabCaption(Status);
  end;
end;

procedure TTaskBoardView.WireParts;
var
  Column: TBoardColumnView;
begin
  Toolbar.HasStatusFilter := False;
  Toolbar.OnNewTask := NewClick;
  Toolbar.OnClearing := ClearingFilters;
  Toolbar.OnLayoutChanged := ToolbarChanged;
  for Column in FColumns do
  begin
    Column.OnNewCard := WireCard;
    Column.OnRetry := RetryClick;
    Column.OnLoadMore := LoadMoreClick;
    Column.OnHeightChanged := ColumnHeightChanged;
  end;
end;

procedure TTaskBoardView.WireCard(Card: TUIBoardCard);
begin
  Card.OnAdvance := AdvanceClick;
  Card.OnMoveBack := MoveBackClick;
  Card.OnEdit := EditClick;
  Card.OnDelete := DeleteClick;
  FDrag.Wire(Card);
end;

procedure TTaskBoardView.Attach(const Controller: ITaskBoardController;
  const Actions: ITaskActionsController; const Editor: ITaskEditorController);
begin
  FController := Controller;
  FActions := Actions;
  FEditor := Editor;
  FDrag.Attach(Controller);
  Toolbar.Attach(Controller);
end;

procedure TTaskBoardView.Resize;
var
  IsDesktop, IsCrossing: Boolean;
  Focused: TControl;
begin
  inherited;
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (FFocus = nil) then
    Exit;
  IsDesktop := Width >= BreakpointDesktop;
  if not IsDesktop then
    CancelDrag;
  IsCrossing := IsDesktop <> FIsDesktop;
  Focused := nil;
  if IsCrossing then
    Focused := FocusedPart;
  FIsDesktop := IsDesktop;
  FDrag.CanDragHere := IsDesktop;
  Arrange;
  FDrag.ShowCursors;
  if Focused <> nil then
    KeepFocus(Focused);
end;

// The control of the board that has the keyboard focus, if one has.
function TTaskBoardView.FocusedPart: TControl;
begin
  Result := nil;
  if (Root <> nil) and (Root.Focused <> nil) and IsChild(Root.Focused.GetObject) then
    Result := TControl(Root.Focused.GetObject);
end;

// Crossing the breakpoint moves or hides what had the focus.
procedure TTaskBoardView.KeepFocus(Part: TControl);
begin
  if Part.ParentedVisible and Part.AbsoluteEnabled then
    Part.SetFocus
  else
    NewTaskButton.SetFocus;
end;

function TTaskBoardView.NewTaskButton: TControl;
begin
  if FIsDesktop then
    Result := Toolbar.NewButton
  else
    Result := NewBarButton;
end;

procedure TTaskBoardView.Arrange;
var
  Padding, ContentWidth, Left, ScrollHeight: Single;
begin
  if (FFocus = nil) or FIsArranging or (Width <= 0) then
    Exit;
  FIsArranging := True;
  try
    if FIsDesktop then
    begin
      Padding := Space5;
      ContentWidth := Min(WidthContent, Width - 2 * Padding);
      ScrollHeight := Height - FKeyboardHeight;
    end
    else
    begin
      Padding := Space4;
      ContentWidth := Width - 2 * Padding;
      ScrollHeight := Height - Max(HeightBottomBar, FKeyboardHeight);
    end;
    Left := (Width - ContentWidth) / 2;
    Scroll.SetBounds(0, 0, Width, Max(0, ScrollHeight));
    Toolbar.Arrange(ContentWidth, FIsDesktop);
    Toolbar.Position.Point := PointF(Left, Padding);
    if FIsDesktop then
      ArrangeDesktop(Left, Padding + Toolbar.Height + Space4, ContentWidth)
    else
      ArrangePhone(Left, Padding + Toolbar.Height + Space4, ContentWidth);
    BottomBar.Visible := not FIsDesktop;
    if not FIsDesktop then
      PlaceBottomBar(BottomBar, NewBarButton, Width, Height);
    Scroll.InvalidateContentSize;
    Scroll.RealignContent;
  finally
    FIsArranging := False;
  end;
end;

// The columns fill the height, and each scrolls on its own.
procedure TTaskBoardView.ArrangeDesktop(Left, Top, AvailableWidth: Single);
var
  Status: TTaskStatus;
  ColumnWidth, ColumnHeight: Single;
begin
  ColumnWidth := (AvailableWidth - 2 * ColumnGap) / 3;
  ColumnHeight := Max(MinColumnHeight, Scroll.Height - Top - Space5);
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FTabs[Status].Visible := False;
    FColumns[Status].Visible := True;
    FColumns[Status].SetBounds(Left + Ord(Status) * (ColumnWidth + ColumnGap), Top,
      ColumnWidth, ColumnHeight);
    FColumns[Status].PlaceInPanel;
  end;
  PageEnd.SetBounds(Left, Top + ColumnHeight, AvailableWidth, Space5);
end;

// The content of one column scrolls with the rest of the page.
procedure TTaskBoardView.ArrangePhone(Left, Top, AvailableWidth: Single);
var
  Status: TTaskStatus;
  TabWidth, ContentTop: Single;
begin
  TabWidth := AvailableWidth / 3;
  ContentTop := Top + HeightControl + Space3;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FTabs[Status].Visible := True;
    FTabs[Status].SetBounds(Left + Ord(Status) * TabWidth, Top, TabWidth, HeightControl);
    FColumns[Status].Visible := False;
    FColumns[Status].Content.Visible := Status = FTab;
  end;
  FColumns[FTab].PlaceInPage(Scroll.Content, Left, ContentTop, AvailableWidth);
  FColumns[FTab].Content.TabOrder := DoneTab.TabOrder + 1;
  PageEnd.SetBounds(Left, ContentTop + FColumns[FTab].Content.Height, AvailableWidth, Space4);
end;

procedure TTaskBoardView.ShowTabCaption(Status: TTaskStatus);
begin
  if FTotals[Status] = UnknownTotal then
    FTabs[Status].Text := StatusLook(Status).Caption
  else
    FTabs[Status].Text := STextBoardTab.Replace('{status}', StatusLook(Status).Caption)
      .Replace('{count}', FTotals[Status].ToString);
end;

procedure TTaskBoardView.ShowColumn(Status: TTaskStatus; const State: TColumnState);
begin
  FTotals[Status] := State.Total;
  FColumns[Status].ShowState(State);
  ShowTabCaption(Status);
  Arrange;
  FDrag.ShowCursors;
end;

procedure TTaskBoardView.ShowTab(Status: TTaskStatus);
var
  Each: TTaskStatus;
begin
  FTab := Status;
  for Each := Low(TTaskStatus) to High(TTaskStatus) do
    FTabs[Each].Selected := Each = Status;
  Arrange;
end;

procedure TTaskBoardView.ShowCount(const Text: string);
begin
  Toolbar.ShowCount(Text);
end;

procedure TTaskBoardView.ShowReloading(Value: Boolean);
begin
  FIsReloading := Value;
  Toolbar.ShowReloading(Value);
end;

procedure TTaskBoardView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  const FiltersCaption: string; CanClear: Boolean);
begin
  Toolbar.ShowQuery(SearchText, Query, FiltersCaption, CanClear);
end;

procedure TTaskBoardView.ShowPeriod(const State: TPeriodState);
begin
  Toolbar.ShowPeriod(State);
end;

procedure TTaskBoardView.SetTaskBusy(Id: Int64; Busy: Boolean);
var
  Column: TBoardColumnView;
  Card: TUIBoardCard;
begin
  for Column in FColumns do
  begin
    Card := Column.FindCard(Id);
    if Card <> nil then
      Card.ShowBusy(Busy);
  end;
  FDrag.ShowCursors;
end;

procedure TTaskBoardView.RefreshDragCursors;
begin
  FDrag.ShowCursors;
end;

procedure TTaskBoardView.ScrollColumnToTop(Status: TTaskStatus);
begin
  FColumns[Status].ScrollToTop;
end;

function TTaskBoardView.StatusOf(Sender: TObject): TTaskStatus;
var
  Status: TTaskStatus;
begin
  Result := tsTodo;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    if (FColumns[Status] = Sender) or (FTabs[Status] = Sender) then
      Result := Status;
end;

procedure TTaskBoardView.EndDrag;
begin
  FDrag.Finish;
end;

procedure TTaskBoardView.CancelDrag;
begin
  FDrag.Cancel;
end;

function TTaskBoardView.IsDragging: Boolean;
begin
  Result := FDrag.IsDragging;
end;

procedure TTaskBoardView.MoveRolledBack(Id: Int64);
begin
  FFocus.MoveRolledBack(Id);
end;

procedure TTaskBoardView.ShowConflict(Id: Int64);
begin
  FFocus.Conflicted(Id);
end;

procedure TTaskBoardView.RestoreFocus;
var
  Card: TUIBoardCard;
begin
  if (Root = nil) or FIsReloading or not ParentedVisible or not AbsoluteEnabled then
    Exit;
  Card := FFocus.Restore(Root, FColumns, NewTaskButton);
  if Card <> nil then
    ScrollIntoView(Card);
end;

procedure TTaskBoardView.KeyboardChanged(KeyboardHeight: Single);
begin
  FKeyboardHeight := KeyboardHeight;
  Arrange;
end;

function TTaskBoardView.CloseFilters: Boolean;
begin
  Result := Toolbar.CloseFilters;
end;

function TTaskBoardView.CloseCalendar: Boolean;
begin
  Result := Toolbar.CloseCalendar;
end;

procedure TTaskBoardView.StartSession;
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

procedure TTaskBoardView.Leave;
var
  Status: TTaskStatus;
begin
  FFocus.Forget;
  Toolbar.StopPeriodTimer;
  Toolbar.CloseCalendar;
  CloseFilters;
  Scroll.ViewportPosition := PointF(0, 0);
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    ScrollColumnToTop(Status);
end;

procedure TTaskBoardView.ClearingFilters(Sender: TObject);
begin
  FFocus.RememberNewTask;
end;

procedure TTaskBoardView.ToolbarChanged(Sender: TObject);
begin
  Arrange;
end;

// The page of the phone is as long as the content of the column shown.
procedure TTaskBoardView.ColumnHeightChanged(Sender: TObject);
begin
  if not FIsDesktop then
    Arrange;
end;

procedure TTaskBoardView.RetryClick(Sender: TObject);
begin
  FFocus.RememberNewTask(TBoardColumnView(Sender).StateBlock.ActionButton);
  FController.Retry;
end;

procedure TTaskBoardView.LoadMoreClick(Sender: TObject);
var
  Status: TTaskStatus;
begin
  Status := StatusOf(Sender);
  FFocus.RememberLoadMore(FColumns[Status], Status);
  FController.LoadMore(Status);
end;

procedure TTaskBoardView.TabClick(Sender: TObject);
begin
  FController.SelectTab(StatusOf(Sender));
end;

procedure TTaskBoardView.NewClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FEditor.OpenNew;
end;

procedure TTaskBoardView.AdvanceClick(Sender: TObject);
var
  Card: TUIBoardCard;
begin
  Card := TUIBoardCard(Sender);
  FFocus.RememberTask(caStatus, Card);
  FActions.Advance(Card.Task);
end;

procedure TTaskBoardView.MoveBackClick(Sender: TObject);
var
  Card: TUIBoardCard;
begin
  Card := TUIBoardCard(Sender);
  FFocus.RememberTask(caMoveBack, Card);
  FActions.ChangeStatus(Card.Task, tsTodo);
end;

procedure TTaskBoardView.EditClick(Sender: TObject);
var
  Card: TUIBoardCard;
begin
  Card := TUIBoardCard(Sender);
  FFocus.RememberTask(caEdit, Card);
  FEditor.OpenTask(Card.Task);
end;

procedure TTaskBoardView.DeleteClick(Sender: TObject);
var
  Card: TUIBoardCard;
begin
  Card := TUIBoardCard(Sender);
  FFocus.RememberTask(caDelete, Card);
  FActions.AskToDelete(Card.Task);
end;

end.
