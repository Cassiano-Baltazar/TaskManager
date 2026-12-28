/// <summary> What the screens need beyond their .fmx: icons, bold text and wrapped heights. </summary>
unit UI.Controls;

interface

uses
  System.UITypes, System.Types, FMX.Types, FMX.Controls, FMX.Graphics, FMX.Layouts, FMX.Objects;

procedure SetIcon(Icon: TPath; const PathData: string; Color: TAlphaColor);
procedure SetBold(Text: TText);
/// <summary> The colours and sizes of the error under a field. </summary>
procedure StyleFieldError(Icon: TPath; ErrorText: TText);
/// <summary> The border of a field says that it has the focus, or an error. </summary>
procedure ShowFieldBorder(Box: TRectangle; HasFocus, HasError: Boolean);
/// <summary> Shows the error under a field; an empty text takes it away. </summary>
procedure ShowFieldErrorText(Row: TLayout; ErrorText: TText; const Text: string);
/// <summary> Gives the row of a field error the height of its text at this width, which may
/// wrap. Answers what it takes under the field, nothing without an error. </summary>
function ArrangeFieldError(Row: TLayout; ErrorText: TText; AvailableWidth: Single): Single;
/// <summary> Takes the focus from what is under this part, before it changes parent: a new
/// parent drops the focus without the exit event, which would leave the ring behind. Answers what
/// had it, nil when the focus was elsewhere. </summary>
function TakeFocusFrom(const Root: IRoot; Part: TFmxObject): TControl;
/// <summary> Scrolls the boxes around a control as far as it takes to see the whole of its part,
/// with the focus ring. Nothing moves when it is in view already. </summary>
procedure ScrollIntoView(Control: TControl);
/// <summary> The bar of the phone that keeps New task at hand. </summary>
procedure PlaceBottomBar(Bar, Button: TControl; ScreenWidth, ScreenHeight: Single);
/// <summary> Width of a text on one line, as this control writes it. </summary>
function TextWidth(Text: TText): Single;
/// <summary> The text as it is, when it takes no more than these lines at this width; if not, its
/// beginning with an ellipsis. FMX does not add one to a wrapped text on Android. </summary>
function ClampToLines(const Text: string; FontSize, Width: Single; MaxLines: Integer): string;
/// <summary> Height of a text wrapped to the given width. </summary>
function WrappedHeight(const Text: string; FontSize, Width: Single): Single;
/// <summary> For the QueryInterface of a frame that takes the focus or holds what does. TFrame
/// declares IControl again, so a frame has two of them: the tab lists hold the one of TControl,
/// while the Tab key asks for the frame and gets the other, does not find it and starts over at
/// the first field. This answers with the one of TControl. </summary>
function QueryFrameAsControl(Frame: TControl; const IID: TGUID; out Obj): Boolean;

implementation

uses
  System.SysUtils, System.Character, System.StrUtils, System.Math, FMX.TextLayout, FMX.Forms,
  UI.Theme, UI.Icons;

type
  TScrollBoxAccess = class(TCustomScrollBox);

const
  // Invisible moves to two corners, so that the path keeps the 24 x 24 grid when it is scaled.
  IconGrid = 'M0,0 M24,24 ';
  UnlimitedSize = 10000;
  Ellipsis = #$2026;

function TakeFocusFrom(const Root: IRoot; Part: TFmxObject): TControl;
var
  Ancestor: TFmxObject;
begin
  Result := nil;
  if (Root = nil) or (Root.Focused = nil) then
    Exit;
  Ancestor := Root.Focused.GetObject;
  while (Ancestor <> nil) and (Ancestor <> Part) do
    Ancestor := Ancestor.Parent;
  if Ancestor = nil then
    Exit;
  Result := TControl(Root.Focused.GetObject);
  Root.SetFocused(nil);
end;

// The focus may be on the inside of a part that is seen as a whole, as a field with its label.
function PartOf(Control: TControl): TControl;
begin
  Result := Control;
  while (Result.ParentControl <> nil) and not (Result is TFrame) do
    Result := Result.ParentControl;
end;

// How far the content has yet to move: a box answers its new position at once, but moves what is
// inside only once in a frame.
function PendingScroll(Box: TCustomScrollBox): Single;
begin
  Result := TScrollBoxAccess(Box).Content.AbsoluteRect.Top - Box.AbsoluteRect.Top +
    Box.ViewportPosition.Y;
end;

// Takes and answers the area where it is once the boxes have moved. Of one taller than the box,
// the top is what is seen.
function ScrollBoxTo(Box: TCustomScrollBox; const Area: TRectF): TRectF;
var
  View: TRectF;
  Position, Distance: Single;
begin
  Result := Area;
  Result.Offset(0, -PendingScroll(Box));
  View := Box.AbsoluteRect;
  if Result.Top < View.Top then
    Distance := Result.Top - View.Top
  else if Result.Bottom > View.Bottom then
    Distance := Min(Result.Bottom - View.Bottom, Result.Top - View.Top)
  else
    Exit;
  Position := Box.ViewportPosition.Y;
  Box.ViewportPosition := PointF(Box.ViewportPosition.X, Position + Distance);
  // The box stops at its ends.
  Result.Offset(0, Position - Box.ViewportPosition.Y);
end;

procedure ScrollIntoView(Control: TControl);
var
  Part: TControl;
  Area: TRectF;
  Ancestor: TFmxObject;
begin
  Part := PartOf(Control);
  Area := Part.AbsoluteRect;
  Area.Inflate(FocusRingRoom, FocusRingRoom);
  Ancestor := Part.Parent;
  while Ancestor <> nil do
  begin
    if Ancestor is TCustomScrollBox then
      Area := ScrollBoxTo(TCustomScrollBox(Ancestor), Area);
    Ancestor := Ancestor.Parent;
  end;
end;

procedure PlaceBottomBar(Bar, Button: TControl; ScreenWidth, ScreenHeight: Single);
begin
  Bar.SetBounds(0, ScreenHeight - HeightBottomBar, ScreenWidth, HeightBottomBar);
  Button.SetBounds(Space4, (HeightBottomBar - HeightControl) / 2, ScreenWidth - 2 * Space4,
    HeightControl);
end;

procedure SetIcon(Icon: TPath; const PathData: string; Color: TAlphaColor);
begin
  Icon.Data.Data := IconGrid + PathData;
  Icon.Fill.Color := Color;
end;

function QueryFrameAsControl(Frame: TControl; const IID: TGUID; out Obj): Boolean;
begin
  Result := IsEqualGUID(IID, IControl);
  if Result then
    IControl(Obj) := Frame;
end;

procedure SetBold(Text: TText);
begin
  Text.TextSettings.Font.Style := [TFontStyle.fsBold];
end;

procedure StyleFieldError(Icon: TPath; ErrorText: TText);
begin
  SetIcon(Icon, IconError, ColorDanger);
  ErrorText.TextSettings.Font.Size := FontSizeCaption;
  ErrorText.TextSettings.FontColor := ColorDanger;
end;

procedure ShowFieldBorder(Box: TRectangle; HasFocus, HasError: Boolean);
begin
  if HasError then
    Box.Stroke.Color := ColorDanger
  else if HasFocus then
    Box.Stroke.Color := ColorPrimary
  else
    Box.Stroke.Color := ColorBorderStrong;
  if HasFocus or HasError then
    Box.Stroke.Thickness := FocusWidth
  else
    Box.Stroke.Thickness := BorderWidth;
end;

procedure ShowFieldErrorText(Row: TLayout; ErrorText: TText; const Text: string);
begin
  ErrorText.Text := Text;
  Row.Visible := Text <> '';
end;

function ArrangeFieldError(Row: TLayout; ErrorText: TText; AvailableWidth: Single): Single;
begin
  if ErrorText.Text = '' then
    Exit(0);
  Row.Height := Max(LineHeightCaption, WrappedHeight(ErrorText.Text, FontSizeCaption,
    AvailableWidth - Row.Margins.Right - ErrorText.Margins.Left));
  Result := Row.Margins.Top + Row.Height;
end;

function TextWidth(Text: TText): Single;
var
  Layout: TTextLayout;
begin
  Layout := TTextLayoutManager.DefaultTextLayout.Create;
  try
    Layout.BeginUpdate;
    Layout.Text := Text.Text;
    Layout.Font := Text.TextSettings.Font;
    Layout.WordWrap := False;
    Layout.MaxSize := PointF(UnlimitedSize, UnlimitedSize);
    Layout.EndUpdate;
    // Rounded up, or the last letter would be cut.
    Result := Ceil(Layout.TextWidth) + 1;
  finally
    Layout.Free;
  end;
end;

// A cut must not leave half of a character written with two.
function Beginning(const Text: string; Length: Integer): string;
begin
  if (Length > 0) and Text.Chars[Length - 1].IsHighSurrogate then
    Dec(Length);
  Result := Text.Substring(0, Length).TrimRight + Ellipsis;
end;

function ClampToLines(const Text: string; FontSize, Width: Single; MaxLines: Integer): string;
var
  Limit: Single;
  Fits, TooLong, Middle: Integer;
begin
  // The height of the lines comes from the font of the platform, not from the design.
  Limit := WrappedHeight('A' + DupeString(sLineBreak + 'A', MaxLines - 1), FontSize, Width);
  if WrappedHeight(Text, FontSize, Width) <= Limit then
    Exit(Text);
  Fits := 0;
  TooLong := Text.Length;
  while TooLong - Fits > 1 do
  begin
    Middle := (Fits + TooLong) div 2;
    if WrappedHeight(Beginning(Text, Middle), FontSize, Width) <= Limit then
      Fits := Middle
    else
      TooLong := Middle;
  end;
  Result := Beginning(Text, Fits);
end;

function WrappedHeight(const Text: string; FontSize, Width: Single): Single;
var
  Layout: TTextLayout;
begin
  Layout := TTextLayoutManager.DefaultTextLayout.Create;
  try
    Layout.BeginUpdate;
    Layout.Text := Text;
    Layout.Font.Size := FontSize;
    Layout.WordWrap := True;
    Layout.MaxSize := PointF(Width, UnlimitedSize);
    Layout.EndUpdate;
    Result := Layout.TextHeight;
  finally
    Layout.Free;
  end;
end;

end.
