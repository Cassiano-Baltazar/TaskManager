/// <summary> A panel with the fill, border and radius of the design tokens. </summary>
unit UI.Surface;

// The class has the name of the VCL one: a .dfm holds a plain TPanel, which the IDE opens without
// a package, and at run time this one is created. In a uses clause this unit must come after
// Vcl.ExtCtrls, or the VCL class is the one seen.

interface

uses
  System.Classes, System.Types, System.UITypes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics;

type
  TPanel = class(Vcl.ExtCtrls.TPanel)
  private
    FFill: TAlphaColor;
    FBorder: TAlphaColor;
    FRadius: Integer;
    FThickness: Integer;
    FIsDashed: Boolean;
    FIsBar: Boolean;
    FOpacity: Byte;
    procedure MakeTranslucent;
    procedure UseFill(Fill, Border: TAlphaColor);
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
  public
    /// <summary> A card: a border all around, the radius in units of 96 PPI. </summary>
    procedure SetupCard(Fill, Border: TAlphaColor; Radius: Integer);
    /// <summary> A card with a border of this thickness, in units of 96 PPI, or a dashed
    /// one. </summary>
    procedure SetupOutline(Fill, Border: TAlphaColor; Radius, Thickness: Integer;
      Dashed: Boolean);
    /// <summary> A bar: a line at the bottom only. </summary>
    procedure SetupBar(Fill, Divider: TAlphaColor);
    /// <summary> A translucent sheet over what is behind it; the alpha of the fill is its
    /// opacity. It needs a manifest for Windows 8 or later. </summary>
    procedure SetupScrim(Fill: TAlphaColor);
  end;

implementation

uses
  Winapi.Windows, UI.Theme, UI.Drawing;

type
  TControlAccess = class(TControl);

procedure TPanel.UseFill(Fill, Border: TAlphaColor);
begin
  FFill := Fill;
  FBorder := Border;
  // What is inside takes it: the corners of a button, the background of a label.
  ParentBackground := False;
  Color := ToColor(Fill);
  Invalidate;
end;

procedure TPanel.SetupCard(Fill, Border: TAlphaColor; Radius: Integer);
begin
  SetupOutline(Fill, Border, Radius, UI.Theme.BorderWidth, False);
end;

procedure TPanel.SetupOutline(Fill, Border: TAlphaColor; Radius, Thickness: Integer;
  Dashed: Boolean);
begin
  FRadius := Radius;
  FThickness := Thickness;
  FIsDashed := Dashed;
  FIsBar := False;
  UseFill(Fill, Border);
end;

procedure TPanel.SetupBar(Fill, Divider: TAlphaColor);
begin
  FIsBar := True;
  UseFill(Fill, Divider);
end;

procedure TPanel.SetupScrim(Fill: TAlphaColor);
begin
  FOpacity := TAlphaColorRec(Fill).A;
  FIsBar := False;
  FRadius := 0;
  UseFill(Fill, Fill);
  if HandleAllocated then
    MakeTranslucent;
end;

procedure TPanel.MakeTranslucent;
begin
  SetWindowLong(Handle, GWL_EXSTYLE, GetWindowLong(Handle, GWL_EXSTYLE) or WS_EX_LAYERED);
  SetLayeredWindowAttributes(Handle, 0, FOpacity, LWA_ALPHA);
end;

procedure TPanel.CreateWnd;
begin
  inherited;
  if FOpacity > 0 then
    MakeTranslucent;
end;

procedure TPanel.Paint;
var
  Line: TRect;
begin
  if FIsBar then
  begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect(ClientRect);
    Line := ClientRect;
    Line.Top := Line.Bottom - ScaleValue(UI.Theme.BorderWidth);
    Canvas.Brush.Color := ToColor(FBorder);
    Canvas.FillRect(Line);
    Exit;
  end;
  if FOpacity > 0 then
  begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect(ClientRect);
    Exit;
  end;
  Canvas.Brush.Color := TControlAccess(Parent).Color;
  Canvas.FillRect(ClientRect);
  DrawSurface(Canvas.Handle, ClientRect, ScaleValue(FRadius), FFill, FBorder,
    ScaleValue(FThickness), FIsDashed);
end;

end.
