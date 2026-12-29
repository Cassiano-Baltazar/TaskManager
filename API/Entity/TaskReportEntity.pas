unit TaskReportEntity;

// The task report as the layers pass it around (contract section 4.8).

interface

uses
  System.SysUtils, TaskEntity;

type
  // The query string of GET /tasks/report as received; empty = not sent. The paging of Selection is not read.
  TTaskReportParams = record
    Selection: TTaskListParams;
    TimeZone: string;
  end;

  TTaskTotals = record
    Total: Integer;
    ByStatus: array[TTaskStatus] of Integer;
    ByPriority: array[TTaskPriority] of Integer;
  end;

  // What the pages show. Texts are already safe to print and every date is in the zone of the report.
  TTaskReportData = record
    GeneratedAt: TDateTime;
    UserName: string;
    TimeZoneName: string;
    Query: TTaskQuery;
    Totals: TTaskTotals;
    Tasks: TArray<TTaskItem>;
  end;

  TTaskReportFile = record
    FileName: string;
    Content: TBytes;
  end;

implementation

end.
