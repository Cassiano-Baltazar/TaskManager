unit GlyphFallback;

// The API runs on Windows only: Win32 checks are what is meant.
{$WARN SYMBOL_PLATFORM OFF}

// Shows as a box what a font cannot. mORMot would write its missing glyph as narrow as a space, over the text that
// follows, so the characters are swapped for a box the font has before anything is measured or drawn.

interface

uses
  Winapi.Windows;

type
  // Holds a device context: create one per document, and use it from one thread.
  TGlyphFallback = class
  private
    FContext: HDC;
    FFont: HFONT;
    FPreviousFont: HGDIOBJ;
  public
    constructor Create(const AFontName: string);
    destructor Destroy; override;
    function Printable(const AText: string): string;
  end;

implementation

uses
  System.SysUtils, System.Character;

const
  BOX = #$25A1;
  MISSING_GLYPH = $FFFF;
  // They only choose between styles of the character before them.
  FIRST_VARIATION_SELECTOR = $FE00;
  LAST_VARIATION_SELECTOR = $FE0F;

constructor TGlyphFallback.Create(const AFontName: string);
begin
  inherited Create;
  FContext := CreateCompatibleDC(0);
  Win32Check(FContext <> 0);
  FFont := CreateFont(0, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
    DEFAULT_QUALITY, DEFAULT_PITCH, PChar(AFontName));
  Win32Check(FFont <> 0);
  FPreviousFont := SelectObject(FContext, FFont);
end;

destructor TGlyphFallback.Destroy;
begin
  if FFont <> 0 then
  begin
    SelectObject(FContext, FPreviousFont);
    DeleteObject(FFont);
  end;
  if FContext <> 0 then
    DeleteDC(FContext);
  inherited;
end;

function IsVariationSelector(ACharacter: Char): Boolean;
begin
  Result := (Ord(ACharacter) >= FIRST_VARIATION_SELECTOR) and (Ord(ACharacter) <= LAST_VARIATION_SELECTOR);
end;

// Every font has these: most texts need no question to Windows.
function IsPlainAscii(const AText: string): Boolean;
var
  LCharacter: Char;
begin
  for LCharacter in AText do
    if (LCharacter < ' ') or (LCharacter > '~') then
      Exit(False);
  Result := True;
end;

function TGlyphFallback.Printable(const AText: string): string;
var
  LGlyphs: TArray<Word>;
  I: Integer;
begin
  if IsPlainAscii(AText) then
    Exit(AText);
  Result := '';
  SetLength(LGlyphs, Length(AText));
  Win32Check(GetGlyphIndices(FContext, PChar(AText), Length(AText), PWord(LGlyphs), GGI_MARK_NONEXISTING_GLYPHS) <>
    GDI_ERROR);
  for I := 0 to Length(AText) - 1 do
    // The second half of a pair was already shown by the box of the first.
    if AText.Chars[I].IsLowSurrogate and (I > 0) and AText.Chars[I - 1].IsHighSurrogate then
      Continue
    else if IsVariationSelector(AText.Chars[I]) then
      Continue
    else if (LGlyphs[I] = MISSING_GLYPH) or AText.Chars[I].IsSurrogate then
      Result := Result + BOX
    else
      Result := Result + AText.Chars[I];
end;

end.
