/// <summary> The tasks of one status on the board: its own calls, so it loads and fails on its
/// own. What it loaded is only what the API said; a move that the API does not show yet is laid
/// over it, by the number of the task (design system sections 3.12 and 4.8). </summary>
unit Controllers.BoardColumn;

interface

uses
  System.SysUtils, System.Generics.Collections, Models.ApiFailure, Models.Task,
  Models.TaskQuery, Services.Tasks, Services.Background, Controllers.TaskChanges,
  Controllers.Messages;

const
  UnknownTotal = -1;

type
  TColumnPhase = (cpLoading, cpFailed, cpEmpty, cpTasks);
  /// <summary> A reload keeps what was loaded; a restart goes back to the first page; more adds
  /// the next one. </summary>
  TColumnCall = (ccReload, ccRestart, ccMore);

  TColumnState = record
    Phase: TColumnPhase;
    /// <summary> That of cpFailed. </summary>
    Message: string;
    Tasks: TArray<TTaskItem>;
    /// <summary> UnknownTotal before the first answer. </summary>
    Total: Integer;
    HasMore: Boolean;
    LoadingMore: Boolean;
    /// <summary> What to say in cpEmpty. </summary>
    EmptyText: string;
  end;

  TBoardColumn = class;
  TColumnEvent = procedure(Column: TBoardColumn) of object;
  TColumnFailedEvent = procedure(const Message: string) of object;
  TColumnSettledEvent = procedure(Call: TColumnCall) of object;

  TBoardColumn = class
  private
    type
      /// <summary> A task shown arriving on top, or leaving, until the API shows it. </summary>
      TOverlay = record
        Task: TTaskItem;
        Arriving: Boolean;
        Confirmed: Boolean;
        Serial: Integer;
      end;
    var
      /// <summary> Who owns the column: kept alive while a call of it runs. </summary>
      [unsafe] FOwner: IInterface;
      FStatus: TTaskStatus;
      FService: ITaskService;
      FRunner: IBackgroundRunner;
      FTasks: TArray<TTaskItem>;
      FTotal: Integer;
      FPages: Integer;
      FQuery: TTaskQuery;
      FHasContent: Boolean;
      FFailure: string;
      FLoading: Boolean;
      FLoadingMore: Boolean;
      FRestarting: Boolean;
      /// <summary> Number of the newest call: answers to older ones are ignored. </summary>
      FRequest: Integer;
      FOverlays: TList<TOverlay>;
      FAcceptedReloads: Integer;
      FSerial: Integer;
      FOnChanged: TColumnEvent;
      FOnScrollToTop: TColumnEvent;
      FOnFailed: TColumnFailedEvent;
      FOnSettled: TColumnSettledEvent;
    procedure Load(Call: TColumnCall; const Query: TTaskQuery; Pages: Integer);
    procedure Send(Call: TColumnCall; const Query: TTaskQuery);
    procedure Accept(Call: TColumnCall; const Query: TTaskQuery; const Page: TTaskPage);
    procedure Append(const Page: TTaskPage);
    procedure Fail(const Failure: TApiFailure);
    procedure Settle(Call: TColumnCall);
    procedure ForgetConfirmed;
    function HasConfirmed: Boolean;
    function EmptyText: string;
    function OverlayIndex(Id: Int64): Integer;
    procedure Changed;
  public
    constructor Create(const Owner: IInterface; Status: TTaskStatus;
      const Service: ITaskService; const Runner: IBackgroundRunner);
    destructor Destroy; override;
    /// <summary> The first page of this selection, scrolled to the top. </summary>
    procedure Restart(const Selection: TTaskQuery);
    /// <summary> As many pages as are loaded, in one call, up to MaxPageSize tasks. </summary>
    procedure Reload(const Selection: TTaskQuery);
    procedure LoadMore;
    /// <summary> Forgets what was loaded and ignores the calls still running. </summary>
    procedure Reset;
    function State: TColumnState;
    function Find(Id: Int64; out Task: TTaskItem): Boolean;
    /// <summary> Shows the task arriving on top, or leaving, before the API does. </summary>
    function ShowMove(const Task: TTaskItem; Arriving: Boolean): IShownMove;
    property Status: TTaskStatus read FStatus;
    property Loading: Boolean read FLoading;
    property HasContent: Boolean read FHasContent;
    property OnChanged: TColumnEvent read FOnChanged write FOnChanged;
    property OnScrollToTop: TColumnEvent read FOnScrollToTop write FOnScrollToTop;
    property OnFailed: TColumnFailedEvent read FOnFailed write FOnFailed;
    property OnSettled: TColumnSettledEvent read FOnSettled write FOnSettled;
  end;

implementation

uses
  System.Math, UI.Texts;

type
  TColumnMove = class(TInterfacedObject, IShownMove)
  private
    FOwner: IInterface;
    FColumn: TBoardColumn;
    FId: Int64;
    FSerial: Integer;
    FPrevious: TBoardColumn.TOverlay;
    FHadPrevious: Boolean;
    FReloadsBefore: Integer;
  public
    procedure Confirm;
    procedure Undo;
  end;

constructor TBoardColumn.Create(const Owner: IInterface; Status: TTaskStatus;
  const Service: ITaskService; const Runner: IBackgroundRunner);
begin
  inherited Create;
  FOwner := Owner;
  FStatus := Status;
  FService := Service;
  FRunner := Runner;
  FOverlays := TList<TOverlay>.Create;
  Reset;
end;

destructor TBoardColumn.Destroy;
begin
  FOverlays.Free;
  inherited;
end;

procedure TBoardColumn.Reset;
begin
  Inc(FRequest);
  FTasks := nil;
  FTotal := 0;
  FPages := 1;
  FQuery := TTaskQuery.Initial;
  FHasContent := False;
  FFailure := '';
  FLoading := False;
  FLoadingMore := False;
  FRestarting := False;
  FOverlays.Clear;
end;

procedure TBoardColumn.Restart(const Selection: TTaskQuery);
begin
  FRestarting := True;
  Load(ccRestart, Selection, 1);
end;

// A restart not answered yet stays a restart: the pages loaded are those of the old selection.
procedure TBoardColumn.Reload(const Selection: TTaskQuery);
begin
  if FRestarting then
    Restart(Selection)
  else
    Load(ccReload, Selection, Min(FPages, MaxPageSize div DefaultPageSize));
end;

procedure TBoardColumn.Load(Call: TColumnCall; const Query: TTaskQuery; Pages: Integer);
var
  Asked: TTaskQuery;
begin
  Asked := Query;
  Asked.Status := Ord(FStatus);
  Asked.PageIndex := 1;
  Asked.PageSize := Pages * DefaultPageSize;
  FLoading := True;
  FLoadingMore := False;
  FFailure := '';
  Changed;
  Send(Call, Asked);
end;

procedure TBoardColumn.LoadMore;
var
  Asked: TTaskQuery;
begin
  if not FHasContent or FLoading or FLoadingMore then
    Exit;
  // A confirmed move not reloaded yet shifts the pages of the API by one: the next would skip
  // a task.
  if HasConfirmed then
  begin
    Reload(FQuery);
    Exit;
  end;
  Asked := FQuery;
  Asked.PageIndex := FPages + 1;
  Asked.PageSize := DefaultPageSize;
  FLoadingMore := True;
  Changed;
  Send(ccMore, Asked);
end;

procedure TBoardColumn.Send(Call: TColumnCall; const Query: TTaskQuery);
var
  KeepAlive: IInterface;
  Service: ITaskService;
  Asked: TTaskQuery;
  Page: TTaskPage;
  Request: Integer;
begin
  KeepAlive := FOwner;
  Service := FService;
  Asked := Query;
  Inc(FRequest);
  Request := FRequest;
  FRunner.Run(
    procedure
    begin
      Page := Service.List(Asked);
    end,
    procedure(Failure: TApiFailure)
    begin
      if (KeepAlive = nil) or (Request <> FRequest) or (Failure.Kind = fkSessionEnded) then
        Exit;
      if Failure.Kind <> fkNone then
        Fail(Failure)
      else if Call = ccMore then
      begin
        Append(Page);
        Exit;
      end
      else
        Accept(Call, Asked, Page);
      Settle(Call);
    end);
end;

procedure TBoardColumn.Accept(Call: TColumnCall; const Query: TTaskQuery; const Page: TTaskPage);
begin
  FTasks := Page.Items;
  FTotal := Page.TotalResults;
  FPages := Query.PageSize div DefaultPageSize;
  FQuery := Query;
  FHasContent := True;
  FRestarting := False;
  Inc(FAcceptedReloads);
  ForgetConfirmed;
  FLoading := False;
  Changed;
  if (Call = ccRestart) and Assigned(FOnScrollToTop) then
    FOnScrollToTop(Self);
end;

procedure TBoardColumn.Append(const Page: TTaskPage);
var
  Task, Shown: TTaskItem;
  Known, Added: Boolean;
begin
  Added := False;
  for Task in Page.Items do
  begin
    Known := False;
    for Shown in FTasks do
      Known := Known or (Shown.Id = Task.Id);
    if Known then
      Continue;
    FTasks := FTasks + [Task];
    Added := True;
  end;
  FTotal := Page.TotalResults;
  Inc(FPages);
  FLoadingMore := False;
  Changed;
  // Nothing new: what is missing was added above, and only a reload brings it.
  if not Added and (Length(FTasks) < FTotal) then
    Reload(FQuery);
  Settle(ccMore);
end;

// Cards on screen stay there; the failure is only told.
procedure TBoardColumn.Fail(const Failure: TApiFailure);
var
  WasMore: Boolean;
begin
  WasMore := FLoadingMore;
  if not WasMore then
  begin
    FLoading := False;
    FRestarting := False;
  end;
  FLoadingMore := False;
  if not FHasContent then
    FFailure := FirstFailureText(Failure);
  Changed;
  if FHasContent and Assigned(FOnFailed) then
    FOnFailed(FirstFailureText(Failure));
end;

procedure TBoardColumn.Settle(Call: TColumnCall);
begin
  if Assigned(FOnSettled) then
    FOnSettled(Call);
end;

procedure TBoardColumn.Changed;
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

function TBoardColumn.State: TColumnState;
var
  Overlay: TOverlay;
  Others: TArray<TTaskItem>;
  Task: TTaskItem;
begin
  Result := Default(TColumnState);
  Result.Total := UnknownTotal;
  Result.LoadingMore := FLoadingMore;
  if not FHasContent then
  begin
    Result.Message := FFailure;
    if FFailure <> '' then
      Result.Phase := cpFailed;
    Exit;
  end;
  Result.Tasks := FTasks;
  Result.Total := FTotal;
  for Overlay in FOverlays do
  begin
    Others := nil;
    for Task in Result.Tasks do
      if Task.Id <> Overlay.Task.Id then
        Others := Others + [Task];
    // Counted only if what was loaded does not show the move yet.
    Result.Total := Result.Total + Ord(Overlay.Arriving) -
      (Length(Result.Tasks) - Length(Others));
    Result.Tasks := Others;
    if Overlay.Arriving then
      Result.Tasks := [Overlay.Task] + Result.Tasks;
  end;
  Result.Total := Max(Result.Total, Length(Result.Tasks));
  Result.HasMore := Length(FTasks) < FTotal;
  Result.EmptyText := EmptyText;
  if Result.Tasks = nil then
    Result.Phase := cpEmpty
  else
    Result.Phase := cpTasks;
end;

// The status of the query is that of the column, so it does not count as a filter.
function TBoardColumn.EmptyText: string;
begin
  if FQuery.LooksForUnfinishedByFinishDate then
    Result := STextPeriodOnlyDone
  else if (FQuery.Search <> '') or (FQuery.Priority <> NoFilter) or FQuery.Period.HasDate then
    Result := STextNoResultsTitle
  else
    Result := STextBoardEmptyColumn;
end;

function TBoardColumn.Find(Id: Int64; out Task: TTaskItem): Boolean;
var
  Shown: TTaskItem;
begin
  for Shown in State.Tasks do
    if Shown.Id = Id then
    begin
      Task := Shown;
      Exit(True);
    end;
  Result := False;
end;

function TBoardColumn.OverlayIndex(Id: Int64): Integer;
begin
  for Result := 0 to FOverlays.Count - 1 do
    if FOverlays[Result].Task.Id = Id then
      Exit;
  Result := -1;
end;

function TBoardColumn.HasConfirmed: Boolean;
var
  Overlay: TOverlay;
begin
  for Overlay in FOverlays do
    if Overlay.Confirmed then
      Exit(True);
  Result := False;
end;

procedure TBoardColumn.ForgetConfirmed;
var
  Index: Integer;
begin
  for Index := FOverlays.Count - 1 downto 0 do
    if FOverlays[Index].Confirmed then
      FOverlays.Delete(Index);
end;

function TBoardColumn.ShowMove(const Task: TTaskItem; Arriving: Boolean): IShownMove;
var
  Move: TColumnMove;
  Overlay: TOverlay;
  Index: Integer;
begin
  Move := TColumnMove.Create;
  Result := Move;
  Move.FOwner := FOwner;
  Move.FColumn := Self;
  Move.FId := Task.Id;
  Move.FReloadsBefore := FAcceptedReloads;
  Index := OverlayIndex(Task.Id);
  Move.FHadPrevious := Index >= 0;
  if Move.FHadPrevious then
  begin
    Move.FPrevious := FOverlays[Index];
    FOverlays.Delete(Index);
  end;
  Inc(FSerial);
  Move.FSerial := FSerial;
  Overlay := Default(TOverlay);
  Overlay.Task := Task;
  Overlay.Arriving := Arriving;
  Overlay.Serial := FSerial;
  FOverlays.Add(Overlay);
  Changed;
  if Arriving and Assigned(FOnScrollToTop) then
    FOnScrollToTop(Self);
end;

procedure TColumnMove.Confirm;
var
  Index: Integer;
  Overlay: TBoardColumn.TOverlay;
begin
  Index := FColumn.OverlayIndex(FId);
  if (Index < 0) or (FColumn.FOverlays[Index].Serial <> FSerial) then
    Exit;
  Overlay := FColumn.FOverlays[Index];
  Overlay.Confirmed := True;
  FColumn.FOverlays[Index] := Overlay;
end;

// What a newer reload brought is not covered again with the move from before it.
procedure TColumnMove.Undo;
var
  Index: Integer;
begin
  Index := FColumn.OverlayIndex(FId);
  if (Index < 0) or (FColumn.FOverlays[Index].Serial <> FSerial) then
    Exit;
  FColumn.FOverlays.Delete(Index);
  if FHadPrevious and (FColumn.FAcceptedReloads = FReloadsBefore) then
    FColumn.FOverlays.Add(FPrevious);
  FColumn.Changed;
end;

end.
