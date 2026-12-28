/// <summary> A task and its values, as the API contract defines them (section 3). </summary>
unit Models.Task;

interface

type
  /// <summary> The order is the one of the numbers of the contract. </summary>
  TTaskStatus = (tsTodo, tsDoing, tsDone);
  TTaskPriority = (tpLow, tpMedium, tpHigh);

  TTaskItem = record
    Id: Int64;
    Description: string;
    Priority: TTaskPriority;
    Status: TTaskStatus;
    /// <summary> UTC. </summary>
    Created: TDateTime;
    /// <summary> UTC; zero when the task is not finished. </summary>
    Finished: TDateTime;
    function IsFinished: Boolean;
  end;

  TTaskPage = record
    Items: TArray<TTaskItem>;
    PageIndex: Integer;
    TotalPages: Integer;
    TotalResults: Integer;
  end;

  /// <summary> What the user writes of a task. </summary>
  TTaskDraft = record
    Description: string;
    Priority: TTaskPriority;
  end;

/// <summary> The one step offered on a task in the list (contract 3.4). </summary>
function NextStatus(Status: TTaskStatus): TTaskStatus;
/// <summary> A task moves one step at a time, forward or back (contract 3.4). </summary>
function CanStep(Current, Target: TTaskStatus): Boolean;

implementation

function TTaskItem.IsFinished: Boolean;
begin
  Result := Finished <> 0;
end;

function NextStatus(Status: TTaskStatus): TTaskStatus;
const
  Next: array[TTaskStatus] of TTaskStatus = (tsDoing, tsDone, tsDoing);
begin
  Result := Next[Status];
end;

function CanStep(Current, Target: TTaskStatus): Boolean;
begin
  Result := Abs(Ord(Target) - Ord(Current)) = 1;
end;

end.
