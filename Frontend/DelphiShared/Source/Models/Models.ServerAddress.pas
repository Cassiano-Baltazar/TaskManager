unit Models.ServerAddress;

interface

/// <summary> Accepts scheme://host[:port] and gives it back without spaces or a final slash. </summary>
function TryNormalizeServerAddress(const Text: string; RequireHttps: Boolean;
  out Address: string): Boolean;

implementation

uses
  System.SysUtils, System.RegularExpressions;

const
  AddressPattern = '^https?://([a-z0-9._\-]+|\[[0-9a-f:.]+\])(:(?<port>[0-9]{1,5}))?$';
  MaxPort = 65535;

function IsValidPort(const Match: TMatch): Boolean;
var
  Port: TGroup;
  Number: Integer;
begin
  if not Match.Groups.TryGetNamedGroup('port', Port) or not Port.Success then
    Exit(True);
  Number := StrToInt(Port.Value);
  Result := (Number > 0) and (Number <= MaxPort);
end;

function TryNormalizeServerAddress(const Text: string; RequireHttps: Boolean;
  out Address: string): Boolean;
var
  Match: TMatch;
begin
  Address := Text.Trim.TrimRight(['/']);
  Match := TRegEx.Match(Address, AddressPattern, [roIgnoreCase]);
  Result := Match.Success and IsValidPort(Match) and
    (not RequireHttps or Address.StartsWith('https:', True));
end;

end.
