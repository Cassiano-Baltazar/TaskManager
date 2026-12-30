/// <summary> Label, icon and colours of each status and priority, design system section 3.4, and
/// the dates of a task, section 3.5. No framework units: the controllers use the labels. </summary>
unit UI.TaskLooks;

interface

uses
  System.UITypes, Models.Task, Models.TaskQuery, Models.Period;

type
  TTaskLook = record
    Caption: string;
    Icon: string;
    Color: TAlphaColor;
    Fill: TAlphaColor;
    Border: TAlphaColor;
  end;

function StatusLook(Status: TTaskStatus): TTaskLook;
function PriorityLook(Priority: TTaskPriority): TTaskLook;
function ActionCaption(Status: TTaskStatus): string;
/// <summary> The options of the status and priority filters and of Sort by, in the order of the
/// values they stand for; the two filters have "All" first. </summary>
function StatusFilterCaptions: TArray<string>;
function PriorityFilterCaptions: TArray<string>;
function SortCaptions: TArray<string>;
/// <summary> The options of the Date select of the period, in the order of TDateField.
/// </summary>
function DateFieldCaptions: TArray<string>;
/// <summary> "26 Dec 2026" in local time; "-" for no date. </summary>
function ListDate(Utc: TDateTime): string;
/// <summary> The date and the time of the editor, in local time; '-' when there is none.
/// </summary>
function EditorDate(Utc: TDateTime): string;

implementation

uses
  System.SysUtils, System.DateUtils, UI.Theme, UI.Texts, UI.Icons;

function Look(const Caption, Icon: string; Color, Fill, Border: TAlphaColor): TTaskLook;
begin
  Result.Caption := Caption;
  Result.Icon := Icon;
  Result.Color := Color;
  Result.Fill := Fill;
  Result.Border := Border;
end;

// A status is filled, a priority outlined: they differ in shape and not only in colour.
function StatusLook(Status: TTaskStatus): TTaskLook;
begin
  case Status of
    tsTodo:
      Result := Look(STextStatusTodo, IconRadioUnchecked, ColorStatusTodo, ColorStatusTodoBg,
        TAlphaColors.Null);
    tsDoing:
      Result := Look(STextStatusDoing, IconRadioChecked, ColorStatusDoing, ColorStatusDoingBg,
        TAlphaColors.Null);
  else
    Result := Look(STextStatusDone, IconCheckCircle, ColorStatusDone, ColorStatusDoneBg,
      TAlphaColors.Null);
  end;
end;

function PriorityLook(Priority: TTaskPriority): TTaskLook;
begin
  case Priority of
    tpLow:
      Result := Look(STextPriorityLow, IconArrowDown, ColorPriorityLow, ColorSurface,
        ColorPriorityLow);
    tpMedium:
      Result := Look(STextPriorityMedium, IconRemove, ColorPriorityMedium, ColorSurface,
        ColorPriorityMedium);
  else
    Result := Look(STextPriorityHigh, IconArrowUp, ColorPriorityHigh, ColorSurface,
      ColorPriorityHigh);
  end;
end;

function ActionCaption(Status: TTaskStatus): string;
const
  Captions: array[TTaskStatus] of string =
    (STextActionStart, STextActionComplete, STextActionReopen);
begin
  Result := Captions[Status];
end;

function SortCaption(Sort: TSortOption): string;
const
  Captions: array[TSortOption] of string = (STextSortNewest, STextSortOldest,
    STextSortPriorityHigh, STextSortPriorityLow, STextSortDescription);
begin
  Result := Captions[Sort];
end;

function StatusFilterCaptions: TArray<string>;
var
  Status: TTaskStatus;
begin
  Result := [STextListAll];
  for Status := Low(TTaskStatus) to High(TTaskStatus) do
    Result := Result + [StatusLook(Status).Caption];
end;

function PriorityFilterCaptions: TArray<string>;
var
  Priority: TTaskPriority;
begin
  Result := [STextListAll];
  for Priority := Low(TTaskPriority) to High(TTaskPriority) do
    Result := Result + [PriorityLook(Priority).Caption];
end;

function SortCaptions: TArray<string>;
var
  Sort: TSortOption;
begin
  Result := [];
  for Sort := Low(TSortOption) to High(TSortOption) do
    Result := Result + [SortCaption(Sort)];
end;

function DateFieldCaptions: TArray<string>;
const
  Captions: array[TDateField] of string = (STextListColumnCreated, STextListColumnFinished);
var
  DateField: TDateField;
begin
  Result := [];
  for DateField := Low(TDateField) to High(TDateField) do
    Result := Result + [Captions[DateField]];
end;

function ListDate(Utc: TDateTime): string;
const
  Months: array[1..12] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug',
    'Sep', 'Oct', 'Nov', 'Dec');
var
  Year, Month, Day: Word;
begin
  if Utc = 0 then
    Exit(STextListNoDate);
  DecodeDate(TTimeZone.Local.ToLocalTime(Utc), Year, Month, Day);
  Result := Format('%d %s %d', [Day, Months[Month], Year]);
end;

function EditorDate(Utc: TDateTime): string;
begin
  Result := ListDate(Utc);
  if Utc <> 0 then
    Result := Result + FormatDateTime(', hh:nn', TTimeZone.Local.ToLocalTime(Utc),
      TFormatSettings.Invariant);
end;

end.
