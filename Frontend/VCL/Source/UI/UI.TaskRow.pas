/// <summary> One task of the table, design system section 3.5. It only shows the task and forwards
/// the actions. The texts seen in the designer are samples. </summary>
unit UI.TaskRow;

interface

uses
  System.Classes, System.Types, System.UITypes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.WinXCtrls, UI.Button, UI.Surface, Models.Task;

type
  TTaskAction = (taStatus, taEdit, taDelete);

  /// <summary> Where the columns of the table start and how wide they are. </summary>
  TTaskColumn = (tcDescription, tcPriority, tcStatus, tcCreated, tcFinished, tcActions);

  TColumnBounds = record
    Left: Integer;
    Width: Integer;
  end;

  TUITaskRow = class(TFrame)
    Surface: TPanel;
    DescriptionText: TLabel;
    PriorityChip: TPaintBox;
    StatusChip: TPaintBox;
    CreatedText: TLabel;
    FinishedText: TLabel;
    ActionButton: TButton;
    EditButton: TButton;
    DeleteButton: TButton;
    BusyIndicator: TActivityIndicator;
    procedure PriorityChipPaint(Sender: TObject);
    procedure StatusChipPaint(Sender: TObject);
    procedure ActionClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
  private
    FTask: TTaskItem;
    FOnAdvance: TNotifyEvent;
    FOnEdit: TNotifyEvent;
    FOnDelete: TNotifyEvent;
    procedure ApplyTheme;
    procedure PlaceColumn(Part: TControl; Column: TTaskColumn; PartHeight: Integer);
    procedure PlaceActions;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowTask(const Task: TTaskItem);
    procedure ShowBusy(Value: Boolean);
    /// <summary> Gives the row this width and places its parts. </summary>
    procedure Arrange(AvailableWidth: Integer);
    function ButtonOf(Action: TTaskAction): TButton;
    property Task: TTaskItem read FTask;
    property OnAdvance: TNotifyEvent read FOnAdvance write FOnAdvance;
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnDelete: TNotifyEvent read FOnDelete write FOnDelete;
  end;

/// <summary> The sizes are scaled as the given control is. </summary>
function ColumnBounds(Column: TTaskColumn; RowWidth: Integer; Scale: TControl): TColumnBounds;

implementation

{$R *.dfm}

uses
  System.Math, System.SysUtils, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing, UI.Icons;

const
  WidthChipColumn = 112;
  WidthDateColumn = 104;
  WidthActionsColumn = 200;
  WidthStatusAction = 96;

function ColumnBounds(Column: TTaskColumn; RowWidth: Integer; Scale: TControl): TColumnBounds;
const
  Widths: array[TTaskColumn] of Integer = (0, WidthChipColumn, WidthChipColumn, WidthDateColumn,
    WidthDateColumn, WidthActionsColumn);
var
  Fixed: Integer;
  Each: TTaskColumn;
begin
  Fixed := 2 * Scale.ScaleValue(Space4);
  for Each := Succ(tcDescription) to High(TTaskColumn) do
    Inc(Fixed, Scale.ScaleValue(Widths[Each]) + Scale.ScaleValue(Space3));
  Result.Left := Scale.ScaleValue(Space4);
  Result.Width := Max(0, RowWidth - Fixed);
  if Column = tcDescription then
    Exit;
  Inc(Result.Left, Result.Width + Scale.ScaleValue(Space3));
  for Each := Succ(tcDescription) to Pred(Column) do
    Inc(Result.Left, Scale.ScaleValue(Widths[Each]) + Scale.ScaleValue(Space3));
  Result.Width := Scale.ScaleValue(Widths[Column]);
end;

constructor TUITaskRow.Create(AOwner: TComponent);
begin
  inherited;
  ActionButton.CountsOnce := True;
  ApplyTheme;
end;

procedure TUITaskRow.ApplyTheme;

  procedure Style(Text: TLabel; Color: TAlphaColor);
  begin
    Text.Font.Height := -ScaleValue(FontSizeLabel);
    Text.Font.Color := ToColor(Color);
  end;

begin
  Surface.SetupBar(ColorSurface, ColorBorder);
  Style(DescriptionText, ColorText);
  Style(CreatedText, ColorTextMuted);
  Style(FinishedText, ColorTextMuted);
end;

procedure TUITaskRow.ShowTask(const Task: TTaskItem);
begin
  FTask := Task;
  DescriptionText.Caption := Task.Description;
  DescriptionText.Hint := Task.Description;
  PriorityChip.Invalidate;
  StatusChip.Invalidate;
  CreatedText.Caption := ListDate(Task.Created);
  FinishedText.Caption := ListDate(Task.Finished);
  ActionButton.Setup(btSecondary, ActionCaption(Task.Status));
  // Named after the task, so that a screen reader tells the rows apart.
  EditButton.SetupIcon(btIcon, IconEdit, STextActionEdit,
    STextActionEditTask.Replace('{description}', Task.Description));
  DeleteButton.SetupIcon(btIcon, IconDelete, STextActionDelete,
    STextActionDeleteTask.Replace('{description}', Task.Description));
  ShowBusy(False);
end;

// The spinner stands where the caption of the status action was.
procedure TUITaskRow.ShowBusy(Value: Boolean);
begin
  ActionButton.Enabled := not Value;
  EditButton.Enabled := not Value;
  DeleteButton.Enabled := not Value;
  // Not with the theme: a change of color draws at once, and then the row has no window yet.
  BusyIndicator.IndicatorColor := aicCustom;
  BusyIndicator.IndicatorCustomColor := ToColor(ColorPrimary);
  BusyIndicator.Visible := Value;
  BusyIndicator.Animate := Value;
  if Value then
    ActionButton.Caption := ''
  else
    ActionButton.Caption := ActionCaption(FTask.Status);
end;

procedure TUITaskRow.PlaceColumn(Part: TControl; Column: TTaskColumn; PartHeight: Integer);
var
  Bounds: TColumnBounds;
  Wanted: Integer;
begin
  Bounds := ColumnBounds(Column, Width, Self);
  Wanted := Bounds.Width;
  if Part is TPaintBox then
    Wanted := ScaleValue(WidthChip);
  Part.SetBounds(Bounds.Left, (Height - PartHeight) div 2, Wanted, PartHeight);
end;

procedure TUITaskRow.PlaceActions;
var
  Left, Top, Spinner: Integer;
begin
  Left := ColumnBounds(tcActions, Width, Self).Left;
  Top := (Height - ScaleValue(HeightControl)) div 2;
  ActionButton.SetBounds(Left, Top, ScaleValue(WidthStatusAction), ScaleValue(HeightControl));
  Spinner := ScaleValue(SizeIcon);
  BusyIndicator.SetBounds(Left + (ActionButton.Width - Spinner) div 2, (Height - Spinner) div 2,
    Spinner, Spinner);
  Inc(Left, ActionButton.Width + ScaleValue(Space2));
  EditButton.SetBounds(Left, Top, ScaleValue(TouchTargetMin), ScaleValue(HeightControl));
  Inc(Left, EditButton.Width + ScaleValue(Space2));
  DeleteButton.SetBounds(Left, Top, ScaleValue(TouchTargetMin), ScaleValue(HeightControl));
end;

procedure TUITaskRow.Arrange(AvailableWidth: Integer);
begin
  SetBounds(Left, Top, AvailableWidth, ScaleValue(HeightRow));
  PlaceColumn(DescriptionText, tcDescription, ScaleValue(LineHeightLabel));
  PlaceColumn(PriorityChip, tcPriority, ScaleValue(HeightChip));
  PlaceColumn(StatusChip, tcStatus, ScaleValue(HeightChip));
  PlaceColumn(CreatedText, tcCreated, ScaleValue(LineHeightLabel));
  PlaceColumn(FinishedText, tcFinished, ScaleValue(LineHeightLabel));
  PlaceActions;
end;

procedure TUITaskRow.PriorityChipPaint(Sender: TObject);
begin
  DrawChip(PriorityChip.Canvas, PriorityChip.ClientRect, PriorityLook(FTask.Priority));
end;

procedure TUITaskRow.StatusChipPaint(Sender: TObject);
begin
  DrawChip(StatusChip.Canvas, StatusChip.ClientRect, StatusLook(FTask.Status));
end;

procedure TUITaskRow.ActionClick(Sender: TObject);
begin
  if Assigned(FOnAdvance) then
    FOnAdvance(Self);
end;

procedure TUITaskRow.EditClick(Sender: TObject);
begin
  if Assigned(FOnEdit) then
    FOnEdit(Self);
end;

procedure TUITaskRow.DeleteClick(Sender: TObject);
begin
  if Assigned(FOnDelete) then
    FOnDelete(Self);
end;

function TUITaskRow.ButtonOf(Action: TTaskAction): TButton;
begin
  case Action of
    taEdit:
      Result := EditButton;
    taDelete:
      Result := DeleteButton;
  else
    Result := ActionButton;
  end;
end;

end.
