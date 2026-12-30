/// <summary> What the changes of a task and the view that shows it tell each other, whichever view
/// that is. </summary>
unit Controllers.TaskChanges;

interface

uses
  System.Generics.Collections, Models.Task, Models.TaskQuery, Models.Period;

type
  /// <summary> What changing a task needs of the view on screen. </summary>
  ITaskChanges = interface
    ['{2F6C9A14-8B3D-4E57-A0C2-6D91F4B7E385}']
    /// <summary> True while a change of the task is sent, or the view is behind it. </summary>
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    /// <summary> The change did not happen. </summary>
    procedure EndChange(Id: Int64);
    /// <summary> The task stays busy until the view is up to date. </summary>
    procedure ReloadAfterChange(Id: Int64);
    /// <summary> Someone else changed or removed the task first. </summary>
    procedure ReloadAfterConflict(Id: Int64);
    procedure ReloadAfterCreate;
    procedure Reload;
  end;

  /// <summary> The logic of one view of the tasks, the list or the board. </summary>
  ITaskViewController = interface(ITaskChanges)
    ['{5A0E7C91-4D28-4B6F-A37E-91C2F8D05B64}']
    /// <summary> The view comes on screen and loads anew, with the shared search and sorting.
    /// </summary>
    procedure Show;
    /// <summary> Another view takes its place: what it loaded is forgotten. </summary>
    procedure Hide;
    /// <summary> The session ended: nothing of the user is kept. </summary>
    procedure Close;
    /// <summary> Each key: the search itself waits for SettleSearch or SearchNow. </summary>
    procedure TypeSearch(const Text: string);
    procedure SettleSearch;
    procedure SearchNow;
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    /// <summary> The Date select of the period: applied at once. </summary>
    procedure SetDateField(Value: TDateField);
    /// <summary> Each change of From or To, NoDate when emptied: the period itself waits for
    /// SettlePeriod. </summary>
    procedure TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
    /// <summary> The clear button of From or To: applied at once. </summary>
    procedure ClearDate(PeriodEnd: TPeriodEnd);
    /// <summary> The wait after a change of From or To ended: asks only when what is applied
    /// changed. </summary>
    procedure SettlePeriod;
    /// <summary> Enter on From or To: a period that can be applied is loaded again from the
    /// first page, changed or not, so that a failed load can be retried. </summary>
    procedure ApplyPeriodNow;
    procedure ClearFilters;
  end;

  /// <summary> A move already on screen, confirmed or taken back by the answer of the API.
  /// </summary>
  IShownMove = interface
    ['{9A41D7C3-05E8-4B2F-BD64-1C7E2A58F093}']
    procedure Confirm;
    procedure Undo;
  end;

  /// <summary> Sends the status of a task that was dragged. </summary>
  ITaskMover = interface
    ['{E3B85F20-76A1-49CD-8E4F-B02D9C61A7D4}']
    procedure Move(const Task: TTaskItem; Target: TTaskStatus; const Shown: IShownMove);
  end;

  /// <summary> The tasks whose change is being sent: one set for all the views, so that a view
  /// opened meanwhile knows of them. </summary>
  ISendingTasks = interface
    ['{61C0E8B7-3D29-4F85-9A16-E47B2F5C0D38}']
    procedure Add(Id: Int64);
    /// <summary> False when the task was not there. </summary>
    function Remove(Id: Int64): Boolean;
    function Contains(Id: Int64): Boolean;
    function ToArray: TArray<Int64>;
    procedure Clear;
  end;

  TSendingTasks = class(TInterfacedObject, ISendingTasks)
  private
    FIds: TList<Int64>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(Id: Int64);
    function Remove(Id: Int64): Boolean;
    function Contains(Id: Int64): Boolean;
    function ToArray: TArray<Int64>;
    procedure Clear;
  end;

implementation

constructor TSendingTasks.Create;
begin
  inherited;
  FIds := TList<Int64>.Create;
end;

destructor TSendingTasks.Destroy;
begin
  FIds.Free;
  inherited;
end;

procedure TSendingTasks.Add(Id: Int64);
begin
  FIds.Add(Id);
end;

function TSendingTasks.Remove(Id: Int64): Boolean;
begin
  Result := FIds.Remove(Id) >= 0;
end;

function TSendingTasks.Contains(Id: Int64): Boolean;
begin
  Result := FIds.Contains(Id);
end;

function TSendingTasks.ToArray: TArray<Int64>;
begin
  Result := FIds.ToArray;
end;

procedure TSendingTasks.Clear;
begin
  FIds.Clear;
end;

end.
