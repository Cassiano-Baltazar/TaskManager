unit Database;

// Horse serves every request on its own thread: each query brings its own pooled connection.

interface

uses
  FireDAC.Comp.Client, AppConfig;

// Only registers the settings; nothing connects until a query runs.
procedure ConfigureDatabase(const ASettings: TDatabaseSettings);
// The query owns its connection: freeing the query returns it to the pool.
function NewDatabaseQuery: TFDQuery;

implementation

uses
  System.SysUtils, System.Classes, FireDAC.Stan.Def, FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Stan.Param,
  FireDAC.Phys.MSSQL, FireDAC.Phys.MSSQLDef, FireDAC.DApt, Data.DB, ServerLimits;

const
  CONNECTION_NAME = 'TaskManager';
  // The legacy "SQL Server" ODBC driver opens connections slowly over a named pipe on a cold server, and a
  // burst on a cold pool opens many at once.
  LOGIN_TIMEOUT_SECONDS = 15;

procedure AddCredentials(AParams: TStrings; const ASettings: TDatabaseSettings);
begin
  if ASettings.User = '' then
    AParams.Values['OSAuthent'] := 'Yes'
  else
  begin
    AParams.Values['User_Name'] := ASettings.User;
    AParams.Values['Password'] := ASettings.Password;
  end;
end;

function ServerAddress(const ASettings: TDatabaseSettings): string;
begin
  Result := ASettings.Server;
  if ASettings.Port > 0 then
    Result := Result + ',' + ASettings.Port.ToString;
end;

procedure ConfigureDatabase(const ASettings: TDatabaseSettings);
var
  LParams: TStringList;
begin
  LParams := TStringList.Create;
  try
    LParams.Values['Server'] := ServerAddress(ASettings);
    LParams.Values['Database'] := ASettings.Database;
    LParams.Values['LoginTimeout'] := LOGIN_TIMEOUT_SECONDS.ToString;
    LParams.Values['Pooled'] := 'True';
    LParams.Values['POOL_MaximumItems'] := MAX_CONNECTIONS.ToString;
    AddCredentials(LParams, ASettings);
    FDManager.SilentMode := True;
    FDManager.AddConnectionDef(CONNECTION_NAME, 'MSSQL', LParams);
  finally
    LParams.Free;
  end;
end;

function NewDatabaseQuery: TFDQuery;
var
  LConnection: TFDConnection;
begin
  Result := TFDQuery.Create(nil);
  try
    LConnection := TFDConnection.Create(Result);
    LConnection.ConnectionDefName := CONNECTION_NAME;
    LConnection.LoginPrompt := False;
    Result.Connection := LConnection;
  except
    Result.Free;
    raise;
  end;
end;

end.
