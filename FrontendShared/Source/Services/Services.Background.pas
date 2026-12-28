unit Services.Background;

interface

uses
  System.SysUtils, Models.ApiFailure;

type
  /// <summary> Keeps the calls off the UI thread. </summary>
  IBackgroundRunner = interface
    ['{C4F0A2B8-3D61-4A97-B5E3-0F8C2D7A6E15}']
    /// <summary> Completed, which may be nil, runs on the UI thread. </summary>
    procedure Run(const Work: TProc; const Completed: TProc<TApiFailure>);
    /// <summary> Runs the action on the UI thread. </summary>
    procedure Post(const Action: TProc);
    /// <summary> Called on the UI thread, before the app closes. </summary>
    procedure WaitUntilIdle;
  end;

  TBackgroundRunner = class(TInterfacedObject, IBackgroundRunner)
  private
    FRunning: Integer;
    procedure Complete(const Completed: TProc<TApiFailure>; const Failure: TApiFailure);
  public
    procedure Run(const Work: TProc; const Completed: TProc<TApiFailure>);
    procedure Post(const Action: TProc);
    procedure WaitUntilIdle;
  end;

function CaptureFailure(const Work: TProc): TApiFailure;

implementation

uses
  System.Classes, System.SyncObjs, System.Threading, Services.DebugLog;

function CaptureFailure(const Work: TProc): TApiFailure;
begin
  Result := Default(TApiFailure);
  try
    Work();
  except
    on E: EApiFailure do
      Result := E.Failure;
    on E: Exception do
      Result := UnexpectedFailure(E);
  end;
end;

procedure TBackgroundRunner.Run(const Work: TProc; const Completed: TProc<TApiFailure>);
var
  KeepAlive: IBackgroundRunner;
begin
  KeepAlive := Self;
  TInterlocked.Increment(FRunning);
  TTask.Run(
    procedure
    var
      Failure: TApiFailure;
    begin
      Failure := CaptureFailure(Work);
      TThread.Queue(nil,
        procedure
        begin
          // The captured reference keeps the runner alive until here.
          if KeepAlive <> nil then
            Complete(Completed, Failure);
        end);
    end);
end;

procedure TBackgroundRunner.Complete(const Completed: TProc<TApiFailure>;
  const Failure: TApiFailure);
begin
  try
    if Assigned(Completed) then
      Completed(Failure);
  finally
    TInterlocked.Decrement(FRunning);
  end;
end;

// Queue from the UI thread itself runs the action at once.
procedure TBackgroundRunner.Post(const Action: TProc);
begin
  TThread.Queue(nil,
    procedure
    begin
      Action();
    end);
end;

procedure TBackgroundRunner.WaitUntilIdle;
begin
  while TInterlocked.CompareExchange(FRunning, 0, 0) > 0 do
    CheckSynchronize(20);
end;

end.
