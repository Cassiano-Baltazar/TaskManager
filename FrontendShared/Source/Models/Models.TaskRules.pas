/// <summary> The rules of the description (contract 5), checked before the API is asked. </summary>
unit Models.TaskRules;

interface

const
  DescriptionMaxLength = 100;

type
  TDescriptionProblem = (dpNone, dpRequired, dpControlCharacter, dpTooLong);

/// <summary> The trim of the API: the white space of Unicode, not the other control characters.
/// </summary>
function TrimDescription(const Text: string): string;
function DescriptionProblem(const Text: string): TDescriptionProblem;

implementation

function IsWhiteSpace(Character: Char): Boolean;
begin
  case Character of
    #9..#13, ' ', #$00A0, #$1680, #$2000..#$200A, #$2028, #$2029, #$202F, #$205F, #$3000,
    #$FEFF:
      Result := True;
  else
    Result := False;
  end;
end;

function TrimDescription(const Text: string): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(Text);
  while (First <= Last) and IsWhiteSpace(Text[First]) do
    Inc(First);
  while (Last >= First) and IsWhiteSpace(Text[Last]) do
    Dec(Last);
  Result := Copy(Text, First, Last - First + 1);
end;

function HasControlCharacter(const Text: string): Boolean;
var
  Character: Char;
begin
  for Character in Text do
    if Character < ' ' then
      Exit(True);
  Result := False;
end;

function DescriptionProblem(const Text: string): TDescriptionProblem;
var
  Trimmed: string;
begin
  Trimmed := TrimDescription(Text);
  if Trimmed = '' then
    Result := dpRequired
  else if HasControlCharacter(Trimmed) then
    Result := dpControlCharacter
  else if Length(Trimmed) > DescriptionMaxLength then
    Result := dpTooLong
  else
    Result := dpNone;
end;

end.
