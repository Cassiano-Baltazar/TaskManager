unit TaskEntity;

// Tasks as the layers pass them around (contract section 3).

interface

type
  // The ordinal of each value is its number in JSON and in the database.
  TTaskStatus = (tsToDo, tsDoing, tsDone);
  TTaskPriority = (tpLow, tpMedium, tpHigh);
  TTaskSortField = (sfCreated, sfPriority, sfDescription);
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

  // The query string of GET /tasks as received; empty = not sent.
  TTaskListParams = record
    Search: string;
    Status: string;
    Priority: string;
    SortBy: string;
    SortDirection: string;
    PageIndex: string;
    PageSize: string;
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
