unit TestEnvironment;

// The database the integration tests run against, and the rows they own there.

interface

uses
  AppConfig;

const
  DB_SERVER_VARIABLE = 'TASKMANAGER_TEST_DB_SERVER';
  TEST_PASSWORD = 'Integration-' + 'Test-1';

// False when the variable is not set: there is nothing to run the tests against.
function TryReadTestDatabase(out ASettings: TDatabaseSettings): Boolean;
// A short text that no other row contains.
function NewMarker: string;

procedure ConnectTestDatabase(const ASettings: TDatabaseSettings);
procedure InsertTestUser(const AUserName: string);
// Its sessions go with it.
procedure DeleteTestUser(const AUserName: string);
procedure DeleteTasksContaining(const AMarker: string);

implementation

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, Database, PasswordHasher;

function TryReadTestDatabase(out ASettings: TDatabaseSettings): Boolean;
begin
  ASettings.Server := GetEnvironmentVariable(DB_SERVER_VARIABLE);
  ASettings.Port := 0;
  ASettings.Database := GetEnvironmentVariable('TASKMANAGER_TEST_DB_DATABASE');
  if ASettings.Database = '' then
    ASettings.Database := 'TaskManager';
  ASettings.User := GetEnvironmentVariable('TASKMANAGER_TEST_DB_USER');
  ASettings.Password := GetEnvironmentVariable('TASKMANAGER_TEST_DB_PASS');
  Result := ASettings.Server <> '';
end;

function NewMarker: string;
begin
  Result := 'it-' + Copy(TGUID.NewGuid.ToString, 2, 8);
end;

procedure ConnectTestDatabase(const ASettings: TDatabaseSettings);
begin
  ConfigureDatabase(ASettings);
end;

procedure ExecuteWithText(const ASql, AValue: string);
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := ASql;
    LQuery.Params[0].DataType := ftWideString;
    LQuery.Params[0].AsWideString := AValue;
    LQuery.ExecSQL;
  finally
    LQuery.Free;
  end;
end;

procedure InsertTestUser(const AUserName: string);
var
  LQuery: TFDQuery;
  LHasher: IPasswordHasher;
begin
  LHasher := TPbkdf2PasswordHasher.Create;
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'INSERT INTO dbo.USERS(USER_NAME, USER_PASS) VALUES(:NAME, :PASS)';
    LQuery.ParamByName('NAME').AsString := AUserName;
    LQuery.ParamByName('PASS').AsString := LHasher.Hash(TEST_PASSWORD);
    LQuery.ExecSQL;
  finally
    LQuery.Free;
  end;
end;

procedure DeleteTestUser(const AUserName: string);
begin
  ExecuteWithText('DELETE FROM dbo.USERS WHERE USER_NAME = :NAME', AUserName);
end;

procedure DeleteTasksContaining(const AMarker: string);
begin
  ExecuteWithText('DELETE FROM dbo.TASK WHERE CHARINDEX(:MARKER, DESCRIPTION) > 0', AMarker);
end;

end.
