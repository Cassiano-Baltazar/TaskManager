unit TimeZones;

// The API runs on Windows only: delayed loading and Win32 checks are what is meant.
{$WARN SYMBOL_PLATFORM OFF}

// Time zones by their IANA names. The names, and the Windows zone of each, come from icu.dll; the offsets come from
// the rules of Win32, which Windows Update keeps current, unlike those inside icu.dll. The rules of a zone are read
// from the registry, where Windows documents their layout: asking Win32 to enumerate them takes about 30 ms.

interface

uses
  Winapi.Windows;

const
  UTC_ZONE_NAME = 'UTC';

type
  ITimeZone = interface
    ['{4C7D1B96-2E58-4A3F-B1C9-8F05D6A27E43}']
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
    // The first instant, in UTC, of the day ADay (no time of day) of this zone.
    function StartOfDay(ADay: TDateTime): TDateTime;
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

  TWindowsTimeZones = class(TInterfacedObject, ITimeZones)
  public
    function List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
    function TryFind(const AName: string; out AZone: ITimeZone): Boolean;
  end;

// The rules of one zone of Windows, read from the registry at each call.
function TryReadWindowsZoneRules(const AWindowsName: string; out ARules: TDynamicTimeZoneInformation): Boolean;
// +HH:MM or -HH:MM.
function FormatUtcOffset(AMinutes: Integer): string;

implementation

uses
  System.SysUtils, System.DateUtils, System.StrUtils, System.Generics.Collections, System.Generics.Defaults;

type
  UErrorCode = Integer;

const
  ICU_LIBRARY = 'icu.dll';
  ICU_ANY_ZONE = 0;
  ICU_NAME_CAPACITY = 128;
  ZONES_KEY = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Time Zones\';
  RULES_VALUE = 'TZI';
  // Only a binary value is accepted.
  RRF_RT_REG_BINARY = $00000008;
  GEOGRAPHIC_AREAS: array[0..9] of string = ('Africa/', 'America/', 'Antarctica/', 'Arctic/', 'Asia/', 'Atlantic/',
    'Australia/', 'Europe/', 'Indian/', 'Pacific/');

function ucal_openTimeZoneIDEnumeration(AType: Integer; ARegion: PAnsiChar; ARawOffset: PInteger;
  var AStatus: UErrorCode): Pointer; cdecl; external ICU_LIBRARY delayed;
function uenum_unext(AEnumeration: Pointer; ALength: PInteger; var AStatus: UErrorCode): PWideChar; cdecl;
  external ICU_LIBRARY delayed;
procedure uenum_close(AEnumeration: Pointer); cdecl; external ICU_LIBRARY delayed;
function ucal_getWindowsTimeZoneID(AName: PWideChar; ALength: Integer; AWindowsName: PWideChar; ACapacity: Integer;
  var AStatus: UErrorCode): Integer; cdecl; external ICU_LIBRARY delayed;

function SystemTimeToTzSpecificLocalTimeEx(const AZone: TDynamicTimeZoneInformation; const AUtc: TSystemTime;
  out ALocal: TSystemTime): BOOL; stdcall; external kernel32 name 'SystemTimeToTzSpecificLocalTimeEx';
function TzSpecificLocalTimeToSystemTimeEx(const AZone: TDynamicTimeZoneInformation; const ALocal: TSystemTime;
  out AUtc: TSystemTime): BOOL; stdcall; external kernel32 name 'TzSpecificLocalTimeToSystemTimeEx';

function RegGetValue(AKey: HKEY; ASubKey, AValueName: PWideChar; AFlags: DWORD; AType: PDWORD; AData: Pointer;
  ASize: PDWORD): Longint; stdcall; external advapi32 name 'RegGetValueW';

type
  // The TZI value of a zone in the registry (REG_TZI_FORMAT).
  TRegistryRules = record
    Bias: Integer;
    StandardBias: Integer;
    DaylightBias: Integer;
    StandardDate: TSystemTime;
    DaylightDate: TSystemTime;
  end;

  TUtcTimeZone = class(TInterfacedObject, ITimeZone)
  public
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
    function StartOfDay(ADay: TDateTime): TDateTime;
  end;

  TWindowsTimeZone = class(TInterfacedObject, ITimeZone)
  private
    FName: string;
    FRules: TDynamicTimeZoneInformation;
  public
    constructor Create(const AName: string; const ARules: TDynamicTimeZoneInformation);
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
    function StartOfDay(ADay: TDateTime): TDateTime;
  end;

function TUtcTimeZone.Name: string;
begin
  Result := UTC_ZONE_NAME;
end;

function TUtcTimeZone.ToLocal(AUtc: TDateTime): TDateTime;
begin
  Result := AUtc;
end;

function TUtcTimeZone.StartOfDay(ADay: TDateTime): TDateTime;
begin
  Result := ADay;
end;

function TryReadWindowsZoneRules(const AWindowsName: string; out ARules: TDynamicTimeZoneInformation): Boolean;
var
  LRegistry: TRegistryRules;
  LSize: DWORD;
begin
  ARules := Default(TDynamicTimeZoneInformation);
  LSize := SizeOf(LRegistry);
  Result := (AWindowsName <> '') and (RegGetValue(HKEY_LOCAL_MACHINE, PChar(ZONES_KEY + AWindowsName),
    RULES_VALUE, RRF_RT_REG_BINARY, nil, @LRegistry, @LSize) = ERROR_SUCCESS) and (LSize = SizeOf(LRegistry));
  if not Result then
    Exit;
  ARules.Bias := LRegistry.Bias;
  ARules.StandardBias := LRegistry.StandardBias;
  ARules.StandardDate := LRegistry.StandardDate;
  ARules.DaylightBias := LRegistry.DaylightBias;
  ARules.DaylightDate := LRegistry.DaylightDate;
  // Win32 finds the rules of each year by this name.
  StrPLCopy(ARules.TimeZoneKeyName, AWindowsName, High(ARules.TimeZoneKeyName));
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

// Given midnight, Win32 answers with the first instant of the day, also where the clocks skip midnight or pass it twice.
function TWindowsTimeZone.StartOfDay(ADay: TDateTime): TDateTime;
var
  LLocal, LUtc: TSystemTime;
begin
  DateTimeToSystemTime(ADay, LLocal);
  Win32Check(TzSpecificLocalTimeToSystemTimeEx(FRules, LLocal, LUtc));
  Result := SystemTimeToDateTime(LUtc);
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

function TWindowsTimeZones.TryFind(const AName: string; out AZone: ITimeZone): Boolean;
var
  LRules: TDynamicTimeZoneInformation;
begin
  AZone := nil;
  if AName = UTC_ZONE_NAME then
    AZone := TUtcTimeZone.Create
  else if IsGeographic(AName) and MatchStr(AName, GeographicNames) and
    TryReadWindowsZoneRules(WindowsNameOf(AName), LRules) then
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
      if TryReadWindowsZoneRules(WindowsNameOf(LName), LRules) then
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
