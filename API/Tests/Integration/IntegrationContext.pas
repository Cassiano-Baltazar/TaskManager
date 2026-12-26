unit IntegrationContext;

// The server and the user that every integration test of a run shares.

interface

uses
  System.JSON, ApiClient, TestServer, AppConfig;

var
  Server: TTestServer;
  UserName: string;

procedure OpenContext(const ADatabase: TDatabaseSettings);
// Removes what OpenContext created; returns what went wrong in the server, empty when nothing did.
function CloseContext: string;
// An address below /TaskManagerAPI/v1.
function Url(const APath: string): string;
function LoginBody(const AUserName, APassword: string): string;
// The answer of a successful login of the test user. The caller frees it.
function SignIn: TJSONObject;
function AccessToken: string;

implementation

uses
  System.SysUtils, TestEnvironment;

var
  GToken: string;

procedure OpenContext(const ADatabase: TDatabaseSettings);
begin
  ConnectTestDatabase(ADatabase);
  UserName := NewMarker;
  InsertTestUser(UserName);
  Server := TTestServer.Create(ADatabase);
end;

function CloseContext: string;
begin
  Result := '';
  try
    if Server <> nil then
      Result := Server.Stop;
  finally
    FreeAndNil(Server);
    if UserName <> '' then
      DeleteTestUser(UserName);
  end;
end;

function Url(const APath: string): string;
begin
  Result := Server.RootUrl + '/v1' + APath;
end;

function LoginBody(const AUserName, APassword: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('userName', AUserName);
    LBody.AddPair('password', APassword);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

function SignIn: TJSONObject;
var
  LResponse: TApiResponse;
begin
  LResponse := Send('POST', Url('/auth/login'), LoginBody(UserName, TEST_PASSWORD));
  if LResponse.Status <> 200 then
    raise Exception.CreateFmt('Login failed: %d %s', [LResponse.Status, LResponse.Body]);
  Result := LResponse.Json;
end;

function AccessToken: string;
var
  LLogin: TJSONObject;
begin
  if GToken = '' then
  begin
    LLogin := SignIn;
    try
      GToken := LLogin.GetValue<string>('token');
    finally
      LLogin.Free;
    end;
  end;
  Result := GToken;
end;

end.
