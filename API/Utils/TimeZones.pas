unit TimeZones;

// The API runs on Windows only: delayed loading and Win32 checks are what is meant.
{$WARN SYMBOL_PLATFORM OFF}

// Time zones by their IANA names. The names, and the Windows zone of each, come from icu.dll; the offsets come from
// the rules of Win32, which Windows Update keeps current, unlike those inside icu.dll.

interface

uses
  Winapi.Windows, System.Generics.Collections;

const
  UTC_ZONE_NAME = 'UTC';

type
  ITimeZone = interface
    ['{4C7D1B96-2E58-4A3F-B1C9-8F05D6A27E43}']
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
  end;

  TTimeZoneOffset = record
    Name: string;
    OffsetMinutes: Integer;
  end;

  ITimeZones = interface
    ['{B39F6E12-7A04-4D8C-95E1-3C2A8B60F7D4}']
    // Sorted by name, each with the offset it has at AUtc.
    function List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
    // The name exactly as listed.
    function TryFind(const AName: string; out AZone: ITimeZone): Boolean;
  end;

  // Reads the zones of Windows at most once: create one per request.
  TWindowsTimeZones = class(TInterfacedObject, ITimeZones)
  private
    FRules: TDictionary<string, TDynamicTimeZoneInformation>;
    procedure ReadRules;
    function TryFindRules(const AName: string; out ARules: TDynamicTimeZoneInformation): Boolean;
  public
    destructor Destroy; override;
    function List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
    function TryFind(const AName: string; out AZone: ITimeZone): Boolean;
  end;

// +HH:MM or -HH:MM.
function FormatUtcOffset(AMinutes: Integer): string;

implementation

uses
  System.SysUtils, System.DateUtils, System.StrUtils, System.Generics.Defaults;

type
  UErrorCode = Integer;

const
  ICU_LIBRARY = 'icu.dll';
  ICU_ANY_ZONE = 0;
  ICU_NAME_CAPACITY = 128;
  GEOGRAPHIC_AREAS: array[0..9] of string = ('Africa/', 'America/', 'Antarctica/', 'Arctic/', 'Asia/', 'Atlantic/',
    'Australia/', 'Europe/', 'Indian/', 'Pacific/');

function ucal_openTimeZoneIDEnumeration(AType: Integer; ARegion: PAnsiChar; ARawOffset: PInteger;
  var AStatus: UErrorCode): Pointer; cdecl; external ICU_LIBRARY delayed;
function uenum_unext(AEnumeration: Pointer; ALength: PInteger; var AStatus: UErrorCode): PWideChar; cdecl;
  external ICU_LIBRARY delayed;
procedure uenum_close(AEnumeration: Pointer); cdecl; external ICU_LIBRARY delayed;
function ucal_getWindowsTimeZoneID(AName: PWideChar; ALength: Integer; AWindowsName: PWideChar; ACapacity: Integer;
  var AStatus: UErrorCode): Integer; cdecl; external ICU_LIBRARY delayed;

function EnumDynamicTimeZoneInformation(AIndex: DWORD; out AZone: TDynamicTimeZoneInformation): DWORD; stdcall;
  external advapi32 name 'EnumDynamicTimeZoneInformation';
function SystemTimeToTzSpecificLocalTimeEx(const AZone: TDynamicTimeZoneInformation; const AUtc: TSystemTime;
  out ALocal: TSystemTime): BOOL; stdcall; external kernel32 name 'SystemTimeToTzSpecificLocalTimeEx';

type
  TUtcTimeZone = class(TInterfacedObject, ITimeZone)
  public
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
  end;

  TWindowsTimeZone = class(TInterfacedObject, ITimeZone)
  private
    FName: string;
    FRules: TDynamicTimeZoneInformation;
  public
    constructor Create(const AName: string; const ARules: TDynamicTimeZoneInformation);
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
  end;

function TUtcTimeZone.Name: string;
begin
  Result := UTC_ZONE_NAME;
end;

function TUtcTimeZone.ToLocal(AUtc: TDateTime): TDateTime;
begin
  Result := AUtc;
end;

function ToLocalByRules(const ARules: TDynamicTimeZoneInformation; AUtc: TDateTime): TDateTime;
var
  LUtc, LLocal: TSystemTime;
begin
  DateTimeToSystemTime(AUtc, LUtc);
  Win32Check(SystemTimeToTzSpecificLocalTimeEx(ARules, LUtc, LLocal));
  Result := SystemTimeToDateTime(LLocal);
end;

constructor TWindowsTimeZone.Create(const AName: string; const ARules: TDynamicTimeZoneInformation);
begin
  inherited Create;
  FName := AName;
  FRules := ARules;
end;

function TWindowsTimeZone.Name: string;
begin
  Result := FName;
end;

function TWindowsTimeZone.ToLocal(AUtc: TDateTime): TDateTime;
begin
  Result := ToLocalByRules(FRules, AUtc);
end;

procedure CheckIcu(AStatus: UErrorCode);
begin
  // Negative values are warnings.
  if AStatus > 0 then
    raise EOSError.CreateFmt('ICU failed with status %d.', [AStatus]);
end;

function IsGeographic(const AName: string): Boolean;
var
  LArea: string;
begin
  for LArea in GEOGRAPHIC_AREAS do
    if StartsStr(LArea, AName) then
      Exit(True);
  Result := False;
end;

function GeographicNames: TArray<string>;
var
  LEnumeration: Pointer;
  LStatus: UErrorCode;
  LText: PWideChar;
  LLength: Integer;
  LName: string;
  LNames: TList<string>;
begin
  LStatus := 0;
  LEnumeration := ucal_openTimeZoneIDEnumeration(ICU_ANY_ZONE, nil, nil, LStatus);
  CheckIcu(LStatus);
  LNames := TList<string>.Create;
  try
    repeat
      LText := uenum_unext(LEnumeration, @LLength, LStatus);
      CheckIcu(LStatus);
      if LText <> nil then
      begin
        SetString(LName, LText, LLength);
        if IsGeographic(LName) then
          LNames.Add(LName);
      end;
    until LText = nil;
    Result := LNames.ToArray;
  finally
    LNames.Free;
    uenum_close(LEnumeration);
  end;
end;

// Empty when ICU knows no Windows zone for the name.
function WindowsNameOf(const AName: string): string;
var
  LBuffer: array[0..ICU_NAME_CAPACITY - 1] of WideChar;
  LStatus: UErrorCode;
  LLength: Integer;
begin
  LStatus := 0;
  LLength := ucal_getWindowsTimeZoneID(PWideChar(AName), Length(AName), LBuffer, ICU_NAME_CAPACITY, LStatus);
  CheckIcu(LStatus);
  SetString(Result, PWideChar(@LBuffer), LLength);
end;

destructor TWindowsTimeZones.Destroy;
begin
  FRules.Free;
  inherited;
end;

procedure TWindowsTimeZones.ReadRules;
var
  LZone: TDynamicTimeZoneInformation;
  LName: string;
  LIndex: DWORD;
begin
  FRules := TDictionary<string, TDynamicTimeZoneInformation>.Create(TIStringComparer.Ordinal);
  LIndex := 0;
  while EnumDynamicTimeZoneInformation(LIndex, LZone) = ERROR_SUCCESS do
  begin
    LName := PWideChar(@LZone.TimeZoneKeyName);
    FRules.AddOrSetValue(LName, LZone);
    Inc(LIndex);
  end;
end;

function TWindowsTimeZones.TryFindRules(const AName: string; out ARules: TDynamicTimeZoneInformation): Boolean;
begin
  if FRules = nil then
    ReadRules;
  Result := FRules.TryGetValue(WindowsNameOf(AName), ARules);
end;

function TWindowsTimeZones.TryFind(const AName: string; out AZone: ITimeZone): Boolean;
var
  LRules: TDynamicTimeZoneInformation;
begin
  AZone := nil;
  if AName = UTC_ZONE_NAME then
    AZone := TUtcTimeZone.Create
  else if IsGeographic(AName) and MatchStr(AName, GeographicNames) and TryFindRules(AName, LRules) then
    AZone := TWindowsTimeZone.Create(AName, LRules);
  Result := AZone <> nil;
end;

function ZoneOffset(const AName: string; AOffsetMinutes: Integer): TTimeZoneOffset;
begin
  Result.Name := AName;
  Result.OffsetMinutes := AOffsetMinutes;
end;

function TWindowsTimeZones.List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
var
  LName: string;
  LRules: TDynamicTimeZoneInformation;
  LZones: TList<TTimeZoneOffset>;
begin
  LZones := TList<TTimeZoneOffset>.Create;
  try
    LZones.Add(ZoneOffset(UTC_ZONE_NAME, 0));
    for LName in GeographicNames do
      if TryFindRules(LName, LRules) then
        LZones.Add(ZoneOffset(LName, Round((ToLocalByRules(LRules, AUtc) - AUtc) * MinsPerDay)));
    LZones.Sort(TComparer<TTimeZoneOffset>.Construct(
      function(const ALeft, ARight: TTimeZoneOffset): Integer
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end));
    Result := LZones.ToArray;
  finally
    LZones.Free;
  end;
end;

function FormatUtcOffset(AMinutes: Integer): string;
const
  SIGNS: array[Boolean] of Char = ('+', '-');
begin
  Result := Format('%s%.2d:%.2d', [SIGNS[AMinutes < 0], Abs(AMinutes) div MinsPerHour, Abs(AMinutes) mod MinsPerHour]);
end;

end.
