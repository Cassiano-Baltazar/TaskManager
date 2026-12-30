unit Fakes;

interface

uses
  Models.ViewMode,
  System.SysUtils, System.Generics.Collections, Models.ApiFailure, Services.Http, Services.Settings,
  Services.Background, Services.Auth, Services.PdfFile, Services.TimeZone, Controllers.Login,
  Controllers.App;

type
  /// <summary> Answers with what the test scripts and keeps every request. Safe for several threads. </summary>
  TFakeTransport = class(TInterfacedObject, IHttpTransport)
  private
    FRequests: TList<THttpRequest>;
  public
    Handler: TFunc<THttpRequest, THttpResponse>;
    constructor Create;
    destructor Destroy; override;
    function Execute(const Request: THttpRequest): THttpResponse;
    procedure Shutdown;
    function Count(const UrlEnd: string): Integer;
    function Last: THttpRequest;
    function Request(Index: Integer): THttpRequest;
  end;

  /// <summary> Keeps the reports in memory and opens no viewer. </summary>
  TFakeReportFiles = class(TInterfacedObject, IReportFiles)
  public
    /// <summary> The names, in the order they happened. </summary>
    Saved: TArray<string>;
    Opened: TArray<string>;
    Deleted: TArray<string>;
    Content: TBytes;
    CleanUps: Integer;
    NoViewer: Boolean;
    SaveFails: Boolean;
    OpenFails: Boolean;
    function Save(const AContent: TBytes): string;
    function Open(const FileName: string): Boolean;
    procedure Delete(const FileName: string);
    procedure DeleteOld;
  end;

  TFakeDeviceZone = class(TInterfacedObject, IDeviceTimeZone)
  public
    Zone: string;
    constructor Create(const AZone: string = 'America/Sao_Paulo');
    function Name: string;
  end;

  TFakeSettings = class(TInterfacedObject, ISettings)
  private
    FAddress: string;
  public
    Mode: TTaskViewMode;
    /// <summary> How often a view was chosen. </summary>
    ModeWrites: Integer;
    constructor Create;
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
    function ViewMode: TTaskViewMode;
    procedure SetViewMode(Value: TTaskViewMode);
  end;

  /// <summary> Runs the work on the calling thread; a deferred one holds it until Flush. </summary>
  TFakeRunner = class(TInterfacedObject, IBackgroundRunner)
  private
    FHeld: TList<TProc>;
  public
    Deferred: Boolean;
    /// <summary> The work is done at once; only its answer waits. </summary>
    HoldAnswers: Boolean;
    HoldPosts: Boolean;
    /// <summary> Closing finds the calls ended with their answers still queued, as the app may.
    /// </summary>
    LeavesAnswersQueued: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Run(const Work: TProc; const Completed: TProc<TApiFailure>);
    procedure Post(const Action: TProc);
    procedure WaitUntilIdle;
    procedure Flush;
    /// <summary> Runs only the oldest, or only the newest, of the held calls. </summary>
    procedure FlushFirst;
    procedure FlushLast;
    /// <summary> Drops the held calls, which refer back to whoever made them. </summary>
    procedure Discard;
  end;

  TFakeAuth = class(TInterfacedObject, IAuthService)
  public
    Logins: Integer;
    SignOuts: Integer;
    UserName: string;
    Password: string;
    Failure: TApiFailure;
    procedure Login(const AUserName, APassword: string);
    procedure SignOut;
  end;

  TFakeLoginView = class(TInterfacedObject, ILoginView)
  public
    Inputs: array[TLoginField] of string;
    Errors: array[TLoginField] of string;
    Banner: string;
    BannerKind: TBannerKind;
    Focused: TLoginField;
    Busy: Boolean;
    SettingsVisible: Boolean;
    /// <summary> Stands for the change event of the real inputs. </summary>
    OnCleared: TProc;
    function UserName: string;
    function Password: string;
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
    procedure SetServerSettingsVisible(Visible: Boolean);
    procedure ClearCredentials;
    procedure ClearPassword;
    procedure SetBusy(Value: Boolean);
    procedure ShowFieldError(Field: TLoginField; const Text: string);
    procedure ShowBanner(Kind: TBannerKind; const Text: string);
    procedure HideBanner;
    procedure Focus(Field: TLoginField);
  end;

  /// <summary> Writes down what the view asks of it. </summary>
  TFakeLoginController = class(TInterfacedObject, ILoginController)
  public
    Calls: string;
    procedure Attach(const View: ILoginView);
    procedure Detach;
    procedure OnSignedIn(const Handler: TProc);
    procedure Open(SessionExpired: Boolean);
    procedure Submit;
    procedure FieldChanged(Field: TLoginField);
    procedure ToggleServerSettings;
  end;

function Respond(Status: Integer; const Body: string = ''): THttpResponse;

implementation

function Respond(Status: Integer; const Body: string): THttpResponse;
begin
  Result.Status := Status;
  Result.Content := TEncoding.UTF8.GetBytes(Body);
end;

{ TFakeReportFiles }

function TFakeReportFiles.Save(const AContent: TBytes): string;
begin
  if SaveFails then
    raise EInOutError.Create('disk full');
  Content := AContent;
  Result := Format('report-%d.pdf', [Length(Saved) + 1]);
  Saved := Saved + [Result];
end;

function TFakeReportFiles.Open(const FileName: string): Boolean;
begin
  if OpenFails then
    raise EReportNotOpened.Create('shell');
  Result := not NoViewer;
  if Result then
    Opened := Opened + [FileName];
end;

procedure TFakeReportFiles.Delete(const FileName: string);
begin
  Deleted := Deleted + [FileName];
end;

procedure TFakeReportFiles.DeleteOld;
begin
  Inc(CleanUps);
end;

{ TFakeDeviceZone }

constructor TFakeDeviceZone.Create(const AZone: string);
begin
  inherited Create;
  Zone := AZone;
end;

function TFakeDeviceZone.Name: string;
begin
  Result := Zone;
end;

{ TFakeLoginController }

procedure TFakeLoginController.Attach(const View: ILoginView);
begin
end;

procedure TFakeLoginController.Detach;
begin
end;

procedure TFakeLoginController.OnSignedIn(const Handler: TProc);
begin
end;

procedure TFakeLoginController.Open(SessionExpired: Boolean);
begin
end;

procedure TFakeLoginController.Submit;
begin
  Calls := Calls + 'submit ';
end;

procedure TFakeLoginController.FieldChanged(Field: TLoginField);
const
  Names: array[TLoginField] of string = ('userName', 'password', 'serverAddress');
begin
  Calls := Calls + 'changed:' + Names[Field] + ' ';
end;

procedure TFakeLoginController.ToggleServerSettings;
begin
  Calls := Calls + 'toggle ';
end;

{ TFakeTransport }

constructor TFakeTransport.Create;
begin
  inherited;
  FRequests := TList<THttpRequest>.Create;
end;

destructor TFakeTransport.Destroy;
begin
  FRequests.Free;
  inherited;
end;

function TFakeTransport.Execute(const Request: THttpRequest): THttpResponse;
begin
  TMonitor.Enter(FRequests);
  try
    FRequests.Add(Request);
  finally
    TMonitor.Exit(FRequests);
  end;
  Result := Handler(Request);
end;

procedure TFakeTransport.Shutdown;
begin
end;

function TFakeTransport.Request(Index: Integer): THttpRequest;
begin
  Result := FRequests[Index];
end;

function TFakeTransport.Count(const UrlEnd: string): Integer;
var
  Request: THttpRequest;
begin
  Result := 0;
  for Request in FRequests do
    if Request.Url.EndsWith(UrlEnd) then
      Inc(Result);
end;

function TFakeTransport.Last: THttpRequest;
begin
  Result := FRequests.Last;
end;

{ TFakeSettings }

constructor TFakeSettings.Create;
begin
  inherited;
  FAddress := 'http://api.test:9000';
end;

function TFakeSettings.ServerAddress: string;
begin
  Result := FAddress;
end;

procedure TFakeSettings.SetServerAddress(const Value: string);
begin
  FAddress := Value;
end;

function TFakeSettings.ViewMode: TTaskViewMode;
begin
  Result := Mode;
end;

procedure TFakeSettings.SetViewMode(Value: TTaskViewMode);
begin
  Mode := Value;
  Inc(ModeWrites);
end;

{ TFakeRunner }

constructor TFakeRunner.Create;
begin
  inherited;
  FHeld := TList<TProc>.Create;
end;

destructor TFakeRunner.Destroy;
begin
  FHeld.Free;
  inherited;
end;

procedure TFakeRunner.Run(const Work: TProc; const Completed: TProc<TApiFailure>);
var
  Call: TProc;
  Answer: TApiFailure;
begin
  if HoldAnswers then
  begin
    Answer := CaptureFailure(Work);
    FHeld.Add(
      procedure
      begin
        if Assigned(Completed) then
          Completed(Answer);
      end);
    Exit;
  end;
  Call :=
    procedure
    var
      Failure: TApiFailure;
    begin
      Failure := CaptureFailure(Work);
      if Assigned(Completed) then
        Completed(Failure);
    end;
  if Deferred then
    FHeld.Add(Call)
  else
    Call();
end;

procedure TFakeRunner.Post(const Action: TProc);
begin
  if HoldPosts then
    FHeld.Add(Action)
  else
    Action();
end;

procedure TFakeRunner.WaitUntilIdle;
begin
  if not LeavesAnswersQueued then
    Flush;
end;

procedure TFakeRunner.Discard;
begin
  FHeld.Clear;
end;

procedure TFakeRunner.FlushFirst;
var
  Call: TProc;
begin
  Call := FHeld.ExtractAt(0);
  Call();
end;

procedure TFakeRunner.FlushLast;
var
  Call: TProc;
begin
  Call := FHeld.ExtractAt(FHeld.Count - 1);
  Call();
end;

procedure TFakeRunner.Flush;
var
  Call: TProc;
begin
  while FHeld.Count > 0 do
  begin
    Call := FHeld.ExtractAt(0);
    Call();
  end;
end;

{ TFakeAuth }

procedure TFakeAuth.Login(const AUserName, APassword: string);
begin
  Inc(Logins);
  UserName := AUserName;
  Password := APassword;
  if Failure.Kind <> fkNone then
    raise EApiFailure.Create(Failure);
end;

procedure TFakeAuth.SignOut;
begin
  Inc(SignOuts);
end;

{ TFakeLoginView }

function TFakeLoginView.UserName: string;
begin
  Result := Inputs[lfUserName];
end;

function TFakeLoginView.Password: string;
begin
  Result := Inputs[lfPassword];
end;

function TFakeLoginView.ServerAddress: string;
begin
  Result := Inputs[lfServerAddress];
end;

procedure TFakeLoginView.SetServerAddress(const Value: string);
begin
  Inputs[lfServerAddress] := Value;
end;

procedure TFakeLoginView.SetServerSettingsVisible(Visible: Boolean);
begin
  SettingsVisible := Visible;
end;

procedure TFakeLoginView.ClearCredentials;
begin
  Inputs[lfUserName] := '';
  Inputs[lfPassword] := '';
  if Assigned(OnCleared) then
    OnCleared();
end;

procedure TFakeLoginView.ClearPassword;
begin
  Inputs[lfPassword] := '';
end;

procedure TFakeLoginView.SetBusy(Value: Boolean);
begin
  Busy := Value;
end;

procedure TFakeLoginView.ShowFieldError(Field: TLoginField; const Text: string);
begin
  Errors[Field] := Text;
end;

procedure TFakeLoginView.ShowBanner(Kind: TBannerKind; const Text: string);
begin
  BannerKind := Kind;
  Banner := Text;
end;

procedure TFakeLoginView.HideBanner;
begin
  Banner := '';
end;

procedure TFakeLoginView.Focus(Field: TLoginField);
begin
  Focused := Field;
end;

end.
