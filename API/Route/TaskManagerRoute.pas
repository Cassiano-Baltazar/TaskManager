unit TaskManagerRoute;

interface

uses
  AppConfig;

const
  API_NAME = 'TaskManagerAPI';
  SWAGGER_HTML_PATH = '/' + API_NAME + '/swagger/index.html';

// Horse keeps routes for the life of the process: they are registered once, with the settings of that moment.
procedure RegisterApi(const AConfig: TAppConfig; const ALogDirectory: string);
function IsApiRegistered: Boolean;

implementation

uses
  Horse, Horse.GBSwagger, GBSwagger.Model.Types, Horse.Compression, Middlewares, ServiceFactory, ErrorLog,
  ServerLimits, HealthControl, AuthControl, TaskControl, TimeZoneControl;

const
  BASE_PATH = '/' + API_NAME + '/v1';
  SWAGGER_JSON_PATH = '/' + API_NAME + '/swagger/index.json';

var
  GRegistered: Boolean;

procedure ConfigureSwagger(const AJwtSecret: string);
begin
  Swagger
    .Info
      .Title('Task Manager API')
      .Description('Task Manager API')
      .Version('1.0')
    .&End
    .AddProtocol(TGBSwaggerProtocol.gbHttp)
    .BasePath(BASE_PATH);

  // These callbacks run, in this order, before every endpoint that is not public.
  Swagger.AddBearerSecurity
    .Name('Authorization')
    .AddCallback(RequireBearerHeader)
    .AddCallback(JwtMiddleware(AJwtSecret));
end;

procedure ApplyServerLimits;
begin
  // Horse hands this limit on to WebBroker, whose own default is 32.
  THorse.MaxConnections := MAX_CONNECTIONS;
  // The default queue of 15 can refuse connections in a burst that the limit above allows.
  THorse.ListenQueue := MAX_CONNECTIONS;
  THorse.ReadTimeout := READ_TIMEOUT_MS;
end;

procedure RegisterMiddlewares(const AAllowedOrigins: TArray<string>; const ALogDirectory: string);
begin
  // The order matters: CORS covers error answers, the logger must not copy a forged line or a body that is
  // too large, and the error handler covers only what follows it.
  THorse
    .Use(CorsMiddleware(AAllowedOrigins))
    .Use(RequireValidUrl)
    .Use(BodyLimit(MAX_BODY_BYTES));
  RegisterRequestLogger(ALogDirectory);
  THorse
    .Use(ErrorHandler)
    .Use(HorseSwagger(SWAGGER_HTML_PATH, SWAGGER_JSON_PATH))
    .Use(PreferGzip)
    .Use(Compression())
    .Use(JsonBodyParser);
end;

procedure RegisterApi(const AConfig: TAppConfig; const ALogDirectory: string);
begin
  if GRegistered then
    Exit;

  ApplyServerLimits;
  ConfigureErrorLog(ALogDirectory);
  ConfigureServices(AConfig);
  ConfigureSwagger(AConfig.JwtSecret);
  RegisterMiddlewares(AConfig.AllowedOrigins, ALogDirectory);

  THorseGBSwaggerRegister.RegisterPath(THealthControl);
  THorseGBSwaggerRegister.RegisterPath(TAuthControl);
  THorseGBSwaggerRegister.RegisterPath(TTaskControl);
  THorseGBSwaggerRegister.RegisterPath(TTimeZoneControl);
  GRegistered := True;
end;

function IsApiRegistered: Boolean;
begin
  Result := GRegistered;
end;

end.
