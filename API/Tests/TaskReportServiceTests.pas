unit TaskReportServiceTests;

interface

uses
  System.SysUtils, DUnitX.TestFramework, TaskEntity, TaskReportEntity, Repositories, TaskReportService, Fakes;

type
  [TestFixture]
  TTaskReportServiceTests = class
  private
    FTasks: TFakeTaskRepository;
    FRenderer: TFakeReportRenderer;
    FRepository: ITaskRepository;
    FService: ITaskReportService;
    FRendererReference: IInterface;
    procedure StoreTasks(ACount: Integer);
    function Generate(const ATimeZone: string = ''): TTaskReportFile;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Generate_NoTasks_RendersZeroTotals;
    [Test]
    procedure Generate_AThousandTasks_RendersAll;
    [Test]
    procedure Generate_OneTaskTooMany_IsUnprocessableAndRendersNothing;
    [Test]
    procedure Generate_ReadsTheRepositoryOnce;
    [Test]
    procedure Generate_PassesFiltersAndOrderOn;
    [Test]
    procedure Generate_ReturnsWhatWasRenderedUnderTheNameOfItsZonedTime;
    [Test]
    procedure Generate_ConvertsEveryDateToTheZone;
    [Test]
    procedure Generate_NoZone_UsesUtc;
    [Test]
    procedure Generate_UnknownZoneAndStatus_ReportsBothAndReadsNothing;
    [Test]
    procedure Generate_CleansWhatUsersTyped;
    [Test]
    procedure Generate_Period_IsCutInTheZoneOfTheReport;
  end;

implementation

uses
  System.DateUtils, ApiErrors;

const
  USER_NAME = 'maria';
  BRAZIL = 'America/Sao_Paulo';

procedure TTaskReportServiceTests.Setup;
begin
  FTasks := TFakeTaskRepository.Create;
  FRepository := FTasks;
  FRenderer := TFakeReportRenderer.Create;
  FRendererReference := FRenderer;
  FService := TTaskReportService.Create(FRepository, TFakeTimeZones.Create, FRenderer,
    TFakeClock.Create(EncodeDateTime(2026, 12, 28, 17, 5, 30, 0)));
end;

procedure TTaskReportServiceTests.TearDown;
begin
  FService := nil;
  FRepository := nil;
  FRendererReference := nil;
end;

procedure TTaskReportServiceTests.StoreTasks(ACount: Integer);
var
  I: Integer;
begin
  for I := 1 to ACount do
    FTasks.Store('task ' + I.ToString, tsToDo);
end;

function TTaskReportServiceTests.Generate(const ATimeZone: string): TTaskReportFile;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.TimeZone := ATimeZone;
  Result := FService.Generate(LParams, USER_NAME);
end;

procedure TTaskReportServiceTests.Generate_NoTasks_RendersZeroTotals;
begin
  Generate;

  Assert.AreEqual(1, FRenderer.Calls);
  Assert.AreEqual(0, FRenderer.Data.Totals.Total);
  Assert.AreEqual<Integer>(0, Length(FRenderer.Data.Tasks));
  Assert.AreEqual(USER_NAME, FRenderer.Data.UserName);
end;

procedure TTaskReportServiceTests.Generate_AThousandTasks_RendersAll;
begin
  StoreTasks(1000);

  Generate;

  Assert.AreEqual(1000, FRenderer.Data.Totals.Total);
  Assert.AreEqual<Integer>(1000, Length(FRenderer.Data.Tasks));
  Assert.AreEqual(1000, FRenderer.Data.Totals.ByStatus[tsToDo]);
end;

procedure TTaskReportServiceTests.Generate_OneTaskTooMany_IsUnprocessableAndRendersNothing;
begin
  StoreTasks(1001);

  Assert.WillRaise(
    procedure
    begin
      Generate;
    end, EUnprocessable);
  Assert.AreEqual(0, FRenderer.Calls);
end;

procedure TTaskReportServiceTests.Generate_ReadsTheRepositoryOnce;
begin
  StoreTasks(3);

  Generate;

  Assert.AreEqual(1, FTasks.Calls);
end;

procedure TTaskReportServiceTests.Generate_PassesFiltersAndOrderOn;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.Search := 'demo';
  LParams.Status := '2';
  LParams.Priority := '0';
  LParams.SortBy := 'description';
  LParams.SortDirection := 'asc';

  FService.Generate(LParams, USER_NAME);

  Assert.AreEqual('demo', FTasks.LastQuery.Search);
  Assert.IsTrue(FTasks.LastQuery.HasStatus and (FTasks.LastQuery.Status = tsDone));
  Assert.IsTrue(FTasks.LastQuery.HasPriority and (FTasks.LastQuery.Priority = tpLow));
  Assert.IsTrue((FTasks.LastQuery.SortBy = sfDescription) and not FTasks.LastQuery.Descending);
  Assert.AreEqual(1001, FTasks.LastQuery.PageSize);
  Assert.AreEqual('demo', FRenderer.Data.Query.Search);
end;

procedure TTaskReportServiceTests.Generate_ReturnsWhatWasRenderedUnderTheNameOfItsZonedTime;
var
  LFile: TTaskReportFile;
begin
  LFile := Generate(BRAZIL);

  Assert.AreEqual('tasks-20261228-1405.pdf', LFile.FileName);
  Assert.AreEqual<Integer>(Length(FRenderer.Content), Length(LFile.Content));
  Assert.AreEqual(BRAZIL, FRenderer.Data.TimeZoneName);
end;

procedure TTaskReportServiceTests.Generate_ConvertsEveryDateToTheZone;
var
  LTask: TTaskItem;
  LId: Int64;
begin
  LId := FTasks.Store('done', tsDone);
  LTask := FTasks.Tasks[LId];
  LTask.Created := EncodeDateTime(2026, 12, 26, 1, 30, 0, 0);
  LTask.IsFinished := True;
  LTask.Finished := EncodeDateTime(2026, 12, 27, 12, 0, 0, 0);
  FTasks.Tasks[LId] := LTask;

  Generate(BRAZIL);

  Assert.AreEqual('2026-12-25 22:30', FormatDateTime('yyyy-mm-dd hh:nn', FRenderer.Data.Tasks[0].Created));
  Assert.AreEqual('2026-12-27 09:00', FormatDateTime('yyyy-mm-dd hh:nn', FRenderer.Data.Tasks[0].Finished));
  Assert.AreEqual('2026-12-28 14:05', FormatDateTime('yyyy-mm-dd hh:nn', FRenderer.Data.GeneratedAt));
end;

procedure TTaskReportServiceTests.Generate_NoZone_UsesUtc;
begin
  Assert.AreEqual('tasks-20261228-1705.pdf', Generate.FileName);
  Assert.AreEqual('UTC', FRenderer.Data.TimeZoneName);
end;

procedure TTaskReportServiceTests.Generate_UnknownZoneAndStatus_ReportsBothAndReadsNothing;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.Status := '9';
  LParams.TimeZone := 'Mars/Phobos';
  try
    FService.Generate(LParams, USER_NAME);
    Assert.Fail('no validation error');
  except
    on E: EValidationError do
    begin
      Assert.AreEqual<Integer>(2, Length(E.FieldErrors));
      Assert.AreEqual('status', E.FieldErrors[0].Field);
      Assert.AreEqual('timeZone', E.FieldErrors[1].Field);
    end;
  end;
  Assert.AreEqual(0, FTasks.Calls);
end;

procedure TTaskReportServiceTests.Generate_CleansWhatUsersTyped;
var
  LParams: TTaskListParams;
begin
  FTasks.Store('a'#$202E'b', tsToDo);
  LParams := Default(TTaskListParams);
  LParams.Search := 'x'#$2028'y';

  FService.Generate(LParams, 'ma'#$200F'ria');

  Assert.AreEqual('a b', FRenderer.Data.Tasks[0].Description);
  Assert.AreEqual('x y', FRenderer.Data.Query.Search);
  Assert.AreEqual('ma ria', FRenderer.Data.UserName);
  // The database is searched for what was typed.
  Assert.AreEqual('x'#$2028'y', FTasks.LastQuery.Search);
end;

procedure TTaskReportServiceTests.Generate_Period_IsCutInTheZoneOfTheReport;
var
  LParams: TTaskListParams;
begin
  LParams := Default(TTaskListParams);
  LParams.DateField := 'finished';
  LParams.DateTo := '2026-12-31';
  LParams.TimeZone := BRAZIL;

  FService.Generate(LParams, USER_NAME);

  Assert.AreEqual('2027-01-01 03:00', FormatDateTime('yyyy-mm-dd hh:nn', FTasks.LastQuery.Period.BeforeUtc));
  Assert.IsTrue(FRenderer.Data.Query.Period.HasLastDay);
  Assert.AreEqual<TTaskDateField>(dfFinished, FRenderer.Data.Query.Period.Field);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskReportServiceTests);

end.
