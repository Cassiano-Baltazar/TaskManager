unit TaskReportLayoutTests;

interface

uses
  System.SysUtils, DUnitX.TestFramework, TaskEntity, TaskReportEntity, TaskReportLayout;

type
  [TestFixture]
  TTaskReportLayoutTests = class
  private
    FData: TTaskReportData;
    function Build: TArray<TReportPage>;
    function Count(const APage: TReportPage; const AText: string): Integer;
    function PageTexts(const APage: TReportPage): string;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure FirstPage_HasTitleWhenWhoAndZone;
    [Test]
    procedure FiltersLine_NamesFiltersSortAndSearch;
    [Test]
    procedure FiltersLine_WithoutSearch_DoesNotMentionIt;
    [Test]
    [TestCase('BothDays', 'dfFinished|2026-12-01|2026-12-31|Finished: 1 Dec 2026 to 31 Dec 2026', '|')]
    [TestCase('SameDayTwice', 'dfFinished|2026-12-01|2026-12-01|Finished: 1 Dec 2026', '|')]
    [TestCase('OnlyTheFirst', 'dfFinished|2026-12-01||Finished: from 1 Dec 2026', '|')]
    [TestCase('OnlyTheLast', 'dfFinished||2026-12-31|Finished: up to 31 Dec 2026', '|')]
    [TestCase('ByCreation', 'dfCreated|2026-12-01|2026-12-31|Created: 1 Dec 2026 to 31 Dec 2026', '|')]
    procedure FiltersLine_NamesThePeriodBeforeTheSearch(AField: TTaskDateField; const AFirstDay, ALastDay,
      AExpected: string);
    [Test]
    [TestCase('Newest', 'sfCreated|True|Newest first', '|')]
    [TestCase('Oldest', 'sfCreated|False|Oldest first', '|')]
    [TestCase('HighToLow', 'sfPriority|True|Priority: high to low', '|')]
    [TestCase('LowToHigh', 'sfPriority|False|Priority: low to high', '|')]
    [TestCase('ZToA', 'sfDescription|True|Description: Z to A', '|')]
    [TestCase('AToZ', 'sfDescription|False|Description: A to Z', '|')]
    procedure FiltersLine_NamesTheSort(AField: TTaskSortField; ADescending: Boolean; const ALabel: string);
    [Test]
    procedure Summary_CountsIncludingZeros;
    [Test]
    procedure Summary_OneTask_IsSingular;
    [Test]
    procedure Row_HasWordsAndDates;
    [Test]
    procedure NoTasks_SaysSoInPlaceOfTheTable;
    [Test]
    procedure ManyTasks_RepeatTheHeaderAndNumberEveryPage;
    [Test]
    procedure ManyTasks_KeepTheirOrderAndNeverSplitARow;
    [Test]
    procedure LongDescription_WrapsWithoutLosingText;
    [Test]
    procedure EveryItem_StaysInsideTheMargins;
  end;

implementation

uses
  System.DateUtils, System.StrUtils, Fakes;

const
  PAGE_HEIGHT = 842;
  MARGIN = 36;
  PRINTABLE_RIGHT = 595 - MARGIN;

procedure TTaskReportLayoutTests.Setup;
begin
  FData := Default(TTaskReportData);
  FData.GeneratedAt := EncodeDateTime(2026, 12, 28, 14, 5, 0, 0);
  FData.UserName := 'maria';
  FData.TimeZoneName := 'America/Sao_Paulo';
  FData.Query.Descending := True;
end;

function TTaskReportLayoutTests.Build: TArray<TReportPage>;
begin
  Result := BuildReportPages(FData, TFakeTextMeasurer.Create);
end;

function TTaskReportLayoutTests.Count(const APage: TReportPage; const AText: string): Integer;
var
  LItem: TReportItem;
begin
  Result := 0;
  for LItem in APage do
    if (LItem.Kind = riText) and (LItem.Text = AText) then
      Inc(Result);
end;

function TTaskReportLayoutTests.PageTexts(const APage: TReportPage): string;
var
  LItem: TReportItem;
begin
  Result := '';
  for LItem in APage do
    if LItem.Kind = riText then
      Result := Result + LItem.Text + #10;
end;

function Tasks(ACount: Integer): TArray<TTaskItem>;
var
  I: Integer;
begin
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    Result[I] := Default(TTaskItem);
    Result[I].Description := 'task ' + (I + 1).ToString;
    Result[I].Created := EncodeDateTime(2026, 12, 26, 9, 10, 0, 0);
  end;
end;

procedure TTaskReportLayoutTests.FirstPage_HasTitleWhenWhoAndZone;
var
  LPage: TReportPage;
begin
  LPage := Build[0];

  Assert.AreEqual(1, Count(LPage, 'Task report'));
  Assert.AreEqual(1, Count(LPage, 'TaskManager'));
  Assert.AreEqual(1, Count(LPage, 'Generated 28 Dec 2026, 14:05 by maria  |  Time zone: America/Sao_Paulo'));
end;

procedure TTaskReportLayoutTests.FiltersLine_NamesFiltersSortAndSearch;
begin
  FData.Query.HasStatus := True;
  FData.Query.Status := tsDoing;
  FData.Query.SortBy := sfPriority;
  FData.Query.Search := 'demo';

  Assert.AreEqual(1,
    Count(Build[0], 'Status: Doing  |  Priority: All  |  Sort by: Priority: high to low  |  Search: "demo"'));
end;

procedure TTaskReportLayoutTests.FiltersLine_WithoutSearch_DoesNotMentionIt;
begin
  FData.Query.HasPriority := True;
  FData.Query.Priority := tpMedium;

  Assert.AreEqual(1, Count(Build[0], 'Status: All  |  Priority: Medium  |  Sort by: Newest first'));
end;

procedure TTaskReportLayoutTests.FiltersLine_NamesThePeriodBeforeTheSearch(AField: TTaskDateField;
  const AFirstDay, ALastDay, AExpected: string);
begin
  FData.Query.Period.Field := AField;
  FData.Query.Period.HasFirstDay := AFirstDay <> '';
  if FData.Query.Period.HasFirstDay then
    FData.Query.Period.FirstDay := ISO8601ToDate(AFirstDay);
  FData.Query.Period.HasLastDay := ALastDay <> '';
  if FData.Query.Period.HasLastDay then
    FData.Query.Period.LastDay := ISO8601ToDate(ALastDay);
  FData.Query.Search := 'demo';

  Assert.AreEqual(1, Count(Build[0],
    'Status: All  |  Priority: All  |  Sort by: Newest first  |  ' + AExpected + '  |  Search: "demo"'));
end;

procedure TTaskReportLayoutTests.FiltersLine_NamesTheSort(AField: TTaskSortField; ADescending: Boolean;
  const ALabel: string);
begin
  FData.Query.SortBy := AField;
  FData.Query.Descending := ADescending;

  Assert.Contains(PageTexts(Build[0]), 'Sort by: ' + ALabel);
end;

procedure TTaskReportLayoutTests.Summary_CountsIncludingZeros;
var
  LPage: TReportPage;
begin
  FData.Totals.Total := 23;
  FData.Totals.ByStatus[tsToDo] := 20;
  FData.Totals.ByStatus[tsDone] := 3;
  FData.Totals.ByPriority[tpHigh] := 23;

  LPage := Build[0];

  Assert.AreEqual(1, Count(LPage, 'Total: 23 tasks'));
  Assert.AreEqual(1, Count(LPage, 'Status: To do 20  |  Doing 0  |  Done 3'));
  Assert.AreEqual(1, Count(LPage, 'Priority: Low 0  |  Medium 0  |  High 23'));
end;

procedure TTaskReportLayoutTests.Summary_OneTask_IsSingular;
begin
  FData.Totals.Total := 1;

  Assert.AreEqual(1, Count(Build[0], 'Total: 1 task'));
end;

procedure TTaskReportLayoutTests.Row_HasWordsAndDates;
var
  LPage: TReportPage;
begin
  FData.Tasks := Tasks(2);
  FData.Tasks[0].Priority := tpHigh;
  FData.Tasks[0].Status := tsDoing;
  FData.Tasks[1].Status := tsDone;
  FData.Tasks[1].IsFinished := True;
  FData.Tasks[1].Finished := EncodeDateTime(2026, 1, 5, 23, 45, 0, 0);

  LPage := Build[0];

  Assert.AreEqual(1, Count(LPage, 'High'));
  Assert.AreEqual(1, Count(LPage, 'Doing'));
  Assert.AreEqual(2, Count(LPage, '26 Dec 2026, 09:10'));
  Assert.AreEqual(1, Count(LPage, '5 Jan 2026, 23:45'));
  Assert.AreEqual(1, Count(LPage, '-'));
end;

procedure TTaskReportLayoutTests.NoTasks_SaysSoInPlaceOfTheTable;
var
  LPages: TArray<TReportPage>;
begin
  LPages := Build;

  Assert.AreEqual<Integer>(1, Length(LPages));
  Assert.AreEqual(1, Count(LPages[0], 'No tasks match these filters.'));
  Assert.AreEqual(0, Count(LPages[0], 'Description'));
  Assert.AreEqual(1, Count(LPages[0], 'Page 1 of 1'));
end;

procedure TTaskReportLayoutTests.ManyTasks_RepeatTheHeaderAndNumberEveryPage;
var
  LPages: TArray<TReportPage>;
  I: Integer;
begin
  FData.Tasks := Tasks(100);

  LPages := Build;

  Assert.IsTrue(Length(LPages) > 2);
  for I := 0 to High(LPages) do
  begin
    Assert.AreEqual(1, Count(LPages[I], 'Description'));
    Assert.AreEqual(1, Count(LPages[I], 'Finished'));
    Assert.AreEqual(1, Count(LPages[I], Format('Page %d of %d', [I + 1, Length(LPages)])));
    Assert.AreEqual<Integer>(Ord(I = 0), Count(LPages[I], 'Task report'));
  end;
end;

procedure TTaskReportLayoutTests.ManyTasks_KeepTheirOrderAndNeverSplitARow;
var
  LPage: TReportPage;
  LItem: TReportItem;
  LNext: Integer;
  LLast: Single;
begin
  FData.Tasks := Tasks(100);
  for LNext := 0 to High(FData.Tasks) do
    FData.Tasks[LNext].Description := 'first' + LNext.ToString + ' ' + DupeString('abcd ', 12) + 'last' +
      LNext.ToString;

  LNext := 0;
  for LPage in Build do
  begin
    for LItem in LPage do
      if (LItem.Kind = riText) and StartsText('first', LItem.Text) then
      begin
        Assert.StartsWith('first' + LNext.ToString + ' ', LItem.Text);
        LLast := LItem.Y;
        Inc(LNext);
        Assert.IsTrue(PageTexts(LPage).Contains('last' + (LNext - 1).ToString), 'split row ' + LNext.ToString);
        Assert.IsTrue(LLast < PAGE_HEIGHT - MARGIN);
      end;
  end;
  Assert.AreEqual(100, LNext);
end;

procedure TTaskReportLayoutTests.LongDescription_WrapsWithoutLosingText;
const
  // Where the texts of the description column start: the margin and the padding of the cell.
  DESCRIPTION_LEFT = MARGIN + 4;
var
  LItem: TReportItem;
  LLines: TArray<string>;
  LPrevious: Single;
begin
  FData.Tasks := Tasks(1);
  FData.Tasks[0].Description := 'alpha bravo charlie delta echo foxtrot golf hotel india juliett kilo lima mike ' +
    'november oscar papa quebec romeo sierra tango uniform victor whiskey xray yankee zulu';

  LLines := nil;
  LPrevious := 0;
  for LItem in Build[0] do
    if (LItem.Kind = riText) and (LItem.X = DESCRIPTION_LEFT) and not LItem.Font.Bold then
    begin
      Assert.IsTrue(LItem.Y > LPrevious);
      LPrevious := LItem.Y;
      LLines := LLines + [LItem.Text];
    end;

  Assert.IsTrue(Length(LLines) >= 3);
  Assert.AreEqual(FData.Tasks[0].Description, string.Join(' ', LLines));
end;

procedure TTaskReportLayoutTests.EveryItem_StaysInsideTheMargins;
var
  LPage: TReportPage;
  LItem: TReportItem;
  LRight: Single;
  LMeasurer: ITextMeasurer;
begin
  FData.Tasks := Tasks(80);
  FData.Tasks[0].Description := StringOfChar('W', 100);
  FData.Query.Search := StringOfChar('s', 100);
  FData.UserName := StringOfChar('u', 100);
  LMeasurer := TFakeTextMeasurer.Create;

  for LPage in BuildReportPages(FData, LMeasurer) do
    for LItem in LPage do
    begin
      LRight := LItem.X + LItem.Width;
      if LItem.Kind = riText then
        LRight := LItem.X + LMeasurer.TextWidth(LItem.Text, LItem.Font);
      Assert.IsTrue((LItem.X >= MARGIN) and (LRight <= PRINTABLE_RIGHT + 0.01), LItem.Text);
      Assert.IsTrue((LItem.Y >= MARGIN) and (LItem.Y <= PAGE_HEIGHT - MARGIN), LItem.Text);
    end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskReportLayoutTests);

end.
