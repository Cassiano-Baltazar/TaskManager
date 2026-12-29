unit TaskReportRules;

// Rules of the task report (contract sections 4.8 and 5).

interface

uses
  TaskEntity, TaskReportEntity, ApiErrors, TimeZones;

const
  MAX_REPORT_TASKS = 1000;

// The filters and order of the report, read as one page that also holds one task too many, so that the limit, the
// totals and the rows come from the same read. Appends what is wrong to AErrors.
function ReadReportQuery(const AParams: TTaskListParams; var AErrors: TArray<TFieldError>): TTaskQuery;
// UTC when not sent; nil when the name is not known, which is appended to AErrors.
function ReadTimeZone(const AName: string; const AZones: ITimeZones; var AErrors: TArray<TFieldError>): ITimeZone;
// Raises EUnprocessable above the limit: the report is never cut.
procedure CheckReportLimit(ATaskCount: Integer);
function CountTasks(const ATasks: TArray<TTaskItem>): TTaskTotals;
// Spaces instead of what would break the layout or change the direction of the text around it.
function CleanReportText(const AText: string): string;

implementation

uses
  System.SysUtils, TaskRules;

const
  TIME_ZONE_FIELD = 'timeZone';
  UNKNOWN_TIME_ZONE_MESSAGE = 'Time zone is not known.';
  REPORT_TOO_LARGE_MESSAGE = 'The report is limited to %d tasks. Use the search or the filters to narrow it down, ' +
    'and try again.';

function ReadReportQuery(const AParams: TTaskListParams; var AErrors: TArray<TFieldError>): TTaskQuery;
begin
  Result := ReadTaskSelection(AParams, AErrors);
  Result.PageIndex := 1;
  Result.PageSize := MAX_REPORT_TASKS + 1;
end;

function ReadTimeZone(const AName: string; const AZones: ITimeZones; var AErrors: TArray<TFieldError>): ITimeZone;
var
  LName: string;
begin
  LName := AName;
  if LName = '' then
    LName := UTC_ZONE_NAME;
  if not AZones.TryFind(LName, Result) then
    AddError(AErrors, TIME_ZONE_FIELD, UNKNOWN_TIME_ZONE_MESSAGE);
end;

procedure CheckReportLimit(ATaskCount: Integer);
begin
  if ATaskCount > MAX_REPORT_TASKS then
    raise EUnprocessable.Create(Format(REPORT_TOO_LARGE_MESSAGE, [MAX_REPORT_TASKS]));
end;

function CountTasks(const ATasks: TArray<TTaskItem>): TTaskTotals;
var
  LTask: TTaskItem;
begin
  Result := Default(TTaskTotals);
  Result.Total := Length(ATasks);
  for LTask in ATasks do
  begin
    Inc(Result.ByStatus[LTask.Status]);
    Inc(Result.ByPriority[LTask.Priority]);
  end;
end;

// Control characters, line separators and the invisible marks of direction. By code number: a character literal
// between #$80 and #$FF would be read in the ANSI code page.
function IsUnprintable(ACharacter: Char): Boolean;
begin
  case Ord(ACharacter) of
    $0000..$001F, $007F..$009F, $061C, $200E, $200F, $2028..$202E, $2066..$2069:
      Result := True;
  else
    Result := False;
  end;
end;

function CleanReportText(const AText: string): string;
var
  I: Integer;
begin
  Result := AText;
  for I := 1 to Length(Result) do
    if IsUnprintable(Result[I]) then
      Result[I] := ' ';
end;

end.
