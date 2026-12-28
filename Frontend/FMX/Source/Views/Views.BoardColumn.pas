/// <summary> One column of the board, design system section 3.12. On the desktop it is a panel
/// with a header and a body that scrolls; on the phone only its content is used, inside the page.
/// It shows what it is given and keeps a card with its task from one load to the next. </summary>
unit Views.BoardColumn;

interface

uses
  System.Classes, System.Types, System.Generics.Collections, FMX.Types, FMX.Controls, FMX.Forms,
  FMX.Layouts, FMX.Objects, UI.Button, UI.Chip, UI.StateBlock, UI.BoardCard, Models.Task,
  Controllers.BoardColumn, Controllers.TaskBoard;

type
  TBoardCardEvent = procedure(Card: TUIBoardCard) of object;

  TBoardColumnView = class(TFrame)
    Surface: TRectangle;
    StatusChip: TUIChip;
    TotalText: TText;
    Body: TVertScrollBox;
    Content: TLayout;
    StateBlock: TUIStateBlock;
    EmptyText: TText;
    MoreButton: TUIButton;
    procedure MoreClick(Sender: TObject);
  private
    FCards: TList<TUIBoardCard>;
    FShown: Integer;
    FCreated: Integer;
    FState: TColumnState;
    FTarget: TDropTarget;
    FContentWidth: Single;
    FOnNewCard: TBoardCardEvent;
    FOnRetry: TNotifyEvent;
    FOnLoadMore: TNotifyEvent;
    FOnHeightChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure ShowParts;
    procedure ShowHeader;
    procedure ShowCards(const Tasks: TArray<TTaskItem>);
    function CardFor(const Task: TTaskItem; Free: TList<TUIBoardCard>): TUIBoardCard;
    function NewCard: TUIBoardCard;
    procedure PutAway(Card: TUIBoardCard);
    procedure ArrangeContent;
    procedure StateActionClick(Sender: TObject);
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure SetStatus(Status: TTaskStatus);
    procedure ShowState(const State: TColumnState);
    procedure ShowTarget(Target: TDropTarget; Hovered: Boolean);
    /// <summary> The content goes into the page of the phone, at this place and width.
    /// </summary>
    procedure PlaceInPage(Page: TFmxObject; Left, Top, AvailableWidth: Single);
    /// <summary> The content goes back into the panel. </summary>
    procedure PlaceInPanel;
    function FindCard(Id: Int64): TUIBoardCard;
    /// <summary> Those with a task, from the top. </summary>
    function Cards: TArray<TUIBoardCard>;
    procedure ScrollToTop;
    property OnNewCard: TBoardCardEvent read FOnNewCard write FOnNewCard;
    property OnRetry: TNotifyEvent read FOnRetry write FOnRetry;
    property OnLoadMore: TNotifyEvent read FOnLoadMore write FOnLoadMore;
    property OnHeightChanged: TNotifyEvent read FOnHeightChanged write FOnHeightChanged;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Math, System.UITypes, FMX.Graphics, UI.Theme, UI.Texts, UI.Controls;

const
  PaddingPanel = Space2;
  HeaderTop = PaddingPanel;
  BodyTop = PaddingPanel + HeightColumnHeader + Space2;
  HeightEmpty = 2 * Space5 + LineHeightLabel;
  CardGap = Space2;

constructor TBoardColumnView.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the body from the Tab key.
  Surface.TabOrder := 0;
  FCards := TList<TUIBoardCard>.Create;
  FState.Total := UnknownTotal;
  StateBlock.OnAction := StateActionClick;
  ApplyTheme;
  ShowParts;
end;

destructor TBoardColumnView.Destroy;
begin
  // The frames themselves belong to this one.
  FCards.Free;
  inherited;
end;

function TBoardColumnView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TBoardColumnView.ApplyTheme;
begin
  Surface.Fill.Kind := TBrushKind.None;
  TotalText.TextSettings.Font.Size := FontSizeLabel;
  TotalText.TextSettings.FontColor := ColorTextMuted;
  EmptyText.TextSettings.Font.Size := FontSizeLabel;
  EmptyText.TextSettings.FontColor := ColorTextMuted;
  MoreButton.Setup(btSecondary, STextBoardLoadMore);
  ShowTarget(dtNone, False);
end;

procedure TBoardColumnView.SetStatus(Status: TTaskStatus);
begin
  StatusChip.ShowStatus(Status);
end;

procedure TBoardColumnView.ShowState(const State: TColumnState);
begin
  FState := State;
  ShowCards(State.Tasks);
  ShowParts;
end;

procedure TBoardColumnView.ShowParts;
begin
  StateBlock.Visible := FState.Phase in [cpLoading, cpFailed];
  if FState.Phase = cpLoading then
    StateBlock.ShowLoading(STextListLoading);
  if FState.Phase = cpFailed then
    StateBlock.ShowMessage(STextLoadErrorTitle, FState.Message, STextLoadErrorRetry, btPrimary);
  EmptyText.Visible := FState.Phase = cpEmpty;
  if FState.Filtered then
    EmptyText.Text := STextNoResultsTitle
  else
    EmptyText.Text := STextBoardEmptyColumn;
  MoreButton.Visible := FState.HasMore and (FState.Phase in [cpTasks, cpEmpty]);
  // Not disabled, so that it keeps the focus.
  MoreButton.Available := not FState.LoadingMore;
  if FState.LoadingMore then
    MoreButton.Text := STextBoardLoadingMore
  else
    MoreButton.Text := STextBoardLoadMore;
  ShowHeader;
  ArrangeContent;
end;

procedure TBoardColumnView.ShowHeader;
begin
  if FTarget = dtRefused then
    TotalText.Text := STextBoardDropRefused
  else if FState.Total = UnknownTotal then
    TotalText.Text := ''
  else
    TotalText.Text := FState.Total.ToString;
end;

// A card stays with its task, so that the focus it holds stays with it too.
procedure TBoardColumnView.ShowCards(const Tasks: TArray<TTaskItem>);
var
  Free, Next: TList<TUIBoardCard>;
  Card: TUIBoardCard;
  Task: TTaskItem;
  Index: Integer;
  Staying: TDictionary<Int64, Boolean>;
begin
  Staying := TDictionary<Int64, Boolean>.Create;
  Free := TList<TUIBoardCard>.Create;
  Next := TList<TUIBoardCard>.Create;
  try
    for Task in Tasks do
      Staying.AddOrSetValue(Task.Id, True);
    for Index := 0 to FCards.Count - 1 do
      if (Index >= FShown) or not Staying.ContainsKey(FCards[Index].Task.Id) then
        Free.Add(FCards[Index]);
    for Task in Tasks do
      Next.Add(CardFor(Task, Free));
    for Card in Free do
      PutAway(Card);
    FShown := Next.Count;
    Next.AddRange(Free);
    FCards.Clear;
    FCards.AddRange(Next);
  finally
    Next.Free;
    Free.Free;
    Staying.Free;
  end;
end;

function TBoardColumnView.CardFor(const Task: TTaskItem;
  Free: TList<TUIBoardCard>): TUIBoardCard;
var
  Card: TUIBoardCard;
begin
  Result := FindCard(Task.Id);
  if Result = nil then
  begin
    if Free.Count > 0 then
    begin
      Card := Free.ExtractAt(0);
      // Its buttons now stand for another task.
      TakeFocusFrom(Root, Card);
      Result := Card;
    end
    else
      Result := NewCard;
  end;
  Result.ShowTask(Task);
  Result.Visible := True;
end;

function TBoardColumnView.NewCard: TUIBoardCard;
begin
  Result := TUIBoardCard.Create(Self);
  // Each one is loaded with the name of the .fmx, which must be free for the next.
  Result.Name := 'BoardCard' + FCreated.ToString;
  Inc(FCreated);
  Result.Parent := Content;
  if Assigned(FOnNewCard) then
    FOnNewCard(Result);
end;

procedure TBoardColumnView.PutAway(Card: TUIBoardCard);
begin
  TakeFocusFrom(Root, Card);
  Card.Visible := False;
end;

function TBoardColumnView.FindCard(Id: Int64): TUIBoardCard;
var
  Index: Integer;
begin
  for Index := 0 to FShown - 1 do
    if FCards[Index].Task.Id = Id then
      Exit(FCards[Index]);
  Result := nil;
end;

function TBoardColumnView.Cards: TArray<TUIBoardCard>;
var
  Index: Integer;
begin
  SetLength(Result, FShown);
  for Index := 0 to FShown - 1 do
    Result[Index] := FCards[Index];
end;

procedure TBoardColumnView.ArrangeContent;
var
  Top: Single;
  Card: TUIBoardCard;
  Order: Integer;
  PreviousHeight: Single;
begin
  if (FCards = nil) or (FContentWidth <= 0) then
    Exit;
  PreviousHeight := Content.Height;
  Top := 0;
  if StateBlock.Visible then
  begin
    StateBlock.Arrange(FContentWidth);
    StateBlock.Position.Point := PointF(0, 0);
    Top := StateBlock.Height;
  end;
  if EmptyText.Visible then
  begin
    EmptyText.SetBounds(0, 0, FContentWidth, HeightEmpty);
    Top := HeightEmpty;
  end;
  // The order of the Tab key follows the order on screen.
  Order := StateBlock.TabOrder + 1;
  for Card in Cards do
  begin
    Card.SetBounds(0, Top, FContentWidth, HeightCard);
    Card.TabOrder := Order;
    Inc(Order);
    Top := Top + HeightCard + CardGap;
  end;
  MoreButton.TabOrder := Content.ControlsCount - 1;
  if MoreButton.Visible then
  begin
    MoreButton.SetBounds(0, Top, FContentWidth, HeightControl);
    Top := Top + HeightControl + CardGap;
  end;
  Content.Height := Max(0, Top);
  if not SameValue(PreviousHeight, Content.Height) then
  begin
    Body.InvalidateContentSize;
    Body.RealignContent;
    if Assigned(FOnHeightChanged) then
      FOnHeightChanged(Self);
  end;
end;

procedure TBoardColumnView.Resize;
begin
  inherited;
  if (csLoading in ComponentState) or (FCards = nil) then
    Exit;
  StatusChip.SetBounds(PaddingPanel, HeaderTop + (HeightColumnHeader - HeightChip) / 2,
    WidthChip, HeightChip);
  TotalText.SetBounds(PaddingPanel + WidthChip + Space2, HeaderTop,
    Max(0, Width - 2 * PaddingPanel - WidthChip - Space2), HeightColumnHeader);
  Body.SetBounds(PaddingPanel - FocusRingRoom, BodyTop,
    Max(0, Width - PaddingPanel + FocusRingRoom - BorderWidth),
    Max(0, Height - BodyTop - PaddingPanel));
  if Content.Parent <> Body.Content then
    Exit;
  FContentWidth := Width - PaddingPanel - WidthScrollBar;
  Content.SetBounds(FocusRingRoom, 0, FContentWidth, Content.Height);
  ArrangeContent;
end;

procedure TBoardColumnView.PlaceInPage(Page: TFmxObject; Left, Top, AvailableWidth: Single);
begin
  if Content.Parent <> Page then
  begin
    TakeFocusFrom(Root, Content);
    Content.Parent := Page;
  end;
  FContentWidth := AvailableWidth;
  Content.SetBounds(Left, Top, AvailableWidth, Content.Height);
  ArrangeContent;
end;

procedure TBoardColumnView.PlaceInPanel;
begin
  Content.Visible := True;
  if Content.Parent = Body.Content then
    Exit;
  TakeFocusFrom(Root, Content);
  Content.Parent := Body;
  Resize;
end;

procedure TBoardColumnView.ShowTarget(Target: TDropTarget; Hovered: Boolean);
begin
  FTarget := Target;
  Surface.Stroke.Kind := TBrushKind.Solid;
  if Target = dtAllowed then
  begin
    Surface.Stroke.Color := ColorPrimary;
    Surface.Stroke.Thickness := FocusWidth;
    Surface.Stroke.Dash := TStrokeDash.Dash;
  end
  else
  begin
    Surface.Stroke.Color := ColorBorder;
    Surface.Stroke.Thickness := BorderWidth;
    Surface.Stroke.Dash := TStrokeDash.Solid;
  end;
  if (Target = dtAllowed) and Hovered then
  begin
    Surface.Fill.Kind := TBrushKind.Solid;
    Surface.Fill.Color := ColorPrimarySubtle;
  end
  else
    Surface.Fill.Kind := TBrushKind.None;
  ShowHeader;
end;

procedure TBoardColumnView.ScrollToTop;
begin
  Body.ViewportPosition := PointF(0, 0);
end;

procedure TBoardColumnView.StateActionClick(Sender: TObject);
begin
  if Assigned(FOnRetry) then
    FOnRetry(Self);
end;

procedure TBoardColumnView.MoreClick(Sender: TObject);
begin
  if Assigned(FOnLoadMore) then
    FOnLoadMore(Self);
end;

end.
