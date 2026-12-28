/// <summary> Task editor, design system section 4.4: a dialog over the scrim, only as large as its
/// panel. It only shows and forwards; its body scrolls in a low window. The texts seen in the
/// designer are samples. </summary>
unit Views.TaskEditor;

interface

uses
  System.Classes, System.UITypes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.WinXCtrls, UI.Button,
  UI.Surface, UI.Input, UI.Select, UI.Banner, Models.Task, Models.TaskRules,
  Controllers.TaskEditor;

type
  TTaskEditorView = class(TFrame, ITaskEditorView)
    TitleText: TLabel;
    LoadingIndicator: TActivityIndicator;
    Scroll: TScrollBox;
    Body: TPanel;
    Banner: TUIBanner;
    DescriptionInput: TUIInput;
    CounterText: TStaticText;
    PrioritySelect: TUISelect;
    StatusCaption: TLabel;
    StatusChip: TPaintBox;
    MoveBackButton: TButton;
    HintText: TLabel;
    DatesText: TLabel;
    CancelButton: TButton;
    SaveButton: TButton;
    procedure StatusChipPaint(Sender: TObject);
    procedure MoveBackClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
  private
    FController: ITaskEditorController;
    FTask: TTaskItem;
    FHasTask: Boolean;
    FOnShownChanged: TNotifyEvent;
    procedure ApplyTheme;
    procedure StyleText(Text: TLabel; FontSize: Integer; IsMuted: Boolean);
    procedure FieldChanged(Sender: TObject);
    procedure SubmitPressed(Sender: TObject);
    procedure NotifyShownChanged;
    function ArrangeBody(AvailableWidth: Integer): Integer;
    function ArrangeDescription(Top, AvailableWidth: Integer): Integer;
    function ArrangeStatus(Top, AvailableWidth: Integer): Integer;
    procedure ArrangeHeader(AvailableWidth: Integer);
    procedure ArrangeFooter(Top, PanelWidth: Integer);
    procedure ShowTaskParts(Value: Boolean);
    { ITaskEditorView }
    procedure Present(const Title: string; const Draft: TTaskDraft);
    procedure ShowTask(const Task: TTaskItem);
    procedure ShowActivity(Activity: TEditorActivity);
    procedure ShowCounter(const Text: string);
    procedure ShowDescriptionError(const Text: string);
    procedure ShowBanner(const Text: string);
    procedure ShowMoveBack(Offered, Enabled, Hinted: Boolean);
    procedure Focus(Target: TEditorFocus);
    procedure Dismiss;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The frame must be on a window by now. </summary>
    procedure Attach(const Controller: ITaskEditorController);
    /// <summary> Places the dialog in the middle of its parent. </summary>
    procedure Arrange;
    /// <summary> Cancel, the Escape key: nothing while a change is being sent. </summary>
    procedure Cancel;
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.Math, Winapi.Windows, Vcl.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Drawing,
  UI.Controls;

const
  WidthEditorButton = 112;
  WidthCounter = 56;
  DateSeparator = '  |  ';

constructor TTaskEditorView.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

procedure TTaskEditorView.StyleText(Text: TLabel; FontSize: Integer; IsMuted: Boolean);
const
  Colors: array[Boolean] of TAlphaColor = (ColorText, ColorTextMuted);
begin
  Text.Font.Height := -ScaleValue(FontSize);
  Text.Font.Color := ToColor(Colors[IsMuted]);
end;

procedure TTaskEditorView.ApplyTheme;
begin
  Color := ToColor(ColorSurface);
  Scroll.Color := ToColor(ColorSurface);
  Body.SetupBar(ColorSurface, ColorSurface);
  StyleText(TitleText, FontSizeTitle, False);
  TitleText.Font.Style := [fsBold];
  CounterText.Font.Height := -ScaleValue(FontSizeCaption);
  CounterText.Font.Color := ToColor(ColorTextMuted);
  StyleText(StatusCaption, FontSizeLabel, False);
  StyleText(HintText, FontSizeCaption, True);
  StyleText(DatesText, FontSizeCaption, True);
  StatusCaption.Caption := STextEditorStatus;
  HintText.Caption := STextEditorMoveBackHint;
  MoveBackButton.Setup(btSecondary, STextEditorMoveBack);
  MoveBackButton.CountsOnce := True;
  CancelButton.Setup(btSecondary, STextEditorCancel);
  SaveButton.Setup(btPrimary, STextEditorSave);
  LoadingIndicator.Visible := False;
  DescriptionInput.Setup(STextEditorDescription, DescriptionMaxLength);
  DescriptionInput.ReservedErrorWidth := WidthCounter;
  DescriptionInput.OnChanged := FieldChanged;
  DescriptionInput.OnSubmitKey := SubmitPressed;
  PrioritySelect.OnChanged := FieldChanged;
  PrioritySelect.OnSubmitKey := SubmitPressed;
end;

procedure TTaskEditorView.Attach(const Controller: ITaskEditorController);
begin
  PrioritySelect.Setup(STextEditorPriority, [STextPriorityLow, STextPriorityMedium,
    STextPriorityHigh]);
  FController := Controller;
end;

procedure TTaskEditorView.FieldChanged(Sender: TObject);
var
  Draft: TTaskDraft;
begin
  if FController = nil then
    Exit;
  Draft.Description := DescriptionInput.Text;
  Draft.Priority := TTaskPriority(PrioritySelect.ItemIndex);
  FController.Change(Draft);
end;

procedure TTaskEditorView.SubmitPressed(Sender: TObject);
begin
  FController.Save;
end;

procedure TTaskEditorView.ShowTaskParts(Value: Boolean);
begin
  FHasTask := Value;
  StatusCaption.Visible := Value;
  StatusChip.Visible := Value;
  DatesText.Visible := Value;
end;

procedure TTaskEditorView.Present(const Title: string; const Draft: TTaskDraft);
begin
  ShowTaskParts(False);
  TitleText.Caption := Title;
  Banner.Visible := False;
  MoveBackButton.Visible := False;
  HintText.Visible := False;
  DescriptionInput.Error := '';
  DescriptionInput.Text := Draft.Description;
  // Or the count of the last task would stand under the field until this one is loaded.
  CounterText.Caption := '';
  PrioritySelect.ItemIndex := Ord(Draft.Priority);
  Scroll.VertScrollBar.Position := 0;
  Visible := True;
  Arrange;
  NotifyShownChanged;
  FocusIfPossible(CancelButton);
end;

procedure TTaskEditorView.ShowTask(const Task: TTaskItem);
begin
  FTask := Task;
  DescriptionInput.Text := Task.Description;
  PrioritySelect.ItemIndex := Ord(Task.Priority);
  DatesText.Caption := STextCardCreated.Replace('{date}', EditorDate(Task.Created)) +
    DateSeparator + STextCardFinished.Replace('{date}', EditorDate(Task.Finished));
  ShowTaskParts(True);
  StatusChip.Invalidate;
  Arrange;
end;

procedure TTaskEditorView.ShowActivity(Activity: TEditorActivity);
const
  SaveCaptions: array[Boolean] of string = (STextEditorSave, STextEditorSaving);
  MoveBackCaptions: array[Boolean] of string = (STextEditorMoveBack, STextEditorMovingBack);
var
  IsIdle: Boolean;
begin
  IsIdle := Activity = eaIdle;
  DescriptionInput.Enabled := IsIdle;
  PrioritySelect.Enabled := IsIdle;
  SaveButton.Enabled := IsIdle;
  CancelButton.Enabled := not (Activity in [eaSaving, eaMovingBack]);
  SaveButton.Caption := SaveCaptions[Activity = eaSaving];
  MoveBackButton.Caption := MoveBackCaptions[Activity = eaMovingBack];
  // Not with the theme: a change of color draws at once.
  LoadingIndicator.IndicatorColor := aicCustom;
  LoadingIndicator.IndicatorCustomColor := ToColor(ColorPrimary);
  LoadingIndicator.Visible := Activity = eaLoading;
  LoadingIndicator.Animate := Activity = eaLoading;
end;

procedure TTaskEditorView.ShowCounter(const Text: string);
begin
  CounterText.Caption := Text;
end;

procedure TTaskEditorView.ShowDescriptionError(const Text: string);
begin
  if DescriptionInput.Error = Text then
    Exit;
  DescriptionInput.Error := Text;
  Arrange;
end;

procedure TTaskEditorView.ShowBanner(const Text: string);
begin
  if Text = '' then
    Banner.Visible := False
  else
    Banner.ShowError(Text);
  Arrange;
  Scroll.VertScrollBar.Position := 0;
end;

procedure TTaskEditorView.ShowMoveBack(Offered, Enabled, Hinted: Boolean);
begin
  MoveBackButton.Enabled := Enabled;
  MoveBackButton.Visible := Offered;
  HintText.Visible := Hinted;
  Arrange;
end;

// The caret goes after the text: a task is mostly opened to add to it.
procedure TTaskEditorView.Focus(Target: TEditorFocus);
begin
  case Target of
    efDescription:
      begin
        DescriptionInput.FocusInput;
        DescriptionInput.Edit.SelStart := Length(DescriptionInput.Text);
      end;
    efSave:
      FocusIfPossible(SaveButton);
    efMoveBack:
      FocusIfPossible(MoveBackButton);
  end;
end;

procedure TTaskEditorView.Dismiss;
begin
  Visible := False;
  DescriptionInput.Clear;
  NotifyShownChanged;
end;

procedure TTaskEditorView.NotifyShownChanged;
begin
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TTaskEditorView.Cancel;
begin
  FController.Cancel;
end;

// The error stands on the line of the counter, which keeps its place.
function TTaskEditorView.ArrangeDescription(Top, AvailableWidth: Integer): Integer;
var
  CounterTop: Integer;
begin
  DescriptionInput.Arrange(AvailableWidth);
  DescriptionInput.SetBounds(0, Top, AvailableWidth, DescriptionInput.Height);
  CounterTop := Top + ScaleValue(LineHeightLabel + Space1 + HeightControl + Space1);
  CounterText.SetBounds(AvailableWidth - ScaleValue(WidthCounter), CounterTop,
    ScaleValue(WidthCounter), ScaleValue(LineHeightCaption));
  Result := Max(DescriptionInput.BoundsRect.Bottom, CounterText.BoundsRect.Bottom);
end;

function TTaskEditorView.ArrangeStatus(Top, AvailableWidth: Integer): Integer;
var
  RowHeight, CaptionWidth, HintHeight: Integer;
begin
  RowHeight := ScaleValue(HeightControl);
  CaptionWidth := WidthOfText(StatusCaption.Caption, StatusCaption.Font);
  StatusCaption.SetBounds(0, Top + (RowHeight - ScaleValue(LineHeightLabel)) div 2,
    CaptionWidth, ScaleValue(LineHeightLabel));
  StatusChip.SetBounds(CaptionWidth + ScaleValue(Space2),
    Top + (RowHeight - ScaleValue(HeightChip)) div 2, ScaleValue(WidthChip),
    ScaleValue(HeightChip));
  MoveBackButton.SetBounds(StatusChip.BoundsRect.Right + ScaleValue(Space2), Top,
    ScaleValue(WidthMoveBack), RowHeight);
  Result := Top + RowHeight;
  if not HintText.Visible then
    Exit;
  HintHeight := WrappedHeight(HintText.Caption, HintText.Font, AvailableWidth);
  HintText.SetBounds(0, Result + ScaleValue(Space2), AvailableWidth, HintHeight);
  Result := HintText.BoundsRect.Bottom;
end;

// Answers the height of the body.
function TTaskEditorView.ArrangeBody(AvailableWidth: Integer): Integer;
var
  Top, Gap: Integer;
begin
  Gap := ScaleValue(Space4);
  Top := 0;
  if Banner.Visible then
  begin
    Banner.Arrange(AvailableWidth);
    Banner.SetBounds(0, 0, AvailableWidth, Banner.Height);
    Top := Banner.Height + Gap;
  end;
  Top := ArrangeDescription(Top, AvailableWidth) + Gap;
  PrioritySelect.Arrange(AvailableWidth);
  PrioritySelect.SetBounds(0, Top, AvailableWidth, PrioritySelect.Height);
  Result := PrioritySelect.BoundsRect.Bottom;
  if not FHasTask then
    Exit;
  Top := ArrangeStatus(Result + Gap, AvailableWidth) + Gap;
  DatesText.SetBounds(0, Top, AvailableWidth, ScaleValue(LineHeightCaption));
  Result := DatesText.BoundsRect.Bottom;
end;

procedure TTaskEditorView.ArrangeHeader(AvailableWidth: Integer);
var
  Padding, TitleWidth, Spinner: Integer;
begin
  Padding := ScaleValue(Space5);
  TitleWidth := Min(AvailableWidth, WidthOfText(TitleText.Caption, TitleText.Font));
  TitleText.SetBounds(Padding, Padding, TitleWidth, ScaleValue(LineHeightDisplay));
  Spinner := ScaleValue(SizeIcon);
  LoadingIndicator.SetBounds(TitleText.BoundsRect.Right + ScaleValue(Space2),
    Padding + (TitleText.Height - Spinner) div 2, Spinner, Spinner);
end;

procedure TTaskEditorView.ArrangeFooter(Top, PanelWidth: Integer);
var
  ButtonWidth, ButtonHeight: Integer;
begin
  ButtonWidth := ScaleValue(WidthEditorButton);
  ButtonHeight := ScaleValue(HeightControl);
  SaveButton.SetBounds(PanelWidth - ScaleValue(Space5) - ButtonWidth, Top, ButtonWidth,
    ButtonHeight);
  CancelButton.SetBounds(SaveButton.Left - ScaleValue(Space2) - ButtonWidth, Top, ButtonWidth,
    ButtonHeight);
end;

// As high as the body asks, within the window; the title and the buttons always stay.
procedure TTaskEditorView.Arrange;
var
  Padding, Gap, PanelWidth, Inner, BodyHeight, Chrome, PanelHeight: Integer;
begin
  if (Parent = nil) or not Visible then
    Exit;
  Padding := ScaleValue(Space5);
  Gap := ScaleValue(Space4);
  PanelWidth := Min(ScaleValue(WidthDialog), Parent.ClientWidth - 2 * Gap);
  Inner := PanelWidth - 2 * Padding;
  BodyHeight := ArrangeBody(Inner);
  Chrome := 2 * Padding + ScaleValue(LineHeightDisplay) + ScaleValue(HeightControl) + 2 * Gap;
  PanelHeight := Min(Chrome + BodyHeight, Parent.ClientHeight - 2 * Gap);
  SetBounds((Parent.ClientWidth - PanelWidth) div 2, (Parent.ClientHeight - PanelHeight) div 2,
    PanelWidth, PanelHeight);
  ArrangeHeader(Inner);
  // The scroll bar stands in the padding of the panel, clear of the fields.
  Scroll.SetBounds(Padding, Padding + ScaleValue(LineHeightDisplay) + Gap,
    Inner + GetSystemMetricsForDpi(SM_CXVSCROLL, CurrentPPI), PanelHeight - Chrome);
  Body.SetBounds(0, -Scroll.VertScrollBar.Position, Inner, BodyHeight);
  ArrangeFooter(PanelHeight - Padding - ScaleValue(HeightControl), PanelWidth);
  RoundCorners(Self, ScaleValue(RadiusLg));
end;

procedure TTaskEditorView.StatusChipPaint(Sender: TObject);
begin
  DrawChip(StatusChip.Canvas, StatusChip.ClientRect, StatusLook(FTask.Status));
end;

procedure TTaskEditorView.MoveBackClick(Sender: TObject);
begin
  FController.MoveBack;
end;

procedure TTaskEditorView.CancelClick(Sender: TObject);
begin
  Cancel;
end;

procedure TTaskEditorView.SaveClick(Sender: TObject);
begin
  FController.Save;
end;

end.
