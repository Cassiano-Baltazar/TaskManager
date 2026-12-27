unit BackgroundTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, Models.ApiFailure, Services.Background,
  Services.DebugLog;

type
  [TestFixture]
  TBackgroundRunnerTests = class
  public
    [Test]
    procedure Run_WorksOffTheUiThreadAndCompletesOnIt;
    [Test]
    procedure Run_UnexpectedException_CompletesWithAFailure;
    [Test]
    procedure WaitUntilIdle_WaitsForWorkStillRunning;
    [Test]
    procedure WaitUntilIdle_RunsTheCompletionBeforeReturning;
    [Test]
    procedure Post_FromAnotherThread_RunsOnTheUiThread;
    [Test]
    procedure Run_UnexpectedException_IsKeptAsADiagnosticAndLogged;
  end;

implementation

procedure TBackgroundRunnerTests.Run_WorksOffTheUiThreadAndCompletesOnIt;
var
  Runner: IBackgroundRunner;
  WorkThread, CompletedThread: TThreadID;
begin
  Runner := TBackgroundRunner.Create;
  Runner.Run(
    procedure
    begin
      WorkThread := TThread.CurrentThread.ThreadID;
    end,
    procedure(Failure: TApiFailure)
    begin
      CompletedThread := TThread.CurrentThread.ThreadID;
    end);
  Runner.WaitUntilIdle;
  Assert.AreNotEqual(MainThreadID, WorkThread);
  Assert.AreEqual(MainThreadID, CompletedThread);
end;

procedure TBackgroundRunnerTests.Run_UnexpectedException_CompletesWithAFailure;
var
  Runner: IBackgroundRunner;
  Kind: TFailureKind;
begin
  Kind := fkNone;
  Runner := TBackgroundRunner.Create;
  Runner.Run(
    procedure
    begin
      raise EInvalidOpException.Create('boom');
    end,
    procedure(Failure: TApiFailure)
    begin
      Kind := Failure.Kind;
    end);
  Runner.WaitUntilIdle;
  Assert.IsTrue(Kind = fkUnexpected);
end;

procedure TBackgroundRunnerTests.WaitUntilIdle_WaitsForWorkStillRunning;
var
  Runner: IBackgroundRunner;
  Finished: Boolean;
begin
  Finished := False;
  Runner := TBackgroundRunner.Create;
  Runner.Run(
    procedure
    begin
      TThread.Sleep(100);
      Finished := True;
    end, nil);
  Runner.WaitUntilIdle;
  Assert.IsTrue(Finished);
end;

procedure TBackgroundRunnerTests.Run_UnexpectedException_IsKeptAsADiagnosticAndLogged;
var
  Failure: TApiFailure;
  Logged: string;
begin
  Logged := '';
  DebugSink :=
    procedure(Text: string)
    begin
      Logged := Logged + Text;
    end;
  try
    Failure := CaptureFailure(
      procedure
      begin
        raise EInvalidOpException.Create('boom');
      end);
  finally
    DebugSink := nil;
  end;
  Assert.AreEqual('EInvalidOpException: boom', Failure.Diagnostic);
  Assert.AreEqual('EInvalidOpException: boom', Logged);
  Assert.AreEqual('', Failure.Message);
end;

procedure TBackgroundRunnerTests.WaitUntilIdle_RunsTheCompletionBeforeReturning;
var
  Runner: IBackgroundRunner;
  Completed: Boolean;
begin
  Completed := False;
  Runner := TBackgroundRunner.Create;
  Runner.Run(
    procedure
    begin
      TThread.Sleep(100);
    end,
    procedure(Failure: TApiFailure)
    begin
      Completed := True;
    end);
  Runner.WaitUntilIdle;
  Assert.IsTrue(Completed);
end;

procedure TBackgroundRunnerTests.Post_FromAnotherThread_RunsOnTheUiThread;
var
  Runner: IBackgroundRunner;
  PostedThread: TThreadID;
begin
  PostedThread := 0;
  Runner := TBackgroundRunner.Create;
  Runner.Run(
    procedure
    begin
      Runner.Post(
        procedure
        begin
          PostedThread := TThread.CurrentThread.ThreadID;
        end);
    end, nil);
  Runner.WaitUntilIdle;
  CheckSynchronize(100);
  Assert.AreEqual(MainThreadID, PostedThread);
  Runner := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TBackgroundRunnerTests);

end.
