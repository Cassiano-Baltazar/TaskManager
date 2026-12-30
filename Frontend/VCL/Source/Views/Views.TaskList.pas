/// <summary> Task list, design system section 4.2: the toolbar, the table and its pages. It only
/// shows and forwards. </summary>
unit Views.TaskList;

interface

uses
  System.Classes, System.Generics.Collections, Winapi.Windows, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, UI.Button, UI.Surface, UI.StateBlock, UI.TaskRow,
  Views.TaskToolbar, Views.TaskListFocus, Models.Task, Models.TaskQuery, Controllers.TaskList,
  Controllers.TaskActions, Controllers.TaskEditor, Controllers.TaskFilters;

type
  TTaskListView = class(TFrame, ITaskListView)
    Toolbar: TTaskToolbarView;
    TableHeader: TPanel;
    DescriptionHeader: TLabel;
    PriorityHeader: TLabel;
    StatusHeader: TLabel;
    CreatedHeader: TLabel;
    FinishedHeader: TLabel;
    ActionsHeader: TLabel;
    Scroll: TScrollBox;
    Content: TPanel;
    StateBlock: TUIStateBlock;
    Paging: TPanel;
    PreviousButton: TButton;
    PageText: TLabel;
    NextButton: TButton;
    procedure PreviousClick(Sender: TObject);
    procedure NextClick(Sender: TObject);
  private
    FController: ITaskListController;
    FActions: ITaskActionsController;
    FEditor: ITaskEditorController;
    FRows: TList<TUITaskRow>;
    FRowCount: Integer;
    FState: TListState;
    FIsReloading: Boolean;
    FCanGoBack: Boolean;
    FCanGoForward: Boolean;
    FFocus: TTaskListFocus;
    procedure ApplyTheme;
    procedure Arrange;
    procedure ArrangeHeader(Left, Top, AvailableWidth: Integer);
    procedure ArrangeScroll(Left, Top, AvailableWidth: Integer);
    procedure ArrangeContent(AvailableWidth: Integer);
    function ArrangeList(AvailableWidth: Integer): Integer;
    function ArrangePaging(Top, AvailableWidth: Integer): Integer;
    procedure EnablePaging;
    function NewRow: TUITaskRow;
    procedure ClearingFilters(Sender: TObject);
    procedure ToolbarHeightChanged(Sender: TObject);
    procedure StateActionClick(Sender: TObject);
    procedure NewClick(Sender: TObject);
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
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary> The frame must be on a window by now. </summary>
    procedure Attach(const Controller: ITaskListController;
      const Actions: ITaskActionsController; const Editor: ITaskEditorController);
    /// <summary> A new user: nothing left of the last one, and the search ready to be typed in.
    /// </summary>
    procedure StartSession;
    /// <summary> Another view takes its place: nothing is left to be given back the focus, and
    /// it opens at the top. </summary>
    procedure Leave;
    /// <summary> Gives the focus back when a change of the screen took it. </summary>
    procedure RestoreFocus;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.Math, System.UITypes, Vcl.Graphics, UI.Theme, UI.Texts, UI.Drawing, UI.Controls;

const
  WidthPagingButton = 112;
  WidthPagingText = 140;

constructor TTaskListView.Create(AOwner: TComponent);
begin
  inherited;
  FRows := TList<TUITaskRow>.Create;
  FFocus := TTaskListFocus.Create;
  ApplyTheme;
  Toolbar.OnClearing := ClearingFilters;
  Toolbar.OnNewTask := NewClick;
  Toolbar.OnHeightChanged := ToolbarHeightChanged;
  StateBlock.OnAction := StateActionClick;
end;

destructor TTaskListView.Destroy;
begin
  // The rows themselves belong to this frame.
  FRows.Free;
  FFocus.Free;
  inherited;
end;

procedure TTaskListView.ApplyTheme;

  procedure StyleHeader(Text: TLabel; const Caption: string);
  begin
    Text.Caption := Caption;
    Text.Font.Height := -ScaleValue(FontSizeLabel);
    Text.Font.Style := [fsBold];
    Text.Font.Color := ToColor(ColorTextMuted);
  end;

begin
  TableHeader.SetupBar(ColorSurface, ColorBorder);
  StyleHeader(DescriptionHeader, STextListColumnDescription);
  StyleHeader(PriorityHeader, STextListColumnPriority);
  StyleHeader(StatusHeader, STextListColumnStatus);
  StyleHeader(CreatedHeader, STextListColumnCreated);
  StyleHeader(FinishedHeader, STextListColumnFinished);
  StyleHeader(ActionsHeader, STextListColumnActions);
  Scroll.Color := ToColor(ColorBackground);
  Content.SetupBar(ColorBackground, ColorBackground);
  Paging.SetupBar(ColorBackground, ColorBackground);
  PageText.Font.Height := -ScaleValue(FontSizeLabel);
  PageText.Font.Color := ToColor(ColorTextMuted);
  PreviousButton.Setup(btSecondary, STextPagingPrevious);
  NextButton.Setup(btSecondary, STextPagingNext);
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
  Arrange;
end;

procedure TTaskListView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Arrange;
end;

// The content is at most 1200 wide, centered. The toolbar and the column headers stay put, and the
// rows scroll under them.
procedure TTaskListView.Arrange;
var
  Padding, ContentWidth, ContentLeft, Top: Integer;
begin
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (Parent = nil) or (FRows = nil) then
    Exit;
  Padding := ScaleValue(Space5);
  ContentWidth := Min(ScaleValue(WidthContent), ClientWidth - 2 * Padding);
  ContentLeft := (ClientWidth - ContentWidth) div 2;
  Toolbar.Arrange(ContentWidth);
  Toolbar.SetBounds(ContentLeft, Padding, Toolbar.Width, Toolbar.Height);
  Top := Toolbar.BoundsRect.Bottom + ScaleValue(Space4);
  TableHeader.Visible := FState = lsTasks;
  if TableHeader.Visible then
  begin
    ArrangeHeader(ContentLeft, Top, ContentWidth);
    Inc(Top, TableHeader.Height);
  end;
  ArrangeScroll(ContentLeft, Top, ContentWidth);
end;

procedure TTaskListView.ArrangeHeader(Left, Top, AvailableWidth: Integer);

  procedure Place(Text: TLabel; Column: TTaskColumn);
  var
    Bounds: TColumnBounds;
  begin
    Bounds := ColumnBounds(Column, AvailableWidth, Self);
    Text.SetBounds(Bounds.Left, ScaleValue((HeightColumnHeader - LineHeightLabel) div 2),
      Bounds.Width, ScaleValue(LineHeightLabel));
  end;

begin
  TableHeader.SetBounds(Left, Top, AvailableWidth, ScaleValue(HeightColumnHeader));
  Place(DescriptionHeader, tcDescription);
  Place(PriorityHeader, tcPriority);
  Place(StatusHeader, tcStatus);
  Place(CreatedHeader, tcCreated);
  Place(FinishedHeader, tcFinished);
  Place(ActionsHeader, tcActions);
end;

// The scroll bar stands in the margin of the page, clear of the rows.
procedure TTaskListView.ArrangeScroll(Left, Top, AvailableWidth: Integer);
begin
  Scroll.SetBounds(Left, Top,
    AvailableWidth + GetSystemMetricsForDpi(SM_CXVSCROLL, CurrentPPI),
    Max(0, ClientHeight - Top - ScaleValue(Space5)));
  // A notch of the wheel moves about one row.
  Scroll.VertScrollBar.Increment := ScaleValue(HeightRow div 3);
  ArrangeContent(AvailableWidth);
end;

// Everything that scrolls is in one panel, so that no part has to know the scroll position.
procedure TTaskListView.ArrangeContent(AvailableWidth: Integer);
var
  Bottom: Integer;
begin
  Bottom := ArrangePaging(ArrangeList(AvailableWidth), AvailableWidth);
  Content.SetBounds(0, -Scroll.VertScrollBar.Position, AvailableWidth, Bottom);
end;

// The rows, or what stands in their place. Answers where the next part goes.
function TTaskListView.ArrangeList(AvailableWidth: Integer): Integer;
var
  Index: Integer;
  Row: TUITaskRow;
begin
  Result := 0;
  StateBlock.Visible := FState <> lsTasks;
  if StateBlock.Visible then
  begin
    StateBlock.Arrange(AvailableWidth);
    StateBlock.SetBounds(0, 0, StateBlock.Width, StateBlock.Height);
    Result := StateBlock.Height;
  end;
  for Index := 0 to FRows.Count - 1 do
  begin
    Row := FRows[Index];
    Row.Visible := (Index < FRowCount) and (FState = lsTasks);
    if not Row.Visible then
      Continue;
    Row.Arrange(AvailableWidth);
    Row.Top := Result;
    Inc(Result, Row.Height);
  end;
end;

function TTaskListView.ArrangePaging(Top, AvailableWidth: Integer): Integer;
var
  ButtonWidth, ButtonHeight, TextWidth, Gap, Start: Integer;
begin
  Paging.Visible := (PageText.Caption <> '') and (FState = lsTasks);
  if not Paging.Visible then
    Exit(Top);
  ButtonWidth := ScaleValue(WidthPagingButton);
  ButtonHeight := ScaleValue(HeightControl);
  TextWidth := ScaleValue(WidthPagingText);
  Gap := ScaleValue(Space3);
  Paging.SetBounds(0, Top + ScaleValue(Space4), AvailableWidth, ButtonHeight);
  Start := (AvailableWidth - 2 * ButtonWidth - TextWidth - 2 * Gap) div 2;
  PreviousButton.SetBounds(Start, 0, ButtonWidth, ButtonHeight);
  PageText.SetBounds(Start + ButtonWidth + Gap,
    (ButtonHeight - ScaleValue(LineHeightLabel)) div 2, TextWidth, ScaleValue(LineHeightLabel));
  NextButton.SetBounds(Start + ButtonWidth + TextWidth + 2 * Gap, 0, ButtonWidth, ButtonHeight);
  Result := Paging.BoundsRect.Bottom;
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
      StateBlock.ShowMessage(STextEmptyTitle, STextEmptyMessage, STextListNewTask, btPrimary);
    lsNoMatch:
      StateBlock.ShowMessage(STextNoResultsTitle, Message,
        STextListClearFilters, btSecondary);
  end;
  Arrange;
end;

function TTaskListView.NewRow: TUITaskRow;
begin
  Result := TUITaskRow.Create(Self);
  // Each row is loaded with the name of the .dfm, which must be free for the next.
  Result.Name := 'TaskRow' + FRows.Count.ToString;
  Result.Parent := Content;
  // The paging comes after the tasks for the Tab key too.
  Result.TabOrder := Paging.TabOrder;
  Result.OnAdvance := AdvanceClick;
  Result.OnEdit := EditClick;
  Result.OnDelete := DeleteClick;
  FRows.Add(Result);
end;

// The rows are reused from page to page: a page holds at most PageSize of them.
procedure TTaskListView.ShowTasks(const Tasks: TArray<TTaskItem>);
var
  Index: Integer;
begin
  FRowCount := Length(Tasks);
  while FRows.Count < FRowCount do
    NewRow;
  for Index := 0 to FRowCount - 1 do
    FRows[Index].ShowTask(Tasks[Index]);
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
  PageText.Caption := Position;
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

// The caption of a filters button is for the narrow layout, which this client does not have.
procedure TTaskListView.ShowQuery(const SearchText: string; const Query: TTaskQuery;
  const FiltersCaption: string; CanClear: Boolean);
begin
  Toolbar.ShowQuery(SearchText, Query, CanClear);
end;

procedure TTaskListView.ShowPeriod(const State: TPeriodState);
begin
  Toolbar.ShowPeriod(State);
end;

procedure TTaskListView.ToolbarHeightChanged(Sender: TObject);
begin
  Arrange;
end;

procedure TTaskListView.SetTaskBusy(Id: Int64; Busy: Boolean);
var
  Index: Integer;
begin
  for Index := 0 to FRowCount - 1 do
    if FRows[Index].Task.Id = Id then
      FRows[Index].ShowBusy(Busy);
end;

procedure TTaskListView.ScrollToTop;
begin
  Scroll.VertScrollBar.Position := 0;
end;

procedure TTaskListView.StartSession;
begin
  Leave;
  // What the last user searched for is not to be undone back.
  Toolbar.ClearSearch;
  // A screen that was hidden while the window changed has not been arranged.
  Arrange;
  Toolbar.SearchInput.FocusInput;
end;

procedure TTaskListView.Leave;
begin
  Toolbar.StopWaiting;
  FFocus.Forget;
  ScrollToTop;
end;

procedure TTaskListView.RestoreFocus;
begin
  if not FIsReloading then
    FFocus.Restore(FRows, Toolbar.NewButton);
end;

procedure TTaskListView.ClearingFilters(Sender: TObject);
begin
  FFocus.RememberNewTask(StateBlock.ActionButton);
end;

procedure TTaskListView.StateActionClick(Sender: TObject);
begin
  case FState of
    lsEmpty:
      begin
        FFocus.RememberNewTask(StateBlock.ActionButton);
        FEditor.OpenNew;
      end;
    lsNoMatch:
      Toolbar.ClearFilters;
    lsFailed:
      begin
        FFocus.RememberNewTask(StateBlock.ActionButton);
        FController.Reload;
      end;
  end;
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
  Row: TUITaskRow;
begin
  Row := TUITaskRow(Sender);
  FFocus.RememberTask(taStatus, Row);
  FActions.Advance(Row.Task);
end;

procedure TTaskListView.NewClick(Sender: TObject);
begin
  FFocus.RememberNewTask;
  FEditor.OpenNew;
end;

procedure TTaskListView.EditClick(Sender: TObject);
var
  Row: TUITaskRow;
begin
  Row := TUITaskRow(Sender);
  FFocus.RememberTask(taEdit, Row);
  FEditor.OpenTask(Row.Task);
end;

procedure TTaskListView.DeleteClick(Sender: TObject);
var
  Row: TUITaskRow;
begin
  Row := TUITaskRow(Sender);
  FFocus.RememberTask(taDelete, Row);
  FActions.AskToDelete(Row.Task);
end;

end.
