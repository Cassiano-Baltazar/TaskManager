/// <summary> Board, design system sections 3.12 to 4.9, desktop layout: the toolbar and three
/// columns side by side. It only shows and forwards. </summary>
unit Views.TaskBoard;

interface

uses
  System.Classes, System.Types, Winapi.Windows, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, UI.Surface, UI.BoardCard, Views.TaskToolbar, Views.BoardColumn,
  Views.TaskBoardFocus, Views.TaskBoardDrag, Models.Task, Models.TaskQuery,
  Controllers.BoardColumn, Controllers.TaskBoard, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.TaskFilters;

type
  TTaskBoardView = class(TFrame, ITaskBoardView)
    Scroll: TScrollBox;
    Page: TPanel;
    Toolbar: TTaskToolbarView;
    TodoColumn: TBoardColumnView;
    DoingColumn: TBoardColumnView;
    DoneColumn: TBoardColumnView;
  private
    FController: ITaskBoardController;
    FActions: ITaskActionsController;
    FEditor: ITaskEditorController;
    FColumns: TBoardColumns;
    FFocus: TTaskBoardFocus;
    FDrag: TTaskBoardDrag;
    FIsReloading: Boolean;
    procedure ApplyTheme;
    procedure WireParts;
    procedure WireCard(Card: TUIBoardCard);
    procedure ArrangeColumns(Left, Top, AvailableWidth, AvailableHeight: Integer);
    function StatusOf(Sender: TObject): TTaskStatus;
    procedure PressCard(Card: TUIBoardCard; const ScreenPoint: TPoint);
    procedure ClearingFilters(Sender: TObject);
    procedure ToolbarHeightChanged(Sender: TObject);
    procedure NewClick(Sender: TObject);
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
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Attach(const Controller: ITaskBoardController;
      const Actions: ITaskActionsController; const Editor: ITaskEditorController);
    procedure Arrange;
    /// <summary> A new user: nothing left of the last one, and the search ready to be typed in.
    /// </summary>
    procedure StartSession;
    /// <summary> Another view takes its place: nothing is left to be given back the focus, and
    /// it opens at the top. </summary>
    procedure Leave;
    /// <summary> Gives the focus back when a change of the screen took it. </summary>
    procedure RestoreFocus;
    function IsDragging: Boolean;
    /// <summary> Escape, or the window left: the card returns. </summary>
    procedure CancelDrag;
    property Drag: TTaskBoardDrag read FDrag;
  end;

implementation

{$R *.dfm}

uses
  System.Math, UI.Theme, UI.Drawing;

const
  ColumnGap = Space4;
  MinColumnHeight = Space2 + HeightColumnHeader + Space2 + HeightCard + Space2;

constructor TTaskBoardView.Create(AOwner: TComponent);
var
  Status: TTaskStatus;
begin
  inherited;
  FFocus := TTaskBoardFocus.Create;
  FColumns[tsTodo] := TodoColumn;
  FColumns[tsDoing] := DoingColumn;
  FColumns[tsDone] := DoneColumn;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    FColumns[Status].SetStatus(Status);
  FDrag := TTaskBoardDrag.Create(Self, FColumns, FFocus);
  ApplyTheme;
  WireParts;
end;

destructor TTaskBoardView.Destroy;
begin
  // The drag control belongs to this frame.
  FFocus.Free;
  inherited;
end;

procedure TTaskBoardView.ApplyTheme;
begin
  Scroll.Color := ToColor(ColorBackground);
  Page.SetupBar(ColorBackground, ColorBackground);
end;

procedure TTaskBoardView.WireParts;
var
  Column: TBoardColumnView;
begin
  Toolbar.HasStatusFilter := False;
  Toolbar.OnNewTask := NewClick;
  Toolbar.OnClearing := ClearingFilters;
  Toolbar.OnHeightChanged := ToolbarHeightChanged;
  for Column in FColumns do
  begin
    Column.OnNewCard := WireCard;
    Column.OnRetry := RetryClick;
    Column.OnLoadMore := LoadMoreClick;
  end;
end;

procedure TTaskBoardView.WireCard(Card: TUIBoardCard);
begin
  Card.OnPress := PressCard;
  Card.OnAdvance := AdvanceClick;
  Card.OnMoveBack := MoveBackClick;
  Card.OnEdit := EditClick;
  Card.OnDelete := DeleteClick;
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
begin
  inherited;
  Arrange;
end;

procedure TTaskBoardView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Arrange;
end;

// The content is at most 1200 wide, centered. The columns fill the height, and each scrolls on
// its own; in a window too low for a card the page scrolls.
procedure TTaskBoardView.Arrange;
var
  Padding, ContentWidth, ContentLeft, Top, ColumnHeight, PageHeight, PageWidth: Integer;
begin
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (Parent = nil) or (FFocus = nil) then
    Exit;
  Padding := ScaleValue(Space5);
  ContentWidth := Min(ScaleValue(WidthContent), ClientWidth - 2 * Padding);
  ContentLeft := (ClientWidth - ContentWidth) div 2;
  Scroll.SetBounds(0, 0, ClientWidth, ClientHeight);
  Scroll.VertScrollBar.Increment := ScaleValue(HeightRow div 3);
  Toolbar.Arrange(ContentWidth);
  Toolbar.SetBounds(ContentLeft, Padding, Toolbar.Width, Toolbar.Height);
  Top := Toolbar.BoundsRect.Bottom + ScaleValue(Space4);
  ColumnHeight := Max(ScaleValue(MinColumnHeight), ClientHeight - Top - Padding);
  PageHeight := Top + ColumnHeight + Padding;
  PageWidth := ClientWidth;
  if PageHeight > ClientHeight then
    Dec(PageWidth, GetSystemMetricsForDpi(SM_CXVSCROLL, CurrentPPI));
  Page.SetBounds(0, -Scroll.VertScrollBar.Position, PageWidth, PageHeight);
  ArrangeColumns(ContentLeft, Top, ContentWidth, ColumnHeight);
end;

procedure TTaskBoardView.ArrangeColumns(Left, Top, AvailableWidth, AvailableHeight: Integer);
var
  Status: TTaskStatus;
  Gap, ColumnWidth: Integer;
begin
  Gap := ScaleValue(ColumnGap);
  ColumnWidth := (AvailableWidth - 2 * Gap) div 3;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
  begin
    FColumns[Status].SetBounds(Left + Ord(Status) * (ColumnWidth + Gap), Top, ColumnWidth,
      AvailableHeight);
    FColumns[Status].Arrange;
  end;
end;

procedure TTaskBoardView.ShowColumn(Status: TTaskStatus; const State: TColumnState);
begin
  FColumns[Status].ShowState(State);
  FDrag.ShowCursors;
end;

// The tabs belong to the phone layout, which this client does not have.
procedure TTaskBoardView.ShowTab(Status: TTaskStatus);
begin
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
  Toolbar.ShowQuery(SearchText, Query, CanClear);
end;

procedure TTaskBoardView.ShowPeriod(const State: TPeriodState);
begin
  Toolbar.ShowPeriod(State);
end;

procedure TTaskBoardView.ToolbarHeightChanged(Sender: TObject);
begin
  Arrange;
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
begin
  if not FIsReloading then
    FFocus.Restore(FColumns, Toolbar.NewButton);
end;

procedure TTaskBoardView.StartSession;
begin
  Leave;
  // What the last user searched for is not to be undone back.
  Toolbar.ClearSearch;
  // A screen that was hidden while the window changed has not been arranged.
  Arrange;
  Toolbar.SearchInput.FocusInput;
end;

procedure TTaskBoardView.Leave;
var
  Status: TTaskStatus;
begin
  Toolbar.StopWaiting;
  FFocus.Forget;
  Scroll.VertScrollBar.Position := 0;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    ScrollColumnToTop(Status);
end;

function TTaskBoardView.StatusOf(Sender: TObject): TTaskStatus;
var
  Status: TTaskStatus;
begin
  Result := tsTodo;
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    if FColumns[Status] = Sender then
      Result := Status;
end;

procedure TTaskBoardView.PressCard(Card: TUIBoardCard; const ScreenPoint: TPoint);
begin
  FDrag.Press(Card, ScreenPoint);
end;

procedure TTaskBoardView.ClearingFilters(Sender: TObject);
begin
  FFocus.RememberNewTask;
end;

procedure TTaskBoardView.NewClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FEditor.OpenNew;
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
