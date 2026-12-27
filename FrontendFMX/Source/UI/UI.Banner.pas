/// <summary> Warning or error banner, design system section 3.7. The colours and text seen in the
/// designer are samples: ShowWarning and ShowError give the real ones. </summary>
unit UI.Banner;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects;

type
  TUIBanner = class(TFrame)
    Surface: TRectangle;
    IconPath: TPath;
    MessageText: TText;
  private
    procedure ApplyTheme(Background, Foreground: TAlphaColor; const Icon, Text: string);
  public
    procedure ShowWarning(const Text: string);
    procedure ShowError(const Text: string);
    /// <summary> Gives the frame the height the message needs at this width. </summary>
    procedure Arrange(AvailableWidth: Single);
  end;

implementation

{$R *.fmx}

uses
  System.Math, UI.Theme, UI.Controls, UI.Icons;

procedure TUIBanner.ApplyTheme(Background, Foreground: TAlphaColor; const Icon, Text: string);
begin
  Surface.Fill.Color := Background;
  SetIcon(IconPath, Icon, Foreground);
  MessageText.TextSettings.Font.Size := FontSizeLabel;
  MessageText.TextSettings.FontColor := Foreground;
  MessageText.Text := Text;
  Visible := True;
end;

procedure TUIBanner.ShowWarning(const Text: string);
begin
  ApplyTheme(ColorWarningSubtle, ColorWarning, IconWarning, Text);
end;

procedure TUIBanner.ShowError(const Text: string);
begin
  ApplyTheme(ColorDangerSubtle, ColorDanger, IconError, Text);
end;

procedure TUIBanner.Arrange(AvailableWidth: Single);
var
  TextWidth, TextHeight: Single;
begin
  TextWidth := AvailableWidth - MessageText.Margins.Left - MessageText.Margins.Right;
  TextHeight := Max(LineHeightLabel, WrappedHeight(MessageText.Text, FontSizeLabel, TextWidth));
  SetBounds(Position.X, Position.Y, AvailableWidth,
    TextHeight + MessageText.Margins.Top + MessageText.Margins.Bottom);
end;

end.
