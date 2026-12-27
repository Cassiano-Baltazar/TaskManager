/// <summary> What the screens need beyond their .fmx: icons, bold text and wrapped heights. </summary>
unit UI.Controls;

interface

uses
  System.UITypes, System.Types, FMX.Types, FMX.Controls, FMX.Graphics, FMX.Objects;

procedure SetIcon(Icon: TPath; const PathData: string; Color: TAlphaColor);
procedure SetBold(Text: TText);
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
  System.SysUtils, System.Character, System.StrUtils, System.Math, FMX.TextLayout;

const
  // Invisible moves to two corners, so that the path keeps the 24 x 24 grid when it is scaled.
  IconGrid = 'M0,0 M24,24 ';
  UnlimitedSize = 10000;
  Ellipsis = #$2026;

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
