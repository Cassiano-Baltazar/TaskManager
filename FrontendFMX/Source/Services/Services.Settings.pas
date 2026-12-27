unit Services.Settings;

interface

const
  DefaultServerAddress = 'http://localhost:9000';

type
  /// <summary> What the app remembers on the device. Never a credential. </summary>
  ISettings = interface
    ['{5D1A8E72-9C36-4F0B-8A4D-7E2B1C6F5A93}']
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
  end;

  TIniSettings = class(TInterfacedObject, ISettings)
  private
    FFileName: string;
    FServerAddress: string;
    function Remember(const Value: string): Boolean;
    procedure Save(const Value: string);
  public
    constructor Create(const FileName: string);
    class function DefaultFileName: string; static;
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.IniFiles, Services.DebugLog;

const
  ServerSection = 'Server';
  AddressKey = 'Address';

constructor TIniSettings.Create(const FileName: string);
var
  Ini: TMemIniFile;
begin
  inherited Create;
  FFileName := FileName;
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  try
    FServerAddress := Ini.ReadString(ServerSection, AddressKey, DefaultServerAddress);
  finally
    Ini.Free;
  end;
end;

// The app's data folder of the user on Windows and the app's own files on Android.
class function TIniSettings.DefaultFileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, 'TaskManager'), 'settings.ini');
end;

// Read by background calls while the login screen may change it.
function TIniSettings.ServerAddress: string;
begin
  TMonitor.Enter(Self);
  try
    Result := FServerAddress;
  finally
    TMonitor.Exit(Self);
  end;
end;

// False when the value is the one already known.
function TIniSettings.Remember(const Value: string): Boolean;
begin
  TMonitor.Enter(Self);
  try
    Result := FServerAddress <> Value;
    FServerAddress := Value;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TIniSettings.Save(const Value: string);
var
  Ini: TMemIniFile;
begin
  ForceDirectories(ExtractFilePath(FFileName));
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  try
    Ini.WriteString(ServerSection, AddressKey, Value);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

// Best effort: a file that cannot be written must not stop the login.
procedure TIniSettings.SetServerAddress(const Value: string);
begin
  if not Remember(Value) then
    Exit;
  try
    Save(Value);
  except
    on E: Exception do
      LogDiagnostic('Settings not saved. ' + E.ClassName + ': ' + E.Message);
  end;
end;

end.
