unit uFrmDebug;

// Developer window: edits the connection settings, runs the API and controls the Windows service.

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TfrmDebug = class(TForm)
    pnlSettings: TPanel;
    grpDatabase: TGroupBox;
    lblServer: TLabel;
    edtServer: TEdit;
    lblServerPort: TLabel;
    edtServerPort: TEdit;
    lblDatabase: TLabel;
    edtDatabase: TEdit;
    lblUser: TLabel;
    edtUser: TEdit;
    lblPassword: TLabel;
    edtPassword: TEdit;
    lblApiPort: TLabel;
    edtApiPort: TEdit;
    btnSaveIni: TButton;
    grpService: TGroupBox;
    btnServiceInstall: TButton;
    btnServiceUninstall: TButton;
    btnServiceStart: TButton;
    btnServiceStop: TButton;
    pnlApi: TPanel;
    btnApiStart: TButton;
    btnApiStop: TButton;
    btnSwagger: TButton;
    btnClearLog: TButton;
    memLog: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure btnSaveIniClick(Sender: TObject);
    procedure btnApiStartClick(Sender: TObject);
    procedure btnApiStopClick(Sender: TObject);
    procedure btnSwaggerClick(Sender: TObject);
    procedure btnClearLogClick(Sender: TObject);
    procedure btnServiceInstallClick(Sender: TObject);
    procedure btnServiceUninstallClick(Sender: TObject);
    procedure btnServiceStartClick(Sender: TObject);
    procedure btnServiceStopClick(Sender: TObject);
  private
    procedure LoadSettings;
    procedure UpdateButtons;
    function PortToListen(ADefaultPort: Integer): Integer;
    procedure Log(const AMessage: string);
    procedure RunServiceAction(const AAction: TProc; const ASuccessMessage: string);
  end;

var
  frmDebug: TfrmDebug;

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, Horse, uServiceUtil, AppConfig, TaskManagerRoute;

{$R *.dfm}

const
  SERVICE_DESCRIPTION = 'Task Manager API';

procedure TfrmDebug.FormCreate(Sender: TObject);
begin
  LoadSettings;
  UpdateButtons;
end;

procedure TfrmDebug.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  if THorse.IsRunning then
    THorse.StopListen;
end;

procedure TfrmDebug.LoadSettings;
var
  Settings: TDatabaseSettings;
  ApiPort: Integer;
begin
  ReadConnectionSettings(DefaultIniFileName, Settings, ApiPort);
  edtServer.Text := Settings.Server;
  edtServerPort.Text := Settings.Port.ToString;
  edtDatabase.Text := Settings.Database;
  edtUser.Text := Settings.User;
  edtPassword.Text := Settings.Password;
  edtApiPort.Text := ApiPort.ToString;
end;

procedure TfrmDebug.UpdateButtons;
var
  Installed, Stopped: Boolean;
begin
  btnApiStart.Enabled := not THorse.IsRunning;
  btnApiStop.Enabled := THorse.IsRunning;
  btnSwagger.Enabled := THorse.IsRunning;
  edtApiPort.Enabled := not THorse.IsRunning;

  Installed := IsServiceInstalled(uServiceUtil.ComputerName, API_NAME);
  Stopped := IsServiceStopped(uServiceUtil.ComputerName, API_NAME);
  btnServiceInstall.Enabled := not Installed;
  btnServiceUninstall.Enabled := Installed;
  btnServiceStart.Enabled := Installed and Stopped;
  btnServiceStop.Enabled := Installed and not Stopped;
end;

procedure TfrmDebug.Log(const AMessage: string);
begin
  memLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + AMessage);
end;

procedure TfrmDebug.btnSaveIniClick(Sender: TObject);
var
  Settings: TDatabaseSettings;
begin
  Settings.Server := edtServer.Text;
  Settings.Port := StrToIntDef(edtServerPort.Text, 0);
  Settings.Database := edtDatabase.Text;
  Settings.User := edtUser.Text;
  Settings.Password := edtPassword.Text;
  SaveConnectionSettings(DefaultIniFileName, Settings, StrToIntDef(edtApiPort.Text, DEFAULT_API_PORT));

  Log('Settings saved to ' + DefaultIniFileName);
  if IsApiRegistered then
    Log('Restart the application to apply the new settings.');
end;

// An empty or impossible port box means the configured port.
function TfrmDebug.PortToListen(ADefaultPort: Integer): Integer;
begin
  Result := StrToIntDef(edtApiPort.Text, ADefaultPort);
  if (Result <= 0) or (Result > High(Word)) then
    Result := ADefaultPort;
end;

procedure TfrmDebug.btnApiStartClick(Sender: TObject);
var
  Config: TAppConfig;
begin
  try
    Config := LoadAppConfig(DefaultIniFileName);
    RegisterApi(Config, ExtractFilePath(ParamStr(0)) + 'Log');
    // Also writes back the port in use, so the log and the Swagger button cannot disagree with it.
    edtApiPort.Text := PortToListen(Config.ApiPort).ToString;
    THorse.Listen(StrToInt(edtApiPort.Text));
    Log('API started on port ' + edtApiPort.Text);
  except
    on E: Exception do
      Log('The API did not start: ' + E.Message);
  end;
  UpdateButtons;
end;

procedure TfrmDebug.btnApiStopClick(Sender: TObject);
begin
  THorse.StopListen;
  Log('API stopped');
  UpdateButtons;
end;

procedure TfrmDebug.btnSwaggerClick(Sender: TObject);
var
  Url: string;
begin
  Url := Format('http://localhost:%s%s', [edtApiPort.Text, SWAGGER_HTML_PATH]);
  ShellExecute(Handle, 'open', PChar(Url), nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmDebug.btnClearLogClick(Sender: TObject);
begin
  memLog.Clear;
end;

procedure TfrmDebug.RunServiceAction(const AAction: TProc; const ASuccessMessage: string);
begin
  try
    AAction();
    Log(ASuccessMessage);
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
  UpdateButtons;
end;

procedure TfrmDebug.btnServiceInstallClick(Sender: TObject);
begin
  RunServiceAction(
    procedure
    begin
      if not InstallService(API_NAME, SERVICE_DESCRIPTION, Application.ExeName, SERVICE_DESCRIPTION) then
        raise Exception.Create('The service was not installed. Run the application as administrator.');
    end, 'Service installed');
end;

procedure TfrmDebug.btnServiceUninstallClick(Sender: TObject);
begin
  RunServiceAction(
    procedure
    begin
      if not DelService(API_NAME) then
        raise Exception.Create('The service was not uninstalled. Run the application as administrator.');
    end, 'Service uninstalled');
end;

procedure TfrmDebug.btnServiceStartClick(Sender: TObject);
begin
  RunServiceAction(
    procedure
    begin
      if not ServiceStart(uServiceUtil.ComputerName, API_NAME) then
        raise Exception.Create('The service did not start. See the Windows event log.');
    end, 'Service started');
end;

procedure TfrmDebug.btnServiceStopClick(Sender: TObject);
begin
  RunServiceAction(
    procedure
    begin
      if not ServiceStop(uServiceUtil.ComputerName, API_NAME) then
        raise Exception.Create('The service did not stop. See the Windows event log.');
    end, 'Service stopped');
end;

end.
