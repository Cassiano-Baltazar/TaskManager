/// <summary> What the screens need beyond their .dfm: stacking, wrapped heights, rounded windows
/// and a safe focus change. </summary>
unit UI.Controls;

interface

uses
  System.Types, Winapi.Windows, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls,
  Vcl.WinXCtrls;

type
  /// <summary> Places the visible parts one under the other. A hidden part takes no room.
  /// </summary>
  TColumnStack = record
  private
    FLeft: Integer;
    FWidth: Integer;
    FNext: Integer;
    FBottom: Integer;
  public
    constructor Create(Left, Top, Width: Integer);
    procedure Add(Part: TControl; Height, GapAfter: Integer);
    /// <summary> Where the last part ends, without its gap. </summary>
    property Bottom: Integer read FBottom;
  end;

/// <summary> Width of a text on one line. </summary>
function WidthOfText(const Text: string; Font: TFont): Integer;
/// <summary> Height of a text wrapped to the given width. </summary>
function WrappedHeight(const Text: string; Font: TFont; Width: Integer): Integer;
/// <summary> Places the icon and the wrapped text of a field error at the top given; answers
/// their height. Reserved is room left at the right, in units of 96 PPI. </summary>
function ArrangeFieldError(Icon: TControl; ErrorText: Vcl.StdCtrls.TLabel; Top, AvailableWidth,
  Reserved: Integer): Integer;
/// <summary> The corners are cut by a window region, so they are not antialiased. </summary>
procedure RoundCorners(Control: TWinControl; Radius: Integer);
/// <summary> VCL raises on a focus change to a hidden or disabled control. </summary>
procedure FocusIfPossible(Control: TWinControl);
/// <summary> What holds the focus, or a part of it, is about to stand for something else.
/// </summary>
procedure TakeFocusFrom(Control: TWinControl);
/// <summary> Shows a spinner in the primary color, or hides it. </summary>
procedure ShowSpinning(Indicator: TActivityIndicator; Value: Boolean);

implementation

uses
  System.Math, UI.WrapLabel, UI.Theme, UI.Drawing;

constructor TColumnStack.Create(Left, Top, Width: Integer);
begin
  FLeft := Left;
  FWidth := Width;
  FNext := Top;
  FBottom := Top;
end;

procedure TColumnStack.Add(Part: TControl; Height, GapAfter: Integer);
begin
  if not Part.Visible then
    Exit;
  Part.SetBounds(FLeft, FNext, FWidth, Height);
  FBottom := FNext + Height;
  FNext := FBottom + GapAfter;
end;

// The text is measured with no control: a frame has no canvas of its own.
function MeasureText(const Text: string; Font: TFont; Width: Integer; Format: UINT): TRect;
var
  Canvas: TCanvas;
  DC: HDC;
begin
  Result := Rect(0, 0, Width, 0);
  DC := GetDC(0);
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := DC;
    Canvas.Font := Font;
    DrawText(Canvas.Handle, PChar(Text), Length(Text), Result,
      DT_CALCRECT or DT_NOPREFIX or Format);
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    ReleaseDC(0, DC);
  end;
end;

function WidthOfText(const Text: string; Font: TFont): Integer;
begin
  Result := MeasureText(Text, Font, 0, DT_SINGLELINE).Width;
end;

function WrappedHeight(const Text: string; Font: TFont; Width: Integer): Integer;
begin
  Result := MeasureText(Text, Font, Width, WrapTextFlags).Height;
end;

function ArrangeFieldError(Icon: TControl; ErrorText: Vcl.StdCtrls.TLabel; Top, AvailableWidth,
  Reserved: Integer): Integer;
var
  Left, TextWidth: Integer;
begin
  Left := Icon.ScaleValue(SizeIconChip + Space1);
  TextWidth := AvailableWidth - Left - Icon.ScaleValue(Reserved);
  Result := Max(Icon.ScaleValue(LineHeightCaption),
    WrappedHeight(ErrorText.Caption, ErrorText.Font, TextWidth));
  Icon.SetBounds(0, Top + Icon.ScaleValue(1), Icon.ScaleValue(SizeIconChip),
    Icon.ScaleValue(SizeIconChip));
  ErrorText.SetBounds(Left, Top, TextWidth, Result);
end;

procedure RoundCorners(Control: TWinControl; Radius: Integer);
var
  Region: HRGN;
begin
  Region := CreateRoundRectRgn(0, 0, Control.Width + 1, Control.Height + 1, 2 * Radius,
    2 * Radius);
  // The window owns the region from here on.
  SetWindowRgn(Control.Handle, Region, True);
end;

procedure TakeFocusFrom(Control: TWinControl);
var
  Form: TCustomForm;
begin
  Form := GetParentForm(Control);
  if (Form <> nil) and (Form.ActiveControl <> nil) and
    Control.ContainsControl(Form.ActiveControl) then
    Form.ActiveControl := nil;
end;

// The color is set only to spin, as each change of it loads every frame again (about 0.1 s), and
// the custom color first, to load them once. Not with the theme of a screen: the change draws at
// once, and then the control has no window yet.
procedure ShowSpinning(Indicator: TActivityIndicator; Value: Boolean);
begin
  if Value then
  begin
    Indicator.IndicatorCustomColor := ToColor(ColorPrimary);
    Indicator.IndicatorColor := aicCustom;
  end;
  Indicator.Visible := Value;
  Indicator.Animate := Value;
end;

// SetFocus of a form that is not on screen raises, while its active control can be chosen.
procedure FocusIfPossible(Control: TWinControl);
begin
  if Control.CanFocus then
    GetParentForm(Control).ActiveControl := Control;
end;

end.
