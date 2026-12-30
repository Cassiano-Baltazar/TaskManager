unit TaskEntity;

// Tasks as the layers pass them around (contract section 3).

interface

type
  // The ordinal of each value is its number in JSON and in the database.
  TTaskStatus = (tsToDo, tsDoing, tsDone);
  TTaskPriority = (tpLow, tpMedium, tpHigh);
  TTaskSortField = (sfCreated, sfPriority, sfDescription);
  // The date that the period of a query looks at.
  TTaskDateField = (dfCreated, dfFinished);
  // What a status change does to the finish time.
  TFinishedChange = (fcKeep, fcSet, fcClear);

  TTaskItem = record
    Id: Int64;
    Description: string;
    Priority: TTaskPriority;
    Status: TTaskStatus;
    Created: TDateTime; // UTC
    IsFinished: Boolean;
    Finished: TDateTime; // UTC, only when IsFinished
  end;

  // A whole number as the client sent it: what is wrong with it is for the rules to say.
  TIntegerState = (isMissing, isNotAnInteger, isPresent);

  TIntegerInput = record
    State: TIntegerState;
    Value: Int64;
  end;

  TTaskInput = record
    Description: string; // empty when absent or not a string
    Priority: TIntegerInput;
  end;

  // A validated task body.
  TTaskData = record
    Description: string;
    Priority: TTaskPriority;
  end;

  // The query string of GET /tasks and GET /tasks/report as received; empty = not sent. The report does not read
  // the paging.
  TTaskListParams = record
    Search: string;
    Status: string;
    Priority: string;
    SortBy: string;
    SortDirection: string;
    PageIndex: string;
    PageSize: string;
    DateField: string;
    DateFrom: string;
    DateTo: string;
    TimeZone: string;
  end;

  // Whole days, both included, each one optional.
  TTaskPeriod = record
    Field: TTaskDateField;
    HasFirstDay: Boolean;
    FirstDay: TDateTime;
    HasLastDay: Boolean;
    LastDay: TDateTime;
    // In UTC, only with the day they come from: the first instant of FirstDay and that of the day after LastDay.
    FromUtc: TDateTime;
    BeforeUtc: TDateTime;
  end;

  TTaskQuery = record
    Search: string;
    HasStatus: Boolean;
    Status: TTaskStatus;
    HasPriority: Boolean;
    Priority: TTaskPriority;
    SortBy: TTaskSortField;
    Descending: Boolean;
    PageIndex: Integer;
    PageSize: Integer;
    Period: TTaskPeriod;
  end;

  TTaskPage = record
    Items: TArray<TTaskItem>;
    PageIndex: Integer;
    PageSize: Integer;
    TotalPages: Int64;
    TotalResults: Int64;
  end;

implementation

end.
