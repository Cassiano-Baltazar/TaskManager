unit ListOnlySettingsTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TListOnlySettingsTests = class
  private
    FFileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RememberedBoard_AnswersList;
    [Test]
    procedure Writing_KeepsTheRememberedBoard;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, Models.ViewMode, Services.Settings, App.ListOnlySettings;

procedure TListOnlySettingsTests.Setup;
begin
  FFileName := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName + '.ini');
  TFile.WriteAllText(FFileName, '[View]'#13#10'Mode=board'#13#10);
end;

procedure TListOnlySettingsTests.TearDown;
begin
  TFile.Delete(FFileName);
end;

procedure TListOnlySettingsTests.RememberedBoard_AnswersList;
var
  Settings: ISettings;
begin
  Settings := TListOnlySettings.Create(FFileName);
  Assert.IsTrue(Settings.ViewMode = vmList);
end;

procedure TListOnlySettingsTests.Writing_KeepsTheRememberedBoard;
var
  Settings: ISettings;
begin
  Settings := TListOnlySettings.Create(FFileName);
  Settings.SetViewMode(vmList);
  Settings.SetServerAddress('http://192.168.0.10:9000');
  Assert.IsTrue(TFile.ReadAllText(FFileName).Contains('Mode=board'));
  Assert.IsTrue(TFile.ReadAllText(FFileName).Contains('192.168.0.10'));
end;

initialization
  TDUnitX.RegisterTestFixture(TListOnlySettingsTests);

end.
