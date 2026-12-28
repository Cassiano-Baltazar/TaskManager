unit App.ListOnlySettings;

interface

uses
  Models.ViewMode, Services.Settings;

type
  /// <summary> The board is not in this client yet: it opens the list and leaves the view chosen in
  /// the FMX client, which shares the file, as it is. </summary>
  // ISettings is named again so that these methods, and not those of the ancestor, implement it.
  TListOnlySettings = class(TIniSettings, ISettings)
  public
    function ViewMode: TTaskViewMode;
    procedure SetViewMode(Value: TTaskViewMode);
  end;

implementation

function TListOnlySettings.ViewMode: TTaskViewMode;
begin
  Result := vmList;
end;

procedure TListOnlySettings.SetViewMode(Value: TTaskViewMode);
begin
end;

end.
