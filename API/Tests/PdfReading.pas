unit PdfReading;

// Just enough of a PDF reader for the tests: page count, and the text that the Windows ANSI code page covers,
// which mORMot writes as literal strings.

interface

uses
  System.SysUtils;

function IsWholePdf(const AContent: TBytes): Boolean;
function PdfPageCount(const AContent: TBytes): Integer;
// Every literal string shown by the pages, one per line.
function PdfText(const AContent: TBytes): string;
// The drawing operators of the pages, as written: colors, positions, literal strings and glyph numbers.
function PdfContent(const AContent: TBytes): string;

implementation

uses
  System.Classes, System.StrUtils, System.ZLib, System.RegularExpressions;

// One character per byte, so positions in the text are positions in the file.
function AsBytesText(const AContent: TBytes): string;
var
  I: Integer;
begin
  SetLength(Result, Length(AContent));
  for I := 0 to High(AContent) do
    Result[I + 1] := Char(AContent[I]);
end;

function IsWholePdf(const AContent: TBytes): Boolean;
var
  LText: string;
  LStart: TMatch;
begin
  LText := AsBytesText(AContent);
  LStart := TRegEx.Match(LText, 'startxref\s+(\d+)\s+%%EOF\s*$');
  // The last offset must point at the cross-reference table: a byte lost or changed on the way would move it.
  Result := LText.StartsWith('%PDF-') and LStart.Success and
    (Copy(LText, LStart.Groups[1].Value.ToInteger + 1, 4) = 'xref');
end;

function PdfPageCount(const AContent: TBytes): Integer;
begin
  Result := TRegEx.Matches(AsBytesText(AContent), '/Type\s*/Page(?![A-Za-z])').Count;
end;

// Empty when the stream is not compressed text, such as an embedded font that does not inflate.
function Inflate(const AContent: TBytes; AStart, ALength: Integer): string;
var
  LSource: TBytesStream;
  LInflater: TZDecompressionStream;
  LTarget: TBytesStream;
begin
  LSource := TBytesStream.Create(Copy(AContent, AStart, ALength));
  LTarget := TBytesStream.Create;
  try
    try
      LInflater := TZDecompressionStream.Create(LSource);
      try
        LTarget.CopyFrom(LInflater, 0);
      finally
        LInflater.Free;
      end;
      Result := TEncoding.ANSI.GetString(Copy(LTarget.Bytes, 0, LTarget.Size));
    except
      on EZDecompressionError do
        Result := '';
    end;
  finally
    LTarget.Free;
    LSource.Free;
  end;
end;

// The compressed streams, inflated. Found by position: a regular expression overflows the stack on a long font.
function InflatedStreams(const AContent: TBytes): TArray<string>;
const
  OPENING = 'stream'#10;
  CLOSING = 'endstream';
var
  LFile: string;
  LStart, LEnd: Integer;
begin
  Result := nil;
  LFile := AsBytesText(AContent);
  LStart := Pos(OPENING, LFile);
  while LStart > 0 do
  begin
    Inc(LStart, Length(OPENING));
    LEnd := PosEx(CLOSING, LFile, LStart);
    if LEnd = 0 then
      Exit;
    Result := Result + [Inflate(AContent, LStart - 1, LEnd - LStart)];
    LStart := PosEx(OPENING, LFile, LEnd + Length(CLOSING));
  end;
end;

function PdfContent(const AContent: TBytes): string;
var
  LStream: string;
begin
  Result := '';
  for LStream in InflatedStreams(AContent) do
    if LStream.Contains('BT') then
      Result := Result + LStream;
end;

function PdfText(const AContent: TBytes): string;
var
  LString: TMatch;
  LResult: TStringBuilder;
begin
  LResult := TStringBuilder.Create;
  try
    for LString in TRegEx.Matches(PdfContent(AContent), '\(([^\\)]*+(?:\\.[^\\)]*+)*+)\)\s*Tj') do
      LResult.Append(TRegEx.Replace(LString.Groups[1].Value, '\\(.)', '$1')).Append(#10);
    Result := LResult.ToString;
  finally
    LResult.Free;
  end;
end;

end.
