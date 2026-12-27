unit Services.Session;

interface

uses
  System.SysUtils;

type
  TSession = record
    /// <summary> Tells sessions apart, so that late answers of an ended one are ignored. </summary>
    Id: Integer;
    /// <summary> The server that issued the tokens; they are never sent to another. </summary>
    ServerAddress: string;
    UserName: string;
    AccessToken: string;
    RefreshToken: string;
    function IsOpen: Boolean;
  end;

  TSessionEnd = (seSignedOut, seExpired);

  /// <summary> The session and its tokens, in memory only (decision 0003). Safe for threads. </summary>
  ISessionStore = interface
    ['{2B7D9F60-1C84-4E3A-A5B2-6D9E0F1A3C47}']
    function Current: TSession;
    procedure Start(const ServerAddress, UserName, AccessToken, RefreshToken: string);
    /// <summary> False when that session is no longer the current one. </summary>
    function Renew(Id: Integer; const AccessToken: string): Boolean;
    /// <summary> Ends the session only if it is still the current one. </summary>
    function Finish(Id: Integer; Reason: TSessionEnd): Boolean;
    function IsCurrent(Id: Integer): Boolean;
    /// <summary> The listener is called on the thread that ended the session. </summary>
    procedure OnEnded(const Listener: TProc<TSessionEnd>);
  end;

  TSessionStore = class(TInterfacedObject, ISessionStore)
  private
    FSession: TSession;
    FLastId: Integer;
    FListener: TProc<TSessionEnd>;
  public
    function Current: TSession;
    procedure Start(const ServerAddress, UserName, AccessToken, RefreshToken: string);
    function Renew(Id: Integer; const AccessToken: string): Boolean;
    function Finish(Id: Integer; Reason: TSessionEnd): Boolean;
    function IsCurrent(Id: Integer): Boolean;
    procedure OnEnded(const Listener: TProc<TSessionEnd>);
  end;

implementation

function TSession.IsOpen: Boolean;
begin
  Result := Id > 0;
end;

function TSessionStore.Current: TSession;
begin
  TMonitor.Enter(Self);
  try
    Result := FSession;
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TSessionStore.Start(const ServerAddress, UserName, AccessToken, RefreshToken: string);
begin
  TMonitor.Enter(Self);
  try
    Inc(FLastId);
    FSession.Id := FLastId;
    FSession.ServerAddress := ServerAddress;
    FSession.UserName := UserName;
    FSession.AccessToken := AccessToken;
    FSession.RefreshToken := RefreshToken;
  finally
    TMonitor.Exit(Self);
  end;
end;

function TSessionStore.Renew(Id: Integer; const AccessToken: string): Boolean;
begin
  TMonitor.Enter(Self);
  try
    Result := IsCurrent(Id);
    if Result then
      FSession.AccessToken := AccessToken;
  finally
    TMonitor.Exit(Self);
  end;
end;

function TSessionStore.Finish(Id: Integer; Reason: TSessionEnd): Boolean;
begin
  TMonitor.Enter(Self);
  try
    Result := IsCurrent(Id);
    if Result then
      FSession := Default(TSession);
  finally
    TMonitor.Exit(Self);
  end;
  if Result and Assigned(FListener) then
    FListener(Reason);
end;

function TSessionStore.IsCurrent(Id: Integer): Boolean;
begin
  TMonitor.Enter(Self);
  try
    Result := FSession.IsOpen and (FSession.Id = Id);
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TSessionStore.OnEnded(const Listener: TProc<TSessionEnd>);
begin
  FListener := Listener;
end;

end.
