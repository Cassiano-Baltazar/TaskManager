/// <summary> The task screen: which view is shown, the list or the board, design system section
/// 3.11. A change of a task reaches the view on screen. </summary>
unit Controllers.TaskScreen;

interface

uses
  Models.ViewMode, Services.Settings, Controllers.Screens, Controllers.TaskChanges,
  Controllers.TaskFilters, Controllers.TaskList, Controllers.TaskBoard;

type
  ITaskScreenView = interface
    ['{4E9B2D60-C137-4A85-8F0D-2B7A961E53C8}']
    procedure ShowViewMode(Mode: TTaskViewMode);
  end;

  ITaskScreenController = interface(ITaskChanges)
    ['{C81F5A37-92D4-4E0B-B6A1-7D30E5C94F82}']
    procedure Attach(const View: ITaskScreenView);
    procedure Detach;
    procedure Open;
    procedure Close;
    function Mode: TTaskViewMode;
    /// <summary> A segment of the view switch was pressed. </summary>
    procedure Select(Value: TTaskViewMode);
  end;

  TTaskScreenController = class(TInterfacedObject, ITaskScreenController, ITaskChanges,
    ISignedInScreen)
  private
    FList: ITaskListController;
    FBoard: ITaskBoardController;
    FFilters: ITaskFilters;
    FSending: ISendingTasks;
    FSettings: ISettings;
    FView: ITaskScreenView;
    FMode: TTaskViewMode;
    FIsOpen: Boolean;
    function Active: ITaskViewController;
    procedure ShowActive;
  public
    constructor Create(const List: ITaskListController; const Board: ITaskBoardController;
      const Filters: ITaskFilters; const Sending: ISendingTasks; const Settings: ISettings);
    procedure Attach(const View: ITaskScreenView);
    procedure Detach;
    procedure Open;
    procedure Close;
    function Mode: TTaskViewMode;
    procedure Select(Value: TTaskViewMode);
    function IsBusy(Id: Int64): Boolean;
    procedure BeginChange(Id: Int64);
    procedure EndChange(Id: Int64);
    procedure ReloadAfterChange(Id: Int64);
    procedure ReloadAfterConflict(Id: Int64);
    procedure ReloadAfterCreate;
    procedure Reload;
  end;

implementation

constructor TTaskScreenController.Create(const List: ITaskListController;
  const Board: ITaskBoardController; const Filters: ITaskFilters; const Sending: ISendingTasks;
  const Settings: ISettings);
begin
  inherited Create;
  FList := List;
  FBoard := Board;
  FFilters := Filters;
  FSending := Sending;
  FSettings := Settings;
  FMode := Settings.ViewMode;
end;

procedure TTaskScreenController.Attach(const View: ITaskScreenView);
begin
  FView := View;
  if FView <> nil then
    FView.ShowViewMode(FMode);
end;

procedure TTaskScreenController.Detach;
begin
  FIsOpen := False;
  FView := nil;
end;

function TTaskScreenController.Active: ITaskViewController;
begin
  if FMode = vmBoard then
    Result := FBoard
  else
    Result := FList;
end;

// What was still being typed is searched for and applied, but for a date the fields of the other
// view cannot show. The board has no status filter, and it is still All back in the list.
procedure TTaskScreenController.ShowActive;
begin
  FFilters.ApplySearch;
  FFilters.DropUnshowableDays;
  FFilters.ApplyPeriod;
  if FMode = vmBoard then
    FFilters.DropStatus;
  Active.Show;
end;

procedure TTaskScreenController.Open;
begin
  FFilters.Reset;
  FSending.Clear;
  FIsOpen := True;
  ShowActive;
end;

procedure TTaskScreenController.Close;
begin
  FIsOpen := False;
  FList.Close;
  FBoard.Close;
end;

function TTaskScreenController.Mode: TTaskViewMode;
begin
  Result := FMode;
end;

procedure TTaskScreenController.Select(Value: TTaskViewMode);
begin
  if Value = FMode then
    Exit;
  if FIsOpen then
    Active.Hide;
  FMode := Value;
  FSettings.SetViewMode(Value);
  if FView <> nil then
    FView.ShowViewMode(Value);
  if FIsOpen then
    ShowActive;
end;

function TTaskScreenController.IsBusy(Id: Int64): Boolean;
begin
  Result := Active.IsBusy(Id);
end;

procedure TTaskScreenController.BeginChange(Id: Int64);
begin
  Active.BeginChange(Id);
end;

procedure TTaskScreenController.EndChange(Id: Int64);
begin
  Active.EndChange(Id);
end;

procedure TTaskScreenController.ReloadAfterChange(Id: Int64);
begin
  Active.ReloadAfterChange(Id);
end;

procedure TTaskScreenController.ReloadAfterConflict(Id: Int64);
begin
  Active.ReloadAfterConflict(Id);
end;

procedure TTaskScreenController.ReloadAfterCreate;
begin
  Active.ReloadAfterCreate;
end;

procedure TTaskScreenController.Reload;
begin
  Active.Reload;
end;

end.
