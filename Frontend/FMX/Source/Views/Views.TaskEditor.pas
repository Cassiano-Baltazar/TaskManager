/// <summary> Task editor, design system section 4.4: a dialog on the desktop, the whole screen on
/// the phone. It only shows and forwards. The .fmx holds the parts; where they go depends on the
/// width. </summary>
unit Views.TaskEditor;

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.Objects, FMX.StdCtrls, UI.Input, UI.Select, UI.Button, UI.Banner, UI.Chip, Models.Task,
  Models.TaskRules, Controllers.TaskEditor;

type
  TTaskEditorView = class(TFrame, ITaskEditorView)
    Scrim: TRectangle;
    Panel: TRectangle;
    Header: TRectangle;
    BackButton: TUIButton;
    TitleText: TText;
    LoadingIndicator: TAniIndicator;
    Scroll: TVertScrollBox;
    Banner: TUIBanner;
    DescriptionInput: TUIInput;
    CounterText: TText;
    PrioritySelect: TUISelect;
    StatusRow: TLayout;
    StatusCaption: TText;
    StatusChip: TUIChip;
    MoveBackButton: TUIButton;
    HintText: TText;
    DatesText: TText;
    PageEnd: TLayout;
    Footer: TRectangle;
    CancelButton: TUIButton;
    SaveButton: TUIButton;
    procedure SaveClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure MoveBackClick(Sender: TObject);
  private
    FController: ITaskEditorController;
    FOnShownChanged: TNotifyEvent;
    FHasTask: Boolean;
    FKeyboardHeight: Single;
    procedure ApplyTheme;
    procedure WireParts;
    procedure SetShown(Value: Boolean);
    function IsDesktop: Boolean;
    procedure Arrange;
    procedure ArrangeDialog;
    procedure ArrangeScreen;
    procedure ArrangeScreenFooter;
    function ArrangeBody(Left, Top, AvailableWidth: Single): Single;
    function ArrangeStatus(Left, Top, AvailableWidth: Single): Single;
    procedure ArrangeTitle(Left, Top, AvailableWidth: Single);
    procedure FieldChanged(Sender: TObject);
    procedure SubmitPressed(Sender: TObject);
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
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Attach(const Controller: ITaskEditorController);
    /// <summary> Keeps the fields and the buttons above the virtual keyboard; 0 when it is
    /// hidden. </summary>
    procedure KeyboardChanged(KeyboardHeight: Single);
    /// <summary> The back button and Escape; false when the editor is not open. </summary>
    function HandleBack: Boolean;
    /// <summary> The editor came up or went away. </summary>
    property OnShownChanged: TNotifyEvent read FOnShownChanged write FOnShownChanged;
  end;

implementation

{$R *.fmx}

uses
  System.SysUtils, System.Math, FMX.Graphics, UI.Theme, UI.Texts, UI.TaskLooks, UI.Controls,
  UI.Icons;

const
  WidthDialogButton = 112;
  WidthCounter = 56;

constructor TTaskEditorView.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide its parts from the Tab key.
  Panel.TabOrder := 0;
  Header.TabOrder := 0;
  Scroll.TabOrder := 1;
  Footer.TabOrder := 2;
  ApplyTheme;
  WireParts;
  Arrange;
end;

function TTaskEditorView.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TTaskEditorView.ApplyTheme;

  procedure StyleText(Text: TText; Size: Single; Color: TAlphaColor);
  begin
    Text.TextSettings.Font.Size := Size;
    Text.TextSettings.FontColor := Color;
  end;

begin
  Scrim.Fill.Color := ElevationOverlayScrim;
  Panel.Fill.Color := ColorSurface;
  Header.Stroke.Color := ColorBorder;
  Footer.Stroke.Color := ColorBorder;
  StyleText(TitleText, FontSizeTitle, ColorText);
  SetBold(TitleText);
  StyleText(CounterText, FontSizeCaption, ColorTextMuted);
  CounterText.TextSettings.HorzAlign := TTextAlign.Trailing;
  StyleText(StatusCaption, FontSizeLabel, ColorText);
  StatusCaption.Text := STextEditorStatus;
  StyleText(HintText, FontSizeCaption, ColorTextMuted);
  HintText.Text := STextEditorMoveBackHint;
  StyleText(DatesText, FontSizeCaption, ColorTextMuted);
  BackButton.SetupIcon(IconArrowBack, STextActionBack);
  DescriptionInput.Setup(STextEditorDescription, DescriptionMaxLength);
  // A long error leaves the counter its place.
  DescriptionInput.ErrorRow.Margins.Right := WidthCounter;
  PrioritySelect.Setup(STextEditorPriority, [STextPriorityLow, STextPriorityMedium,
    STextPriorityHigh]);
  MoveBackButton.Setup(btSecondary, STextEditorMoveBack);
  CancelButton.Setup(btSecondary, STextEditorCancel);
  SaveButton.Setup(btPrimary, STextEditorSave);
end;

procedure TTaskEditorView.WireParts;
begin
  DescriptionInput.OnChanged := FieldChanged;
  DescriptionInput.OnSubmitKey := SubmitPressed;
  PrioritySelect.OnChanged := FieldChanged;
  PrioritySelect.OnSubmitKey := SubmitPressed;
end;

procedure TTaskEditorView.Attach(const Controller: ITaskEditorController);
begin
  FController := Controller;
end;

function TTaskEditorView.IsDesktop: Boolean;
begin
  Result := Width >= BreakpointDesktop;
end;

procedure TTaskEditorView.Resize;
begin
  inherited;
  Arrange;
end;

procedure TTaskEditorView.Arrange;
begin
  // A resize can arrive while the screen is still being loaded.
  if (csLoading in ComponentState) or (SaveButton = nil) or (Width <= 0) then
    Exit;
  BackButton.Visible := not IsDesktop;
  if IsDesktop then
    ArrangeDialog
  else
    ArrangeScreen;
  Scroll.InvalidateContentSize;
  Scroll.RealignContent;
end;

// As high as its content, up to the window: then the body scrolls.
procedure TTaskEditorView.ArrangeDialog;
var
  PanelWidth, Inner, BodyHeight, Chrome, PanelHeight, Available: Single;
begin
  Header.Stroke.Kind := TBrushKind.None;
  Footer.Stroke.Kind := TBrushKind.None;
  Panel.XRadius := RadiusLg;
  Panel.YRadius := RadiusLg;
  PanelWidth := Min(WidthDialog, Width - 2 * Space4);
  Inner := PanelWidth - 2 * Space5;
  BodyHeight := ArrangeBody(FocusRingRoom, FocusRingRoom, Inner) - FocusRingRoom;
  Chrome := 2 * Space5 + LineHeightDisplay + HeightControl + 2 * Space4;
  Available := Height - FKeyboardHeight;
  PanelHeight := Min(Chrome + BodyHeight, Available - 2 * Space4);
  Panel.SetBounds((Width - PanelWidth) / 2, Max(0, (Available - PanelHeight) / 2), PanelWidth,
    PanelHeight);
  Header.SetBounds(Space5, Space5, Inner, LineHeightDisplay);
  ArrangeTitle(0, 0, Inner);
  Scroll.SetBounds(Space5 - FocusRingRoom, Space5 + LineHeightDisplay + Space4 - FocusRingRoom,
    Inner + 2 * FocusRingRoom, Max(0, PanelHeight - Chrome) + 2 * FocusRingRoom);
  Footer.SetBounds(Space5, PanelHeight - Space5 - HeightControl, Inner, HeightControl);
  SaveButton.SetBounds(Inner - WidthDialogButton, 0, WidthDialogButton, HeightControl);
  CancelButton.SetBounds(SaveButton.Position.X - Space2 - WidthDialogButton, 0,
    WidthDialogButton, HeightControl);
end;

procedure TTaskEditorView.ArrangeScreen;
var
  ScreenHeight: Single;
begin
  Header.Stroke.Kind := TBrushKind.Solid;
  Footer.Stroke.Kind := TBrushKind.Solid;
  Panel.XRadius := 0;
  Panel.YRadius := 0;
  ScreenHeight := Max(0, Height - FKeyboardHeight);
  Panel.SetBounds(0, 0, Width, ScreenHeight);
  Header.SetBounds(0, 0, Width, HeightAppBar);
  BackButton.SetBounds(Space2, (HeightAppBar - HeightControl) / 2, TouchTargetMin,
    HeightControl);
  ArrangeTitle(Space2 + TouchTargetMin + Space2, (HeightAppBar - LineHeightDisplay) / 2,
    Width - Space4);
  ArrangeBody(Space4, Space4, Width - 2 * Space4);
  Scroll.SetBounds(0, HeightAppBar, Width,
    Max(0, ScreenHeight - HeightAppBar - HeightBottomBar));
  Footer.SetBounds(0, ScreenHeight - HeightBottomBar, Width, HeightBottomBar);
  ArrangeScreenFooter;
end;

procedure TTaskEditorView.ArrangeScreenFooter;
var
  ButtonWidth, Top: Single;
begin
  ButtonWidth := (Width - 2 * Space4 - Space2) / 2;
  Top := (HeightBottomBar - HeightControl) / 2;
  CancelButton.SetBounds(Space4, Top, ButtonWidth, HeightControl);
  SaveButton.SetBounds(Space4 + ButtonWidth + Space2, Top, ButtonWidth, HeightControl);
end;

// The spinner follows the title.
procedure TTaskEditorView.ArrangeTitle(Left, Top, AvailableWidth: Single);
var
  Needed: Single;
begin
  Needed := Min(TextWidth(TitleText), AvailableWidth - Left - SizeIcon - Space2);
  TitleText.SetBounds(Left, Top, Needed, LineHeightDisplay);
  LoadingIndicator.SetBounds(Left + Needed + Space2, Top + (LineHeightDisplay - SizeIcon) / 2,
    SizeIcon, SizeIcon);
end;

// The fields, one under the other. Answers where they end.
function TTaskEditorView.ArrangeBody(Left, Top, AvailableWidth: Single): Single;
var
  CounterTop: Single;
begin
  if Banner.Visible then
  begin
    Banner.Arrange(AvailableWidth);
    Banner.Position.Point := PointF(Left, Top);
    Top := Top + Banner.Height + Space4;
  end;
  DescriptionInput.Arrange(AvailableWidth);
  DescriptionInput.Position.Point := PointF(Left, Top);
  // Under the box, on the line of the error message.
  CounterTop := Top + LineHeightLabel + Space1 + HeightControl + Space1;
  CounterText.SetBounds(Left + AvailableWidth - WidthCounter, CounterTop, WidthCounter,
    LineHeightCaption);
  Top := Max(Top + DescriptionInput.Height, CounterTop + LineHeightCaption) + Space4;
  PrioritySelect.SetBounds(Left, Top, AvailableWidth, PrioritySelect.Height);
  Result := Top + PrioritySelect.Height;
  StatusRow.Visible := FHasTask;
  DatesText.Visible := FHasTask;
  if FHasTask then
    Result := ArrangeStatus(Left, Result + Space4, AvailableWidth);
  // Room under the last field for its focus ring, where the body can be scrolled to.
  PageEnd.SetBounds(Left, Result, AvailableWidth, FocusRingRoom);
end;

function TTaskEditorView.ArrangeStatus(Left, Top, AvailableWidth: Single): Single;
var
  CaptionWidth, TextHeight: Single;
begin
  StatusRow.SetBounds(Left, Top, AvailableWidth, HeightControl);
  CaptionWidth := TextWidth(StatusCaption);
  StatusCaption.SetBounds(0, (HeightControl - LineHeightBody) / 2, CaptionWidth,
    LineHeightBody);
  StatusChip.SetBounds(CaptionWidth + Space2, (HeightControl - HeightChip) / 2, WidthChip,
    HeightChip);
  MoveBackButton.SetBounds(CaptionWidth + Space2 + WidthChip + Space2, 0, WidthMoveBack,
    HeightControl);
  Top := Top + HeightControl;
  if HintText.Visible then
  begin
    TextHeight := Max(LineHeightCaption,
      WrappedHeight(HintText.Text, FontSizeCaption, AvailableWidth));
    HintText.SetBounds(Left, Top + Space2, AvailableWidth, TextHeight);
    Top := Top + Space2 + TextHeight;
  end;
  TextHeight := Max(LineHeightCaption,
    WrappedHeight(DatesText.Text, FontSizeCaption, AvailableWidth));
  DatesText.SetBounds(Left, Top + Space4, AvailableWidth, TextHeight);
  Result := Top + Space4 + TextHeight;
end;

procedure TTaskEditorView.SetShown(Value: Boolean);
begin
  Visible := Value;
  if Assigned(FOnShownChanged) then
    FOnShownChanged(Self);
end;

procedure TTaskEditorView.Present(const Title: string; const Draft: TTaskDraft);
begin
  FHasTask := False;
  TitleText.Text := Title;
  Banner.Visible := False;
  HintText.Visible := False;
  MoveBackButton.Visible := False;
  DescriptionInput.Error := '';
  DescriptionInput.Text := Draft.Description;
  PrioritySelect.ItemIndex := Ord(Draft.Priority);
  Scroll.ViewportPosition := PointF(0, 0);
  SetShown(True);
  Arrange;
  // The focus leaves the screen behind, also while the form cannot be used.
  CancelButton.SetFocus;
end;

procedure TTaskEditorView.ShowTask(const Task: TTaskItem);
begin
  FHasTask := True;
  DescriptionInput.Text := Task.Description;
  PrioritySelect.ItemIndex := Ord(Task.Priority);
  StatusChip.ShowStatus(Task.Status);
  DatesText.Text := STextCardCreated.Replace('{date}', EditorDate(Task.Created)) + '  |  ' +
    STextCardFinished.Replace('{date}', EditorDate(Task.Finished));
  Arrange;
end;

procedure TTaskEditorView.ShowActivity(Activity: TEditorActivity);
var
  CanLeave: Boolean;
begin
  DescriptionInput.Enabled := Activity = eaIdle;
  PrioritySelect.Enabled := Activity = eaIdle;
  SaveButton.Enabled := Activity = eaIdle;
  CanLeave := not (Activity in [eaSaving, eaMovingBack]);
  CancelButton.Enabled := CanLeave;
  BackButton.Enabled := CanLeave;
  if Activity = eaSaving then
    SaveButton.Text := STextEditorSaving
  else
    SaveButton.Text := STextEditorSave;
  if Activity = eaMovingBack then
    MoveBackButton.Text := STextEditorMovingBack
  else
    MoveBackButton.Text := STextEditorMoveBack;
  LoadingIndicator.Visible := Activity = eaLoading;
  LoadingIndicator.Enabled := LoadingIndicator.Visible;
end;

procedure TTaskEditorView.ShowCounter(const Text: string);
begin
  CounterText.Text := Text;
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
  if Banner.Visible then
    Scroll.ViewportPosition := PointF(0, 0);
end;

procedure TTaskEditorView.ShowMoveBack(Offered, Enabled, Hinted: Boolean);
begin
  MoveBackButton.Enabled := Enabled;
  if (MoveBackButton.Visible = Offered) and (HintText.Visible = Hinted) then
    Exit;
  MoveBackButton.Visible := Offered;
  HintText.Visible := Hinted;
  Arrange;
end;

procedure TTaskEditorView.Focus(Target: TEditorFocus);
begin
  case Target of
    efDescription:
      begin
        DescriptionInput.FocusInput;
        // A text that exists is continued, not written before.
        DescriptionInput.Edit.GoToTextEnd;
      end;
    efSave:
      SaveButton.SetFocus;
    efMoveBack:
      MoveBackButton.SetFocus;
  end;
end;

procedure TTaskEditorView.Dismiss;
begin
  SetShown(False);
  // Nothing typed stays to be undone back, for this user or the next.
  DescriptionInput.Clear;
end;

// The description is the field that brings the keyboard, and it is at the top.
procedure TTaskEditorView.KeyboardChanged(KeyboardHeight: Single);
begin
  FKeyboardHeight := KeyboardHeight;
  Arrange;
  if (KeyboardHeight > 0) and Visible then
    Scroll.ViewportPosition := PointF(0, Max(0, DescriptionInput.Position.Y - Space4));
end;

function TTaskEditorView.HandleBack: Boolean;
begin
  Result := Visible;
  if Result then
    FController.Cancel;
end;

procedure TTaskEditorView.FieldChanged(Sender: TObject);
var
  Draft: TTaskDraft;
begin
  if FController = nil then
    Exit;
  Draft.Description := DescriptionInput.Text;
  Draft.Priority := TTaskPriority(Max(0, PrioritySelect.ItemIndex));
  FController.Change(Draft);
end;

procedure TTaskEditorView.SubmitPressed(Sender: TObject);
begin
  FController.Save;
end;

procedure TTaskEditorView.SaveClick(Sender: TObject);
begin
  FController.Save;
end;

procedure TTaskEditorView.CancelClick(Sender: TObject);
begin
  FController.Cancel;
end;

procedure TTaskEditorView.MoveBackClick(Sender: TObject);
begin
  FController.MoveBack;
end;

end.
