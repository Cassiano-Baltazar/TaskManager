unit TaskReportService;

// Use case of GET /tasks/report.

interface

uses
  System.SysUtils, TaskEntity, TaskReportEntity, Repositories, TimeZones, TaskReportPdf, Clock;

type
  ITaskReportService = interface
    ['{8A1E5C37-9D42-4B8F-A0E3-6C7B2F94D518}']
    function Generate(const AParams: TTaskListParams; const AUserName: string): TTaskReportFile;
  end;

  TTaskReportService = class(TInterfacedObject, ITaskReportService)
  private
    FTasks: ITaskRepository;
    FZones: ITimeZones;
    FRenderer: ITaskReportRenderer;
    FClock: IClock;
    function BuildData(const AQuery: TTaskQuery; const AZone: ITimeZone; const AUserName: string): TTaskReportData;
  public
    constructor Create(const ATasks: ITaskRepository; const AZones: ITimeZones; const ARenderer: ITaskReportRenderer;
      const AClock: IClock);
    function Generate(const AParams: TTaskListParams; const AUserName: string): TTaskReportFile;
  end;

implementation

uses
  ApiErrors, TaskRules, TaskReportRules;

const
  FILE_NAME_FORMAT = '"tasks-"yyyymmdd"-"hhnn".pdf"';

procedure PrepareForPrinting(var ATasks: TArray<TTaskItem>; const AZone: ITimeZone);
var
  I: Integer;
begin
  for I := 0 to High(ATasks) do
  begin
    ATasks[I].Description := CleanReportText(ATasks[I].Description);
    ATasks[I].Created := AZone.ToLocal(ATasks[I].Created);
    if ATasks[I].IsFinished then
      ATasks[I].Finished := AZone.ToLocal(ATasks[I].Finished);
  end;
end;

constructor TTaskReportService.Create(const ATasks: ITaskRepository; const AZones: ITimeZones;
  const ARenderer: ITaskReportRenderer; const AClock: IClock);
begin
  inherited Create;
  FTasks := ATasks;
  FZones := AZones;
  FRenderer := ARenderer;
  FClock := AClock;
end;

function TTaskReportService.BuildData(const AQuery: TTaskQuery; const AZone: ITimeZone;
  const AUserName: string): TTaskReportData;
begin
  Result.Tasks := FTasks.List(AQuery);
  CheckReportLimit(Length(Result.Tasks));
  Result.Totals := CountTasks(Result.Tasks);
  PrepareForPrinting(Result.Tasks, AZone);
  Result.GeneratedAt := AZone.ToLocal(FClock.UtcNow);
  Result.TimeZoneName := AZone.Name;
  Result.UserName := CleanReportText(AUserName);
  Result.Query := AQuery;
  Result.Query.Search := CleanReportText(AQuery.Search);
end;

function TTaskReportService.Generate(const AParams: TTaskListParams; const AUserName: string): TTaskReportFile;
var
  LErrors: TArray<TFieldError>;
  LQuery: TTaskQuery;
  LZone: ITimeZone;
  LData: TTaskReportData;
begin
  LErrors := nil;
  LQuery := ReadReportQuery(AParams, LErrors);
  LZone := ReadTimeZone(AParams.TimeZone, FZones, LErrors);
  RaiseIfInvalid(LErrors);
  SetPeriodBounds(LQuery.Period, LZone);

  LData := BuildData(LQuery, LZone, AUserName);
  Result.FileName := FormatDateTime(FILE_NAME_FORMAT, LData.GeneratedAt);
  Result.Content := FRenderer.Render(LData);
end;

end.
