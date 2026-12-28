/// <summary> One task of the list, design system section 3.5: a table row on the desktop and a card
/// on the phone. It only shows the task and forwards the actions. The texts seen in the designer
/// are samples. </summary>
unit UI.TaskItem;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, FMX.StdCtrls, UI.Button,
  UI.Chip, Models.Task;

type
  /// <summary> Where the columns of the table start and how wide they are. </summary>
  TTaskColumn = (tcDescription, tcPriority, tcStatus, tcCreated, tcFinished, tcActions);

  TColumnBounds = record
    Left: Single;
    Width: Single;
  end;

  TUITaskItem = class(TFrame)
    Surface: TRectangle;
    DescriptionText: TText;
    PriorityChip: TUIChip;
    StatusChip: TUIChip;
    CreatedText: TText;
    FinishedText: TText;
    ActionButton: TUIButton;
    EditButton: TUIButton;
    DeleteButton: TUIButton;
    BusyIndicator: TAniIndicator;
    procedure ActionClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
  private
    FTask: TTaskItem;
    FAsCard: Boolean;
    FOnAdvance: TNotifyEvent;
    FOnEdit: TNotifyEvent;
    FOnDelete: TNotifyEvent;
    procedure ApplyTheme;
    procedure ShowDates;
    procedure ArrangeRow;
    procedure ArrangeCard;
    procedure PlaceActions(Left, Top: Single);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure ShowTask(const Task: TTaskItem);
    procedure ShowBusy(Value: Boolean);
    /// <summary> Gives the frame this width, and the height and places its layout needs. </summary>
    procedure Arrange(AvailableWidth: Single; AsCard: Boolean);
    property Task: TTaskItem read FTask;
    property OnAdvance: TNotifyEvent read FOnAdvance write FOnAdvance;
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnDelete: TNotifyEvent read FOnDelete write FOnDelete;
  end;

function ColumnBounds(Column: TTaskColumn; RowWidth: Single): TColumnBounds;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Types, System.Math, FMX.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls,
  UI.Icons;

const
  WidthChipColumn = 112;
  WidthDateColumn = 104;
  WidthActionsColumn = 200;
  WidthStatusAction = 96;
  LinesCardDescription = 2;
  HeightCardDescription = LinesCardDescription * LineHeightBody;

function ColumnBounds(Column: TTaskColumn; RowWidth: Single): TColumnBounds;
const
  Widths: array[TTaskColumn] of Single = (0, WidthChipColumn, WidthChipColumn, WidthDateColumn,
    WidthDateColumn, WidthActionsColumn);
var
  Fixed: Single;
  Previous: TTaskColumn;
  Index: TTaskColumn;
begin
  Fixed := 2 * Space4;
  for Index := Succ(tcDescription) to High(TTaskColumn) do
    Fixed := Fixed + Widths[Index] + Space3;
  Result.Left := Space4;
  Result.Width := Max(0, RowWidth - Fixed);
  if Column = tcDescription then
    Exit;
  Result.Left := Result.Left + Result.Width + Space3;
  Previous := Succ(tcDescription);
  while Previous < Column do
  begin
    Result.Left := Result.Left + Widths[Previous] + Space3;
    Inc(Previous);
  end;
  Result.Width := Widths[Column];
end;

constructor TUITaskItem.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the buttons from the Tab key.
  Surface.TabOrder := 0;
  ActionButton.CountsOnce := True;
  ApplyTheme;
end;

function TUITaskItem.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUITaskItem.ApplyTheme;
begin
  Surface.Fill.Color := ColorSurface;
  Surface.Stroke.Color := ColorBorder;
  DescriptionText.TextSettings.FontColor := ColorText;
  CreatedText.TextSettings.FontColor := ColorTextMuted;
  FinishedText.TextSettings.FontColor := ColorTextMuted;
  EditButton.SetupIcon(IconEdit, STextActionEdit);
  DeleteButton.SetupIcon(IconDelete, STextActionDelete);
end;

procedure TUITaskItem.ShowTask(const Task: TTaskItem);
begin
  FTask := Task;
  DescriptionText.Text := Task.Description;
  // The text lets the pointer through to the surface under it.
  Surface.Hint := Task.Description;
  Surface.ShowHint := True;
  PriorityChip.ShowPriority(Task.Priority);
  StatusChip.ShowStatus(Task.Status);
  ActionButton.Setup(btSecondary, ActionCaption(Task.Status));
  ShowDates;
  ShowBusy(False);
end;

// A card says what each date is; the table has its column headers.
procedure TUITaskItem.ShowDates;
begin
  if not FAsCard then
  begin
    CreatedText.Text := ListDate(FTask.Created);
    FinishedText.Text := ListDate(FTask.Finished);
    Exit;
  end;
  CreatedText.Text := STextCardCreated.Replace('{date}', ListDate(FTask.Created));
  if FTask.IsFinished then
    CreatedText.Text := CreatedText.Text + '  |  ' +
      STextCardFinished.Replace('{date}', ListDate(FTask.Finished));
end;

procedure TUITaskItem.ShowBusy(Value: Boolean);
begin
  ActionButton.Enabled := not Value;
  EditButton.Enabled := not Value;
  DeleteButton.Enabled := not Value;
  BusyIndicator.Visible := Value;
  BusyIndicator.Enabled := Value;
  if Value then
    ActionButton.Text := ''
  else
    ActionButton.Text := ActionCaption(FTask.Status);
end;

procedure TUITaskItem.Arrange(AvailableWidth: Single; AsCard: Boolean);
begin
  FAsCard := AsCard;
  Width := AvailableWidth;
  FinishedText.Visible := not AsCard;
  if AsCard then
    ArrangeCard
  else
    ArrangeRow;
  ShowDates;
end;

procedure TUITaskItem.ArrangeRow;

  procedure Place(Control: TControl; Column: TTaskColumn; ControlHeight: Single);
  var
    Bounds: TColumnBounds;
  begin
    Bounds := ColumnBounds(Column, Width);
    Control.SetBounds(Bounds.Left, (HeightRow - ControlHeight) / 2,
      Min(Control.Width, Bounds.Width), ControlHeight);
  end;

var
  Description: TColumnBounds;
begin
  Height := HeightRow;
  Surface.Sides := [TSide.Bottom];
  Surface.XRadius := 0;
  Surface.YRadius := 0;
  Description := ColumnBounds(tcDescription, Width);
  DescriptionText.Text := FTask.Description;
  DescriptionText.TextSettings.Font.Size := FontSizeLabel;
  DescriptionText.TextSettings.WordWrap := False;
  DescriptionText.TextSettings.VertAlign := TTextAlign.Center;
  DescriptionText.SetBounds(Description.Left, (HeightRow - LineHeightLabel) / 2,
    Description.Width, LineHeightLabel);
  Place(PriorityChip, tcPriority, HeightChip);
  Place(StatusChip, tcStatus, HeightChip);
  CreatedText.Width := WidthDateColumn;
  CreatedText.TextSettings.Font.Size := FontSizeLabel;
  Place(CreatedText, tcCreated, LineHeightLabel);
  FinishedText.TextSettings.Font.Size := FontSizeLabel;
  Place(FinishedText, tcFinished, LineHeightLabel);
  PlaceActions(ColumnBounds(tcActions, Width).Left, (HeightRow - HeightControl) / 2);
  EditButton.Position.X := ActionButton.Position.X + WidthStatusAction + Space2;
  DeleteButton.Position.X := EditButton.Position.X + TouchTargetMin + Space2;
end;

procedure TUITaskItem.ArrangeCard;
var
  Inner, Top: Single;
begin
  Height := HeightCard;
  Surface.Sides := [TSide.Top, TSide.Left, TSide.Bottom, TSide.Right];
  Surface.XRadius := RadiusMd;
  Surface.YRadius := RadiusMd;
  Inner := Width - 2 * Space3;
  DescriptionText.TextSettings.Font.Size := FontSizeBody;
  DescriptionText.TextSettings.WordWrap := True;
  DescriptionText.TextSettings.VertAlign := TTextAlign.Leading;
  DescriptionText.SetBounds(Space3, Space3, Inner, HeightCardDescription);
  DescriptionText.Text := ClampToLines(FTask.Description, FontSizeBody, Inner,
    LinesCardDescription);
  Top := Space3 + HeightCardDescription + Space2;
  StatusChip.SetBounds(Space3, Top, WidthChip, HeightChip);
  PriorityChip.SetBounds(Space3 + WidthChip + Space2, Top, WidthChip, HeightChip);
  Top := Top + HeightChip + Space2;
  CreatedText.TextSettings.Font.Size := FontSizeCaption;
  CreatedText.SetBounds(Space3, Top, Inner, LineHeightCaption);
  Top := Height - Space3 - HeightControl;
  PlaceActions(Space3, Top);
  DeleteButton.Position.X := Width - Space3 - TouchTargetMin;
  EditButton.Position.X := DeleteButton.Position.X - Space2 - TouchTargetMin;
end;

procedure TUITaskItem.PlaceActions(Left, Top: Single);
begin
  ActionButton.SetBounds(Left, Top, WidthStatusAction, HeightControl);
  BusyIndicator.SetBounds(Left + (WidthStatusAction - SizeIcon) / 2,
    Top + (HeightControl - SizeIcon) / 2, SizeIcon, SizeIcon);
  EditButton.SetBounds(Left, Top, TouchTargetMin, HeightControl);
  DeleteButton.SetBounds(Left, Top, TouchTargetMin, HeightControl);
end;

procedure TUITaskItem.ActionClick(Sender: TObject);
begin
  if Assigned(FOnAdvance) then
    FOnAdvance(Self);
end;

procedure TUITaskItem.EditClick(Sender: TObject);
begin
  if Assigned(FOnEdit) then
    FOnEdit(Self);
end;

procedure TUITaskItem.DeleteClick(Sender: TObject);
begin
  if Assigned(FOnDelete) then
    FOnDelete(Self);
end;

end.
