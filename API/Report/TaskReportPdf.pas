unit TaskReportPdf;

// Draws the report with mORMot: no printer, desktop or global state, so requests can run it at the same time.

interface

uses
  System.SysUtils, TaskReportEntity;

type
  ITaskReportRenderer = interface
    ['{17F4A8C2-6B3D-4E95-A7D0-2C58E1B9F304}']
    function Render(const AData: TTaskReportData): TBytes;
  end;

  TMormotTaskReportRenderer = class(TInterfacedObject, ITaskReportRenderer)
  public
    function Render(const AData: TTaskReportData): TBytes;
  end;

// mORMot loads the font subsetting of Windows on first use, without a lock: call once before serving requests.
procedure PrepareReportRendering;

implementation

uses
  System.Classes, System.DateUtils, mormot.core.base, mormot.lib.uniscribe, mormot.ui.pdf, TaskReportLayout,
  GlyphFallback;

const
  FONT_NAME = 'Arial';
  // Fixed, so that the output does not depend on the locale of the server.
  ANSI_CODE_PAGE = 1252;

type
  // Measures on a document of its own, so that the one saved holds only what is drawn.
  TPdfTextMeasurer = class(TInterfacedObject, ITextMeasurer)
  private
    FDocument: TPdfDocument;
  public
    constructor Create;
    destructor Destroy; override;
    function TextWidth(const AText: string; const AFont: TReportFont): Single;
  end;

procedure PrepareReportRendering;
begin
  HasCreateFontPackage;
end;

function NewDocument: TPdfDocument;
begin
  Result := TPdfDocument.Create(False, ANSI_CODE_PAGE);
  try
    Result.EmbeddedTtf := True;
    // Shapes and orders right-to-left text.
    Result.UseUniscribe := True;
    // A character the font lacks shows as a box, the same on every server.
    Result.UseFontFallBack := False;
    Result.DefaultPaperSize := psA4;
    Result.Info.Title := REPORT_TITLE;
    // PDF dates are written as UTC.
    Result.Info.CreationDate := TDateTime.NowUTC;
  except
    Result.Free;
    raise;
  end;
end;

procedure SelectFont(ADocument: TPdfDocument; const AFont: TReportFont);
var
  LStyle: TPdfFontStyles;
begin
  LStyle := [];
  if AFont.Bold then
    LStyle := [pfsBold];
  ADocument.Canvas.SetFont(FONT_NAME, AFont.Size, LStyle);
end;

// PDF colors have red in the lowest byte.
function PdfColor(AColor: TReportColor): TPdfColor;
begin
  Result := TPdfColor(((AColor and $FF) shl 16) or (AColor and $FF00) or (AColor shr 16));
end;

constructor TPdfTextMeasurer.Create;
begin
  inherited Create;
  FDocument := NewDocument;
  FDocument.AddPage;
end;

destructor TPdfTextMeasurer.Destroy;
begin
  FDocument.Free;
  inherited;
end;

function TPdfTextMeasurer.TextWidth(const AText: string; const AFont: TReportFont): Single;
begin
  SelectFont(FDocument, AFont);
  Result := FDocument.Canvas.UnicodeTextWidth(PWideChar(AText));
end;

// The canvas counts from the bottom of the page.
procedure DrawItem(ADocument: TPdfDocument; const AItem: TReportItem);
var
  LY: Single;
begin
  LY := ADocument.DefaultPageHeight - AItem.Y;
  case AItem.Kind of
    riText:
      begin
        ADocument.Canvas.SetRGBFillColor(PdfColor(AItem.Color));
        // Before every text: the canvas keeps whatever font the last one ended with.
        SelectFont(ADocument, AItem.Font);
        ADocument.Canvas.TextOutW(AItem.X, LY, PWideChar(AItem.Text));
      end;
    riLine:
      begin
        ADocument.Canvas.SetRGBStrokeColor(PdfColor(AItem.Color));
        ADocument.Canvas.SetLineWidth(AItem.Height);
        ADocument.Canvas.MoveTo(AItem.X, LY);
        ADocument.Canvas.LineTo(AItem.X + AItem.Width, LY);
        ADocument.Canvas.Stroke;
      end;
    riFill:
      begin
        ADocument.Canvas.SetRGBFillColor(PdfColor(AItem.Color));
        ADocument.Canvas.Rectangle(AItem.X, LY - AItem.Height, AItem.Width, AItem.Height);
        ADocument.Canvas.Fill;
      end;
  end;
end;

function SaveToBytes(ADocument: TPdfDocument): TBytes;
var
  LStream: TBytesStream;
begin
  LStream := TBytesStream.Create;
  try
    // The second argument is the modification date, which would be the local time.
    ADocument.SaveToStream(LStream, TDateTime.NowUTC);
    Result := Copy(LStream.Bytes, 0, LStream.Size);
  finally
    LStream.Free;
  end;
end;

// What users typed, with boxes for the characters the font lacks. Once per text and before anything is measured:
// asking Windows at every measure was slow. The fixed texts need no such look.
function WithPrintableTexts(const AData: TTaskReportData): TTaskReportData;
var
  LFallback: TGlyphFallback;
  I: Integer;
begin
  Result := AData;
  // The array is shared with the caller until copied.
  Result.Tasks := Copy(AData.Tasks);
  LFallback := TGlyphFallback.Create(FONT_NAME);
  try
    Result.UserName := LFallback.Printable(AData.UserName);
    Result.Query.Search := LFallback.Printable(AData.Query.Search);
    for I := 0 to High(Result.Tasks) do
      Result.Tasks[I].Description := LFallback.Printable(Result.Tasks[I].Description);
  finally
    LFallback.Free;
  end;
end;

procedure DrawPages(ADocument: TPdfDocument; const APages: TArray<TReportPage>);
var
  LPage: TReportPage;
  LItem: TReportItem;
begin
  for LPage in APages do
  begin
    ADocument.AddPage;
    for LItem in LPage do
      DrawItem(ADocument, LItem);
  end;
end;

function TMormotTaskReportRenderer.Render(const AData: TTaskReportData): TBytes;
var
  LDocument: TPdfDocument;
begin
  LDocument := NewDocument;
  try
    DrawPages(LDocument, BuildReportPages(WithPrintableTexts(AData), TPdfTextMeasurer.Create));
    Result := SaveToBytes(LDocument);
  finally
    LDocument.Free;
  end;
end;

end.
