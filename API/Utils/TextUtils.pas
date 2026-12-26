unit TextUtils;

interface

// Anything below U+0020.
function HasControlCharacter(const AText: string): Boolean;
// Trims what JavaScript's trim() does, so the clients and the API agree on what blank is.
function TrimWhiteSpace(const AText: string): string;

implementation

function HasControlCharacter(const AText: string): Boolean;
var
  LCharacter: Char;
begin
  for LCharacter in AText do
    if LCharacter < #32 then
      Exit(True);
  Result := False;
end;

function IsWhiteSpace(ACharacter: Char): Boolean;
begin
  case ACharacter of
    #9..#13, ' ', #$00A0, #$1680, #$2000..#$200A, #$2028, #$2029, #$202F, #$205F, #$3000, #$FEFF:
      Result := True;
  else
    Result := False;
  end;
end;

function TrimWhiteSpace(const AText: string): string;
var
  LFirst, LLast: Integer;
begin
  LFirst := 1;
  LLast := Length(AText);
  while (LFirst <= LLast) and IsWhiteSpace(AText[LFirst]) do
    Inc(LFirst);
  while (LLast >= LFirst) and IsWhiteSpace(AText[LLast]) do
    Dec(LLast);
  Result := Copy(AText, LFirst, LLast - LFirst + 1);
end;

end.
