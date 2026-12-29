unit TaskReportPdfTests;

// The real PDF: what needs mORMot and the fonts of Windows. The content and places are tested on the layout.

interface

uses
  System.SysUtils, DUnitX.TestFramework, TaskEntity, TaskReportEntity, TaskReportPdf;

type
  [TestFixture]
  TTaskReportPdfTests = class
  private
    FRenderer: ITaskReportRenderer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Render_NoTasks_IsAWholeOnePagePdf;
    [Test]
    procedure Render_ManyTasks_HasTheHeaderAndTheNumberOnEveryPage;
    [Test]
    procedure Render_WritesTheUserNameAndTheTexts;
    [Test]
    procedure Render_LongDescription_ShowsAllOfItOnFourLines;
    [Test]
    procedure Render_PriorityAndStatus_AreDrawnInTheirColors;
    [Test]
    procedure Render_RightToLeftText_IsDrawnInVisualOrder;
    [Test]
    procedure Render_CharactersArialLacks_AreDrawnAsBoxes;
    [Test]
    procedure Render_FileProperties_HaveTheTimesInUtc;
    [Test]
    procedure Render_DoesNotChangeTheDataOfTheCaller;
    [Test]
    procedure Render_TextOfAnyScript_Succeeds;
    [Test]
    procedure Render_FromManyThreads_GivesTheSamePages;
  end;

implementation

uses
  Winapi.Windows, System.Classes, System.StrUtils, System.SyncObjs, System.DateUtils, System.RegularExpressions,
  PdfReading;

function ReportData(ACount: Integer): TTaskReportData;
var
  I: Integer;
begin
  Result := Default(TTaskReportData);
  Result.GeneratedAt := EncodeDate(2026, 12, 28) + EncodeTime(14, 5, 0, 0);
  Result.UserName := 'maria';
  Result.TimeZoneName := 'UTC';
  Result.Totals.Total := ACount;
  SetLength(Result.Tasks, ACount);
  for I := 0 to ACount - 1 do
  begin
    Result.Tasks[I] := Default(TTaskItem);
    Result.Tasks[I].Description := 'task ' + (I + 1).ToString;
    Result.Tasks[I].Created := Result.GeneratedAt;
  end;
end;

function Occurrences(const AText, APart: string): Integer;
var
  LAt: Integer;
begin
  Result := 0;
  LAt := PosEx(APart, AText);
  while LAt > 0 do
  begin
    Inc(Result);
    LAt := PosEx(APart, AText, LAt + Length(APart));
  end;
end;

// The glyph numbers of Arial for a text, as the pages write them.
function GlyphsHex(const AText: string): string;
var
  LContext: HDC;
  LFont: HFONT;
  LGlyphs: TArray<Word>;
  LGlyph: Word;
begin
  LContext := CreateCompatibleDC(0);
  LFont := CreateFont(0, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
    DEFAULT_QUALITY, DEFAULT_PITCH, 'Arial');
  try
    SelectObject(LContext, LFont);
    SetLength(LGlyphs, Length(AText));
    GetGlyphIndices(LContext, PChar(AText), Length(AText), PWord(LGlyphs), 0);
  finally
    DeleteDC(LContext);
    DeleteObject(LFont);
  end;
  Result := '';
  for LGlyph in LGlyphs do
    Result := Result + IntToHex(LGlyph, 4);
end;

procedure TTaskReportPdfTests.Setup;
begin
  FRenderer := TMormotTaskReportRenderer.Create;
end;

procedure TTaskReportPdfTests.TearDown;
begin
  FRenderer := nil;
end;

procedure TTaskReportPdfTests.Render_NoTasks_IsAWholeOnePagePdf;
var
  LPdf: TBytes;
begin
  LPdf := FRenderer.Render(ReportData(0));

  Assert.IsTrue(IsWholePdf(LPdf));
  Assert.AreEqual(1, PdfPageCount(LPdf));
  Assert.Contains(PdfText(LPdf), 'No tasks match these filters.');
end;

procedure TTaskReportPdfTests.Render_ManyTasks_HasTheHeaderAndTheNumberOnEveryPage;
var
  LPdf: TBytes;
  LPages: Integer;
  LText: string;
begin
  LPdf := FRenderer.Render(ReportData(100));

  Assert.IsTrue(IsWholePdf(LPdf));
  LPages := PdfPageCount(LPdf);
  Assert.IsTrue(LPages > 2);
  LText := PdfText(LPdf);
  Assert.AreEqual(LPages, Occurrences(LText, 'Description'#10));
  Assert.Contains(LText, Format('Page %d of %0:d', [LPages]));
  Assert.Contains(LText, 'task 100'#10);
end;

procedure TTaskReportPdfTests.Render_WritesTheUserNameAndTheTexts;
var
  LText: string;
begin
  LText := PdfText(FRenderer.Render(ReportData(1)));

  Assert.Contains(LText, 'Generated 28 Dec 2026, 14:05 by maria  |  Time zone: UTC');
  Assert.Contains(LText, 'Total: 1 task');
end;

// 100 times the widest letter: 27 of them fit the column in Arial 9.
procedure TTaskReportPdfTests.Render_LongDescription_ShowsAllOfItOnFourLines;
var
  LData: TTaskReportData;
  LLine: TMatch;
  LShown: string;
  LLines: Integer;
begin
  LData := ReportData(1);
  LData.Tasks[0].Description := StringOfChar('W', 100);

  LShown := '';
  LLines := 0;
  for LLine in TRegEx.Matches(PdfText(FRenderer.Render(LData)), '^W+$', [roMultiLine]) do
  begin
    LShown := LShown + LLine.Value;
    Inc(LLines);
  end;

  Assert.AreEqual(4, LLines);
  Assert.AreEqual(LData.Tasks[0].Description, LShown);
end;

procedure TTaskReportPdfTests.Render_PriorityAndStatus_AreDrawnInTheirColors;

  // The fill color in force when a word is shown.
  function ColorOf(const AContent, AWord: string): string;
  begin
    Result := TRegEx.Match(AContent, '([\d.]+ [\d.]+ [\d.]+) rg\s+(?:/F\d+ \d+ Tf\s+)?BT\s+[\d.]+ [\d.]+ Td\s+\(' +
      AWord + '\) Tj').Groups[1].Value;
  end;

var
  LData: TTaskReportData;
  LContent: string;
begin
  LData := ReportData(1);
  LData.Tasks[0].Priority := tpHigh;
  LData.Tasks[0].Status := tsDoing;

  LContent := PdfContent(FRenderer.Render(LData));

  Assert.AreEqual('0.6 0.11 0.11', ColorOf(LContent, 'High'), 'red');
  Assert.AreEqual('0.12 0.25 0.69', ColorOf(LContent, 'Doing'), 'blue');
end;

procedure TTaskReportPdfTests.Render_RightToLeftText_IsDrawnInVisualOrder;
const
  ALEF = #$05D0;
  BET = #$05D1;
var
  LData: TTaskReportData;
begin
  LData := ReportData(1);
  LData.Tasks[0].Description := ALEF + BET;

  // The first letter of a Hebrew word is the one on the right, so it is drawn last.
  Assert.Contains(PdfContent(FRenderer.Render(LData)), GlyphsHex(BET + ALEF));
end;

procedure TTaskReportPdfTests.Render_CharactersArialLacks_AreDrawnAsBoxes;
const
  CHINESE = #$4F60;
  BOX = #$25A1;
var
  LData: TTaskReportData;
begin
  LData := ReportData(1);
  LData.Tasks[0].Description := CHINESE;
  LData.UserName := CHINESE;
  LData.Query.Search := CHINESE;

  // The task, the user and the search.
  Assert.AreEqual(3, Occurrences(PdfContent(FRenderer.Render(LData)), '<' + GlyphsHex(BOX)));
end;

procedure TTaskReportPdfTests.Render_FileProperties_HaveTheTimesInUtc;
const
  TOLERANCE_MINUTES = 2;
var
  LText: string;
  LName: string;
  LDate: TMatch;
  LWritten: TDateTime;
begin
  LText := TEncoding.ANSI.GetString(FRenderer.Render(ReportData(0)));

  for LName in TArray<string>.Create('CreationDate', 'ModDate') do
  begin
    LDate := TRegEx.Match(LText, '/' + LName + '\s*\(D:(\d{4})(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)Z\)');
    Assert.IsTrue(LDate.Success, LName);
    LWritten := EncodeDateTime(LDate.Groups[1].Value.ToInteger, LDate.Groups[2].Value.ToInteger,
      LDate.Groups[3].Value.ToInteger, LDate.Groups[4].Value.ToInteger, LDate.Groups[5].Value.ToInteger,
      LDate.Groups[6].Value.ToInteger, 0);
    Assert.IsTrue(MinutesBetween(LWritten, TDateTime.NowUTC) <= TOLERANCE_MINUTES, LName + ' ' + LDate.Value);
  end;
end;

procedure TTaskReportPdfTests.Render_DoesNotChangeTheDataOfTheCaller;
var
  LData: TTaskReportData;
begin
  LData := ReportData(1);
  LData.Tasks[0].Description := #$4F60;

  FRenderer.Render(LData);

  Assert.AreEqual(#$4F60, LData.Tasks[0].Description);
end;

procedure TTaskReportPdfTests.Render_TextOfAnyScript_Succeeds;
const
  TEXTS: array[0..6] of string = (
    #$05E9#$05DC#$05D5#$05DD' 123',
    #$0645#$0631#$062D#$0628#$0627,
    'emoji '#$D83D#$DE00' '#$D83D#$DC68#$200D#$D83D#$DC69,
    #$4F60#$597D' '#$0928#$092E#$0938#$094D#$0924#$0947' '#$0E2A#$0E27,
    'lone '#$D83D' surrogate',
    'control '#1#9' characters',
    '(parentheses) \ back');
var
  LData: TTaskReportData;
  I: Integer;
begin
  LData := ReportData(Length(TEXTS));
  for I := 0 to High(TEXTS) do
    LData.Tasks[I].Description := TEXTS[I];
  LData.UserName := TEXTS[0];

  Assert.IsTrue(IsWholePdf(FRenderer.Render(LData)));
end;

procedure TTaskReportPdfTests.Render_FromManyThreads_GivesTheSamePages;
const
  THREAD_COUNT = 8;
  ROUNDS = 4;
var
  LThreads: TArray<TThread>;
  LData: TTaskReportData;
  LExpected, LGood, I: Integer;
begin
  LData := ReportData(100);
  LData.Tasks[0].Description := #$05E9#$05DC#$05D5#$05DD;
  LExpected := PdfPageCount(FRenderer.Render(LData));
  LGood := 0;
  SetLength(LThreads, THREAD_COUNT);
  for I := 0 to High(LThreads) do
  begin
    LThreads[I] := TThread.CreateAnonymousThread(
      procedure
      var
        LRound: Integer;
        LPdf: TBytes;
      begin
        for LRound := 1 to ROUNDS do
        begin
          LPdf := FRenderer.Render(LData);
          if IsWholePdf(LPdf) and (PdfPageCount(LPdf) = LExpected) then
            TInterlocked.Increment(LGood);
        end;
      end);
    LThreads[I].FreeOnTerminate := False;
    LThreads[I].Start;
  end;
  for I := 0 to High(LThreads) do
  begin
    LThreads[I].WaitFor;
    LThreads[I].Free;
  end;

  Assert.AreEqual(THREAD_COUNT * ROUNDS, LGood);
end;

initialization
  TDUnitX.RegisterTestFixture(TTaskReportPdfTests);

end.
