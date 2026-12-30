unit Fakes;

interface

uses
  System.SysUtils, System.Generics.Collections, AuthEntity, TaskEntity, TaskReportEntity, Repositories, Clock,
  PasswordHasher, TimeZones, TaskReportPdf, TaskReportLayout;

type
  TFakeClock = class(TInterfacedObject, IClock)
  public
    Now: TDateTime;
    constructor Create(ANow: TDateTime);
    function UtcNow: TDateTime;
  end;

  // Treats "hashed:<password>" as the stored form, so service tests stay fast.
  TFakePasswordHasher = class(TInterfacedObject, IPasswordHasher)
  public
    LastStoredHash: string;
    VerifyCount: Integer;
    function Hash(const APassword: string): string;
    function Verify(const APassword, AStoredHash: string): Boolean;
  end;

  TFakeUserRepository = class(TInterfacedObject, IUserRepository)
  private
    FUsers: TDictionary<string, TUserCredentials>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(AId: Int64; const AName, APasswordHash: string);
    function TryFindByName(const AUserName: string; out ACredentials: TUserCredentials): Boolean;
  end;

  TFakeSessionRepository = class(TInterfacedObject, ISessionRepository)
  public
    Sessions: TDictionary<string, TSession>;
    constructor Create;
    destructor Destroy; override;
    procedure DeleteExpired(ANowUtc: TDateTime);
    procedure Insert(const ATokenHash: string; const ASession: TSession);
    function TryFind(const ATokenHash: string; out ASession: TSession): Boolean;
    procedure Delete(const ATokenHash: string);
  end;

  // UTC and one zone three hours behind it.
  TFakeTimeZones = class(TInterfacedObject, ITimeZones)
  public
    Lookups: Integer;
    function List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
    function TryFind(const AName: string; out AZone: ITimeZone): Boolean;
  end;

  TFakeReportRenderer = class(TInterfacedObject, ITaskReportRenderer)
  public
    Data: TTaskReportData;
    Content: TBytes;
    Calls: Integer;
    function Render(const AData: TTaskReportData): TBytes;
  end;

  // Every character is half as wide as the font is high.
  TFakeTextMeasurer = class(TInterfacedObject, ITextMeasurer)
  public
    function TextWidth(const AText: string; const AFont: TReportFont): Single;
  end;

  // Ignores search, filters and sorting, which belong to the DAO and are tested over HTTP.
  TFakeTaskRepository = class(TInterfacedObject, ITaskRepository)
  private
    FLastId: Int64;
    FHasOtherStatus: Boolean;
    FOtherStatus: TTaskStatus;
  public
    Tasks: TDictionary<Int64, TTaskItem>;
    Calls: Integer;
    LastQuery: TTaskQuery;
    // How many of the next status changes find the task no longer as it was read.
    Refusals: Integer;
    constructor Create;
    destructor Destroy; override;
    function Store(const ADescription: string; AStatus: TTaskStatus): Int64;
    // Plays the second client of a race: the status moves between the read and the change.
    procedure StatusSetByAnotherBeforeTheNextChange(AStatus: TTaskStatus);
    function Count(const AQuery: TTaskQuery): Int64;
    function List(const AQuery: TTaskQuery): TArray<TTaskItem>;
    function TryFind(AId: Int64; out ATask: TTaskItem): Boolean;
    function Insert(const AData: TTaskData): TTaskItem;
    function TryUpdate(AId: Int64; const AData: TTaskData; out ATask: TTaskItem): Boolean;
    function TryChangeStatus(AId: Int64; AFrom, ATo: TTaskStatus; AFinished: TFinishedChange;
      out ATask: TTaskItem): Boolean;
    function TryDelete(AId: Int64): Boolean;
  end;

implementation

uses
  System.Math, System.DateUtils;

constructor TFakeTaskRepository.Create;
begin
  inherited;
  Tasks := TDictionary<Int64, TTaskItem>.Create;
end;

destructor TFakeTaskRepository.Destroy;
begin
  Tasks.Free;
  inherited;
end;

function TFakeTaskRepository.Store(const ADescription: string; AStatus: TTaskStatus): Int64;
var
  LTask: TTaskItem;
begin
  Inc(FLastId);
  LTask := Default(TTaskItem);
  LTask.Id := FLastId;
  LTask.Description := ADescription;
  LTask.Status := AStatus;
  Tasks.Add(LTask.Id, LTask);
  Result := LTask.Id;
end;

procedure TFakeTaskRepository.StatusSetByAnotherBeforeTheNextChange(AStatus: TTaskStatus);
begin
  FHasOtherStatus := True;
  FOtherStatus := AStatus;
end;

function TFakeTaskRepository.Count(const AQuery: TTaskQuery): Int64;
begin
  Inc(Calls);
  Result := Tasks.Count;
end;

function TFakeTaskRepository.List(const AQuery: TTaskQuery): TArray<TTaskItem>;
var
  LAll: TArray<TTaskItem>;
  LFirst: Integer;
begin
  Inc(Calls);
  LastQuery := AQuery;
  LAll := Tasks.Values.ToArray;
  LFirst := Min((AQuery.PageIndex - 1) * AQuery.PageSize, Length(LAll));
  Result := Copy(LAll, LFirst, AQuery.PageSize);
end;

function TFakeTaskRepository.TryFind(AId: Int64; out ATask: TTaskItem): Boolean;
begin
  Inc(Calls);
  Result := Tasks.TryGetValue(AId, ATask);
end;

function TFakeTaskRepository.Insert(const AData: TTaskData): TTaskItem;
begin
  Inc(Calls);
  Result := Tasks[Store(AData.Description, tsToDo)];
  Result.Priority := AData.Priority;
  Tasks[Result.Id] := Result;
end;

function TFakeTaskRepository.TryUpdate(AId: Int64; const AData: TTaskData; out ATask: TTaskItem): Boolean;
begin
  Inc(Calls);
  Result := Tasks.TryGetValue(AId, ATask);
  if not Result then
    Exit;
  ATask.Description := AData.Description;
  ATask.Priority := AData.Priority;
  Tasks[AId] := ATask;
end;

function TFakeTaskRepository.TryChangeStatus(AId: Int64; AFrom, ATo: TTaskStatus; AFinished: TFinishedChange;
  out ATask: TTaskItem): Boolean;
begin
  Inc(Calls);
  if Refusals > 0 then
  begin
    Dec(Refusals);
    Exit(False);
  end;
  if FHasOtherStatus and Tasks.TryGetValue(AId, ATask) then
  begin
    FHasOtherStatus := False;
    ATask.Status := FOtherStatus;
    Tasks[AId] := ATask;
  end;

  Result := Tasks.TryGetValue(AId, ATask) and (ATask.Status = AFrom);
  if not Result then
    Exit;
  ATask.Status := ATo;
  if AFinished <> fcKeep then
    ATask.IsFinished := AFinished = fcSet;
  Tasks[AId] := ATask;
end;

function TFakeTaskRepository.TryDelete(AId: Int64): Boolean;
begin
  Inc(Calls);
  Result := Tasks.ContainsKey(AId);
  Tasks.Remove(AId);
end;

type
  TFakeTimeZone = class(TInterfacedObject, ITimeZone)
  private
    FName: string;
    FOffsetMinutes: Integer;
  public
    constructor Create(const AName: string; AOffsetMinutes: Integer);
    function Name: string;
    function ToLocal(AUtc: TDateTime): TDateTime;
    function StartOfDay(ADay: TDateTime): TDateTime;
  end;

constructor TFakeTimeZone.Create(const AName: string; AOffsetMinutes: Integer);
begin
  inherited Create;
  FName := AName;
  FOffsetMinutes := AOffsetMinutes;
end;

function TFakeTimeZone.Name: string;
begin
  Result := FName;
end;

function TFakeTimeZone.ToLocal(AUtc: TDateTime): TDateTime;
begin
  Result := IncMinute(AUtc, FOffsetMinutes);
end;

function TFakeTimeZone.StartOfDay(ADay: TDateTime): TDateTime;
begin
  Result := IncMinute(ADay, -FOffsetMinutes);
end;

function TFakeTimeZones.List(AUtc: TDateTime): TArray<TTimeZoneOffset>;
begin
  Result := nil;
end;

function TFakeTimeZones.TryFind(const AName: string; out AZone: ITimeZone): Boolean;
begin
  Inc(Lookups);
  Result := True;
  if AName = 'UTC' then
    AZone := TFakeTimeZone.Create(AName, 0)
  else if AName = 'America/Sao_Paulo' then
    AZone := TFakeTimeZone.Create(AName, -180)
  else
    Result := False;
end;

function TFakeReportRenderer.Render(const AData: TTaskReportData): TBytes;
begin
  Inc(Calls);
  Data := AData;
  Content := TEncoding.ASCII.GetBytes('rendered');
  Result := Content;
end;

function TFakeTextMeasurer.TextWidth(const AText: string; const AFont: TReportFont): Single;
begin
  Result := Length(AText) * AFont.Size / 2;
end;

constructor TFakeClock.Create(ANow: TDateTime);
begin
  inherited Create;
  Now := ANow;
end;

function TFakeClock.UtcNow: TDateTime;
begin
  Result := Now;
end;

function TFakePasswordHasher.Hash(const APassword: string): string;
begin
  Result := 'hashed:' + APassword;
end;

function TFakePasswordHasher.Verify(const APassword, AStoredHash: string): Boolean;
begin
  LastStoredHash := AStoredHash;
  Inc(VerifyCount);
  Result := AStoredHash = Hash(APassword);
end;

constructor TFakeUserRepository.Create;
begin
  inherited;
  FUsers := TDictionary<string, TUserCredentials>.Create;
end;

destructor TFakeUserRepository.Destroy;
begin
  FUsers.Free;
  inherited;
end;

procedure TFakeUserRepository.Add(AId: Int64; const AName, APasswordHash: string);
var
  LCredentials: TUserCredentials;
begin
  LCredentials.User.Id := AId;
  LCredentials.User.UserName := AName;
  LCredentials.PasswordHash := APasswordHash;
  FUsers.Add(AName.ToLower, LCredentials);
end;

function TFakeUserRepository.TryFindByName(const AUserName: string; out ACredentials: TUserCredentials): Boolean;
begin
  Result := FUsers.TryGetValue(AUserName.ToLower, ACredentials);
end;

constructor TFakeSessionRepository.Create;
begin
  inherited;
  Sessions := TDictionary<string, TSession>.Create;
end;

destructor TFakeSessionRepository.Destroy;
begin
  Sessions.Free;
  inherited;
end;

procedure TFakeSessionRepository.DeleteExpired(ANowUtc: TDateTime);
var
  LHash: string;
begin
  for LHash in Sessions.Keys.ToArray do
    if Sessions[LHash].ExpiresAt <= ANowUtc then
      Sessions.Remove(LHash);
end;

procedure TFakeSessionRepository.Insert(const ATokenHash: string; const ASession: TSession);
begin
  Sessions.Add(ATokenHash, ASession);
end;

function TFakeSessionRepository.TryFind(const ATokenHash: string; out ASession: TSession): Boolean;
begin
  Result := Sessions.TryGetValue(ATokenHash, ASession);
end;

procedure TFakeSessionRepository.Delete(const ATokenHash: string);
begin
  Sessions.Remove(ATokenHash);
end;

end.
