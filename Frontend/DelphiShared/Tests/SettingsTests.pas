unit SettingsTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.IOUtils, Models.ServerAddress, Services.Settings, Models.ViewMode;

type
  [TestFixture]
  TSettingsTests = class
  private
    FFolder: string;
    function FileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ServerAddress_WithoutFile_IsTheDefault;
    [Test]
    procedure SetServerAddress_IsReadByAnotherInstance;
    [Test]
    procedure SetServerAddress_WritesOnlyTheAddress;
    [Test]
    [TestCase('lan', 'http://192.168.0.10:9000,http://192.168.0.10:9000')]
    [TestCase('spaces and slash', '  http://localhost:9000/  ,http://localhost:9000')]
    [TestCase('https without port', 'HTTPS://tasks.example.com,HTTPS://tasks.example.com')]
    [TestCase('ipv6', 'http://[::1]:9000,http://[::1]:9000')]
    procedure TryNormalize_ValidAddress_IsTrimmed(const Text, Expected: string);
    [Test]
    [TestCase('empty', '')]
    [TestCase('no scheme', '192.168.0.10:9000')]
    [TestCase('other scheme', 'ftp://host')]
    [TestCase('no host', 'http://')]
    [TestCase('port zero', 'http://host:0')]
    [TestCase('port too big', 'http://host:70000')]
    [TestCase('credentials', 'http://user:secret@host')]
    [TestCase('path', 'http://host/path')]
    [TestCase('query', 'http://host?x=1')]
    [TestCase('space inside', 'http://ho st')]
    procedure TryNormalize_InvalidAddress_IsRefused(const Text: string);
    [Test]
    procedure TryNormalize_HttpsRequired_RefusesHttp;
    [Test]
    procedure SetServerAddress_IsReadBackAtOnce;
    [Test]
    procedure SetServerAddress_Unchanged_WritesNothing;
    [Test]
    procedure SetServerAddress_FileCannotBeWritten_KeepsItWithoutFailing;
    [Test]
    procedure ViewMode_WithoutFile_IsTheList;
    [Test]
    [TestCase('board', 'board,1')]
    [TestCase('any case', 'BOARD,1')]
    [TestCase('list', 'list,0')]
    [TestCase('unknown', 'kanban,0')]
    [TestCase('empty', ',0')]
    procedure ViewMode_OfTheFile_IsRead(const Text: string; Expected: Integer);
    [Test]
    procedure SetViewMode_IsReadByAnotherInstance_AndKeepsTheAddress;
    [Test]
    procedure SetViewMode_FileCannotBeWritten_KeepsItWithoutFailing;
  end;

implementation

procedure TSettingsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'TaskManagerFMXTests-' + TGUID.NewGuid.ToString);
end;

procedure TSettingsTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
end;

function TSettingsTests.FileName: string;
begin
  Result := TPath.Combine(FFolder, 'settings.ini');
end;

procedure TSettingsTests.ServerAddress_WithoutFile_IsTheDefault;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Assert.AreEqual(DefaultServerAddress, Settings.ServerAddress);
end;

procedure TSettingsTests.SetServerAddress_IsReadByAnotherInstance;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress('http://192.168.0.10:9000');
  Settings := TIniSettings.Create(FileName);
  Assert.AreEqual('http://192.168.0.10:9000', Settings.ServerAddress);
end;

procedure TSettingsTests.SetServerAddress_WritesOnlyTheAddress;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress('http://host:9000');
  Assert.AreEqual('[Server]' + sLineBreak + 'Address=http://host:9000',
    TFile.ReadAllText(FileName).Trim);
end;

procedure TSettingsTests.TryNormalize_ValidAddress_IsTrimmed(const Text, Expected: string);
var
  Address: string;
begin
  Assert.IsTrue(TryNormalizeServerAddress(Text, False, Address));
  Assert.AreEqual(Expected, Address);
end;

procedure TSettingsTests.TryNormalize_InvalidAddress_IsRefused(const Text: string);
var
  Address: string;
begin
  Assert.IsFalse(TryNormalizeServerAddress(Text, False, Address));
end;

procedure TSettingsTests.TryNormalize_HttpsRequired_RefusesHttp;
var
  Address: string;
begin
  Assert.IsFalse(TryNormalizeServerAddress('http://host:9000', True, Address));
  Assert.IsTrue(TryNormalizeServerAddress('https://host', True, Address));
end;

procedure TSettingsTests.SetServerAddress_IsReadBackAtOnce;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress('http://host:9000');
  Assert.AreEqual('http://host:9000', Settings.ServerAddress);
end;

procedure TSettingsTests.SetServerAddress_Unchanged_WritesNothing;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress(DefaultServerAddress);
  Assert.IsFalse(TFile.Exists(FileName));
end;

procedure TSettingsTests.SetServerAddress_FileCannotBeWritten_KeepsItWithoutFailing;
var
  Settings: ISettings;
begin
  // A folder where the file should be.
  TDirectory.CreateDirectory(FileName);
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress('http://host:9000');
  Assert.AreEqual('http://host:9000', Settings.ServerAddress);
end;

procedure TSettingsTests.ViewMode_WithoutFile_IsTheList;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Assert.AreEqual(Ord(vmList), Ord(Settings.ViewMode));
  Assert.IsFalse(TFile.Exists(FileName));
end;

procedure TSettingsTests.ViewMode_OfTheFile_IsRead(const Text: string; Expected: Integer);
var
  Settings: ISettings;
begin
  ForceDirectories(ExtractFilePath(FileName));
  TFile.WriteAllText(FileName, '[View]' + sLineBreak + 'Mode=' + Text + sLineBreak,
    TEncoding.UTF8);
  Settings := TIniSettings.Create(FileName);
  Assert.AreEqual(Expected, Integer(Ord(Settings.ViewMode)));
end;

procedure TSettingsTests.SetViewMode_IsReadByAnotherInstance_AndKeepsTheAddress;
var
  Settings: ISettings;
begin
  Settings := TIniSettings.Create(FileName);
  Settings.SetServerAddress('http://host:9000');
  Settings.SetViewMode(vmBoard);
  Settings := TIniSettings.Create(FileName);
  Assert.AreEqual(Ord(vmBoard), Ord(Settings.ViewMode));
  Assert.AreEqual('http://host:9000', Settings.ServerAddress);
end;

procedure TSettingsTests.SetViewMode_FileCannotBeWritten_KeepsItWithoutFailing;
var
  Settings: ISettings;
begin
  TDirectory.CreateDirectory(FileName);
  Settings := TIniSettings.Create(FileName);
  Settings.SetViewMode(vmBoard);
  Assert.AreEqual(Ord(vmBoard), Ord(Settings.ViewMode));
end;

initialization
  TDUnitX.RegisterTestFixture(TSettingsTests);

end.
