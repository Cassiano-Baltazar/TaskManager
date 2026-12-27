/// <summary> Button of the design system, section 3.1, drawn the same on every platform. The
/// colours and texts seen in the designer are samples: ApplyLook and Setup give the real ones. </summary>
unit UI.Button;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects;

type
  /// <summary> A segment is half of the view switch and a tab one of the column tabs: both can
  /// be the selected one. </summary>
  TButtonKind = (btPrimary, btSecondary, btLink, btIcon, btDanger, btSegment, btTab);

  TUIButton = class(TFrame)
    Surface: TRectangle;
    CaptionText: TText;
    IconPath: TPath;
    FocusRing: TRectangle;
  private
    FKind: TButtonKind;
    FHovered: Boolean;
    FCountsOnce: Boolean;
    FIsDoubleClick: Boolean;
    FAvailable: Boolean;
    FFocusedBefore: TControl;
    FHasLeadingIcon: Boolean;
    FSelected: Boolean;
    procedure SetAvailable(Value: Boolean);
    procedure SetSelected(Value: Boolean);
    procedure ApplySegmentLook;
    procedure ApplyTabLook;
    procedure ArrangeLeadingIcon;
    procedure ApplyTheme;
    procedure ApplyLook;
    function GetText: string;
    procedure SetText(const Value: string);
  protected
    procedure Resize; override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    procedure Click; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure DoMouseEnter; override;
    procedure DoMouseLeave; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Setup(Kind: TButtonKind; const Text: string);
    procedure SetupIcon(const PathData, AccessibleName: string);
    /// <summary> One half of a pair joined in the middle: rounded on the outer side only.
    /// </summary>
    procedure SetupSegment(const Text: string; IsFirst: Boolean);
    /// <summary> A caption with an icon before it, the two centered. </summary>
    procedure SetupWithIcon(Kind: TButtonKind; const Text, PathData: string);
    /// <summary> Of a segment or a tab. </summary>
    property Selected: Boolean read FSelected write SetSelected;
    /// <summary> False looks disabled and does nothing, but keeps the focus. </summary>
    property Available: Boolean read FAvailable write SetAvailable;
    /// <summary> What had the focus before a press of the pointer gave it to this button.
    /// </summary>
    property FocusedBefore: TControl read FFocusedBefore;
    property Text: string read GetText write SetText;
    /// <summary> For an action that a second click would undo: a double click counts once.
    /// </summary>
    property CountsOnce: Boolean read FCountsOnce write FCountsOnce;
  end;

implementation

{$R *.fmx}

uses
  System.Types, System.Math, FMX.Graphics, UI.Theme, UI.Controls, UI.ActivationKey;

constructor TUIButton.Create(AOwner: TComponent);
begin
  inherited;
  CanFocus := True;
  FAvailable := True;
  ApplyTheme;
end;

function TUIButton.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIButton.ApplyTheme;
begin
  DisabledOpacity := UI.Theme.DisabledOpacity;
  CaptionText.TextSettings.Font.Size := FontSizeLabel;
  CaptionText.TextSettings.FontColor := ColorPrimary;
  SetBold(CaptionText);
  FocusRing.Stroke.Color := ColorPrimary;
  ApplyLook;
end;

// What depends on the kind of the button and on the pointer.
procedure TUIButton.ApplyLook;
const
  Fills: array[TButtonKind, Boolean] of TAlphaColor = (
    (ColorPrimary, ColorPrimaryHover),
    (ColorSurface, ColorPrimarySubtle),
    (TAlphaColors.Null, ColorPrimarySubtle),
    (TAlphaColors.Null, ColorPrimarySubtle),
    (ColorDanger, ColorDangerHover),
    (ColorSurface, ColorPrimarySubtle),
    (TAlphaColors.Null, ColorPrimarySubtle));
begin
  Surface.Fill.Color := Fills[FKind, FHovered or Pressed];
  if FKind = btSegment then
  begin
    ApplySegmentLook;
    Exit;
  end;
  if FKind = btTab then
  begin
    ApplyTabLook;
    Exit;
  end;
  if FKind = btSecondary then
  begin
    Surface.Stroke.Kind := TBrushKind.Solid;
    Surface.Stroke.Color := ColorBorderStrong;
    Surface.Stroke.Thickness := BorderWidth;
  end
  else
    Surface.Stroke.Kind := TBrushKind.None;
  if FKind in [btPrimary, btDanger] then
    CaptionText.TextSettings.FontColor := ColorOnPrimary;
end;

procedure TUIButton.ApplySegmentLook;
begin
  Surface.Stroke.Kind := TBrushKind.Solid;
  Surface.Stroke.Color := ColorBorderStrong;
  Surface.Stroke.Thickness := BorderWidth;
  if FSelected then
  begin
    Surface.Fill.Color := ColorPrimary;
    CaptionText.TextSettings.FontColor := ColorOnPrimary;
  end
  else
    CaptionText.TextSettings.FontColor := ColorText;
end;

// Only the line under it: thicker and in the primary colour when selected.
procedure TUIButton.ApplyTabLook;
begin
  // Inside the tab: the last one reaches the scroll bar of the page, which would cover the ring.
  FocusRing.Margins.Rect := TRectF.Empty;
  Surface.Sides := [TSide.Bottom];
  Surface.XRadius := 0;
  Surface.YRadius := 0;
  Surface.Stroke.Kind := TBrushKind.Solid;
  if FSelected then
  begin
    Surface.Stroke.Color := ColorPrimary;
    Surface.Stroke.Thickness := FocusWidth;
    CaptionText.TextSettings.FontColor := ColorText;
  end
  else
  begin
    Surface.Stroke.Color := ColorBorder;
    Surface.Stroke.Thickness := BorderWidth;
    CaptionText.TextSettings.FontColor := ColorTextMuted;
  end;
end;

procedure TUIButton.SetupSegment(const Text: string; IsFirst: Boolean);
begin
  Setup(btSegment, Text);
  if IsFirst then
    Surface.Corners := [TCorner.TopLeft, TCorner.BottomLeft]
  else
  begin
    Surface.Corners := [TCorner.TopRight, TCorner.BottomRight];
    Surface.Sides := [TSide.Top, TSide.Right, TSide.Bottom];
  end;
end;

procedure TUIButton.SetSelected(Value: Boolean);
begin
  FSelected := Value;
  ApplyLook;
end;

procedure TUIButton.Setup(Kind: TButtonKind; const Text: string);
begin
  FKind := Kind;
  CaptionText.Text := Text;
  CaptionText.Align := TAlignLayout.Client;
  IconPath.Align := TAlignLayout.Center;
  IconPath.Visible := False;
  FHasLeadingIcon := False;
  ApplyTheme;
end;

procedure TUIButton.SetupIcon(const PathData, AccessibleName: string);
begin
  Setup(btIcon, '');
  SetIcon(IconPath, PathData, ColorTextMuted);
  IconPath.Visible := True;
  Hint := AccessibleName;
  ShowHint := True;
end;

procedure TUIButton.SetupWithIcon(Kind: TButtonKind; const Text, PathData: string);
begin
  Setup(Kind, Text);
  SetIcon(IconPath, PathData, CaptionText.TextSettings.FontColor);
  IconPath.Visible := True;
  IconPath.Align := TAlignLayout.None;
  CaptionText.Align := TAlignLayout.None;
  FHasLeadingIcon := True;
  ArrangeLeadingIcon;
end;

procedure TUIButton.ArrangeLeadingIcon;
var
  CaptionWidth, Left: Single;
begin
  CaptionWidth := TextWidth(CaptionText);
  Left := Max(0, (Width - SizeIcon - Space2 - CaptionWidth) / 2);
  IconPath.SetBounds(Left, (Height - SizeIcon) / 2, SizeIcon, SizeIcon);
  CaptionText.SetBounds(Left + SizeIcon + Space2, 0, CaptionWidth, Height);
end;

procedure TUIButton.Resize;
begin
  inherited;
  if FHasLeadingIcon then
    ArrangeLeadingIcon;
end;

function TUIButton.GetText: string;
begin
  Result := CaptionText.Text;
end;

procedure TUIButton.SetText(const Value: string);
begin
  CaptionText.Text := Value;
  if FHasLeadingIcon then
    ArrangeLeadingIcon;
end;

procedure TUIButton.KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if (Key = vkReturn) or (KeyChar = ' ') then
  begin
    Key := 0;
    KeyChar := #0;
    FIsDoubleClick := False;
    if TActivationKey.Press then
      Click;
  end
  else
    inherited;
end;

procedure TUIButton.KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if (Key = vkReturn) or (Key = vkSpace) or (KeyChar = ' ') then
    TActivationKey.Release;
  inherited;
end;

procedure TUIButton.Click;
var
  IsDoubleClick: Boolean;
begin
  IsDoubleClick := FIsDoubleClick;
  FIsDoubleClick := False;
  if FAvailable and not (FCountsOnce and IsDoubleClick) then
    inherited;
end;

procedure TUIButton.DoEnter;
begin
  inherited;
  FocusRing.Visible := True;
end;

procedure TUIButton.DoExit;
begin
  inherited;
  FFocusedBefore := nil;
  FocusRing.Visible := False;
end;

// Shows the pressed colour on touch screens, which have no hover.
procedure TUIButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FIsDoubleClick := ssDouble in Shift;
  FFocusedBefore := nil;
  if (Root <> nil) and (Root.Focused <> nil) and (Root.Focused.GetObject <> Self) and
    (Root.Focused.GetObject is TControl) then
    FFocusedBefore := TControl(Root.Focused.GetObject);
  inherited;
  ApplyLook;
end;

procedure TUIButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  ApplyLook;
end;

procedure TUIButton.SetAvailable(Value: Boolean);
begin
  FAvailable := Value;
  if Value then
    Opacity := 1
  else
    Opacity := UI.Theme.DisabledOpacity;
end;

procedure TUIButton.DoMouseEnter;
begin
  inherited;
  FHovered := True;
  ApplyLook;
end;

procedure TUIButton.DoMouseLeave;
begin
  inherited;
  FHovered := False;
  ApplyLook;
end;

end.
