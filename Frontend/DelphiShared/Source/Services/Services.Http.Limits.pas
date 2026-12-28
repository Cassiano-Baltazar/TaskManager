/// <summary> The bounds of one call: how large its answer may be and how long it may take. </summary>
unit Services.Http.Limits;

interface

uses
  System.Classes, System.SysUtils, System.Diagnostics, System.SyncObjs;

const
  /// <summary> A send forgets a cancel that came before it, so a cancel is repeated. </summary>
  CancelRetryMs = 20;

type
  /// <summary> Takes the answer in and refuses it when it is too large or arrives too slowly.
  /// A stream sees every answer; the receive callback of the RTL skips those of status 300 and
  /// above, and an aborted one looks complete. </summary>
  TLimitedStream = class(TStream)
  private
    FContent: TBytesStream;
    FMaxBytes: Int64;
    FDeadlineMs: Integer;
    FElapsed: TStopwatch;
  public
    constructor Create(MaxBytes: Int64; DeadlineMs: Integer);
    destructor Destroy; override;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
    /// <summary> The bytes as received, decoded as UTF-8. </summary>
    function Text: string;
  end;

  /// <summary> Cancels the call that takes longer than the deadline, also while its headers or
  /// chunk sizes arrive, which the stream does not see. Windows closes the request; the Android
  /// client only notes the cancel, so there only the timeout of each read bounds that part. </summary>
  TCallDeadline = class(TThread)
  private
    FCancel: TProc;
    FDeadlineMs: Integer;
    FEnded: TEvent;
  protected
    procedure Execute; override;
  public
    constructor Create(const Cancel: TProc; DeadlineMs: Integer);
    destructor Destroy; override;
  end;

implementation

uses
  Models.ApiFailure;

constructor TLimitedStream.Create(MaxBytes: Int64; DeadlineMs: Integer);
begin
  inherited Create;
  FContent := TBytesStream.Create;
  FMaxBytes := MaxBytes;
  FDeadlineMs := DeadlineMs;
  FElapsed := TStopwatch.StartNew;
end;

destructor TLimitedStream.Destroy;
begin
  FContent.Free;
  inherited;
end;

function TLimitedStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result := FContent.Read(Buffer, Count);
end;

function TLimitedStream.Write(const Buffer; Count: Longint): Longint;
begin
  if (FContent.Size + Count > FMaxBytes) or (FElapsed.ElapsedMilliseconds > FDeadlineMs) then
    raise EApiFailure.Create(TApiFailure.Network);
  Result := FContent.Write(Buffer, Count);
end;

function TLimitedStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FContent.Seek(Offset, Origin);
end;

function TLimitedStream.Text: string;
begin
  Result := TEncoding.UTF8.GetString(FContent.Bytes, 0, FContent.Size);
end;

constructor TCallDeadline.Create(const Cancel: TProc; DeadlineMs: Integer);
begin
  FCancel := Cancel;
  FDeadlineMs := DeadlineMs;
  FEnded := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TCallDeadline.Destroy;
begin
  FEnded.SetEvent;
  // Waits for the thread, which uses the event.
  inherited;
  FEnded.Free;
end;

procedure TCallDeadline.Execute;
begin
  if FEnded.WaitFor(FDeadlineMs) <> wrTimeout then
    Exit;
  // More than once: the send forgets a cancel that came before it.
  repeat
    FCancel;
  until FEnded.WaitFor(CancelRetryMs) = wrSignaled;
end;

end.
