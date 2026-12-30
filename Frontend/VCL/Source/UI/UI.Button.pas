/// <summary> Button of the design system, section 3.1: a native button, drawn by us. </summary>
unit UI.Button;

// The class has the name of the VCL one: a .dfm holds a plain TButton, which the IDE opens without
// a package, and at run time this one is created. In a uses clause this unit must come after
// Vcl.StdCtrls, or the VCL class is the one seen.

interface

uses
  System.Classes, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.StdCtrls, Vcl.Graphics, Vcl.Forms;

type
  /// <summary> A segment is one half of the view switch and can be the selected one. </summary>
  TButtonKind = (btPrimary, btSecondary, btDanger, btLink, btIcon, btIconOnDanger, btSegment);

  TButton = class(Vcl.StdCtrls.TButton)
  private
    FKind: TButtonKind;
    FIconData: string;
    FShowsIconOnly: Boolean;
    FCountsOnce: Boolean;
    FIsUnavailable: Boolean;
    FIsHovered: Boolean;
    FFocusedBefore: TWinControl;
    FIsFirstSegment: Boolean;
    FSelected: Boolean;
    FIconSize: Integer;
    procedure SetSelected(Value: Boolean);
    procedure PaintSegment(Canvas: TCanvas; IsHot, HasFocus: Boolean);
    function GetAvailable: Boolean;
    procedure SetAvailable(Value: Boolean);
    function FillColor(IsHot: Boolean): TAlphaColor;
    function ContentColor: TAlphaColor;
    function RingColor: TAlphaColor;
    procedure PaintFace(Canvas: TCanvas; IsHot, HasFocus: Boolean);
    procedure PaintSurface(Canvas: TCanvas; IsHot, HasFocus: Boolean);
    procedure PaintIcon(Canvas: TCanvas; Left: Integer);
    procedure PaintContent(Canvas: TCanvas);
    procedure PaintDimmed(Target: TCanvas; IsHot, HasFocus: Boolean);
    procedure PaintBackground(Canvas: TCanvas);
    procedure CNDrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure WMLButtonDblClk(var Message: TWMLButtonDblClk); message WM_LBUTTONDBLCLK;
    procedure CMDialogKey(var Message: TCMDialogKey); message CM_DIALOGKEY;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure SetButtonStyle(ADefault: Boolean); override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Click; override;
    procedure Setup(Kind: TButtonKind; const Text: string);
    /// <summary> One half of a pair joined in the middle: rounded on the outer side only.
    /// </summary>
    procedure SetupSegment(const Text: string; IsFirst: Boolean);
    /// <summary> Of a segment. </summary>
    property Selected: Boolean read FSelected write SetSelected;
    /// <summary> The icon stands before the text. </summary>
    procedure SetupWithIcon(Kind: TButtonKind; const Text, PathData: string);
    /// <summary> Only the icon is painted; the accessible name is the caption. </summary>
    procedure SetupIcon(Kind: TButtonKind; const PathData, HintText, AccessibleName: string);
    /// <summary> What had the focus before this button took it; nil if nothing had.
    /// </summary>
    property FocusedBefore: TWinControl read FFocusedBefore;
    /// <summary> A double click is one click: the second would act on what the first changed.
    /// </summary>
    property CountsOnce: Boolean read FCountsOnce write FCountsOnce;
    /// <summary> Of the icon, at 96 PPI. </summary>
    property IconSize: Integer read FIconSize write FIconSize;
    /// <summary> Unavailable it looks disabled and does nothing, but keeps the focus. </summary>
    property Available: Boolean read GetAvailable write SetAvailable;
  end;

implementation

uses
  System.SysUtils, UI.Theme, UI.Drawing, UI.ActivationKey;

type
  TControlAccess = class(TControl);

constructor TButton.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crHandPoint;
  FIconSize := SizeIcon;
end;

procedure TButton.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or BS_OWNERDRAW;
end;

// The VCL sets the style again on a focus change, which would bring the native look back.
procedure TButton.SetButtonStyle(ADefault: Boolean);
begin
end;

procedure TButton.Setup(Kind: TButtonKind; const Text: string);
begin
  SetupWithIcon(Kind, Text, '');
end;

procedure TButton.SetupWithIcon(Kind: TButtonKind; const Text, PathData: string);
begin
  FKind := Kind;
  FIconData := PathData;
  FShowsIconOnly := False;
  Caption := Text;
  Invalidate;
end;

procedure TButton.SetupSegment(const Text: string; IsFirst: Boolean);
begin
  FIsFirstSegment := IsFirst;
  Setup(btSegment, Text);
end;

procedure TButton.SetSelected(Value: Boolean);
begin
  FSelected := Value;
  Invalidate;
end;

procedure TButton.SetupIcon(Kind: TButtonKind; const PathData, HintText, AccessibleName: string);
begin
  FKind := Kind;
  FIconData := PathData;
  FShowsIconOnly := True;
  // Or a letter after an ampersand would click the button.
  Caption := AccessibleName.Replace('&', '&&');
  Hint := HintText;
  ShowHint := True;
  Invalidate;
end;

function TButton.GetAvailable: Boolean;
begin
  Result := not FIsUnavailable;
end;

procedure TButton.SetAvailable(Value: Boolean);
const
  Cursors: array[Boolean] of TCursor = (crDefault, crHandPoint);
begin
  FIsUnavailable := not Value;
  Cursor := Cursors[Value];
  Invalidate;
end;

procedure TButton.Click;
begin
  if Available then
    inherited;
end;

function TButton.FillColor(IsHot: Boolean): TAlphaColor;
const
  Fills: array[TButtonKind, Boolean] of TAlphaColor = (
    (ColorPrimary, ColorPrimaryHover),
    (ColorSurface, ColorPrimarySubtle),
    (ColorDanger, ColorDangerHover),
    (TAlphaColors.Null, ColorPrimarySubtle),
    (TAlphaColors.Null, ColorPrimarySubtle),
    (TAlphaColors.Null, ColorDangerHover),
    (ColorSurface, ColorPrimarySubtle));
begin
  if FSelected then
    Result := ColorPrimary
  else
    Result := Fills[FKind, IsHot];
end;

function TButton.ContentColor: TAlphaColor;
const
  Colors: array[TButtonKind] of TAlphaColor = (ColorOnPrimary, ColorPrimary,
    ColorOnPrimary, ColorPrimary, ColorTextMuted, ColorOnPrimary, ColorText);
begin
  if FSelected then
    Result := ColorOnPrimary
  else
    Result := Colors[FKind];
end;

// The primary color would not show on the red of the toast.
function TButton.RingColor: TAlphaColor;
begin
  if FKind = btIconOnDanger then
    Result := ColorOnPrimary
  else
    Result := ColorPrimary;
end;

procedure TButton.PaintBackground(Canvas: TCanvas);
begin
  Canvas.Brush.Color := TControlAccess(Parent).Color;
  Canvas.FillRect(ClientRect);
end;

// The inner corners are pushed out of the button, which clips them; the first half draws the
// line between the two.
procedure TButton.PaintSegment(Canvas: TCanvas; IsHot, HasFocus: Boolean);
var
  Area, Divider: TRect;
  Radius, Line: Integer;
begin
  Area := ClientRect;
  Radius := ScaleValue(RadiusMd);
  Line := ScaleValue(UI.Theme.BorderWidth);
  if FIsFirstSegment then
    Inc(Area.Right, Radius)
  else
    Dec(Area.Left, Radius);
  DrawSurface(Canvas.Handle, Area, Radius, FillColor(IsHot), ColorBorderStrong, Line);
  if FIsFirstSegment then
  begin
    Divider := ClientRect;
    Divider.Left := Divider.Right - Line;
    Canvas.Brush.Color := ToColor(ColorBorderStrong);
    Canvas.FillRect(Divider);
  end;
  if not HasFocus then
    Exit;
  Area := ClientRect;
  if FSelected then
  begin
    DrawSurface(Canvas.Handle, Area, Radius, ColorSurface, ColorPrimary,
      ScaleValue(FocusWidth));
    Area.Inflate(-2 * ScaleValue(FocusWidth), -2 * ScaleValue(FocusWidth));
    DrawSurface(Canvas.Handle, Area, Radius - ScaleValue(FocusWidth), ColorPrimary,
      TAlphaColors.Null, 0);
  end
  else
    DrawSurface(Canvas.Handle, Area, Radius, TAlphaColors.Null, ColorPrimary,
      ScaleValue(FocusWidth));
end;

// The ring of a filled button stands at its edge, with a gap inside; the others get a border.
procedure TButton.PaintSurface(Canvas: TCanvas; IsHot, HasFocus: Boolean);
var
  Area: TRect;
  Radius: Integer;
begin
  if FKind = btSegment then
  begin
    PaintSegment(Canvas, IsHot, HasFocus);
    Exit;
  end;
  Area := ClientRect;
  Radius := ScaleValue(RadiusMd);
  if HasFocus and (FKind in [btPrimary, btDanger]) then
  begin
    DrawSurface(Canvas.Handle, Area, Radius, ColorSurface, ColorPrimary,
      ScaleValue(FocusWidth));
    Area.Inflate(-2 * ScaleValue(FocusWidth), -2 * ScaleValue(FocusWidth));
    DrawSurface(Canvas.Handle, Area, Radius - ScaleValue(FocusWidth), FillColor(IsHot),
      TAlphaColors.Null, 0);
  end
  else if HasFocus then
    DrawSurface(Canvas.Handle, Area, Radius, FillColor(IsHot), RingColor,
      ScaleValue(FocusWidth))
  else if FKind = btSecondary then
    DrawSurface(Canvas.Handle, Area, Radius, FillColor(IsHot), ColorBorderStrong,
      ScaleValue(UI.Theme.BorderWidth))
  else
    DrawSurface(Canvas.Handle, Area, Radius, FillColor(IsHot), TAlphaColors.Null, 0);
end;

procedure TButton.PaintIcon(Canvas: TCanvas; Left: Integer);
var
  Size: Integer;
begin
  Size := ScaleValue(FIconSize);
  DrawIcon(Canvas.Handle, Bounds(Left, (Height - Size) div 2, Size, Size), FIconData,
    ContentColor);
end;

// A leading icon and its text are centered together.
procedure TButton.PaintContent(Canvas: TCanvas);
var
  Area: TRect;
  Left: Integer;
begin
  Area := ClientRect;
  if FShowsIconOnly then
  begin
    PaintIcon(Canvas, (Width - ScaleValue(FIconSize)) div 2);
    Exit;
  end;
  Canvas.Font := Font;
  Canvas.Font.Height := -ScaleValue(FontSizeLabel);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(ContentColor);
  Canvas.Brush.Style := bsClear;
  if FIconData <> '' then
  begin
    Left := (Width - ScaleValue(SizeIcon + Space2) - Canvas.TextWidth(Caption)) div 2;
    PaintIcon(Canvas, Left);
    Area.Left := Left + ScaleValue(SizeIcon + Space2);
    Area.Right := Area.Left + Canvas.TextWidth(Caption);
  end;
  DrawText(Canvas.Handle, PChar(Caption), Length(Caption), Area,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TButton.PaintFace(Canvas: TCanvas; IsHot, HasFocus: Boolean);
begin
  PaintBackground(Canvas);
  PaintSurface(Canvas, IsHot, HasFocus);
  PaintContent(Canvas);
end;

procedure TButton.PaintDimmed(Target: TCanvas; IsHot, HasFocus: Boolean);
var
  Face: Vcl.Graphics.TBitmap;
  Blend: TBlendFunction;
begin
  Face := Vcl.Graphics.TBitmap.Create;
  try
    Face.SetSize(Width, Height);
    PaintFace(Face.Canvas, IsHot, HasFocus);
    PaintBackground(Target);
    Blend.BlendOp := AC_SRC_OVER;
    Blend.BlendFlags := 0;
    Blend.SourceConstantAlpha := Round(DisabledOpacity * High(Byte));
    Blend.AlphaFormat := 0;
    Winapi.Windows.AlphaBlend(Target.Handle, 0, 0, Width, Height, Face.Canvas.Handle, 0, 0,
      Width, Height, Blend);
  finally
    Face.Free;
  end;
end;

procedure TButton.CNDrawItem(var Message: TWMDrawItem);
var
  Buffer: Vcl.Graphics.TBitmap;
  State: UINT;
  IsHot, HasFocus: Boolean;
begin
  State := Message.DrawItemStruct^.itemState;
  IsHot := Enabled and Available and (FIsHovered or (State and ODS_SELECTED <> 0));
  HasFocus := State and ODS_FOCUS <> 0;
  Buffer := Vcl.Graphics.TBitmap.Create;
  try
    Buffer.SetSize(Width, Height);
    if Enabled and Available then
      PaintFace(Buffer.Canvas, IsHot, HasFocus)
    else
      PaintDimmed(Buffer.Canvas, IsHot, HasFocus);
    BitBlt(Message.DrawItemStruct^.hDC, 0, 0, Width, Height, Buffer.Canvas.Handle, 0, 0,
      SRCCOPY);
  finally
    Buffer.Free;
  end;
  Message.Result := 1;
end;

procedure TButton.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

// Read here: a native button takes the focus before it hears of the press of the pointer.
procedure TButton.WMSetFocus(var Message: TWMSetFocus);
var
  Previous: TWinControl;
begin
  Previous := FindControl(Message.FocusedWnd);
  // Back from another window the focus comes from the form: the control before it still counts.
  if (Previous <> nil) and not (Previous is TCustomForm) then
    FFocusedBefore := Previous;
  inherited;
end;

// An owner drawn button turns the second click into a double click and would not click.
procedure TButton.WMLButtonDblClk(var Message: TWMLButtonDblClk);
begin
  if not FCountsOnce then
    Perform(WM_LBUTTONDOWN, Message.Keys, MakeLParam(Message.XPos, Message.YPos));
end;

// Enter arrives here, again and again while it is held. Space is native and clicks on release.
procedure TButton.CMDialogKey(var Message: TCMDialogKey);
var
  Form: TCustomForm;
begin
  Form := GetParentForm(Self);
  if (Message.CharCode = VK_RETURN) and (KeyDataToShiftState(Message.KeyData) = []) and
    (Form <> nil) and (Form.ActiveControl = Self) and Enabled then
  begin
    if TActivationKey.Press then
      Click;
    Message.Result := 1;
  end
  else
    inherited;
end;

procedure TButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FIsHovered := True;
  Invalidate;
end;

procedure TButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FIsHovered := False;
  Invalidate;
end;

procedure TButton.DoExit;
begin
  inherited;
  FFocusedBefore := nil;
end;

end.
