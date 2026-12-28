/// <summary> One column of the board, design system section 3.12: a panel with a header and a
/// body that scrolls. It shows what it is given and keeps a card with its task from one load to
/// the next. </summary>
unit Views.BoardColumn;

interface

uses
  System.Classes, System.Types, System.UITypes, System.Generics.Collections, Winapi.Windows,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, UI.Button, UI.Surface, UI.StateBlock,
  UI.BoardCard, Models.Task, Controllers.BoardColumn, Controllers.TaskBoard;

type
  TBoardCardEvent = procedure(Card: TUIBoardCard) of object;

  TBoardColumnView = class(TFrame)
    Surface: TPanel;
    StatusChip: TPaintBox;
    TotalText: TLabel;
    Body: TScrollBox;
    Content: TPanel;
    StateBlock: TUIStateBlock;
    EmptyText: TLabel;
    MoreButton: TButton;
    procedure StatusChipPaint(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure BodyMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
  private
    FCards: TList<TUIBoardCard>;
    FShown: Integer;
    FCreated: Integer;
    FStatus: TTaskStatus;
    FState: TColumnState;
    FTarget: TDropTarget;
    FIsHovered: Boolean;
    FContentWidth: Integer;
    FOnNewCard: TBoardCardEvent;
    FOnRetry: TNotifyEvent;
    FOnLoadMore: TNotifyEvent;
    procedure ApplyTheme;
    procedure ApplyOutline;
    function Paper: TAlphaColor;
    procedure ShowParts;
    procedure ShowStateParts;
    procedure ShowHeader;
    procedure ShowCards(const Tasks: TArray<TTaskItem>);
    function CardFor(const Task: TTaskItem; Free: TList<TUIBoardCard>): TUIBoardCard;
    function NewCard: TUIBoardCard;
    procedure ArrangeHeader;
    procedure ArrangeBody;
    procedure ArrangeContent;
    function ArrangeState: Integer;
    function CanScroll(WheelDelta: Integer): Boolean;
    function WheelNotch: Integer;
    procedure StateActionClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetStatus(Status: TTaskStatus);
    procedure ShowState(const State: TColumnState);
    procedure ShowTarget(Target: TDropTarget; Hovered: Boolean);
    /// <summary> Places the parts in the size the column has. </summary>
    procedure Arrange;
    function FindCard(Id: Int64): TUIBoardCard;
    /// <summary> Those with a task, from the top. </summary>
    function Cards: TArray<TUIBoardCard>;
    procedure ScrollToTop;
    property OnNewCard: TBoardCardEvent read FOnNewCard write FOnNewCard;
    property OnRetry: TNotifyEvent read FOnRetry write FOnRetry;
    property OnLoadMore: TNotifyEvent read FOnLoadMore write FOnLoadMore;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.Math, Vcl.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing,
  UI.Controls;

const
  PaddingPanel = Space2;
  TopBody = PaddingPanel + HeightColumnHeader + Space2;
  LeftTotal = PaddingPanel + WidthChip + Space2;
  HeightEmpty = 2 * Space5 + LineHeightLabel;
  CardGap = Space2;

constructor TBoardColumnView.Create(AOwner: TComponent);
begin
  inherited;
  FCards := TList<TUIBoardCard>.Create;
  FState.Total := UnknownTotal;
  StateBlock.OnAction := StateActionClick;
  ApplyTheme;
  ShowStateParts;
end;

destructor TBoardColumnView.Destroy;
begin
  // The frames themselves belong to this one.
  FCards.Free;
  inherited;
end;

procedure TBoardColumnView.ApplyTheme;
begin
  Color := ToColor(ColorBackground);
  TotalText.Font.Height := -ScaleValue(FontSizeLabel);
  TotalText.Font.Color := ToColor(ColorTextMuted);
  EmptyText.Font.Height := -ScaleValue(FontSizeLabel);
  EmptyText.Font.Color := ToColor(ColorTextMuted);
  MoreButton.Setup(btSecondary, STextBoardLoadMore);
  ApplyOutline;
end;

function TBoardColumnView.Paper: TAlphaColor;
begin
  if (FTarget = dtAllowed) and FIsHovered then
    Result := ColorPrimarySubtle
  else
    Result := ColorBackground;
end;

// The panel has no fill of its own; everything inside takes the same, for the corners.
procedure TBoardColumnView.ApplyOutline;
var
  Card: TUIBoardCard;
begin
  if FTarget = dtAllowed then
    Surface.SetupOutline(Paper, ColorPrimary, RadiusMd, FocusWidth, True)
  else
    Surface.SetupCard(Paper, ColorBorder, RadiusMd);
  Body.Color := ToColor(Paper);
  Content.SetupBar(Paper, Paper);
  StateBlock.Color := ToColor(Paper);
  for Card in FCards do
    Card.ShowPaper(Paper);
end;

procedure TBoardColumnView.SetStatus(Status: TTaskStatus);
begin
  FStatus := Status;
  StatusChip.Invalidate;
end;

procedure TBoardColumnView.ShowState(const State: TColumnState);
begin
  FState := State;
  ShowCards(State.Tasks);
  ShowParts;
end;

procedure TBoardColumnView.ShowParts;
begin
  ShowStateParts;
  ShowHeader;
  ArrangeContent;
end;

procedure TBoardColumnView.ShowStateParts;
begin
  StateBlock.Visible := FState.Phase in [cpLoading, cpFailed];
  if FState.Phase = cpLoading then
    StateBlock.ShowLoading(STextListLoading);
  if FState.Phase = cpFailed then
    StateBlock.ShowMessage(STextLoadErrorTitle, FState.Message, STextLoadErrorRetry, btPrimary);
  EmptyText.Visible := FState.Phase = cpEmpty;
  if FState.Filtered then
    EmptyText.Caption := STextNoResultsTitle
  else
    EmptyText.Caption := STextBoardEmptyColumn;
  MoreButton.Visible := FState.HasMore and (FState.Phase in [cpTasks, cpEmpty]);
  // Not disabled, so that it keeps the focus.
  MoreButton.Available := not FState.LoadingMore;
  if FState.LoadingMore then
    MoreButton.Caption := STextBoardLoadingMore
  else
    MoreButton.Caption := STextBoardLoadMore;
end;

procedure TBoardColumnView.ShowHeader;
begin
  if FTarget = dtRefused then
    TotalText.Caption := STextBoardDropRefused
  else if FState.Total = UnknownTotal then
    TotalText.Caption := ''
  else
    TotalText.Caption := FState.Total.ToString;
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
  Staying := nil;
  Free := nil;
  Next := nil;
  try
    Staying := TDictionary<Int64, Boolean>.Create;
    Free := TList<TUIBoardCard>.Create;
    Next := TList<TUIBoardCard>.Create;
    for Task in Tasks do
      Staying.AddOrSetValue(Task.Id, True);
    for Index := 0 to FCards.Count - 1 do
      if (Index >= FShown) or not Staying.ContainsKey(FCards[Index].Task.Id) then
        Free.Add(FCards[Index]);
    for Task in Tasks do
      Next.Add(CardFor(Task, Free));
    for Card in Free do
      // VCL itself takes the focus away from a control that is hidden.
      Card.Visible := False;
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
begin
  Result := FindCard(Task.Id);
  if Result = nil then
  begin
    if Free.Count > 0 then
    begin
      Result := Free.ExtractAt(0);
      // Its buttons now stand for another task.
      TakeFocusFrom(Result);
    end
    else
      Result := NewCard;
  end;
  Result.ShowTask(Task);
end;

function TBoardColumnView.NewCard: TUIBoardCard;
begin
  Result := TUIBoardCard.Create(Self);
  // Each one is loaded with the name of the .dfm, which must be free for the next.
  Result.Name := 'BoardCard' + FCreated.ToString;
  Inc(FCreated);
  // Shown when it has its place: creating its windows on screen and moving them is slow.
  Result.Visible := False;
  Result.Parent := Content;
  Result.ShowPaper(Paper);
  if Assigned(FOnNewCard) then
    FOnNewCard(Result);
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

procedure TBoardColumnView.Arrange;
begin
  if (csLoading in ComponentState) or (FCards = nil) then
    Exit;
  Surface.SetBounds(0, 0, Width, Height);
  ArrangeHeader;
  ArrangeBody;
end;

procedure TBoardColumnView.ArrangeHeader;
begin
  StatusChip.SetBounds(ScaleValue(PaddingPanel),
    ScaleValue(PaddingPanel + (HeightColumnHeader - HeightChip) div 2), ScaleValue(WidthChip),
    ScaleValue(HeightChip));
  TotalText.SetBounds(ScaleValue(LeftTotal),
    ScaleValue(PaddingPanel + (HeightColumnHeader - LineHeightLabel) div 2),
    Max(0, Width - ScaleValue(LeftTotal + PaddingPanel)), ScaleValue(LineHeightLabel));
end;

// The scroll bar stands at the right of the cards, inside the border of the panel.
procedure TBoardColumnView.ArrangeBody;
var
  Padding, BarWidth: Integer;
begin
  Padding := ScaleValue(PaddingPanel);
  BarWidth := GetSystemMetricsForDpi(SM_CXVSCROLL, CurrentPPI);
  FContentWidth := Max(0, Width - Padding - ScaleValue(UI.Theme.BorderWidth) - BarWidth);
  Body.SetBounds(Padding, ScaleValue(TopBody), FContentWidth + BarWidth,
    Max(0, Height - ScaleValue(TopBody) - Padding));
  // A notch of the wheel moves about half a card.
  Body.VertScrollBar.Increment := ScaleValue(HeightCard div 6);
  ArrangeContent;
end;

// The loading, failed or empty part; answers where the cards start.
function TBoardColumnView.ArrangeState: Integer;
begin
  Result := 0;
  if StateBlock.Visible then
  begin
    StateBlock.Arrange(FContentWidth);
    StateBlock.SetBounds(0, 0, StateBlock.Width, StateBlock.Height);
    Result := StateBlock.Height;
  end;
  if EmptyText.Visible then
  begin
    EmptyText.SetBounds(0, 0, FContentWidth, ScaleValue(HeightEmpty));
    Result := EmptyText.Height;
  end;
end;

procedure TBoardColumnView.ArrangeContent;
var
  Top, Order: Integer;
  Card: TUIBoardCard;
begin
  if (FCards = nil) or (FContentWidth <= 0) then
    Exit;
  Top := ArrangeState;
  // The order of the Tab key follows the order on screen.
  Order := StateBlock.TabOrder + 1;
  for Card in Cards do
  begin
    Card.Arrange(FContentWidth);
    Card.SetBounds(0, Top, Card.Width, Card.Height);
    Card.Visible := True;
    Card.TabOrder := Order;
    Inc(Order);
    Inc(Top, Card.Height + ScaleValue(CardGap));
  end;
  MoreButton.TabOrder := Content.ControlCount - 1;
  if MoreButton.Visible then
  begin
    MoreButton.SetBounds(0, Top, FContentWidth, ScaleValue(HeightControl));
    Inc(Top, MoreButton.Height);
  end;
  Content.SetBounds(0, -Body.VertScrollBar.Position, FContentWidth, Top);
end;

procedure TBoardColumnView.ShowTarget(Target: TDropTarget; Hovered: Boolean);
begin
  // Asked on every move of the pointer: painting again only on a change does not flicker.
  if (Target = FTarget) and (Hovered = FIsHovered) then
    Exit;
  FTarget := Target;
  FIsHovered := Hovered;
  ApplyOutline;
  ShowHeader;
end;

procedure TBoardColumnView.ScrollToTop;
begin
  Body.VertScrollBar.Position := 0;
end;

function TBoardColumnView.CanScroll(WheelDelta: Integer): Boolean;
begin
  if WheelDelta > 0 then
    Result := Body.VertScrollBar.Position > 0
  else
    Result := Body.VertScrollBar.Position < Body.VertScrollBar.Range - Body.ClientHeight;
end;

// The column takes the wheel while it can still scroll: left to the VCL, the page moves with it.
procedure TBoardColumnView.BodyMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  Handled := CanScroll(WheelDelta);
  if Handled then
    Body.VertScrollBar.Position := Body.VertScrollBar.Position -
      MulDiv(WheelDelta, WheelNotch, WHEEL_DELTA);
end;

// Windows gives a negative number of lines for "one screen at a time".
function TBoardColumnView.WheelNotch: Integer;
begin
  if Mouse.WheelScrollLines < 0 then
    Result := Body.ClientHeight
  else
    Result := Mouse.WheelScrollLines * Body.VertScrollBar.Increment;
end;

procedure TBoardColumnView.StatusChipPaint(Sender: TObject);
begin
  DrawChip(StatusChip.Canvas, StatusChip.ClientRect, StatusLook(FStatus));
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
