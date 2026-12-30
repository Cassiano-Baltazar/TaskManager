unit TaskReportLayout;

// What goes where on each page of the report (design system, section 4.11). It draws nothing: the measures of the
// text come from the outside, and the result is a list of texts, lines and fills per page.

interface

uses
  TaskReportEntity;

const
  REPORT_TITLE = 'Task report';

type
  TReportFont = record
    Size: Single;
    Bold: Boolean;
  end;

  // $RRGGBB
  TReportColor = Cardinal;

  ITextMeasurer = interface
    ['{E6B20D58-3A91-4C7E-8F24-59A1C3D0B7E6}']
    function TextWidth(const AText: string; const AFont: TReportFont): Single;
  end;

  TReportItemKind = (riText, riLine, riFill);

  // In points from the top left corner of the page. Y is the baseline of a text and the top of a fill.
  TReportItem = record
    Kind: TReportItemKind;
    X, Y: Single;
    Width, Height: Single; // lines and fills
    Text: string;
    Font: TReportFont;
    Color: TReportColor;
  end;

  TReportPage = TArray<TReportItem>;

function BuildReportPages(const AData: TTaskReportData; const AMeasurer: ITextMeasurer): TArray<TReportPage>;

implementation

uses
  System.SysUtils, TaskEntity, TaskRules, TextWrap;

type
  TReportColumn = (rcDescription, rcPriority, rcStatus, rcCreated, rcFinished);

const
  // A4 portrait.
  PAGE_WIDTH = 595;
  PAGE_HEIGHT = 842;
  MARGIN = 36;
  PRINTABLE_WIDTH = PAGE_WIDTH - 2 * MARGIN;
  FOOTER_BASELINE = PAGE_HEIGHT - MARGIN;
  // Where the body ends, clear of the footer.
  BODY_BOTTOM = FOOTER_BASELINE - 18;

  TITLE_SIZE = 18;
  APP_NAME_SIZE = 10;
  TOTAL_SIZE = 11;
  TEXT_SIZE = 9;
  FOOTER_SIZE = 8;

  TITLE_HEIGHT = 22;
  TOTAL_HEIGHT = 15;
  LINE_HEIGHT = 11;
  // The baseline sits this far below the top of a line, as a share of the size of its font.
  BASELINE_RATIO = 0.95;
  CELL_PADDING = 4;
  HAIRLINE = 0.5;

  GAP_SMALL = 2;
  GAP_TITLE = 4;
  GAP_RULE = 8;
  GAP_TABLE = 16;

  COLOR_TEXT = $111827;
  COLOR_MUTED = $4B5563;
  COLOR_BORDER = $D1D5DB;
  COLOR_BORDER_STRONG = $6B7280;
  COLOR_HEADER_FILL = $F3F4F6;
  STATUS_COLORS: array[TTaskStatus] of TReportColor = ($374151, $1E40AF, $166534);
  PRIORITY_COLORS: array[TTaskPriority] of TReportColor = ($475569, $92400E, $991B1B);

  COLUMN_WIDTHS: array[TReportColumn] of Integer = (239, 52, 48, 92, 92);
  COLUMN_LABELS: array[TReportColumn] of string = ('Description', 'Priority', 'Status', 'Created', 'Finished');

  APP_NAME = 'TaskManager';
  SEPARATOR = '  |  ';
  ALL_LABEL = 'All';
  NO_DATE = '-';
  NO_TASKS = 'No tasks match these filters.';
  DAY_FORMAT = 'd mmm yyyy';
  DATE_FORMAT = DAY_FORMAT + '", "hh":"nn';
  DATE_FIELD_LABELS: array[TTaskDateField] of string = ('Created', 'Finished');
  // By field and by direction, descending last.
  SORT_LABELS: array[TTaskSortField, Boolean] of string = (
    ('Oldest first', 'Newest first'),
    ('Priority: low to high', 'Priority: high to low'),
    ('Description: A to Z', 'Description: Z to A'));

type
  TReportLayout = class
  private
    FData: TTaskReportData;
    FMeasurer: ITextMeasurer;
    FPages: TArray<TReportPage>;
    // Top of the next block on the last page.
    FTop: Single;
    procedure AddPage;
    procedure Add(const AItem: TReportItem);
    procedure AddText(AX, ABaseline: Single; const AText: string; const AFont: TReportFont; AColor: TReportColor);
    procedure AddRule(AY: Single; AColor: TReportColor);
    procedure AddParagraph(const AText: string; const AFont: TReportFont; AColor: TReportColor; ALineHeight: Single);
    function Wrap(const AText: string; AWidth: Single; const AFont: TReportFont): TArray<string>;
    procedure AddTitle;
    procedure AddHeading;
    procedure AddSummary;
    procedure AddTableHeader;
    procedure AddRow(const ATask: TTaskItem);
    procedure AddCell(AColumn: TReportColumn; ALine: Integer; const AText: string; AColor: TReportColor);
    procedure AddTable;
    procedure AddFooters;
  public
    constructor Create(const AData: TTaskReportData; const AMeasurer: ITextMeasurer);
    function Build: TArray<TReportPage>;
  end;

function Font(ASize: Single; ABold: Boolean = False): TReportFont;
begin
  Result.Size := ASize;
  Result.Bold := ABold;
end;

function DateText(ADate: TDateTime): string;
begin
  // The invariant settings carry the English month names.
  Result := FormatDateTime(DATE_FORMAT, ADate, TFormatSettings.Invariant);
end;

function GenerationLine(const AData: TTaskReportData): string;
begin
  Result := Format('Generated %s by %s', [DateText(AData.GeneratedAt), AData.UserName]) + SEPARATOR +
    'Time zone: ' + AData.TimeZoneName;
end;

function DayText(ADay: TDateTime): string;
begin
  Result := FormatDateTime(DAY_FORMAT, ADay, TFormatSettings.Invariant);
end;

// The days of a period that has at least one.
function PeriodText(const APeriod: TTaskPeriod): string;
begin
  if not APeriod.HasLastDay then
    Result := 'from ' + DayText(APeriod.FirstDay)
  else if not APeriod.HasFirstDay then
    Result := 'up to ' + DayText(APeriod.LastDay)
  else if APeriod.FirstDay = APeriod.LastDay then
    Result := DayText(APeriod.FirstDay)
  else
    Result := DayText(APeriod.FirstDay) + ' to ' + DayText(APeriod.LastDay);
  Result := DATE_FIELD_LABELS[APeriod.Field] + ': ' + Result;
end;

function FiltersLine(const AQuery: TTaskQuery): string;
var
  LStatus, LPriority: string;
begin
  LStatus := ALL_LABEL;
  if AQuery.HasStatus then
    LStatus := STATUS_LABELS[AQuery.Status];
  LPriority := ALL_LABEL;
  if AQuery.HasPriority then
    LPriority := PRIORITY_LABELS[AQuery.Priority];
  Result := 'Status: ' + LStatus + SEPARATOR + 'Priority: ' + LPriority + SEPARATOR + 'Sort by: ' +
    SORT_LABELS[AQuery.SortBy, AQuery.Descending];
  if AQuery.Period.HasFirstDay or AQuery.Period.HasLastDay then
    Result := Result + SEPARATOR + PeriodText(AQuery.Period);
  if AQuery.Search <> '' then
    Result := Result + SEPARATOR + 'Search: "' + AQuery.Search + '"';
end;

function TotalLine(ATotal: Integer): string;
begin
  if ATotal = 1 then
    Result := 'Total: 1 task'
  else
    Result := Format('Total: %d tasks', [ATotal]);
end;

function StatusTotalsLine(const ATotals: TTaskTotals): string;
var
  LStatus: TTaskStatus;
  LParts: TArray<string>;
begin
  LParts := nil;
  for LStatus := Low(TTaskStatus) to High(TTaskStatus) do
    LParts := LParts + [Format('%s %d', [STATUS_LABELS[LStatus], ATotals.ByStatus[LStatus]])];
  Result := 'Status: ' + string.Join(SEPARATOR, LParts);
end;

function PriorityTotalsLine(const ATotals: TTaskTotals): string;
var
  LPriority: TTaskPriority;
  LParts: TArray<string>;
begin
  LParts := nil;
  for LPriority := Low(TTaskPriority) to High(TTaskPriority) do
    LParts := LParts + [Format('%s %d', [PRIORITY_LABELS[LPriority], ATotals.ByPriority[LPriority]])];
  Result := 'Priority: ' + string.Join(SEPARATOR, LParts);
end;

function ColumnLeft(AColumn: TReportColumn): Single;
var
  LPrevious: TReportColumn;
begin
  Result := MARGIN;
  for LPrevious := Low(TReportColumn) to High(TReportColumn) do
  begin
    if LPrevious = AColumn then
      Exit;
    Result := Result + COLUMN_WIDTHS[LPrevious];
  end;
end;

constructor TReportLayout.Create(const AData: TTaskReportData; const AMeasurer: ITextMeasurer);
begin
  inherited Create;
  FData := AData;
  FMeasurer := AMeasurer;
end;

procedure TReportLayout.AddPage;
begin
  SetLength(FPages, Length(FPages) + 1);
  FTop := MARGIN;
end;

procedure TReportLayout.Add(const AItem: TReportItem);
begin
  FPages[High(FPages)] := FPages[High(FPages)] + [AItem];
end;

procedure TReportLayout.AddText(AX, ABaseline: Single; const AText: string; const AFont: TReportFont;
  AColor: TReportColor);
var
  LItem: TReportItem;
begin
  LItem := Default(TReportItem);
  LItem.Kind := riText;
  LItem.X := AX;
  LItem.Y := ABaseline;
  LItem.Text := AText;
  LItem.Font := AFont;
  LItem.Color := AColor;
  Add(LItem);
end;

procedure TReportLayout.AddRule(AY: Single; AColor: TReportColor);
var
  LItem: TReportItem;
begin
  LItem := Default(TReportItem);
  LItem.Kind := riLine;
  LItem.X := MARGIN;
  LItem.Y := AY;
  LItem.Width := PRINTABLE_WIDTH;
  LItem.Height := HAIRLINE;
  LItem.Color := AColor;
  Add(LItem);
end;

function TReportLayout.Wrap(const AText: string; AWidth: Single; const AFont: TReportFont): TArray<string>;
begin
  Result := WrapText(AText, AWidth,
    function(const APart: string): Single
    begin
      Result := FMeasurer.TextWidth(APart, AFont);
    end);
end;

procedure TReportLayout.AddParagraph(const AText: string; const AFont: TReportFont; AColor: TReportColor;
  ALineHeight: Single);
var
  LLine: string;
begin
  for LLine in Wrap(AText, PRINTABLE_WIDTH, AFont) do
  begin
    AddText(MARGIN, FTop + AFont.Size * BASELINE_RATIO, LLine, AFont, AColor);
    FTop := FTop + ALineHeight;
  end;
end;

procedure TReportLayout.AddTitle;
var
  LBaseline: Single;
begin
  LBaseline := FTop + TITLE_SIZE * BASELINE_RATIO;
  AddText(MARGIN, LBaseline, REPORT_TITLE, Font(TITLE_SIZE, True), COLOR_TEXT);
  AddText(PAGE_WIDTH - MARGIN - FMeasurer.TextWidth(APP_NAME, Font(APP_NAME_SIZE)), LBaseline, APP_NAME,
    Font(APP_NAME_SIZE), COLOR_MUTED);
  FTop := FTop + TITLE_HEIGHT + GAP_TITLE;
end;

procedure TReportLayout.AddHeading;
begin
  AddTitle;
  AddParagraph(GenerationLine(FData), Font(TEXT_SIZE), COLOR_MUTED, LINE_HEIGHT);
  FTop := FTop + GAP_SMALL;
  AddParagraph(FiltersLine(FData.Query), Font(TEXT_SIZE), COLOR_TEXT, LINE_HEIGHT);
  FTop := FTop + GAP_RULE;
  AddRule(FTop, COLOR_BORDER_STRONG);
  FTop := FTop + GAP_RULE;
end;

procedure TReportLayout.AddSummary;
begin
  AddParagraph(TotalLine(FData.Totals.Total), Font(TOTAL_SIZE, True), COLOR_TEXT, TOTAL_HEIGHT);
  AddParagraph(StatusTotalsLine(FData.Totals), Font(TEXT_SIZE), COLOR_TEXT, LINE_HEIGHT);
  AddParagraph(PriorityTotalsLine(FData.Totals), Font(TEXT_SIZE), COLOR_TEXT, LINE_HEIGHT);
  FTop := FTop + GAP_TABLE;
end;

procedure TReportLayout.AddCell(AColumn: TReportColumn; ALine: Integer; const AText: string; AColor: TReportColor);
begin
  AddText(ColumnLeft(AColumn) + CELL_PADDING, FTop + CELL_PADDING + TEXT_SIZE * BASELINE_RATIO + ALine * LINE_HEIGHT,
    AText, Font(TEXT_SIZE), AColor);
end;

procedure TReportLayout.AddTableHeader;
var
  LColumn: TReportColumn;
  LFill: TReportItem;
begin
  LFill := Default(TReportItem);
  LFill.Kind := riFill;
  LFill.X := MARGIN;
  LFill.Y := FTop;
  LFill.Width := PRINTABLE_WIDTH;
  LFill.Height := LINE_HEIGHT + 2 * CELL_PADDING;
  LFill.Color := COLOR_HEADER_FILL;
  Add(LFill);
  for LColumn := Low(TReportColumn) to High(TReportColumn) do
    AddText(ColumnLeft(LColumn) + CELL_PADDING, FTop + CELL_PADDING + TEXT_SIZE * BASELINE_RATIO,
      COLUMN_LABELS[LColumn], Font(TEXT_SIZE, True), COLOR_MUTED);
  FTop := FTop + LFill.Height;
  AddRule(FTop, COLOR_BORDER_STRONG);
end;

// A row is never split: it moves whole to the next page, under a new header.
procedure TReportLayout.AddRow(const ATask: TTaskItem);
var
  LLines: TArray<string>;
  LHeight: Single;
  LFinished: string;
  I: Integer;
begin
  LLines := Wrap(ATask.Description, COLUMN_WIDTHS[rcDescription] - 2 * CELL_PADDING, Font(TEXT_SIZE));
  LHeight := Length(LLines) * LINE_HEIGHT + 2 * CELL_PADDING;
  if FTop + LHeight > BODY_BOTTOM then
  begin
    AddPage;
    AddTableHeader;
  end;

  for I := 0 to High(LLines) do
    AddCell(rcDescription, I, LLines[I], COLOR_TEXT);
  AddCell(rcPriority, 0, PRIORITY_LABELS[ATask.Priority], PRIORITY_COLORS[ATask.Priority]);
  AddCell(rcStatus, 0, STATUS_LABELS[ATask.Status], STATUS_COLORS[ATask.Status]);
  AddCell(rcCreated, 0, DateText(ATask.Created), COLOR_TEXT);
  LFinished := NO_DATE;
  if ATask.IsFinished then
    LFinished := DateText(ATask.Finished);
  AddCell(rcFinished, 0, LFinished, COLOR_TEXT);
  FTop := FTop + LHeight;
  AddRule(FTop, COLOR_BORDER);
end;

procedure TReportLayout.AddTable;
var
  LTask: TTaskItem;
begin
  if Length(FData.Tasks) = 0 then
  begin
    AddParagraph(NO_TASKS, Font(TEXT_SIZE), COLOR_TEXT, LINE_HEIGHT);
    Exit;
  end;
  AddTableHeader;
  for LTask in FData.Tasks do
    AddRow(LTask);
end;

// Last, when the number of pages is known.
procedure TReportLayout.AddFooters;
var
  LPage: Integer;
  LText: string;
  LItem: TReportItem;
begin
  for LPage := 0 to High(FPages) do
  begin
    LText := Format('Page %d of %d', [LPage + 1, Length(FPages)]);
    LItem := Default(TReportItem);
    LItem.Kind := riText;
    LItem.X := (PAGE_WIDTH - FMeasurer.TextWidth(LText, Font(FOOTER_SIZE))) / 2;
    LItem.Y := FOOTER_BASELINE;
    LItem.Text := LText;
    LItem.Font := Font(FOOTER_SIZE);
    LItem.Color := COLOR_MUTED;
    FPages[LPage] := FPages[LPage] + [LItem];
  end;
end;

function TReportLayout.Build: TArray<TReportPage>;
begin
  FPages := nil;
  AddPage;
  AddHeading;
  AddSummary;
  AddTable;
  AddFooters;
  Result := FPages;
end;

function BuildReportPages(const AData: TTaskReportData; const AMeasurer: ITextMeasurer): TArray<TReportPage>;
var
  LLayout: TReportLayout;
begin
  LLayout := TReportLayout.Create(AData, AMeasurer);
  try
    Result := LLayout.Build;
  finally
    LLayout.Free;
  end;
end;

end.
