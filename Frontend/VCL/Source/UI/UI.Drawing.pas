/// <summary> GDI+ drawing of the rounded surfaces and icons of the design system. </summary>
unit UI.Drawing;

interface

uses
  System.Types, System.UITypes, Winapi.Windows, Vcl.Graphics, UI.TaskLooks;

/// <summary> The token colours are those of FMX; VCL wants blue and red swapped. </summary>
function ToColor(Value: TAlphaColor): TColor;
/// <summary> A filled rectangle with rounded corners and its border inside the bounds. A
/// transparent colour draws nothing. </summary>
procedure DrawSurface(DC: HDC; const Bounds: TRect; Radius: Integer; Fill, Border: TAlphaColor;
  BorderWidth: Integer; Dashed: Boolean = False);
/// <summary> Scales the 24 x 24 grid of the icon to the bounds. </summary>
procedure DrawIcon(DC: HDC; const Bounds: TRect; const PathData: string; Color: TAlphaColor);
/// <summary> A status or priority chip, design system section 3.4, scaled to the height of the
/// bounds. </summary>
procedure DrawChip(Canvas: TCanvas; const Bounds: TRect; const Look: TTaskLook);

implementation

uses
  System.Math, System.UIConsts, Winapi.GDIPAPI, Winapi.GDIPOBJ, UI.IconPath, UI.Theme;

const
  IconGridSize = 24;
  // Where the icon and the text of a chip stand, from its left and right.
  ChipIconLeft = 14;
  ChipTextLeft = 28;
  ChipTextRight = 8;

function ToColor(Value: TAlphaColor): TColor;
begin
  Result := TColor(AlphaColorToColor(Value));
end;

function CreateSmoothGraphics(DC: HDC): TGPGraphics;
begin
  Result := TGPGraphics.Create(DC);
  Result.SetSmoothingMode(SmoothingModeAntiAlias);
  Result.SetPixelOffsetMode(PixelOffsetModeHalf);
end;

procedure AddRoundedRect(Path: TGPGraphicsPath; const Area: TRectF; Radius: Single);
var
  Diameter: Single;
begin
  if Radius <= 0 then
  begin
    Path.AddRectangle(MakeRect(Area.Left, Area.Top, Area.Width, Area.Height));
    Exit;
  end;
  // Corners wider than the rectangle would cross and stick out of a pill.
  Diameter := Min(2 * Radius, Min(Area.Width, Area.Height));
  Path.AddArc(Area.Left, Area.Top, Diameter, Diameter, 180, 90);
  Path.AddArc(Area.Right - Diameter, Area.Top, Diameter, Diameter, 270, 90);
  Path.AddArc(Area.Right - Diameter, Area.Bottom - Diameter, Diameter, Diameter, 0, 90);
  Path.AddArc(Area.Left, Area.Bottom - Diameter, Diameter, Diameter, 90, 90);
  Path.CloseFigure;
end;

procedure DrawSurface(DC: HDC; const Bounds: TRect; Radius: Integer; Fill, Border: TAlphaColor;
  BorderWidth: Integer; Dashed: Boolean);
var
  Graphics: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  Pen: TGPPen;
  Area: TRectF;
begin
  Area := TRectF.Create(Bounds);
  Area.Inflate(-BorderWidth / 2, -BorderWidth / 2);
  Graphics := nil;
  Path := nil;
  Brush := nil;
  Pen := nil;
  try
    Graphics := CreateSmoothGraphics(DC);
    Path := TGPGraphicsPath.Create;
    AddRoundedRect(Path, Area, Radius);
    Brush := TGPSolidBrush.Create(Cardinal(Fill));
    Graphics.FillPath(Brush, Path);
    if BorderWidth > 0 then
    begin
      Pen := TGPPen.Create(Cardinal(Border), BorderWidth);
      if Dashed then
        Pen.SetDashStyle(DashStyleDash);
      Graphics.DrawPath(Pen, Path);
    end;
  finally
    Pen.Free;
    Brush.Free;
    Path.Free;
    Graphics.Free;
  end;
end;

procedure DrawIcon(DC: HDC; const Bounds: TRect; const PathData: string; Color: TAlphaColor);
var
  Graphics: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
begin
  Graphics := nil;
  Path := nil;
  Brush := nil;
  try
    Graphics := CreateSmoothGraphics(DC);
    Path := CreateIconPath(PathData);
    Brush := TGPSolidBrush.Create(Cardinal(Color));
    Graphics.TranslateTransform(Bounds.Left, Bounds.Top);
    Graphics.ScaleTransform(Bounds.Width / IconGridSize, Bounds.Height / IconGridSize);
    Graphics.FillPath(Brush, Path);
  finally
    Brush.Free;
    Path.Free;
    Graphics.Free;
  end;
end;

procedure DrawChip(Canvas: TCanvas; const Bounds: TRect; const Look: TTaskLook);

  function Scaled(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, Bounds.Height, HeightChip);
  end;

var
  TextArea, IconArea: TRect;
  BorderSize: Integer;
begin
  BorderSize := 0;
  if Look.Border <> TAlphaColors.Null then
    BorderSize := Scaled(UI.Theme.BorderWidth);
  DrawSurface(Canvas.Handle, Bounds, Bounds.Height div 2, Look.Fill, Look.Border, BorderSize);
  IconArea := System.Types.Bounds(Bounds.Left + Scaled(ChipIconLeft),
    Bounds.Top + (Bounds.Height - Scaled(SizeIconChip)) div 2, Scaled(SizeIconChip),
    Scaled(SizeIconChip));
  DrawIcon(Canvas.Handle, IconArea, Look.Icon, Look.Color);
  TextArea := Bounds;
  Inc(TextArea.Left, Scaled(ChipTextLeft));
  Dec(TextArea.Right, Scaled(ChipTextRight));
  Canvas.Font.Height := -Scaled(FontSizeCaption);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Look.Color);
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(Look.Caption), Length(Look.Caption), TextArea,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

end.
