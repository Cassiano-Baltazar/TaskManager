unit TaskReportRulesTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTaskReportRulesTests = class
  public
    [Test]
    procedure ReadReportQuery_TakesFiltersAndOrderAndReadsOneTaskMoreThanTheLimit;
    [Test]
    procedure ReadReportQuery_IgnoresThePaging;
    [Test]
    procedure ReadReportQuery_InvalidFilters_AreAppended;
    [Test]
    procedure ReadTimeZone_NotSent_IsUtc;
    [Test]
    procedure ReadTimeZone_Unknown_IsAFieldError;
    [Test]
    procedure CheckReportLimit_UpToTheLimit_Passes;
    [Test]
    procedure CheckReportLimit_AboveTheLimit_IsUnprocessable;
    [Test]
    procedure CountTasks_CountsByStatusAndPriority;
    [Test]
    procedure CleanReportText_ControlCharacters_BecomeSpaces;
    [Test]
    procedure CleanReportText_SeparatorsAndDirectionMarks_BecomeSpaces;
    [Test]
    procedure CleanReportText_AnyScript_IsKept;
  end;

implementation

uses
  System.SysUtils, TaskEntity, TaskReportEntity, ApiErrors, TimeZones, TaskReportRules, Fakes;

function Params(const ASearch, AStatus, APriority, ASortBy, ADirection: string): TTaskListParams;
begin
  Result := Default(TTaskListParams);
  Result.Search := ASearch;
  Result.Status := AStatus;
  Result.Priority := APriority;
  Result.SortBy := ASortBy;
  Result.SortDirection := ADirection;
end;

procedure TTaskReportRulesTests.ReadReportQuery_TakesFiltersAndOrderAndReadsOneTaskMoreThanTheLimit;
var
  LErrors: TArray<TFieldError>;
  LQuery: TTaskQuery;
begin
  LErrors := nil;
  LQuery := ReadReportQuery(Params(' demo ', '1', '2', 'priority', 'asc'), LErrors);

  Assert.AreEqual<Integer>(0, Length(LErrors));
  Assert.AreEqual('demo', LQuery.Search);
  Assert.IsTrue(LQuery.HasStatus and (LQuery.Status = tsDoing));
  Assert.IsTrue(LQuery.HasPriority and (LQuery.Priority = tpHigh));
  Assert.IsTrue((LQuery.SortBy = sfPriority) and not LQuery.Descending);
  Assert.AreEqual(1, LQuery.PageIndex);
  Assert.AreEqual(1001, LQuery.PageSize);
end;

procedure TTaskReportRulesTests.ReadReportQuery_IgnoresThePaging;
var
  LErrors: TArray<TFieldError>;
  LParams: TTaskListParams;
  LQuery: TTaskQuery;
begin
  LParams := Params('', '', '', '', '');
  LParams.PageIndex := 'x';
  LParams.PageSize := '5000';
  LErrors := nil;

  LQuery := ReadReportQuery(LParams, LErrors);

  Assert.AreEqual<Integer>(0, Length(LErrors));
  Assert.AreEqual(1001, LQuery.PageSize);
  Assert.IsTrue(LQuery.Descending);
end;

procedure TTaskReportRulesTests.ReadReportQuery_InvalidFilters_AreAppended;
var
  LErrors: TArray<TFieldError>;
begin
  LErrors := nil;
  ReadReportQuery(Params(StringOfChar('a', 101), '3', 'x', 'id', 'up'), LErrors);

  Assert.AreEqual<Integer>(5, Length(LErrors));
  Assert.AreEqual('search', LErrors[0].Field);
  Assert.AreEqual('sortDirection', LErrors[4].Field);
end;

procedure TTaskReportRulesTests.ReadTimeZone_NotSent_IsUtc;
var
  LErrors: TArray<TFieldError>;
  LZones: ITimeZones;
begin
  LZones := TFakeTimeZones.Create;
  LErrors := nil;

  Assert.AreEqual('UTC', ReadTimeZone('', LZones, LErrors).Name);
  Assert.AreEqual<Integer>(0, Length(LErrors));
end;

procedure TTaskReportRulesTests.ReadTimeZone_Unknown_IsAFieldError;
var
  LErrors: TArray<TFieldError>;
  LZones: ITimeZones;
begin
  LZones := TFakeTimeZones.Create;
  LErrors := nil;

  ReadTimeZone('Mars/Phobos', LZones, LErrors);

  Assert.AreEqual<Integer>(1, Length(LErrors));
  Assert.AreEqual('timeZone', LErrors[0].Field);
  Assert.AreEqual('Time zone is not known.', LErrors[0].Message);
end;

procedure TTaskReportRulesTests.CheckReportLimit_UpToTheLimit_Passes;
begin
  Assert.WillNotRaise(
    procedure
    begin
      CheckReportLimit(0);
      CheckReportLimit(1000);
    end);
end;

procedure TTaskReportRulesTests.CheckReportLimit_AboveTheLimit_IsUnprocessable;
begin
  Assert.WillRaiseWithMessage(
    procedure
    begin
      CheckReportLimit(1001);
    end, EUnprocessable,
    'The report is limited to 1000 tasks. Use the search or the filters to narrow it down, and try again.');
end;

procedure TTaskReportRulesTests.CountTasks_CountsByStatusAndPriority;
var
  LTasks: TArray<TTaskItem>;
  LTotals: TTaskTotals;
  I: Integer;
begin
  SetLength(LTasks, 6);
  for I := 0 to High(LTasks) do
  begin
    LTasks[I] := Default(TTaskItem);
    LTasks[I].Status := TTaskStatus(I mod 2);
    LTasks[I].Priority := TTaskPriority(I mod 3);
  end;
  LTasks[0].Priority := tpHigh;

  LTotals := CountTasks(LTasks);

  Assert.AreEqual(6, LTotals.Total);
  Assert.AreEqual(3, LTotals.ByStatus[tsToDo]);
  Assert.AreEqual(3, LTotals.ByStatus[tsDoing]);
  Assert.AreEqual(0, LTotals.ByStatus[tsDone]);
  Assert.AreEqual(1, LTotals.ByPriority[tpLow]);
  Assert.AreEqual(2, LTotals.ByPriority[tpMedium]);
  Assert.AreEqual(3, LTotals.ByPriority[tpHigh]);
end;

procedure TTaskReportRulesTests.CleanReportText_ControlCharacters_BecomeSpaces;
begin
  Assert.AreEqual('a b  c', CleanReportText('a'#9'b'#13#10'c'));
  Assert.AreEqual('a b c d', CleanReportText('a'#0'b'#$7F'c' + Char($85) + 'd'));
end;

procedure TTaskReportRulesTests.CleanReportText_SeparatorsAndDirectionMarks_BecomeSpaces;
const
  MARKS: array[0..13] of Char = (#$2028, #$2029, #$061C, #$200E, #$200F, #$202A, #$202B, #$202C, #$202D, #$202E,
    #$2066, #$2067, #$2068, #$2069);
var
  LMark: Char;
begin
  for LMark in MARKS do
    Assert.AreEqual('a b', CleanReportText('a' + LMark + 'b'), IntToHex(Ord(LMark), 4));
end;

procedure TTaskReportRulesTests.CleanReportText_AnyScript_IsKept;
const
  // Accents, Hebrew, an emoji joined by U+200D and a no-break space.
  TEXT = 'a'#$00E7#$00E3'o '#$05E9#$05DC' '#$D83D#$DC68#$200D#$D83D#$DC69#$00A0'z';
begin
  Assert.AreEqual(TEXT, CleanReportText(TEXT));
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskReportRulesTests);

end.
