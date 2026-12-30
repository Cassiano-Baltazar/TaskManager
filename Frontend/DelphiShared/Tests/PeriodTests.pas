/// <summary> The period filter (decision 0013): the days and their query string, the fields of the
/// screens, the zone of the list and the board, and the copy that opens the report. </summary>
unit PeriodTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.DateUtils, Models.ApiFailure, Models.Task,
  Models.TaskQuery, Models.Period, Models.ViewMode, Services.Tasks, Services.Api,
  Services.Session, Services.Http, Services.TimeZone, Services.PdfFile, Controllers.TaskFilters,
  Controllers.TaskList, Controllers.TaskBoard, Controllers.TaskScreen, Controllers.TaskActions,
  Controllers.TaskChanges, Controllers.TaskReport, Fakes, TaskFakes, TaskBoardTests,
  ReportTests;

type
  [TestFixture]
  TPeriodModelTests = class
  public
    [Test]
    procedure Query_NoDay_SendsNoPeriodParameter;
    [Test]
    procedure Query_DaysAreSentAsIsoWhateverTheLocale;
    [Test]
    procedure Query_OneDay_SendsOnlyThatOne;
    [Test]
    procedure Period_CountsAsOneFilter;
    [Test]
    procedure SameSelection_LooksAtTheDaysAndTheDateOnlyWithADay;
    [Test]
    [TestCase('first day', '2000-01-01,True')]
    [TestCase('last day', '2099-12-31,True')]
    [TestCase('before', '1999-12-31,False')]
    [TestCase('after', '2100-01-01,False')]
    procedure Period_DayRange(const Day: string; Valid: Boolean);
    [Test]
    procedure Period_HalfTypedYear_IsNeitherValidNorInError;
    [Test]
    procedure Period_FromAfterTo_MarksBoth;
  end;

  [TestFixture]
  TPeriodFiltersTests = class
  private
    FFilters: ITaskFilters;
    FZone: TFakeDeviceZone;
    FListZone: IListTimeZone;
    procedure Fill(const DateFrom, DateTo: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Start_CopiesEveryFieldOfTheQuery;
    [Test]
    procedure Start_WrongPeriod_KeepsItOnScreenAndAppliesNone;
    [Test]
    procedure TypedDay_WaitsToBeApplied;
    [Test]
    procedure Apply_OutOfRange_SaysWhichFieldAndKeepsTheLastPeriod;
    [Test]
    procedure Apply_BothOutOfRange_SaysBoth;
    [Test]
    procedure Apply_OutOfRangeAndReversed_MarksOnlyTheDayOutOfRange;
    [Test]
    procedure Error_GoesAsSoonAsTheDaysAgree_AndComesOnlyAfterTheWait;
    [Test]
    procedure HalfTypedDay_AppliesNothingAndSaysNothing;
    [Test]
    procedure DateFieldAlone_ChangesNothingApplied;
    [Test]
    procedure ADayFilled_EvenWrong_CanBeCleared;
    [Test]
    procedure Clear_EmptiesTheDaysAndGoesBackToCreated;
    [Test]
    procedure Caption_CountsAnAppliedPeriodOnce;
    [Test]
    procedure Note_OnlyForTheFallbackWithAPeriodApplied;
  end;

  [TestFixture]
  TPeriodListTests = class
  private
    FService: TFakeTaskService;
    FView: TFakeTaskListView;
    FRunner: TFakeRunner;
    FNotifier: TFakeNotifier;
    FFilters: ITaskFilters;
    FList: ITaskListController;
    FActions: ITaskActionsController;
    FZone: TFakeDeviceZone;
    FListZone: IListTimeZone;
    FKeep: TArray<IInterface>;
    procedure PickDays(const DateFrom, DateTo: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TypedDays_AreAskedOnlyWhenTheWaitEnds;
    [Test]
    procedure Period_StartsAtTheFirstPage;
    [Test]
    procedure WrongPeriod_MakesNoRequest_AlsoNotThroughOtherChanges;
    [Test]
    procedure DateFieldWithADay_AppliesAtOnce;
    [Test]
    procedure DateFieldWithoutADay_AsksNothing;
    [Test]
    procedure ClearedDay_AppliesAtOnce;
    [Test]
    procedure ClearFilters_DropsThePeriod;
    [Test]
    [TestCase('to do', '0,True')]
    [TestCase('doing', '1,True')]
    [TestCase('done', '2,False')]
    procedure NoMatchByFinished_SaysOnlyDoneTasksHaveADate(Status: Integer; OnlyDone: Boolean);
    [Test]
    procedure ZoneRefused_SaysTheDaysAreInUtc;
    [Test]
    procedure OlderPeriodAnswerLate_IsIgnored;
    [Test]
    procedure Reopen_UnderAFinishedPeriod_TellsWhereTheTaskWentAndReloads;
    [Test]
    procedure Enter_AfterAFailedLoad_LoadsAgainFromTheFirstPage;
    [Test]
    procedure EndOfTheWaitOrEnter_AfterTheListWasLeft_DoNothing;
    [Test]
    [TestCase('wrong', '2026-12-20,2026-12-01,True')]
    [TestCase('half typed', '0202-12-01,,False')]
    procedure Enter_WrongOrHalfTypedPeriod_AsksNothing(const DateFrom, DateTo: string;
      SaysSo: Boolean);
    [Test]
    procedure Enter_WithADayStillWaiting_AppliesIt;
  end;

  [TestFixture]
  TPeriodBoardTests = class
  private
    FService: TFakeTaskService;
    FView: TFakeBoardView;
    FRunner: TFakeRunner;
    FFilters: ITaskFilters;
    FBoard: ITaskBoardController;
    FKeep: TArray<IInterface>;
    procedure PickDays(const DateFrom, DateTo: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Period_AppliesToTheThreeColumns;
    [Test]
    procedure ByFinished_UnfinishedColumnsSayWhy;
    [Test]
    procedure WrongPeriod_IsShownAndAsksNothing;
    [Test]
    procedure ClearedDay_AppliesAtOnce;
    [Test]
    procedure ZoneRefused_IsToldWhenTheColumnsArrive;
    [Test]
    procedure Enter_WithNothingChanged_LoadsTheThreeColumnsAgain;
    [Test]
    procedure Enter_WrongPeriod_ShowsItAndAsksNothing;
    [Test]
    procedure Enter_WithADayStillWaiting_AppliesIt;
    [Test]
    procedure TypedDay_IsShownBeforeTheWaitEnds;
    [Test]
    procedure EndOfTheWaitOrEnter_AfterTheBoardWasLeft_DoNothing;
  end;

  [TestFixture]
  TPeriodScreenTests = class
  private
    FService: TFakeTaskService;
    FListView: TFakeTaskListView;
    FBoardView: TFakeBoardView;
    FRunner: TFakeRunner;
    FFilters: ITaskFilters;
    FList: ITaskListController;
    FBoard: ITaskBoardController;
    FScreen: ITaskScreenController;
    FKeep: TArray<IInterface>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwitchView_KeepsThePeriodAndAppliesWhatWaited;
    [Test]
    procedure SignOut_ResetsThePeriod;
    [Test]
    [TestCase('impossible', '1000-01-01')]
    [TestCase('half typed', '0001-01-01')]
    procedure SwitchView_DropsTheDayTheNextViewCannotShow(const Entry: string);
    [Test]
    procedure SwitchView_KeepsADayOutOfRangeWithItsError;
  end;

  [TestFixture]
  TPeriodServiceTests = class
  private
    FTransport: TFakeTransport;
    FZone: TFakeDeviceZone;
    FListZone: IListTimeZone;
    FService: ITaskService;
    FRefusedZone: string;
    FRefusedField: string;
    procedure Compose(const DeviceZone: string);
    function Query: TTaskQuery;
    function Url(Index: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoPeriod_SendsNoZone;
    [Test]
    procedure Period_SendsTheZoneOfTheDevice;
    [Test]
    procedure UnknownZone_IsRepeatedOnceInUtcAndRemembered;
    [Test]
    procedure UtcRefusedToo_IsAFailureAfterOneRepeat;
    [Test]
    procedure OtherRefusal_IsNotRepeated;
    [Test]
    procedure NoDeviceZone_SendsUtc;
  end;

  [TestFixture]
  TPeriodReportTests = class
  private
    FService: TFakeReportService;
    FView: TFakeReportView;
    FRunner: TFakeRunner;
    FScreen: ITaskFilters;
    FController: ITaskReportController;
    FKeep: TArray<IInterface>;
    procedure PickScreenDays(const DateFrom, DateTo: string);
    procedure Compose(const DeviceZone: string);
    procedure FailAGeneration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Show_TakesThePeriodOnScreen_EvenWaiting;
    [Test]
    procedure Show_WrongPeriod_ShowsItsErrorOnOpening;
    [Test]
    procedure Show_HalfTypedDay_GoesAsNoDate;
    [Test]
    procedure Generate_HalfTypedDay_CountsAsNoDateAndIsShownEmpty;
    [Test]
    procedure Show_ImpossibleDay_GoesAsNoDateWithoutError;
    [Test]
    procedure Generate_ImpossibleDay_ShowsItsError;
    [Test]
    procedure TypedDay_DropsTheMessagesAndIsShown;
    [Test]
    procedure DateField_DropsTheMessagesAndIsShown;
    [Test]
    procedure EndOfTheWait_WhenTheScreenIsNotReady_DoesNothing;
    [Test]
    procedure Generate_WrongPeriod_AsksNothingAndFocusesTheFirstWrongDay;
    [Test]
    procedure Generate_SendsThePeriodShown;
    [Test]
    procedure PeriodChanges_StayInTheReport;
    [Test]
    procedure ClearDate_EmptiesThatFieldOnly;
    [Test]
    [TestCase('date field', 'dateField,rfDateField')]
    [TestCase('from', 'dateFrom,rfDateFrom')]
    [TestCase('to', 'dateTo,rfDateTo')]
    procedure Generate_ApiErrorOfThePeriod_GoesToItsField(const Name, Expected: string);
    [Test]
    procedure Note_IsNeverShownOnTheReport;
  end;

implementation

uses
  System.Rtti, UI.Texts;

function Day(const Iso: string): TDate;
begin
  if Iso = '' then
    Exit(NoDate);
  Result := EncodeDate(StrToInt(Copy(Iso, 1, 4)), StrToInt(Copy(Iso, 6, 2)),
    StrToInt(Copy(Iso, 9, 2)));
end;

function PeriodOf(const DateFrom, DateTo: string; DateField: TDateField = dfCreated): TPeriod;
begin
  Result := Default(TPeriod);
  Result.DateField := DateField;
  Result.Days[peFrom] := Day(DateFrom);
  Result.Days[peTo] := Day(DateTo);
end;

function QueryWith(const Period: TPeriod): TTaskQuery;
begin
  Result := TTaskQuery.Initial;
  Result.Period := Period;
end;

{ TPeriodModelTests }

procedure TPeriodModelTests.Query_NoDay_SendsNoPeriodParameter;
var
  Query: TTaskQuery;
begin
  Query := QueryWith(PeriodOf('', '', dfFinished));
  Assert.AreEqual('?sortBy=created&sortDirection=desc&pageIndex=1&pageSize=20',
    Query.ToQueryString);
  Assert.AreEqual('?sortBy=created&sortDirection=desc', Query.SelectionQueryString);
end;

procedure TPeriodModelTests.Query_DaysAreSentAsIsoWhateverTheLocale;
var
  Saved: TFormatSettings;
  Query: TTaskQuery;
begin
  Saved := FormatSettings;
  try
    FormatSettings.DateSeparator := '.';
    FormatSettings.ShortDateFormat := 'd.M.yy';
    Query := QueryWith(PeriodOf('2026-01-05', '2026-12-31', dfFinished));
    Assert.AreEqual('?sortBy=created&sortDirection=desc&dateField=finished' +
      '&dateFrom=2026-01-05&dateTo=2026-12-31', Query.SelectionQueryString);
    Assert.EndsWith('&dateField=finished&dateFrom=2026-01-05&dateTo=2026-12-31',
      Query.ToQueryString);
  finally
    FormatSettings := Saved;
  end;
end;

procedure TPeriodModelTests.Query_OneDay_SendsOnlyThatOne;
begin
  Assert.AreEqual('?sortBy=created&sortDirection=desc&dateField=created&dateFrom=2026-12-01',
    QueryWith(PeriodOf('2026-12-01', '')).SelectionQueryString);
  Assert.AreEqual('?sortBy=created&sortDirection=desc&dateField=created&dateTo=2026-12-31',
    QueryWith(PeriodOf('', '2026-12-31')).SelectionQueryString);
end;

procedure TPeriodModelTests.Period_CountsAsOneFilter;
begin
  Assert.AreEqual(1, QueryWith(PeriodOf('2026-12-01', '2026-12-31')).ActiveFilterCount);
  Assert.AreEqual(1, QueryWith(PeriodOf('', '2026-12-31')).ActiveFilterCount);
  Assert.AreEqual(0, QueryWith(PeriodOf('', '', dfFinished)).ActiveFilterCount);
  Assert.IsTrue(QueryWith(PeriodOf('2026-12-01', '')).IsFiltered);
end;

procedure TPeriodModelTests.SameSelection_LooksAtTheDaysAndTheDateOnlyWithADay;
var
  Query: TTaskQuery;
begin
  Query := QueryWith(PeriodOf('', ''));
  Assert.IsTrue(Query.SameSelection(QueryWith(PeriodOf('', '', dfFinished))));
  Assert.IsFalse(Query.SameSelection(QueryWith(PeriodOf('2026-12-01', ''))));
  Query := QueryWith(PeriodOf('2026-12-01', ''));
  Assert.IsFalse(Query.SameSelection(QueryWith(PeriodOf('2026-12-01', '', dfFinished))));
  Assert.IsFalse(Query.SameSelection(QueryWith(PeriodOf('2026-12-01', '2026-12-02'))));
  Assert.IsTrue(Query.SameSelection(QueryWith(PeriodOf('2026-12-01', ''))));
end;

procedure TPeriodModelTests.Period_DayRange(const Day: string; Valid: Boolean);
var
  Period: TPeriod;
begin
  Period := PeriodOf(Day, '');
  Assert.AreEqual(Valid, Period.IsValid);
  Assert.AreEqual(not Valid, peFrom in Period.InvalidEnds);
  Assert.IsFalse(peTo in Period.InvalidEnds);
end;

procedure TPeriodModelTests.Period_HalfTypedYear_IsNeitherValidNorInError;
var
  Period: TPeriod;
begin
  Period := PeriodOf('0202-12-01', '2026-12-31');
  Assert.IsFalse(Period.IsValid);
  Assert.IsTrue(Period.InvalidEnds = []);
end;

procedure TPeriodModelTests.Period_FromAfterTo_MarksBoth;
begin
  Assert.IsTrue(PeriodOf('2026-12-20', '2026-12-01').InvalidEnds = [peFrom, peTo]);
  Assert.IsTrue(PeriodOf('2026-12-01', '2026-12-01').IsValid);
end;

{ TPeriodFiltersTests }

procedure TPeriodFiltersTests.Setup;
begin
  FZone := TFakeDeviceZone.Create;
  FListZone := TListTimeZone.Create(FZone);
  FFilters := TTaskFilters.Create(FListZone);
end;

procedure TPeriodFiltersTests.TearDown;
begin
  FFilters := nil;
  FListZone := nil;
end;

procedure TPeriodFiltersTests.Fill(const DateFrom, DateTo: string);
begin
  FFilters.TypeDate(peFrom, Day(DateFrom));
  FFilters.TypeDate(peTo, Day(DateTo));
end;

// Every field is given a value that is not the initial one, so a field left out of Start fails.
procedure TPeriodFiltersTests.Start_CopiesEveryFieldOfTheQuery;
var
  Source: TTaskQuery;
  Context: TRttiContext;
  Field: TRttiField;
  Copied, Initial: TTaskQuery;
begin
  Source := TTaskQuery.Initial;
  Source.Search := 'milk';
  Source.Status := 2;
  Source.Priority := 1;
  Source.Sort := soDescription;
  Source.PageIndex := 3;
  Source.PageSize := 40;
  Source.Period := PeriodOf('2026-12-01', '2026-12-31', dfFinished);
  FFilters.Start(Source);
  Copied := FFilters.Query;
  Initial := TTaskQuery.Initial;
  Context := TRttiContext.Create;
  try
    // The page is not copied: a copy starts at the first one.
    for Field in Context.GetType(TypeInfo(TTaskQuery)).GetFields do
      if (Field.Name <> 'PageIndex') and (Field.Name <> 'PageSize') then
        Assert.IsFalse(CompareMem(PByte(@Copied) + Field.Offset,
          PByte(@Initial) + Field.Offset, Field.FieldType.TypeSize), Field.Name);
  finally
    Context.Free;
  end;
  Assert.IsTrue(Copied.SameSelection(Source));
  Assert.AreEqual(Source.SelectionQueryString, Copied.SelectionQueryString);
  Assert.AreEqual(1, Copied.PageIndex);
  Assert.AreEqual(DefaultPageSize, Copied.PageSize);
end;

procedure TPeriodFiltersTests.Start_WrongPeriod_KeepsItOnScreenAndAppliesNone;
begin
  FFilters.Start(QueryWith(PeriodOf('2026-12-20', '2026-12-01', dfFinished)));
  Assert.IsTrue(FFilters.PeriodState.Period.Days[peFrom] = Day('2026-12-20'));
  Assert.IsTrue(FFilters.PeriodState.Period.DateField = dfFinished);
  Assert.AreEqual(STextValidationPeriodOrder, FFilters.PeriodState.Error);
  Assert.IsFalse(FFilters.Query.Period.HasDate);
end;

procedure TPeriodFiltersTests.TypedDay_WaitsToBeApplied;
begin
  Assert.IsTrue(FFilters.TypeDate(peFrom, Day('2026-12-01')));
  // The time a control gives with the day does not count.
  Assert.IsFalse(FFilters.TypeDate(peFrom, Day('2026-12-01') + EncodeTime(15, 30, 0, 0)));
  Assert.IsFalse(FFilters.Query.Period.HasDate);
  Assert.IsTrue(FFilters.ApplyPeriod);
  Assert.IsTrue(FFilters.Query.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.IsFalse(FFilters.ApplyPeriod);
end;

procedure TPeriodFiltersTests.Apply_OutOfRange_SaysWhichFieldAndKeepsTheLastPeriod;
begin
  Fill('2026-12-01', '2026-12-31');
  FFilters.ApplyPeriod;
  FFilters.TypeDate(peTo, Day('2100-01-01'));
  Assert.IsFalse(FFilters.ApplyPeriod);
  Assert.IsTrue(FFilters.PeriodState.InvalidEnds = [peTo]);
  Assert.AreEqual(STextValidationPeriodEnd, FFilters.PeriodState.Error);
  Assert.IsTrue(FFilters.Query.Period.Days[peTo] = Day('2026-12-31'));
  FFilters.TypeDate(peTo, NoDate);
  FFilters.TypeDate(peFrom, Day('1999-12-31'));
  FFilters.ApplyPeriod;
  Assert.AreEqual(STextValidationPeriodStart, FFilters.PeriodState.Error);
end;

procedure TPeriodFiltersTests.Apply_BothOutOfRange_SaysBoth;
begin
  Fill('1999-01-01', '2100-01-01');
  FFilters.ApplyPeriod;
  Assert.AreEqual(STextValidationPeriodStart + sLineBreak + STextValidationPeriodEnd,
    FFilters.PeriodState.Error);
end;

procedure TPeriodFiltersTests.Error_GoesAsSoonAsTheDaysAgree_AndComesOnlyAfterTheWait;
begin
  Fill('2026-12-20', '2026-12-01');
  Assert.AreEqual('', FFilters.PeriodState.Error);
  FFilters.ApplyPeriod;
  Assert.AreEqual(STextValidationPeriodOrder, FFilters.PeriodState.Error);
  Assert.IsTrue(FFilters.PeriodState.InvalidEnds = [peFrom, peTo]);
  FFilters.TypeDate(peTo, Day('2026-12-21'));
  Assert.AreEqual('', FFilters.PeriodState.Error);
  Assert.IsTrue(FFilters.PeriodState.InvalidEnds = []);
  FFilters.TypeDate(peTo, Day('2026-12-02'));
  Assert.AreEqual('', FFilters.PeriodState.Error);
end;

procedure TPeriodFiltersTests.HalfTypedDay_AppliesNothingAndSaysNothing;
begin
  Fill('2026-12-01', '');
  FFilters.ApplyPeriod;
  FFilters.TypeDate(peFrom, Day('0202-12-01'));
  Assert.IsFalse(FFilters.ApplyPeriod);
  Assert.AreEqual('', FFilters.PeriodState.Error);
  Assert.IsTrue(FFilters.Query.Period.Days[peFrom] = Day('2026-12-01'));
end;

procedure TPeriodFiltersTests.DateFieldAlone_ChangesNothingApplied;
begin
  Assert.IsTrue(FFilters.TypeDateField(dfFinished));
  Assert.IsFalse(FFilters.TypeDateField(dfFinished));
  Assert.IsFalse(FFilters.ApplyPeriod);
  Assert.IsFalse(FFilters.CanClear);
  Assert.IsTrue(FFilters.PeriodState.Period.DateField = dfFinished);
end;

procedure TPeriodFiltersTests.ADayFilled_EvenWrong_CanBeCleared;
begin
  FFilters.TypeDate(peFrom, Day('1999-01-01'));
  Assert.IsTrue(FFilters.CanClear);
  FFilters.ApplyPeriod;
  Assert.IsTrue(FFilters.CanClear);
end;

procedure TPeriodFiltersTests.Clear_EmptiesTheDaysAndGoesBackToCreated;
begin
  FFilters.TypeDateField(dfFinished);
  Fill('2026-12-20', '2026-12-01');
  FFilters.ApplyPeriod;
  FFilters.Clear;
  Assert.IsFalse(FFilters.PeriodState.Period.HasDate);
  Assert.IsTrue(FFilters.PeriodState.Period.DateField = dfCreated);
  Assert.AreEqual('', FFilters.PeriodState.Error);
  Assert.IsFalse(FFilters.CanClear);
end;

procedure TPeriodFiltersTests.Caption_CountsAnAppliedPeriodOnce;
begin
  Fill('2026-12-01', '2026-12-31');
  Assert.AreEqual(STextListFilters, FFilters.Caption);
  FFilters.ApplyPeriod;
  Assert.AreEqual('Filters (1)', FFilters.Caption);
end;

procedure TPeriodFiltersTests.Note_OnlyForTheFallbackWithAPeriodApplied;
begin
  Fill('2026-12-01', '');
  FFilters.ApplyPeriod;
  Assert.AreEqual('', FFilters.PeriodState.Note);
  FListZone.FallBackToUtc;
  Assert.AreEqual(STextPeriodUtcDays, FFilters.PeriodState.Note);
  FFilters.Clear;
  Assert.AreEqual('', FFilters.PeriodState.Note);
end;

procedure TPeriodFiltersTests.Apply_OutOfRangeAndReversed_MarksOnlyTheDayOutOfRange;
begin
  Fill('2100-01-01', '2026-01-01');
  FFilters.ApplyPeriod;
  Assert.IsTrue(FFilters.PeriodState.InvalidEnds = [peFrom]);
  Assert.AreEqual(STextValidationPeriodStart, FFilters.PeriodState.Error);
end;

{ TPeriodListTests }

procedure TPeriodListTests.Setup;
begin
  FService := TFakeTaskService.Create;
  FView := TFakeTaskListView.Create;
  FRunner := TFakeRunner.Create;
  FNotifier := TFakeNotifier.Create;
  FZone := TFakeDeviceZone.Create;
  FKeep := [FService, FView, FRunner, FNotifier];
  FListZone := TListTimeZone.Create(FZone);
  FFilters := TTaskFilters.Create(FListZone);
  FList := TTaskListController.Create(FService, FRunner, FNotifier, FFilters,
    TSendingTasks.Create);
  FList.Attach(FView);
  FActions := TTaskActionsController.Create(FService, FRunner, FNotifier, FList);
  FActions.Attach(TFakeDeleteView.Create);
  FList.Show;
end;

procedure TPeriodListTests.TearDown;
begin
  FRunner.Discard;
  FActions.Detach;
  FList.Detach;
  FActions := nil;
  FList := nil;
  FFilters := nil;
  FListZone := nil;
  FService.OnList := nil;
  FKeep := nil;
end;

procedure TPeriodListTests.PickDays(const DateFrom, DateTo: string);
begin
  FList.TypeDate(peFrom, Day(DateFrom));
  FList.TypeDate(peTo, Day(DateTo));
  FList.SettlePeriod;
end;

procedure TPeriodListTests.TypedDays_AreAskedOnlyWhenTheWaitEnds;
begin
  FList.TypeDate(peFrom, Day('2026-12-01'));
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.IsTrue(FView.CanClear);
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = Day('2026-12-01'));
  FList.SettlePeriod;
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
  FList.SettlePeriod;
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TPeriodListTests.Period_StartsAtTheFirstPage;
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([1], Query.PageIndex, 3, 41);
    end;
  FList.Reload;
  FList.NextPage;
  Assert.AreEqual(2, FService.Last.PageIndex);
  PickDays('2026-12-01', '2026-12-31');
  Assert.AreEqual(1, FService.Last.PageIndex);
end;

procedure TPeriodListTests.WrongPeriod_MakesNoRequest_AlsoNotThroughOtherChanges;
begin
  PickDays('2026-12-01', '2026-12-31');
  PickDays('2026-12-20', '2026-12-01');
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
  FList.SetPriorityFilter(1);
  Assert.IsTrue(FService.Last.Period.Days[peTo] = Day('2026-12-31'));
  FList.SetSort(soOldest);
  FList.TypeSearch('milk');
  FList.SearchNow;
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
end;

procedure TPeriodListTests.DateFieldWithADay_AppliesAtOnce;
begin
  FList.TypeDate(peFrom, Day('2026-12-01'));
  FList.SetDateField(dfFinished);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.DateField = dfFinished);
  FList.SetDateField(dfFinished);
  Assert.AreEqual(2, Integer(FService.Queries.Count));
end;

procedure TPeriodListTests.DateFieldWithoutADay_AsksNothing;
begin
  FList.SetDateField(dfFinished);
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Assert.IsTrue(FView.Period.Period.DateField = dfFinished);
end;

procedure TPeriodListTests.ClearedDay_AppliesAtOnce;
begin
  PickDays('2026-12-01', '2026-12-31');
  FList.ClearDate(peTo);
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.Days[peTo] = NoDate);
  FList.ClearDate(peTo);
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

procedure TPeriodListTests.ClearFilters_DropsThePeriod;
begin
  PickDays('2026-12-01', '2026-12-31');
  Assert.AreEqual('Filters (1)', FView.FiltersCaption);
  FList.ClearFilters;
  Assert.IsFalse(FService.Last.Period.HasDate);
  Assert.IsFalse(FView.Period.Period.HasDate);
  Assert.AreEqual(STextListFilters, FView.FiltersCaption);
end;

procedure TPeriodListTests.NoMatchByFinished_SaysOnlyDoneTasksHaveADate(Status: Integer;
  OnlyDone: Boolean);
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([], 1, 0, 0);
    end;
  FList.SetStatusFilter(Status);
  FList.SetDateField(dfFinished);
  PickDays('2026-12-01', '');
  Assert.IsTrue(FView.State = lsNoMatch);
  if OnlyDone then
    Assert.AreEqual(STextPeriodOnlyDone, FView.Message)
  else
    Assert.AreEqual(STextNoResultsMessage, FView.Message);
end;

procedure TPeriodListTests.ZoneRefused_SaysTheDaysAreInUtc;
var
  Zone: IListTimeZone;
begin
  Zone := FListZone;
  // What the service does when the API refuses the zone, seen when the answer arrives.
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Zone.FallBackToUtc;
      Result := APage([1], 1, 1, 1);
    end;
  PickDays('2026-12-01', '');
  Assert.AreEqual(STextPeriodUtcDays, FView.Period.Note);
end;

procedure TPeriodListTests.OlderPeriodAnswerLate_IsIgnored;
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([DayOf(Query.Period.Days[peFrom])], 1, 1, 1);
    end;
  FRunner.Deferred := True;
  PickDays('2026-12-01', '');
  PickDays('2026-12-02', '');
  FRunner.Flush;
  Assert.AreEqual('2 ', FView.Ids);
end;

// The API takes the finish date away, and the list is read again without the task.
procedure TPeriodListTests.Reopen_UnderAFinishedPeriod_TellsWhereTheTaskWentAndReloads;
var
  Calls: Integer;
begin
  FList.SetDateField(dfFinished);
  PickDays('2026-12-01', '');
  Calls := FService.Queries.Count;
  FActions.Advance(ATask(1, tsDone));
  Assert.AreEqual('ok:' + STextToastStatus.Replace('{status}', STextStatusDoing) + ' ',
    FNotifier.Messages);
  Assert.AreEqual(Calls + 1, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.DateField = dfFinished);
end;

procedure TPeriodListTests.Enter_AfterAFailedLoad_LoadsAgainFromTheFirstPage;
var
  Calls: Integer;
begin
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      raise EApiFailure.Create(TApiFailure.Network);
    end;
  PickDays('2026-12-01', '');
  Assert.Contains(FNotifier.Messages, STextErrorNetwork);
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([7], Query.PageIndex, 1, 1);
    end;
  Calls := FService.Queries.Count;
  FList.ApplyPeriodNow;
  Assert.AreEqual(Calls + 1, Integer(FService.Queries.Count));
  Assert.AreEqual(1, FService.Last.PageIndex);
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.AreEqual('7 ', FView.Ids);
end;

procedure TPeriodListTests.Enter_WrongOrHalfTypedPeriod_AsksNothing(const DateFrom,
  DateTo: string; SaysSo: Boolean);
var
  Expected: string;
begin
  FList.TypeDate(peFrom, Day(DateFrom));
  FList.TypeDate(peTo, Day(DateTo));
  FList.ApplyPeriodNow;
  Assert.AreEqual(1, Integer(FService.Queries.Count));
  Expected := '';
  if SaysSo then
    Expected := STextValidationPeriodOrder;
  Assert.AreEqual(Expected, FView.Period.Error);
end;

// Enter does not wait for the pause to end.
procedure TPeriodListTests.Enter_WithADayStillWaiting_AppliesIt;
begin
  FList.TypeDate(peFrom, Day('2026-12-01'));
  FList.ApplyPeriodNow;
  Assert.AreEqual(2, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
end;

procedure TPeriodListTests.EndOfTheWaitOrEnter_AfterTheListWasLeft_DoNothing;
begin
  FList.TypeDate(peFrom, Day('2026-12-01'));
  FList.Hide;
  FView.Period.Error := 'untouched';
  FList.SettlePeriod;
  FList.ApplyPeriodNow;
  Assert.IsFalse(FFilters.Query.Period.HasDate);
  FFilters.ApplyPeriod;
  FList.SettlePeriod;
  Assert.AreEqual('untouched', FView.Period.Error);
  Assert.AreEqual(1, Integer(FService.Queries.Count));
end;

{ TPeriodBoardTests }

procedure TPeriodBoardTests.Setup;
begin
  FService := TFakeTaskService.Create;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Result := APage([], 1, 0, 0);
    end;
  FView := TFakeBoardView.Create;
  FRunner := TFakeRunner.Create;
  FKeep := [FService, FView, FRunner];
  FFilters := TTaskFilters.Create(TListTimeZone.Create(TFakeDeviceZone.Create));
  FBoard := TTaskBoardController.Create(FService, FRunner, TFakeNotifier.Create, FFilters,
    TSendingTasks.Create);
  FBoard.Attach(FView);
  FBoard.Show;
end;

procedure TPeriodBoardTests.TearDown;
begin
  FRunner.Discard;
  FBoard.Detach;
  FBoard := nil;
  FFilters := nil;
  FService.OnList := nil;
  FKeep := nil;
end;

procedure TPeriodBoardTests.PickDays(const DateFrom, DateTo: string);
begin
  FBoard.TypeDate(peFrom, Day(DateFrom));
  FBoard.TypeDate(peTo, Day(DateTo));
  FBoard.SettlePeriod;
end;

procedure TPeriodBoardTests.Period_AppliesToTheThreeColumns;
var
  Index: Integer;
begin
  PickDays('2026-12-01', '2026-12-31');
  Assert.AreEqual(6, Integer(FService.Queries.Count));
  for Index := 3 to 5 do
  begin
    Assert.IsTrue(FService.Queries[Index].Period.Days[peFrom] = Day('2026-12-01'));
    Assert.AreEqual(1, FService.Queries[Index].PageIndex);
  end;
  Assert.AreEqual(STextNoResultsTitle, FView.Columns[tsTodo].EmptyText);
end;

procedure TPeriodBoardTests.ByFinished_UnfinishedColumnsSayWhy;
begin
  Assert.AreEqual(STextBoardEmptyColumn, FView.Columns[tsTodo].EmptyText);
  FBoard.SetDateField(dfFinished);
  PickDays('2026-12-01', '');
  Assert.AreEqual(STextPeriodOnlyDone, FView.Columns[tsTodo].EmptyText);
  Assert.AreEqual(STextPeriodOnlyDone, FView.Columns[tsDoing].EmptyText);
  Assert.AreEqual(STextNoResultsTitle, FView.Columns[tsDone].EmptyText);
end;

procedure TPeriodBoardTests.WrongPeriod_IsShownAndAsksNothing;
begin
  PickDays('2026-12-20', '2026-12-01');
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
end;

procedure TPeriodBoardTests.ClearedDay_AppliesAtOnce;
begin
  PickDays('2026-12-01', '');
  FBoard.ClearDate(peFrom);
  Assert.AreEqual(9, Integer(FService.Queries.Count));
  Assert.IsFalse(FService.Last.Period.HasDate);
end;

procedure TPeriodBoardTests.ZoneRefused_IsToldWhenTheColumnsArrive;
var
  Zone: IListTimeZone;
  Board: ITaskBoardController;
  Filters: ITaskFilters;
begin
  Zone := TListTimeZone.Create(TFakeDeviceZone.Create);
  Filters := TTaskFilters.Create(Zone);
  Board := TTaskBoardController.Create(FService, FRunner, TFakeNotifier.Create, Filters,
    TSendingTasks.Create);
  Board.Attach(FView);
  Board.Show;
  FService.OnList :=
    function(Query: TTaskQuery): TTaskPage
    begin
      Zone.FallBackToUtc;
      Result := APage([], 1, 0, 0);
    end;
  Board.TypeDate(peFrom, Day('2026-12-01'));
  Board.SettlePeriod;
  Assert.AreEqual(STextPeriodUtcDays, FView.Period.Note);
  Board.Detach;
end;

procedure TPeriodBoardTests.Enter_WithNothingChanged_LoadsTheThreeColumnsAgain;
begin
  PickDays('2026-12-01', '');
  FBoard.ApplyPeriodNow;
  Assert.AreEqual(9, Integer(FService.Queries.Count));
  Assert.AreEqual(1, FService.Last.PageIndex);
end;

procedure TPeriodBoardTests.Enter_WrongPeriod_ShowsItAndAsksNothing;
begin
  FBoard.TypeDate(peFrom, Day('2026-12-20'));
  FBoard.TypeDate(peTo, Day('2026-12-01'));
  FBoard.ApplyPeriodNow;
  Assert.AreEqual(3, Integer(FService.Queries.Count));
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
end;

procedure TPeriodBoardTests.Enter_WithADayStillWaiting_AppliesIt;
begin
  FBoard.TypeDate(peFrom, Day('2026-12-01'));
  FBoard.ApplyPeriodNow;
  Assert.AreEqual(6, Integer(FService.Queries.Count));
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
end;

procedure TPeriodBoardTests.TypedDay_IsShownBeforeTheWaitEnds;
begin
  FBoard.TypeDate(peFrom, Day('2026-12-01'));
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

procedure TPeriodBoardTests.EndOfTheWaitOrEnter_AfterTheBoardWasLeft_DoNothing;
begin
  FBoard.TypeDate(peFrom, Day('2026-12-01'));
  FBoard.Hide;
  FView.Period.Error := 'untouched';
  FBoard.SettlePeriod;
  FBoard.ApplyPeriodNow;
  Assert.IsFalse(FFilters.Query.Period.HasDate);
  FFilters.ApplyPeriod;
  FBoard.SettlePeriod;
  Assert.AreEqual('untouched', FView.Period.Error);
  Assert.AreEqual(3, Integer(FService.Queries.Count));
end;

{ TPeriodScreenTests }

procedure TPeriodScreenTests.Setup;
var
  Sending: ISendingTasks;
  Notifier: TFakeNotifier;
  ScreenView: TFakeScreenView;
  Settings: TFakeSettings;
begin
  FService := TFakeTaskService.Create;
  FListView := TFakeTaskListView.Create;
  FBoardView := TFakeBoardView.Create;
  FRunner := TFakeRunner.Create;
  Notifier := TFakeNotifier.Create;
  ScreenView := TFakeScreenView.Create;
  Settings := TFakeSettings.Create;
  FKeep := [FService, FListView, FBoardView, FRunner, Notifier, ScreenView, Settings];
  FFilters := TTaskFilters.Create;
  Sending := TSendingTasks.Create;
  FList := TTaskListController.Create(FService, FRunner, Notifier, FFilters, Sending);
  FList.Attach(FListView);
  FBoard := TTaskBoardController.Create(FService, FRunner, Notifier, FFilters, Sending);
  FBoard.Attach(FBoardView);
  FScreen := TTaskScreenController.Create(FList, FBoard, FFilters, Sending, Settings);
  FScreen.Attach(ScreenView);
  FScreen.Open;
end;

procedure TPeriodScreenTests.TearDown;
begin
  FRunner.Discard;
  FScreen.Detach;
  FBoard.Detach;
  FList.Detach;
  FScreen := nil;
  FBoard := nil;
  FList := nil;
  FFilters := nil;
  FService.OnList := nil;
  FKeep := nil;
end;

procedure TPeriodScreenTests.SwitchView_KeepsThePeriodAndAppliesWhatWaited;
begin
  FList.SetDateField(dfFinished);
  FList.TypeDate(peFrom, Day('2026-12-01'));
  FScreen.Select(vmBoard);
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.IsTrue(FBoardView.Period.Period.DateField = dfFinished);
  FScreen.Select(vmList);
  Assert.IsTrue(FListView.Period.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.IsTrue(FService.Last.Period.HasDate);
end;

procedure TPeriodScreenTests.SignOut_ResetsThePeriod;
begin
  FList.SetDateField(dfFinished);
  FList.TypeDate(peFrom, Day('2026-12-01'));
  FList.SettlePeriod;
  FScreen.Close;
  FScreen.Open;
  Assert.IsFalse(FService.Last.Period.HasDate);
  Assert.IsFalse(FListView.Period.Period.HasDate);
  Assert.IsTrue(FListView.Period.Period.DateField = dfCreated);
end;

procedure TPeriodScreenTests.SwitchView_DropsTheDayTheNextViewCannotShow(const Entry: string);
begin
  FList.TypeDate(peFrom, Day('2026-12-10'));
  FList.SettlePeriod;
  FList.TypeDate(peFrom, Day(Entry));
  FScreen.Select(vmBoard);
  // What the field shows is what is asked for: the day applied before goes too.
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = NoDate, 'asked on the switch');
  Assert.IsTrue(FBoardView.Period.Period.Days[peFrom] = NoDate, 'shown empty');
  Assert.AreEqual('', FBoardView.Period.Error);
  FBoard.TypeDate(peTo, Day('2026-12-31'));
  FBoard.SettlePeriod;
  Assert.IsTrue(FService.Last.Period.Days[peTo] = Day('2026-12-31'), 'the other day applies');
  Assert.IsTrue(FService.Last.Period.Days[peFrom] = NoDate);
end;

procedure TPeriodScreenTests.SwitchView_KeepsADayOutOfRangeWithItsError;
begin
  FList.TypeDate(peFrom, Day('1999-12-01'));
  FScreen.Select(vmBoard);
  Assert.IsTrue(FBoardView.Period.Period.Days[peFrom] = Day('1999-12-01'));
  Assert.AreEqual(STextValidationPeriodStart, FBoardView.Period.Error);
end;

{ TPeriodServiceTests }

procedure TPeriodServiceTests.Setup;
begin
  FRefusedZone := '';
  FRefusedField := 'timeZone';
  Compose('America/Sao_Paulo');
end;

procedure TPeriodServiceTests.TearDown;
begin
  FTransport.Handler := nil;
  FService := nil;
  FListZone := nil;
end;

// The zones listed in FRefusedZone are answered with a 400 on FRefusedField.
procedure TPeriodServiceTests.Compose(const DeviceZone: string);
var
  Store: ISessionStore;
begin
  FTransport := TFakeTransport.Create;
  FTransport.Handler :=
    function(Request: THttpRequest): THttpResponse
    begin
      if (FRefusedZone <> '') and Request.Url.EndsWith(FRefusedZone) then
        Exit(Respond(400, '{"success":false,"message":"Validation failed.","errors":' +
          '[{"field":"' + FRefusedField + '","message":"Time zone is not known."}]}'));
      Result := Respond(200, '{"data":[],"pageIndex":1,"pageSize":20,"totalPages":0,' +
        '"totalResults":0}');
    end;
  Store := TSessionStore.Create;
  Store.Start('http://api.test:9000', 'admin', 'access-1', 'refresh-1');
  FZone := TFakeDeviceZone.Create(DeviceZone);
  FListZone := TListTimeZone.Create(FZone);
  FService := TTaskService.Create(TApiClient.Create(FTransport, Store), FListZone);
end;

function TPeriodServiceTests.Query: TTaskQuery;
begin
  Result := QueryWith(PeriodOf('2026-12-01', '2026-12-31'));
end;

function TPeriodServiceTests.Url(Index: Integer): string;
begin
  Result := FTransport.Request(Index).Url;
end;

procedure TPeriodServiceTests.NoPeriod_SendsNoZone;
begin
  FService.List(TTaskQuery.Initial);
  Assert.DoesNotContain(Url(0), 'timeZone');
end;

procedure TPeriodServiceTests.Period_SendsTheZoneOfTheDevice;
begin
  FService.List(Query);
  Assert.EndsWith('&dateTo=2026-12-31&timeZone=America%2FSao_Paulo', Url(0));
  Assert.IsFalse(FListZone.IsUtcFallback);
end;

procedure TPeriodServiceTests.UnknownZone_IsRepeatedOnceInUtcAndRemembered;
begin
  FRefusedZone := 'America%2FSao_Paulo';
  FService.List(Query);
  Assert.EndsWith('&timeZone=UTC', Url(1));
  Assert.IsTrue(FListZone.IsUtcFallback);
  FService.List(Query);
  Assert.EndsWith('&timeZone=UTC', Url(2));
  Assert.AreEqual(3, FTransport.Count(''));
end;

procedure TPeriodServiceTests.UtcRefusedToo_IsAFailureAfterOneRepeat;
begin
  FRefusedZone := 'America%2FSao_Paulo';
  FService.List(Query);
  FRefusedZone := 'UTC';
  Assert.WillRaise(
    procedure
    begin
      FService.List(Query);
    end, EApiFailure);
  Assert.AreEqual(3, FTransport.Count(''));
end;

procedure TPeriodServiceTests.OtherRefusal_IsNotRepeated;
begin
  FRefusedZone := 'America%2FSao_Paulo';
  FRefusedField := 'dateTo';
  Assert.WillRaise(
    procedure
    begin
      FService.List(Query);
    end, EApiFailure);
  Assert.AreEqual(1, FTransport.Count(''));
  Assert.IsFalse(FListZone.IsUtcFallback);
end;

procedure TPeriodServiceTests.NoDeviceZone_SendsUtc;
begin
  Compose('');
  FService.List(Query);
  Assert.EndsWith('&timeZone=UTC', Url(0));
  Assert.IsTrue(FListZone.IsUtcFallback);
end;

{ TPeriodReportTests }

procedure TPeriodReportTests.Setup;
begin
  Compose('America/Sao_Paulo');
end;

procedure TPeriodReportTests.Compose(const DeviceZone: string);
var
  Services: TReportServices;
  Files: TFakeReportFiles;
  Device: TFakeDeviceZone;
  Notifier: TFakeNotifier;
begin
  FService := TFakeReportService.Create;
  FView := TFakeReportView.Create;
  FRunner := TFakeRunner.Create;
  Files := TFakeReportFiles.Create;
  Device := TFakeDeviceZone.Create(DeviceZone);
  Notifier := TFakeNotifier.Create;
  FKeep := [FService, FView, FRunner, Files, Device, Notifier];
  FScreen := TTaskFilters.Create;
  Services.Reports := FService;
  Services.Files := Files;
  Services.DeviceZone := Device;
  FController := TTaskReportController.Create(Services, FRunner, Notifier, FScreen);
  FController.Attach(FView);
end;

procedure TPeriodReportTests.TearDown;
begin
  FRunner.Discard;
  FController.Detach;
  FController := nil;
  FScreen := nil;
  FKeep := nil;
end;

procedure TPeriodReportTests.PickScreenDays(const DateFrom, DateTo: string);
begin
  FScreen.TypeDate(peFrom, Day(DateFrom));
  FScreen.TypeDate(peTo, Day(DateTo));
end;

procedure TPeriodReportTests.Show_TakesThePeriodOnScreen_EvenWaiting;
begin
  FScreen.TypeDateField(dfFinished);
  PickScreenDays('2026-12-01', '2026-12-31');
  FController.Show;
  Assert.IsTrue(FView.Period.Period.DateField = dfFinished);
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = Day('2026-12-01'));
  Assert.IsTrue(FView.Period.Period.Days[peTo] = Day('2026-12-31'));
  Assert.AreEqual('', FView.Period.Error);
end;

procedure TPeriodReportTests.Show_WrongPeriod_ShowsItsErrorOnOpening;
begin
  PickScreenDays('2026-12-20', '2026-12-01');
  FController.Show;
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
end;

procedure TPeriodReportTests.Show_HalfTypedDay_GoesAsNoDate;
begin
  PickScreenDays('0202-12-01', '2026-12-31');
  FController.Show;
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = NoDate);
  Assert.IsTrue(FView.Period.Period.Days[peTo] = Day('2026-12-31'));
end;

procedure TPeriodReportTests.Show_ImpossibleDay_GoesAsNoDateWithoutError;
begin
  PickScreenDays('1000-01-01', '2026-12-31');
  FController.Show;
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = NoDate);
  Assert.IsTrue(FView.Period.Period.Days[peTo] = Day('2026-12-31'));
  Assert.AreEqual('', FView.Period.Error);
end;

// Typed on the report itself, the day is on screen: it is said to be wrong, not dropped.
procedure TPeriodReportTests.Generate_ImpossibleDay_ShowsItsError;
begin
  FController.Show;
  FController.TypeDate(peFrom, Day('1000-01-01'));
  FController.Generate;
  Assert.AreEqual(0, FService.Downloads);
  Assert.AreEqual(STextValidationPeriodStart, FView.Period.Error);
end;

procedure TPeriodReportTests.Generate_HalfTypedDay_CountsAsNoDateAndIsShownEmpty;
begin
  FController.Show;
  FController.TypeDate(peFrom, Day('2026-12-01'));
  FController.SettlePeriod;
  FController.TypeDate(peFrom, Day('0202-12-01'));
  FController.Generate;
  Assert.AreEqual(1, FService.Downloads);
  Assert.IsTrue(FService.Query.Period.Days[peFrom] = NoDate);
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = NoDate);
end;

procedure TPeriodReportTests.FailAGeneration;
var
  Error: TFieldError;
begin
  Error.Field := 'dateFrom';
  Error.Message := 'refused';
  FService.Failure := TApiFailure.Http(400, 'Validation failed.', [Error]);
  FController.Show;
  FController.Generate;
  Assert.AreEqual('refused', FView.Errors[rfDateFrom]);
  FView.Banner := 'refused';
end;

procedure TPeriodReportTests.TypedDay_DropsTheMessagesAndIsShown;
begin
  FailAGeneration;
  FController.TypeDate(peFrom, Day('2026-12-01'));
  Assert.AreEqual('', FView.Errors[rfDateFrom]);
  Assert.AreEqual('', FView.Banner);
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = Day('2026-12-01'));
end;

procedure TPeriodReportTests.DateField_DropsTheMessagesAndIsShown;
begin
  FailAGeneration;
  FController.SetDateField(dfFinished);
  Assert.AreEqual('', FView.Errors[rfDateFrom]);
  Assert.AreEqual('', FView.Banner);
  Assert.IsTrue(FView.Period.Period.DateField = dfFinished);
end;

procedure TPeriodReportTests.EndOfTheWait_WhenTheScreenIsNotReady_DoesNothing;
begin
  FView.Period.Error := 'untouched';
  FController.SettlePeriod;
  Assert.AreEqual('untouched', FView.Period.Error);
  FController.Show;
  FRunner.Deferred := True;
  FController.Generate;
  FView.Period.Error := 'untouched';
  FController.SettlePeriod;
  Assert.AreEqual('untouched', FView.Period.Error);
end;

procedure TPeriodReportTests.Generate_WrongPeriod_AsksNothingAndFocusesTheFirstWrongDay;
begin
  PickScreenDays('2026-12-01', '2100-01-01');
  FController.Show;
  FController.Generate;
  Assert.AreEqual(0, FService.Downloads);
  Assert.AreEqual(IntToStr(Ord(rfDateTo)), FView.Focused);
  Assert.IsFalse(FView.Generating);
  FController.TypeDate(peFrom, Day('2026-12-20'));
  FController.TypeDate(peTo, Day('2026-12-01'));
  FController.Generate;
  Assert.AreEqual(0, FService.Downloads);
  Assert.AreEqual(IntToStr(Ord(rfDateFrom)), FView.Focused);
  Assert.AreEqual(STextValidationPeriodOrder, FView.Period.Error);
end;

procedure TPeriodReportTests.Generate_SendsThePeriodShown;
begin
  FController.Show;
  FController.SetDateField(dfFinished);
  FController.TypeDate(peFrom, Day('2026-12-01'));
  FController.Generate;
  Assert.IsTrue(FService.Query.Period.DateField = dfFinished);
  Assert.IsTrue(FService.Query.Period.Days[peFrom] = Day('2026-12-01'));
end;

procedure TPeriodReportTests.PeriodChanges_StayInTheReport;
begin
  FController.Show;
  FController.TypeDate(peFrom, Day('2026-12-01'));
  FController.SettlePeriod;
  Assert.IsFalse(FScreen.PeriodState.Period.HasDate);
end;

procedure TPeriodReportTests.ClearDate_EmptiesThatFieldOnly;
begin
  PickScreenDays('2026-12-20', '2026-12-01');
  FController.Show;
  FController.ClearDate(peTo);
  Assert.IsTrue(FView.Period.Period.Days[peTo] = NoDate);
  Assert.IsTrue(FView.Period.Period.Days[peFrom] = Day('2026-12-20'));
  Assert.AreEqual('', FView.Period.Error);
end;

procedure TPeriodReportTests.Generate_ApiErrorOfThePeriod_GoesToItsField(const Name,
  Expected: string);
var
  Error: TFieldError;
  Field: TReportField;
begin
  Field := TRttiEnumerationType.GetValue<TReportField>(Expected);
  Error.Field := Name;
  Error.Message := 'refused';
  FService.Failure := TApiFailure.Http(400, 'Validation failed.', [Error]);
  FController.Show;
  FController.Generate;
  Assert.AreEqual('refused', FView.Errors[Field]);
  Assert.AreEqual(IntToStr(Ord(Field)), FView.Focused);
  Assert.AreEqual('', FView.Banner);
end;

procedure TPeriodReportTests.Note_IsNeverShownOnTheReport;
begin
  FController.Detach;
  Compose('');
  PickScreenDays('2026-12-01', '');
  FController.Show;
  Assert.AreEqual('', FView.Period.Note);
end;

initialization
  TDUnitX.RegisterTestFixture(TPeriodModelTests);
  TDUnitX.RegisterTestFixture(TPeriodFiltersTests);
  TDUnitX.RegisterTestFixture(TPeriodListTests);
  TDUnitX.RegisterTestFixture(TPeriodBoardTests);
  TDUnitX.RegisterTestFixture(TPeriodScreenTests);
  TDUnitX.RegisterTestFixture(TPeriodServiceTests);
  TDUnitX.RegisterTestFixture(TPeriodReportTests);

end.
