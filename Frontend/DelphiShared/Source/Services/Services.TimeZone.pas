/// <summary> The IANA time zone of the device (decisions 0012 and 0013). </summary>
unit Services.TimeZone;

interface

const
  UtcZone = 'UTC';

type
  IDeviceTimeZone = interface
    ['{F4A80D27-6C19-4B3E-8D55-9E2B0C7A1F64}']
    /// <summary> Empty when the system does not tell. </summary>
    function Name: string;
  end;

  TDeviceTimeZone = class(TInterfacedObject, IDeviceTimeZone)
  private
    FLibraryName: string;
  public
    constructor Create; overload;
    /// <summary> Of the ICU library of Windows; a test names one that is not there. </summary>
    constructor Create(const LibraryName: string); overload;
    function Name: string;
  end;

  /// <summary> The zone of the days of the period on the list and the board (contract 4.1.1):
  /// that of the device, or UTC when it gives none or the API does not know it. </summary>
  IListTimeZone = interface
    ['{B3E19A57-4C2D-4F81-9E60-7A5D2C84F1B9}']
    function Name: string;
    function IsUtcFallback: Boolean;
    /// <summary> For the rest of the run. </summary>
    procedure FallBackToUtc;
  end;

  /// <summary> Used by calls in the background: the device is asked each time, and only a
  /// Boolean is remembered. </summary>
  TListTimeZone = class(TInterfacedObject, IListTimeZone)
  private
    FDevice: IDeviceTimeZone;
    [volatile] FRefused: Boolean;
  public
    constructor Create(const Device: IDeviceTimeZone);
    function Name: string;
    function IsUtcFallback: Boolean;
    procedure FallBackToUtc;
  end;

implementation

{$IF Defined(MSWINDOWS)}
uses
  Winapi.Windows;
{$ELSEIF Defined(ANDROID)}
uses
  Androidapi.Helpers, Androidapi.JNI.JavaTypes;
{$ENDIF}

const
  IcuLibrary = 'icu.dll';
{$IFDEF MSWINDOWS}
  // LOAD_LIBRARY_SEARCH_SYSTEM32, which the RTL unit does not declare.
  LoadFromSystem32 = $00000800;
{$ENDIF}

constructor TListTimeZone.Create(const Device: IDeviceTimeZone);
begin
  inherited Create;
  FDevice := Device;
end;

function TListTimeZone.Name: string;
begin
  if FRefused then
    Exit(UtcZone);
  Result := FDevice.Name;
  if Result = '' then
    Result := UtcZone;
end;

function TListTimeZone.IsUtcFallback: Boolean;
begin
  Result := FRefused or (FDevice.Name = '');
end;

procedure TListTimeZone.FallBackToUtc;
begin
  FRefused := True;
end;

constructor TDeviceTimeZone.Create;
begin
  Create(IcuLibrary);
end;

constructor TDeviceTimeZone.Create(const LibraryName: string);
begin
  inherited Create;
  FLibraryName := LibraryName;
end;

{$IF Defined(MSWINDOWS)}
type
  TGetDefaultTimeZone = function(Target: PWideChar; Capacity: Integer;
    var Status: Integer): Integer; cdecl;

// Loaded when asked, not imported: without it the app must still start. Only from System32, so
// that a file of that name beside the app is not run.
function TDeviceTimeZone.Name: string;
const
  Capacity = 128;
var
  Module: HMODULE;
  GetDefaultTimeZone: TGetDefaultTimeZone;
  Buffer: array[0..Capacity - 1] of WideChar;
  Status, Size: Integer;
begin
  Result := '';
  Module := LoadLibraryEx(PChar(FLibraryName), 0, LoadFromSystem32);
  if Module = 0 then
    Exit;
  try
    @GetDefaultTimeZone := GetProcAddress(Module, 'ucal_getDefaultTimeZone');
    if not Assigned(GetDefaultTimeZone) then
      Exit;
    // Zero or below is success, a warning included.
    Status := 0;
    Size := GetDefaultTimeZone(@Buffer[0], Capacity, Status);
    if (Status <= 0) and (Size > 0) and (Size < Capacity) then
      SetString(Result, PWideChar(@Buffer[0]), Size);
  finally
    FreeLibrary(Module);
  end;
end;
{$ELSEIF Defined(ANDROID)}
function TDeviceTimeZone.Name: string;
begin
  Result := JStringToString(TJTimeZone.JavaClass.getDefault.getID);
end;
{$ELSE}
function TDeviceTimeZone.Name: string;
begin
  Result := '';
end;
{$ENDIF}

end.
