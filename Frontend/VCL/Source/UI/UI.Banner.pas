/// <summary> Warning or error banner, design system section 3.7. The text seen in the designer is
/// a sample: ShowWarning and ShowError give the real one. </summary>
unit UI.Banner;

interface

uses
  System.Classes, System.Types, System.UITypes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, UI.WrapLabel;

type
  TUIBanner = class(TFrame)
    Surface: TPaintBox;
    MessageText: TLabel;
    procedure SurfacePaint(Sender: TObject);
  private
    FFill: TAlphaColor;
    FForeground: TAlphaColor;
    FIcon: string;
    procedure Present(Fill, Foreground: TAlphaColor; const Icon, Text: string);
  public
    procedure ShowWarning(const Text: string);
    procedure ShowError(const Text: string);
    /// <summary> Gives the frame this width and the height the message needs. </summary>
    procedure Arrange(AvailableWidth: Integer);
  end;

implementation

{$R *.dfm}

uses
  System.Math, UI.Theme, UI.Drawing, UI.Controls, UI.Icons;

procedure TUIBanner.Present(Fill, Foreground: TAlphaColor; const Icon, Text: string);
begin
  FFill := Fill;
  FForeground := Foreground;
  FIcon := Icon;
  MessageText.Font.Height := -ScaleValue(FontSizeLabel);
  MessageText.Font.Color := ToColor(Foreground);
  MessageText.Caption := Text;
  Visible := True;
  Surface.Invalidate;
end;

procedure TUIBanner.ShowWarning(const Text: string);
begin
  Present(ColorWarningSubtle, ColorWarning, IconWarning, Text);
end;

procedure TUIBanner.ShowError(const Text: string);
begin
  Present(ColorDangerSubtle, ColorDanger, IconError, Text);
end;

procedure TUIBanner.Arrange(AvailableWidth: Integer);
var
  Left, TextWidth, TextHeight: Integer;
begin
  Left := ScaleValue(Space3 + SizeIcon + Space2);
  TextWidth := AvailableWidth - Left - ScaleValue(Space3);
  TextHeight := Max(ScaleValue(LineHeightLabel),
    WrappedHeight(MessageText.Caption, MessageText.Font, TextWidth));
  SetBounds(Self.Left, Top, AvailableWidth, TextHeight + 2 * ScaleValue(Space3));
  Surface.SetBounds(0, 0, Width, Height);
  MessageText.SetBounds(Left, ScaleValue(Space3), TextWidth, TextHeight);
end;

procedure TUIBanner.SurfacePaint(Sender: TObject);
var
  Offset, Size: Integer;
begin
  DrawSurface(Surface.Canvas.Handle, Surface.ClientRect, ScaleValue(RadiusSm), FFill,
    TAlphaColors.Null, 0);
  Offset := ScaleValue(Space3);
  Size := ScaleValue(SizeIcon);
  DrawIcon(Surface.Canvas.Handle, Bounds(Offset, Offset, Size, Size), FIcon, FForeground);
end;

end.
