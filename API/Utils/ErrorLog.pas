unit ErrorLog;

// Details of unexpected errors, which never reach the client. One file per day.

interface

procedure ConfigureErrorLog(const ADirectory: string);
// Never raises: a log that cannot be written must not change the answer to the client.
procedure LogError(const AContext, AMessage: string);

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.SyncObjs;

var
  GLock: TCriticalSection;
  GDirectory: string;

procedure ConfigureErrorLog(const ADirectory: string);
begin
  GDirectory := ADirectory;
  ForceDirectories(ADirectory);
end;

function OneLine(const AText: string): string;
begin
  Result := AText.Replace(#13, ' ').Replace(#10, ' ');
end;

procedure LogError(const AContext, AMessage: string);
var
  LFileName, LLine: string;
begin
  LFileName := TPath.Combine(GDirectory, 'error_' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
  LLine := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' ' + OneLine(AContext) + ' ' + OneLine(AMessage) + sLineBreak;

  GLock.Enter;
  try
    try
      TFile.AppendAllText(LFileName, LLine, TEncoding.UTF8);
    except
      on E: Exception do // the debugger and DebugView are what is left
        OutputDebugString(PChar(LLine + E.Message));
    end;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  GLock.Free;

end.
