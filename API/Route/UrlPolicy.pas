unit UrlPolicy;

// Which request lines are served at all.

interface

// The path and the query as received, still percent-encoded.
function IsValidUrl(const AMethod, ARawPath, ARawQuery: string): Boolean;

implementation

uses
  System.SysUtils, TextUtils;

function TryReadEscape(const AText: string; APosition: Integer; out AByte: Byte): Boolean;
const
  HEX_DIGITS = ['0'..'9', 'A'..'F', 'a'..'f'];
begin
  Result := (AText[APosition] = '%') and (APosition + 2 <= Length(AText))
    and CharInSet(AText[APosition + 1], HEX_DIGITS) and CharInSet(AText[APosition + 2], HEX_DIGITS);
  if Result then
    AByte := StrToInt('$' + Copy(AText, APosition + 1, 2));
end;

function DecodesToUtf8(const AText: string): Boolean;
var
  LBytes: TBytes;
  LByte: Byte;
  LPosition, LCount: Integer;
begin
  SetLength(LBytes, Length(AText));
  LCount := 0;
  LPosition := 1;
  while LPosition <= Length(AText) do
  begin
    if TryReadEscape(AText, LPosition, LByte) then
      Inc(LPosition, 3)
    else
    begin
      // Only the escapes matter here: any other character just ends a sequence.
      if AText[LPosition] < #128 then
        LByte := Ord(AText[LPosition])
      else
        LByte := Ord('?');
      Inc(LPosition);
    end;
    LBytes[LCount] := LByte;
    Inc(LCount);
  end;

  if LCount = 0 then
    Exit(True);
  try
    TEncoding.UTF8.GetString(LBytes, 0, LCount);
    Result := True;
  except
    on E: EEncodingError do
      Result := False;
  end;
end;

function IsValidUrl(const AMethod, ARawPath, ARawQuery: string): Boolean;
begin
  Result := not HasControlCharacter(AMethod + ARawPath + ARawQuery)
    and DecodesToUtf8(ARawPath) and DecodesToUtf8(ARawQuery);
end;

end.
