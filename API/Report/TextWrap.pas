unit TextWrap;

// Breaks a text into the lines that fit a width, by words and, for a word longer than the line, inside it.

interface

type
  TTextWidth = reference to function(const AText: string): Single;

// Always returns at least one line.
function WrapText(const AText: string; AMaxWidth: Single; const AWidthOf: TTextWidth): TArray<string>;

implementation

uses
  System.SysUtils, System.Character;

// The second half of a surrogate pair and the combining marks stay with what comes before them.
function BelongsToPrevious(ACharacter: Char): Boolean;
begin
  Result := ACharacter.IsLowSurrogate or
    (ACharacter.GetUnicodeCategory in [TUnicodeCategory.ucNonSpacingMark, TUnicodeCategory.ucCombiningMark,
      TUnicodeCategory.ucEnclosingMark]);
end;

// Length of the longest start of AWord that fits, never splitting a character; at least one character.
function FittingLength(const AWord: string; AMaxWidth: Single; const AWidthOf: TTextWidth): Integer;
var
  LEnd: Integer;
begin
  Result := 0;
  LEnd := 1;
  while LEnd <= Length(AWord) do
  begin
    while (LEnd < Length(AWord)) and BelongsToPrevious(AWord.Chars[LEnd]) do
      Inc(LEnd);
    if (Result > 0) and (AWidthOf(Copy(AWord, 1, LEnd)) > AMaxWidth) then
      Exit;
    Result := LEnd;
    Inc(LEnd);
  end;
end;

// Adds to ALines the full lines of a word wider than one, and returns what is left of it.
function BreakWord(const AWord: string; AMaxWidth: Single; const AWidthOf: TTextWidth;
  var ALines: TArray<string>): string;
var
  LLength: Integer;
begin
  Result := AWord;
  while AWidthOf(Result) > AMaxWidth do
  begin
    LLength := FittingLength(Result, AMaxWidth, AWidthOf);
    if LLength = Length(Result) then
      Exit;
    ALines := ALines + [Copy(Result, 1, LLength)];
    Delete(Result, 1, LLength);
  end;
end;

function WrapText(const AText: string; AMaxWidth: Single; const AWidthOf: TTextWidth): TArray<string>;
var
  LWord, LLine: string;
  LHasLine: Boolean;
begin
  Result := nil;
  LLine := '';
  LHasLine := False;
  for LWord in AText.Split([' ']) do
    if LHasLine and (AWidthOf(LLine + ' ' + LWord) <= AMaxWidth) then
      LLine := LLine + ' ' + LWord
    else
    begin
      if LHasLine then
        Result := Result + [LLine.TrimRight];
      LLine := BreakWord(LWord, AMaxWidth, AWidthOf, Result);
      // Spaces left over from a wrap do not start the next line.
      LHasLine := LLine <> '';
    end;
  if LHasLine or (Result = nil) then
    Result := Result + [LLine];
end;

end.
