unit LimitsTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, Models.ApiFailure, Services.Http.Limits;

type
  [TestFixture]
  THttpLimitsTests = class
  private
    procedure AssertRefused(Stream: TStream; const Bytes: TBytes);
  public
    [Test]
    procedure Stream_GivesACopyOfItsBytes;
    [Test]
    procedure Stream_PastTheSize_Refuses;
    [Test]
    procedure Stream_PastTheDeadline_Refuses;
    [Test]
    procedure Deadline_Passed_CancelsAgainUntilTheCallEnds;
    [Test]
    procedure Deadline_CallEndedInTime_DoesNotCancel;
  end;

implementation

uses
  System.Diagnostics, System.SyncObjs;

procedure THttpLimitsTests.AssertRefused(Stream: TStream; const Bytes: TBytes);
begin
  try
    Stream.WriteBuffer(Bytes[0], Length(Bytes));
    Assert.Fail('not refused');
  except
    on E: EApiFailure do
      Assert.Pass;
  end;
end;

procedure THttpLimitsTests.Stream_GivesACopyOfItsBytes;
var
  Stream: TLimitedStream;
  Bytes: TBytes;
begin
  Stream := TLimitedStream.Create(100, 1000);
  try
    Assert.AreEqual<Integer>(0, Length(Stream.ReceivedBytes));
    Bytes := TEncoding.UTF8.GetBytes('Jos' + #$00E9);
    Stream.WriteBuffer(Bytes[0], Length(Bytes));
    Assert.AreEqual<string>('Jos' + #$00E9, TEncoding.UTF8.GetString(Stream.ReceivedBytes));
  finally
    Stream.Free;
  end;
end;

procedure THttpLimitsTests.Stream_PastTheSize_Refuses;
var
  Stream: TLimitedStream;
begin
  Stream := TLimitedStream.Create(3, 1000);
  try
    AssertRefused(Stream, [1, 2, 3, 4]);
  finally
    Stream.Free;
  end;
end;

// On Android the cancel is only noted, so this is what ends a body that drips.
procedure THttpLimitsTests.Stream_PastTheDeadline_Refuses;
var
  Stream: TLimitedStream;
begin
  Stream := TLimitedStream.Create(100, 10);
  try
    Sleep(40);
    AssertRefused(Stream, [1]);
  finally
    Stream.Free;
  end;
end;

procedure THttpLimitsTests.Deadline_Passed_CancelsAgainUntilTheCallEnds;
var
  Deadline: TCallDeadline;
  Cancels: Integer;
  Watch: TStopwatch;
begin
  Cancels := 0;
  Deadline := TCallDeadline.Create(
    procedure
    begin
      TInterlocked.Increment(Cancels);
    end, 10);
  try
    Watch := TStopwatch.StartNew;
    while (Cancels < 2) and (Watch.ElapsedMilliseconds < 2000) do
      Sleep(5);
    Assert.IsTrue(Cancels >= 2, Cancels.ToString);
  finally
    Deadline.Free;
  end;
end;

procedure THttpLimitsTests.Deadline_CallEndedInTime_DoesNotCancel;
var
  Cancels: Integer;
begin
  Cancels := 0;
  TCallDeadline.Create(
    procedure
    begin
      TInterlocked.Increment(Cancels);
    end, 5000).Free;
  Assert.AreEqual(0, Cancels);
end;

initialization
  TDUnitX.RegisterTestFixture(THttpLimitsTests);

end.
