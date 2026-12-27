/// <summary> What a developer needs to find a defect. Never a token, a password or a body. </summary>
unit Services.DebugLog;

interface

uses
  System.SysUtils, Models.ApiFailure;

var
  /// <summary> Set by the program to write the log, and by the tests to read it. </summary>
  DebugSink: TProc<string>;

procedure LogDiagnostic(const Text: string);
/// <summary> Logs the exception and gives the failure that carries it. </summary>
function UnexpectedFailure(const Error: Exception): TApiFailure;
/// <summary> The same for a network exception. Those of the RTL carry error codes, system texts
/// and the server address, never a header or a body, so no token. </summary>
function NetworkFailure(const Error: Exception): TApiFailure;

implementation

procedure LogDiagnostic(const Text: string);
begin
  if Assigned(DebugSink) then
    DebugSink(Text);
end;

function Diagnosed(const Failure: TApiFailure; const Error: Exception): TApiFailure;
begin
  Result := Failure;
  Result.Diagnostic := Error.ClassName + ': ' + Error.Message;
  LogDiagnostic(Result.Diagnostic);
end;

function UnexpectedFailure(const Error: Exception): TApiFailure;
begin
  Result := Diagnosed(TApiFailure.Unexpected, Error);
end;

function NetworkFailure(const Error: Exception): TApiFailure;
begin
  Result := Diagnosed(TApiFailure.Network, Error);
end;

end.
