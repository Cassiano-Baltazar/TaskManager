unit AppConfig;

// Keys of the ini next to the executable (contract section 2.6).

interface

uses
  System.SysUtils, System.IniFiles;

const
  DEFAULT_API_PORT = 9000;

type
  EConfigError = class(Exception);

  TDatabaseSettings = record
    Server: string;
    Port: Integer; // 0 = not set
    Database: string;
    User: string; // empty = Windows authentication
    Password: string;
  end;

  TAppConfig = record
    ApiPort: Integer;
    Database: TDatabaseSettings;
    JwtSecret: string;
    TokenMinutes: Integer;
    SessionMinutes: Integer;
    AllowedOrigins: TArray<string>;
  end;

// Validates everything; raises EConfigError naming the invalid key.
function ReadAppConfig(AIni: TCustomIniFile): TAppConfig;
function LoadAppConfig(const AFileName: string): TAppConfig;
function DefaultIniFileName: string;

// Unvalidated access for the debug form, which edits an incomplete file.
procedure ReadConnectionSettings(const AFileName: string; out ADatabase: TDatabaseSettings; out AApiPort: Integer);
procedure SaveConnectionSettings(const AFileName: string; const ADatabase: TDatabaseSettings; AApiPort: Integer);

implementation

const
  API_SECTION = 'API';
  DATABASE_SECTION = 'DATABASE';
  JWT_SECTION = 'JWT';
  SESSION_SECTION = 'SESSION';
  CORS_SECTION = 'CORS';
  MIN_SECRET_BYTES = 32;
  MAX_PORT = 65535;
  DEFAULT_TOKEN_MINUTES = 60;
  DEFAULT_SESSION_MINUTES = 480;
  DEFAULT_ALLOWED_ORIGIN = 'http://localhost:4200';

function ReadInteger(AIni: TCustomIniFile; const ASection, AKey: string; ADefault, AMinimum, AMaximum: Integer): Integer;
var
  LText: string;
begin
  LText := Trim(AIni.ReadString(ASection, AKey, ''));
  if LText = '' then
    Exit(ADefault);

  if not TryStrToInt(LText, Result) or (Result < AMinimum) or (Result > AMaximum) then
    raise EConfigError.CreateFmt('[%s] %s must be a whole number from %d to %d.', [ASection, AKey, AMinimum, AMaximum]);
end;

function ReadRequired(AIni: TCustomIniFile; const ASection, AKey: string): string;
begin
  Result := Trim(AIni.ReadString(ASection, AKey, ''));
  if Result = '' then
    raise EConfigError.CreateFmt('[%s] %s is required.', [ASection, AKey]);
end;

function ReadSecret(AIni: TCustomIniFile): string;
begin
  Result := AIni.ReadString(JWT_SECTION, 'SECRET', '');
  if TEncoding.UTF8.GetByteCount(Result) < MIN_SECRET_BYTES then
    raise EConfigError.CreateFmt('[%s] SECRET is missing or shorter than %d bytes.', [JWT_SECTION, MIN_SECRET_BYTES]);
end;

function ReadOrigins(AIni: TCustomIniFile): TArray<string>;
var
  LOrigin: string;
begin
  Result := nil;
  for LOrigin in AIni.ReadString(CORS_SECTION, 'ALLOWED_ORIGINS', DEFAULT_ALLOWED_ORIGIN).Split([',']) do
    if Trim(LOrigin) <> '' then
      Result := Result + [Trim(LOrigin)];
end;

function ReadDatabase(AIni: TCustomIniFile): TDatabaseSettings;
begin
  Result.Server := ReadRequired(AIni, DATABASE_SECTION, 'SERVER');
  Result.Port := ReadInteger(AIni, DATABASE_SECTION, 'PORT', 0, 0, MAX_PORT);
  Result.Database := ReadRequired(AIni, DATABASE_SECTION, 'DATABASE');
  Result.User := Trim(AIni.ReadString(DATABASE_SECTION, 'USER', ''));
  Result.Password := AIni.ReadString(DATABASE_SECTION, 'PASS', '');
end;

function ReadAppConfig(AIni: TCustomIniFile): TAppConfig;
begin
  Result.ApiPort := ReadInteger(AIni, API_SECTION, 'PORT', DEFAULT_API_PORT, 1, MAX_PORT);
  Result.Database := ReadDatabase(AIni);
  Result.JwtSecret := ReadSecret(AIni);
  Result.TokenMinutes := ReadInteger(AIni, JWT_SECTION, 'EXPIRATION_MINUTES', DEFAULT_TOKEN_MINUTES, 1, MaxInt);
  Result.SessionMinutes := ReadInteger(AIni, SESSION_SECTION, 'DURATION_MINUTES', DEFAULT_SESSION_MINUTES, 1, MaxInt);
  Result.AllowedOrigins := ReadOrigins(AIni);
end;

function LoadAppConfig(const AFileName: string): TAppConfig;
var
  LIni: TIniFile;
begin
  if not FileExists(AFileName) then
    raise EConfigError.CreateFmt('Configuration file not found: %s (see TaskManagerAPI.example.ini).', [AFileName]);

  LIni := TIniFile.Create(AFileName);
  try
    Result := ReadAppConfig(LIni);
  finally
    LIni.Free;
  end;
end;

function DefaultIniFileName: string;
begin
  Result := ChangeFileExt(ParamStr(0), '.ini');
end;

procedure ReadConnectionSettings(const AFileName: string; out ADatabase: TDatabaseSettings; out AApiPort: Integer);
var
  LIni: TIniFile;
begin
  LIni := TIniFile.Create(AFileName);
  try
    ADatabase.Server := LIni.ReadString(DATABASE_SECTION, 'SERVER', '');
    ADatabase.Port := StrToIntDef(LIni.ReadString(DATABASE_SECTION, 'PORT', ''), 0);
    ADatabase.Database := LIni.ReadString(DATABASE_SECTION, 'DATABASE', '');
    ADatabase.User := LIni.ReadString(DATABASE_SECTION, 'USER', '');
    ADatabase.Password := LIni.ReadString(DATABASE_SECTION, 'PASS', '');
    AApiPort := StrToIntDef(LIni.ReadString(API_SECTION, 'PORT', ''), DEFAULT_API_PORT);
  finally
    LIni.Free;
  end;
end;

procedure SaveConnectionSettings(const AFileName: string; const ADatabase: TDatabaseSettings; AApiPort: Integer);
var
  LIni: TIniFile;
begin
  LIni := TIniFile.Create(AFileName);
  try
    LIni.WriteString(DATABASE_SECTION, 'SERVER', ADatabase.Server);
    LIni.WriteInteger(DATABASE_SECTION, 'PORT', ADatabase.Port);
    LIni.WriteString(DATABASE_SECTION, 'DATABASE', ADatabase.Database);
    LIni.WriteString(DATABASE_SECTION, 'USER', ADatabase.User);
    LIni.WriteString(DATABASE_SECTION, 'PASS', ADatabase.Password);
    LIni.WriteInteger(API_SECTION, 'PORT', AApiPort);
  finally
    LIni.Free;
  end;
end;

end.
