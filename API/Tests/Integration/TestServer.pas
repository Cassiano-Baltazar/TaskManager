unit TestServer;

// Runs TaskManagerAPIHost, built next to the tests, with a temporary ini and a random port and secret.

interface

uses
  Winapi.Windows, AppConfig;

const
  ALLOWED_ORIGIN = 'http://app.test';

type
  TTestServer = class
  private
    FFolder: string;
    FPort: Integer;
    FSecret: string;
    FProcess: TProcessInformation;
    procedure WriteIni(const ADatabase: TDatabaseSettings);
    procedure StartProcess;
    procedure WaitUntilListening;
    function ReadOutput: string;
    function StopFileName: string;
  public
    constructor Create(const ADatabase: TDatabaseSettings);
    destructor Destroy; override;
    // Stops the server and returns what went wrong while it ran or closed; empty when nothing did.
    function Stop: string;
    function RootUrl: string;
    function LogDirectory: string;
    property Port: Integer read FPort;
    property Secret: string read FSecret;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.IniFiles, System.Net.HttpClient;

const
  HOST_EXE = 'TaskManagerAPIHost.exe';
  START_ATTEMPTS = 100;
  START_INTERVAL_MS = 100;
  STOP_TIMEOUT_MS = 30000;
  FIRST_PORT = 20000;
  PORT_RANGE = 20000;

constructor TTestServer.Create(const ADatabase: TDatabaseSettings);
begin
  inherited Create;
  Randomize;
  FPort := FIRST_PORT + Random(PORT_RANGE);
  FSecret := TGUID.NewGuid.ToString + TGUID.NewGuid.ToString;
  FFolder := TPath.Combine(TPath.GetTempPath, 'taskmanager-host-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  WriteIni(ADatabase);
  StartProcess;
  WaitUntilListening;
end;

destructor TTestServer.Destroy;
begin
  if FProcess.hProcess <> 0 then
    Stop;
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
  inherited;
end;

function TTestServer.RootUrl: string;
begin
  Result := Format('http://localhost:%d/TaskManagerAPI', [FPort]);
end;

function TTestServer.LogDirectory: string;
begin
  Result := TPath.Combine(ExtractFilePath(ParamStr(0)), 'Log');
end;

function TTestServer.StopFileName: string;
begin
  Result := TPath.Combine(FFolder, 'stop');
end;

procedure TTestServer.WriteIni(const ADatabase: TDatabaseSettings);
var
  LIni: TIniFile;
begin
  LIni := TIniFile.Create(TPath.Combine(FFolder, 'api.ini'));
  try
    LIni.WriteInteger('API', 'PORT', FPort);
    LIni.WriteString('DATABASE', 'SERVER', ADatabase.Server);
    LIni.WriteString('DATABASE', 'DATABASE', ADatabase.Database);
    LIni.WriteString('DATABASE', 'USER', ADatabase.User);
    LIni.WriteString('DATABASE', 'PASS', ADatabase.Password);
    LIni.WriteString('JWT', 'SECRET', FSecret);
    LIni.WriteString('CORS', 'ALLOWED_ORIGINS', ALLOWED_ORIGIN);
  finally
    LIni.Free;
  end;
end;

procedure TTestServer.StartProcess;
var
  LStartup: TStartupInfo;
  LSecurity: TSecurityAttributes;
  LOutput: THandle;
  LCommand: string;
begin
  LSecurity := Default(TSecurityAttributes);
  LSecurity.nLength := SizeOf(LSecurity);
  LSecurity.bInheritHandle := True;
  LOutput := CreateFile(PChar(TPath.Combine(FFolder, 'output.txt')), GENERIC_WRITE, FILE_SHARE_READ, @LSecurity,
    CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if LOutput = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    LStartup := Default(TStartupInfo);
    LStartup.cb := SizeOf(LStartup);
    LStartup.dwFlags := STARTF_USESTDHANDLES;
    LStartup.hStdOutput := LOutput;
    LStartup.hStdError := LOutput;
    LCommand := Format('"%s" "%s" "%s"', [TPath.Combine(ExtractFilePath(ParamStr(0)), HOST_EXE),
      TPath.Combine(FFolder, 'api.ini'), StopFileName]);
    UniqueString(LCommand);
    if not CreateProcess(nil, PChar(LCommand), nil, nil, True, CREATE_NO_WINDOW, nil, nil, LStartup, FProcess) then
      RaiseLastOSError;
  finally
    CloseHandle(LOutput);
  end;
end;

procedure TTestServer.WaitUntilListening;
var
  LClient: THTTPClient;
  I: Integer;
begin
  LClient := THTTPClient.Create;
  try
    for I := 1 to START_ATTEMPTS do
    begin
      if WaitForSingleObject(FProcess.hProcess, START_INTERVAL_MS) = WAIT_OBJECT_0 then
        Break;
      try
        if LClient.Get(RootUrl + '/v1/health').StatusCode = 200 then
          Exit;
      except
        on E: ENetHTTPClientException do
          ; // not listening yet
      end;
    end;
  finally
    LClient.Free;
  end;
  raise Exception.Create('The API host did not start: ' + ReadOutput);
end;

function TTestServer.ReadOutput: string;
var
  LStream: TFileStream;
  LReader: TStreamReader;
begin
  LStream := TFileStream.Create(TPath.Combine(FFolder, 'output.txt'), fmOpenRead or fmShareDenyNone);
  try
    LReader := TStreamReader.Create(LStream, TEncoding.ANSI);
    try
      Result := LReader.ReadToEnd;
    finally
      LReader.Free;
    end;
  finally
    LStream.Free;
  end;
end;

function TTestServer.Stop: string;
var
  LExitCode: DWORD;
begin
  Result := '';
  TFile.WriteAllText(StopFileName, '');
  if WaitForSingleObject(FProcess.hProcess, STOP_TIMEOUT_MS) <> WAIT_OBJECT_0 then
  begin
    TerminateProcess(FProcess.hProcess, 1); // our own process
    Result := 'The API host did not stop in time.';
  end
  else if not GetExitCodeProcess(FProcess.hProcess, LExitCode) or (LExitCode <> 0) then
    Result := 'The API host ended with an error: ' + ReadOutput
  else if ReadOutput.Contains('Unexpected Memory Leak') then
    Result := 'The API host leaked memory: ' + ReadOutput;
  CloseHandle(FProcess.hThread);
  CloseHandle(FProcess.hProcess);
  FProcess := Default(TProcessInformation);
end;

end.
