unit CorsPolicy;

interface

// Exact match only; a missing, "null" or "*" origin is never allowed.
function IsOriginAllowed(const AOrigin: string; const AAllowedOrigins: TArray<string>): Boolean;

implementation

function IsOriginAllowed(const AOrigin: string; const AAllowedOrigins: TArray<string>): Boolean;
var
  LAllowed: string;
begin
  Result := False;
  if (AOrigin = '') or (AOrigin = 'null') or (AOrigin = '*') then
    Exit;

  for LAllowed in AAllowedOrigins do
    if LAllowed = AOrigin then
      Exit(True);
end;

end.
