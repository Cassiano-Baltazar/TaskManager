unit Main;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.SvcMgr, Vcl.Dialogs;

type
  TMainTaskManager = class(TService)
    procedure ServiceStart(Sender: TService; var Started: Boolean);
    procedure ServiceStop(Sender: TService; var Stopped: Boolean);
  public
    function GetServiceController: TServiceController; override;
  end;

var
  MainTaskManager: TMainTaskManager;

implementation

uses
  Horse, AppConfig, TaskManagerRoute;

{$R *.dfm}

procedure ServiceController(CtrlCode: DWord); stdcall;
begin
  MainTaskManager.Controller(CtrlCode);
end;

function TMainTaskManager.GetServiceController: TServiceController;
begin
  Result := ServiceController;
end;

procedure TMainTaskManager.ServiceStart(Sender: TService; var Started: Boolean);
var
  Config: TAppConfig;
begin
  try
    Config := LoadAppConfig(DefaultIniFileName);
    RegisterApi(Config, ExtractFilePath(ParamStr(0)) + 'Log');
    THorse.Listen(Config.ApiPort);
    Started := True;
  except
    on E: Exception do
    begin
      LogMessage(E.Message); // Windows event log
      Started := False;
    end;
  end;
end;

procedure TMainTaskManager.ServiceStop(Sender: TService; var Stopped: Boolean);
begin
  THorse.StopListen;
  Stopped := True;
end;

end.
