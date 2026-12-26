unit ErrorLogTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TErrorLogTests = class
  private
    FDirectory: string;
    function LogFileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LogError_WritesOneLine;
    [Test]
    procedure LogError_FileLockedByOthers_DoesNotRaise;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, ErrorLog;

procedure TErrorLogTests.Setup;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'taskmanager-' + TGUID.NewGuid.ToString);
  ConfigureErrorLog(FDirectory);
end;

procedure TErrorLogTests.TearDown;
begin
  TDirectory.Delete(FDirectory, True);
end;

function TErrorLogTests.LogFileName: string;
begin
  Result := TPath.Combine(FDirectory, 'error_' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
end;

procedure TErrorLogTests.LogError_WritesOneLine;
var
  LLines: TArray<string>;
begin
  LogError('GET /x', 'first' + sLineBreak + 'second');

  LLines := TFile.ReadAllLines(LogFileName, TEncoding.UTF8);
  Assert.AreEqual<Integer>(1, Length(LLines));
  Assert.Contains(LLines[0], 'GET /x first  second');
end;

procedure TErrorLogTests.LogError_FileLockedByOthers_DoesNotRaise;
var
  LLock: TFileStream;
begin
  LLock := TFileStream.Create(LogFileName, fmCreate or fmShareExclusive);
  try
    Assert.WillNotRaiseAny(
      procedure
      begin
        LogError('GET /x', 'message');
      end);
  finally
    LLock.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TErrorLogTests);

end.
