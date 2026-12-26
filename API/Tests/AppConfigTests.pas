unit AppConfigTests;

interface

uses
  System.IniFiles, DUnitX.TestFramework, AppConfig;

type
  [TestFixture]
  TAppConfigTests = class
  private
    FIni: TMemIniFile;
    procedure ExpectRefusal(const AMessagePart: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Read_MinimalIni_UsesTheDefaults;
    [Test]
    procedure Read_AllKeys_UsesThem;
    [Test]
    procedure Read_EmptyNumbers_UseTheDefaults;
    [Test]
    procedure Read_MissingSecret_Refuses;
    [Test]
    procedure Read_ShortSecret_Refuses;
    [Test]
    [TestCase('Zero', '0')]
    [TestCase('Negative', '-5')]
    [TestCase('Text', 'abc')]
    procedure Read_InvalidDuration_Refuses(const AValue: string);
    [Test]
    procedure Read_InvalidSessionDuration_Refuses;
    [Test]
    procedure Read_InvalidApiPort_Refuses;
    [Test]
    procedure Read_MissingServer_Refuses;
    [Test]
    procedure Read_EmptyOrigins_AllowsNone;
    [Test]
    procedure Load_MissingFile_Refuses;
  end;

implementation

uses
  System.SysUtils;

const
  SECRET = '0123456789012345678901234567890-';

procedure TAppConfigTests.Setup;
begin
  FIni := TMemIniFile.Create('');
  FIni.WriteString('DATABASE', 'SERVER', 'localhost');
  FIni.WriteString('DATABASE', 'DATABASE', 'TaskManager');
  FIni.WriteString('JWT', 'SECRET', SECRET);
end;

procedure TAppConfigTests.TearDown;
begin
  FIni.Free;
end;

procedure TAppConfigTests.ExpectRefusal(const AMessagePart: string);
begin
  try
    ReadAppConfig(FIni);
    Assert.Fail('Expected the configuration to be refused');
  except
    on E: EConfigError do
      Assert.Contains(E.Message, AMessagePart);
  end;
end;

procedure TAppConfigTests.Read_MinimalIni_UsesTheDefaults;
var
  LConfig: TAppConfig;
begin
  LConfig := ReadAppConfig(FIni);

  Assert.AreEqual<Integer>(9000, LConfig.ApiPort);
  Assert.AreEqual<Integer>(60, LConfig.TokenMinutes);
  Assert.AreEqual<Integer>(480, LConfig.SessionMinutes);
  Assert.AreEqual<Integer>(1, Length(LConfig.AllowedOrigins));
  Assert.AreEqual('http://localhost:4200', LConfig.AllowedOrigins[0]);
  Assert.IsEmpty(LConfig.Database.User);
  Assert.AreEqual<Integer>(0, LConfig.Database.Port);
end;

procedure TAppConfigTests.Read_AllKeys_UsesThem;
var
  LConfig: TAppConfig;
begin
  FIni.WriteString('API', 'PORT', '9100');
  FIni.WriteString('DATABASE', 'PORT', '1433');
  FIni.WriteString('DATABASE', 'USER', 'app');
  FIni.WriteString('JWT', 'EXPIRATION_MINUTES', '15');
  FIni.WriteString('SESSION', 'DURATION_MINUTES', '120');
  FIni.WriteString('CORS', 'ALLOWED_ORIGINS', ' http://a.test , http://b.test,');

  LConfig := ReadAppConfig(FIni);

  Assert.AreEqual<Integer>(9100, LConfig.ApiPort);
  Assert.AreEqual<Integer>(1433, LConfig.Database.Port);
  Assert.AreEqual('app', LConfig.Database.User);
  Assert.AreEqual<Integer>(15, LConfig.TokenMinutes);
  Assert.AreEqual<Integer>(120, LConfig.SessionMinutes);
  Assert.AreEqual('http://a.test|http://b.test', string.Join('|', LConfig.AllowedOrigins));
end;

procedure TAppConfigTests.Read_EmptyNumbers_UseTheDefaults;
var
  LConfig: TAppConfig;
begin
  FIni.WriteString('API', 'PORT', '');
  FIni.WriteString('DATABASE', 'PORT', '');
  FIni.WriteString('JWT', 'EXPIRATION_MINUTES', ' ');
  FIni.WriteString('SESSION', 'DURATION_MINUTES', '');

  LConfig := ReadAppConfig(FIni);

  Assert.AreEqual<Integer>(9000, LConfig.ApiPort);
  Assert.AreEqual<Integer>(0, LConfig.Database.Port);
  Assert.AreEqual<Integer>(60, LConfig.TokenMinutes);
  Assert.AreEqual<Integer>(480, LConfig.SessionMinutes);
end;

procedure TAppConfigTests.Read_MissingSecret_Refuses;
begin
  FIni.DeleteKey('JWT', 'SECRET');
  ExpectRefusal('[JWT] SECRET');
end;

procedure TAppConfigTests.Read_ShortSecret_Refuses;
begin
  FIni.WriteString('JWT', 'SECRET', Copy(SECRET, 1, 31));
  ExpectRefusal('[JWT] SECRET');
end;

procedure TAppConfigTests.Read_InvalidDuration_Refuses(const AValue: string);
begin
  FIni.WriteString('JWT', 'EXPIRATION_MINUTES', AValue);
  ExpectRefusal('[JWT] EXPIRATION_MINUTES');
end;

procedure TAppConfigTests.Read_InvalidSessionDuration_Refuses;
begin
  FIni.WriteString('SESSION', 'DURATION_MINUTES', '1.5');
  ExpectRefusal('[SESSION] DURATION_MINUTES');
end;

procedure TAppConfigTests.Read_InvalidApiPort_Refuses;
begin
  FIni.WriteString('API', 'PORT', '70000');
  ExpectRefusal('[API] PORT');
end;

procedure TAppConfigTests.Read_MissingServer_Refuses;
begin
  FIni.DeleteKey('DATABASE', 'SERVER');
  ExpectRefusal('[DATABASE] SERVER');
end;

procedure TAppConfigTests.Read_EmptyOrigins_AllowsNone;
begin
  FIni.WriteString('CORS', 'ALLOWED_ORIGINS', '');
  Assert.AreEqual<Integer>(0, Length(ReadAppConfig(FIni).AllowedOrigins));
end;

procedure TAppConfigTests.Load_MissingFile_Refuses;
begin
  Assert.WillRaise(
    procedure
    begin
      LoadAppConfig('Z:\does-not-exist\TaskManagerAPI.ini');
    end, EConfigError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAppConfigTests);

end.
