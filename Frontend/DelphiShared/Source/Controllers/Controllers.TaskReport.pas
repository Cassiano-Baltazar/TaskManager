/// <summary> Screen logic of the Report screen, design system section 4.10: its own filters,
/// started from those of the task screen, the time zone, and the PDF. </summary>
unit Controllers.TaskReport;

interface

uses
  System.SysUtils, Models.ApiFailure, Models.TaskQuery, Models.Period, Services.Reports,
  Services.PdfFile,
  Services.TimeZone, Services.Background, Controllers.Messages, Controllers.Screens,
  Controllers.TaskFilters, Controllers.ReportZones;

type
  /// <summary> The fields of the screen, those an error of the API can name. </summary>
  TReportField = (rfSearch, rfStatus, rfPriority, rfSort, rfTimeZone, rfDateField,
    rfDateFrom, rfDateTo);

  IReportView = interface
    ['{8A3C57E0-1D94-4F6B-B2C8-047E9A5D13F6}']
    /// <summary> Opens the screen with these options, without banner or errors, and gives it
    /// the focus. </summary>
    procedure Present(const SearchText: string; const Query: TTaskQuery);
    /// <summary> The three fields of the period, after Present and after each change of them.
    /// </summary>
    procedure ShowPeriod(const State: TPeriodState);
    /// <summary> The options of the time zone select; Enabled is false while they are asked.
    /// </summary>
    procedure ShowTimeZones(const Captions: TArray<string>; Selected: Integer;
      Enabled: Boolean);
    /// <summary> Under the time zone; an empty text takes it away. </summary>
    procedure ShowZoneNote(const Text: string);
    /// <summary> Fields disabled, the button busy but keeping the focus, Cancel shown.
    /// </summary>
    procedure ShowGenerating(Value: Boolean);
    /// <summary> An error; an empty text takes it away. </summary>
    procedure ShowBanner(const Text: string);
    procedure ShowFieldError(Field: TReportField; const Text: string);
    procedure FocusField(Field: TReportField);
    procedure FocusGenerate;
    /// <summary> Leaves the screen. </summary>
    procedure Dismiss;
  end;

  ITaskReportController = interface(ISignedInScreen)
    ['{C60F2B9D-7E35-4A18-9B4C-51D8E0A26F73}']
    procedure Attach(const View: IReportView);
    procedure Detach;
    /// <summary> The Report button of the task screen. </summary>
    procedure Show;
    procedure TypeSearch(const Text: string);
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    /// <summary> The period, as on the task screen (ITaskViewController). </summary>
    procedure SetDateField(Value: TDateField);
    procedure TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure ClearDate(PeriodEnd: TPeriodEnd);
    procedure SettlePeriod;
    /// <summary> The index in the captions shown. </summary>
    procedure SelectTimeZone(Index: Integer);
    procedure Generate;
    /// <summary> The Cancel button: the screen stays, and a late answer is ignored. </summary>
    procedure Cancel;
    /// <summary> Back in the app bar: cancels and leaves. </summary>
    procedure Back;
    /// <summary> Escape and the back button of Android: cancels while generating, else leaves.
    /// </summary>
    procedure Escape;
    function IsShown: Boolean;
  end;

  /// <summary> What the report reaches outside the screen. </summary>
  TReportServices = record
    Reports: IReportService;
    Files: IReportFiles;
    DeviceZone: IDeviceTimeZone;
  end;

  TTaskReportController = class(TInterfacedObject, ITaskReportController, ISignedInScreen)
  private type
    /// <summary> Read by the call in the background, so that what was given up is not saved.
    /// </summary>
    ICancellation = interface
      procedure Cancel;
      function IsCancelled: Boolean;
    end;
  private
    FServices: TReportServices;
    FRunner: IBackgroundRunner;
    FNotifier: INotifier;
    FScreenFilters: ITaskFilters;
    FFilters: ITaskFilters;
    FView: IReportView;
    FIsShown: Boolean;
    /// <summary> While the screen is filled, what it reports is not a choice of the user.
    /// </summary>
    FIsFilling: Boolean;
    FIsGenerating: Boolean;
    FHasMessage: Boolean;
    /// <summary> Changes whenever a report is given up: older answers are ignored. </summary>
    FRequest: Integer;
    FCancellation: ICancellation;
    FZones: TReportZones;
    function IsReady: Boolean;
    procedure AskZones;
    procedure ZonesArrived;
    procedure ShowZones;
    procedure ShowPeriod;
    function FocusWrongDate: Boolean;
    procedure StartGenerating;
    procedure AskReport(const Query: TTaskQuery; const Zone: string);
    procedure ClearMessages;
    procedure ShowError(const Text: string);
    procedure ShowFailure(const Failure: TApiFailure);
    function ShowFieldErrors(const Errors: TArray<TFieldError>): Boolean;
    procedure Generated(const FileName: string; const Failure: TApiFailure);
    procedure Deliver(const FileName: string);
    procedure Discard(const FileName, Reason: string);
    procedure Abandon;
    procedure DropHalfTypedDays;
  public
    constructor Create(const Services: TReportServices; const Runner: IBackgroundRunner;
      const Notifier: INotifier; const ScreenFilters: ITaskFilters);
    destructor Destroy; override;
    procedure Attach(const View: IReportView);
    procedure Detach;
    procedure Open;
    procedure Close;
    procedure Show;
    procedure TypeSearch(const Text: string);
    procedure SetStatusFilter(Value: Integer);
    procedure SetPriorityFilter(Value: Integer);
    procedure SetSort(Value: TSortOption);
    procedure SetDateField(Value: TDateField);
    procedure TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
    procedure ClearDate(PeriodEnd: TPeriodEnd);
    procedure SettlePeriod;
    procedure SelectTimeZone(Index: Integer);
    procedure Generate;
    procedure Cancel;
    procedure Back;
    procedure Escape;
    function IsShown: Boolean;
  end;

implementation

uses
  UI.Texts, Services.DebugLog;

type
  TCancellation = class(TInterfacedObject, TTaskReportController.ICancellation)
  private
    [volatile] FCancelled: Boolean;
  public
    procedure Cancel;
    function IsCancelled: Boolean;
  end;

procedure TCancellation.Cancel;
begin
  FCancelled := True;
end;

function TCancellation.IsCancelled: Boolean;
begin
  Result := FCancelled;
end;

// The names of the fields of the API (contract 4.8).
function FieldNamed(const Name: string; out Field: TReportField): Boolean;
const
  Names: array[0..8] of string = ('search', 'status', 'priority', 'sortBy', 'sortDirection',
    'timeZone', 'dateField', 'dateFrom', 'dateTo');
  Fields: array[0..8] of TReportField = (rfSearch, rfStatus, rfPriority, rfSort, rfSort,
    rfTimeZone, rfDateField, rfDateFrom, rfDateTo);
var
  Index: Integer;
begin
  for Index := Low(Names) to High(Names) do
    if Names[Index] = Name then
    begin
      Field := Fields[Index];
      Exit(True);
    end;
  Result := False;
end;

constructor TTaskReportController.Create(const Services: TReportServices;
  const Runner: IBackgroundRunner; const Notifier: INotifier;
  const ScreenFilters: ITaskFilters);
begin
  inherited Create;
  FServices := Services;
  FRunner := Runner;
  FNotifier := Notifier;
  FScreenFilters := ScreenFilters;
  FFilters := TTaskFilters.Create;
  FZones := TReportZones.Create;
end;

destructor TTaskReportController.Destroy;
begin
  FZones.Free;
  inherited;
end;

procedure TTaskReportController.Attach(const View: IReportView);
begin
  FView := View;
end;

// The notifier is a screen too: nothing of them is held once they are let go.
procedure TTaskReportController.Detach;
begin
  Abandon;
  FIsShown := False;
  FView := nil;
  FNotifier := nil;
end;

procedure TTaskReportController.Open;
begin
  Close;
end;

// The end of the session: the screen goes, and the zones are asked again by the next user.
procedure TTaskReportController.Close;
begin
  FZones.Forget;
  Back;
end;

function TTaskReportController.IsShown: Boolean;
begin
  Result := FIsShown;
end;

function TTaskReportController.IsReady: Boolean;
begin
  Result := FIsShown and not FIsGenerating and not FIsFilling;
end;

// Filled anew on every opening; a search and a period still waiting go as typed.
procedure TTaskReportController.Show;
var
  Query: TTaskQuery;
  MustAsk: Boolean;
begin
  if FIsShown or (FView = nil) then
    Exit;
  Query := FScreenFilters.Query;
  Query.Search := FScreenFilters.SearchText;
  Query.Period := FScreenFilters.PeriodState.Period.WithoutUnshowableDays;
  FFilters.Start(Query);
  FIsShown := True;
  FHasMessage := False;
  MustAsk := FZones.StartLoading;
  FIsFilling := True;
  try
    // Before Present, which gives the focus: a field still disabled would refuse it.
    FView.ShowGenerating(False);
    FView.Present(FFilters.SearchText, FFilters.Query);
    FView.ShowPeriod(FFilters.PeriodState);
    ShowZones;
  finally
    FIsFilling := False;
  end;
  if MustAsk then
    AskZones;
end;

procedure TTaskReportController.AskZones;
var
  KeepAlive: ITaskReportController;
  Service: IReportService;
  Zones: TArray<TTimeZoneOption>;
  Session: Integer;
begin
  KeepAlive := Self;
  Service := FServices.Reports;
  Session := FZones.Session;
  FRunner.Run(
    procedure
    begin
      Zones := Service.TimeZones;
    end,
    procedure(Failure: TApiFailure)
    begin
      // A list that did not come is empty, and asked again at the next opening.
      if (KeepAlive <> nil) and FZones.Loaded(Session, Zones) then
        ZonesArrived;
    end);
end;

procedure TTaskReportController.ZonesArrived;
begin
  if not FIsShown or (FView = nil) then
    Exit;
  FIsFilling := True;
  try
    ShowZones;
  finally
    FIsFilling := False;
  end;
end;

procedure TTaskReportController.ShowZones;
var
  Captions: TArray<string>;
  Note: string;
begin
  FZones.Offer(FServices.DeviceZone.Name, Captions, Note);
  FView.ShowZoneNote(Note);
  FView.ShowTimeZones(Captions, FZones.Selected, not FZones.IsLoading);
end;

// A banner or a field error stays until the next report or a change of option.
procedure TTaskReportController.ClearMessages;
var
  Field: TReportField;
begin
  if not FHasMessage then
    Exit;
  FHasMessage := False;
  FView.ShowBanner('');
  for Field := Low(TReportField) to High(TReportField) do
    FView.ShowFieldError(Field, '');
end;

procedure TTaskReportController.TypeSearch(const Text: string);
begin
  if IsReady and FFilters.TypeSearch(Text) then
    ClearMessages;
end;

procedure TTaskReportController.SetStatusFilter(Value: Integer);
begin
  if IsReady and FFilters.SetStatus(Value) then
    ClearMessages;
end;

procedure TTaskReportController.SetPriorityFilter(Value: Integer);
begin
  if IsReady and FFilters.SetPriority(Value) then
    ClearMessages;
end;

procedure TTaskReportController.SetSort(Value: TSortOption);
begin
  if IsReady and FFilters.SetSort(Value) then
    ClearMessages;
end;

procedure TTaskReportController.SetDateField(Value: TDateField);
begin
  if IsReady and FFilters.TypeDateField(Value) then
  begin
    ClearMessages;
    SettlePeriod;
  end;
end;

procedure TTaskReportController.TypeDate(PeriodEnd: TPeriodEnd; Day: TDate);
begin
  if IsReady and FFilters.TypeDate(PeriodEnd, Day) then
  begin
    ClearMessages;
    ShowPeriod;
  end;
end;

procedure TTaskReportController.ClearDate(PeriodEnd: TPeriodEnd);
begin
  if IsReady and FFilters.TypeDate(PeriodEnd, NoDate) then
  begin
    ClearMessages;
    SettlePeriod;
  end;
end;

procedure TTaskReportController.SettlePeriod;
begin
  if not IsReady then
    Exit;
  FFilters.ApplyPeriod;
  ShowPeriod;
end;

// Otherwise the report would be made with the day applied before the one being typed.
procedure TTaskReportController.DropHalfTypedDays;
var
  Complete: TPeriod;
  PeriodEnd: TPeriodEnd;
begin
  Complete := FFilters.PeriodState.Period.WithoutHalfTypedDays;
  for PeriodEnd := Low(TPeriodEnd) to High(TPeriodEnd) do
    FFilters.TypeDate(PeriodEnd, Complete.Days[PeriodEnd]);
end;

procedure TTaskReportController.ShowPeriod;
begin
  FIsFilling := True;
  try
    FView.ShowPeriod(FFilters.PeriodState);
  finally
    FIsFilling := False;
  end;
end;

// A wrong period makes no report: its first wrong day gets the focus.
function TTaskReportController.FocusWrongDate: Boolean;
var
  Wrong: TPeriodEnds;
begin
  Wrong := FFilters.PeriodState.InvalidEnds;
  Result := Wrong <> [];
  if not Result then
    Exit;
  if peFrom in Wrong then
    FView.FocusField(rfDateFrom)
  else
    FView.FocusField(rfDateTo);
end;

procedure TTaskReportController.SelectTimeZone(Index: Integer);
begin
  if not IsReady or not FZones.Select(Index) then
    Exit;
  FView.ShowZoneNote('');
  ClearMessages;
end;

procedure TTaskReportController.Generate;
var
  Query: TTaskQuery;
begin
  if not IsReady then
    Exit;
  ClearMessages;
  DropHalfTypedDays;
  SettlePeriod;
  if FocusWrongDate then
    Exit;
  FFilters.ApplySearch;
  Query := FFilters.Query;
  StartGenerating;
  AskReport(Query, FZones.SelectedName);
end;

procedure TTaskReportController.StartGenerating;
begin
  FIsGenerating := True;
  // Before the fields are disabled: one of them may have the focus.
  FView.FocusGenerate;
  FView.ShowGenerating(True);
  Inc(FRequest);
  FCancellation := TCancellation.Create;
end;

// The file is saved in the background, unless the report was given up while it was on the way.
procedure TTaskReportController.AskReport(const Query: TTaskQuery; const Zone: string);
var
  KeepAlive: ITaskReportController;
  Services: TReportServices;
  Cancellation: ICancellation;
  FileName: string;
  Request: Integer;
begin
  KeepAlive := Self;
  Services := FServices;
  Cancellation := FCancellation;
  Request := FRequest;
  FRunner.Run(
    procedure
    var
      Content: TBytes;
    begin
      Content := Services.Reports.Download(Query, Zone);
      if not Cancellation.IsCancelled then
        FileName := Services.Files.Save(Content);
    end,
    procedure(Failure: TApiFailure)
    begin
      if KeepAlive = nil then
        Exit;
      if Request = FRequest then
        Generated(FileName, Failure)
      else if FileName <> '' then
        Services.Files.Delete(FileName);
    end);
end;

procedure TTaskReportController.Generated(const FileName: string;
  const Failure: TApiFailure);
begin
  FIsGenerating := False;
  FView.ShowGenerating(False);
  if Failure.Kind = fkNone then
    Deliver(FileName)
  else
    ShowFailure(Failure);
end;

procedure TTaskReportController.Deliver(const FileName: string);
begin
  FView.FocusGenerate;
  try
    if FServices.Files.Open(FileName) then
      FNotifier.Success(STextToastReport)
    else
      Discard(FileName, STextReportNoViewer);
  except
    on E: EReportNotOpened do
    begin
      LogDiagnostic(E.ClassName + ': ' + E.Message);
      Discard(FileName, STextErrorGeneric);
    end;
  end;
end;

// A report nobody can see is not kept.
procedure TTaskReportController.Discard(const FileName, Reason: string);
begin
  FServices.Files.Delete(FileName);
  ShowError(Reason);
end;

procedure TTaskReportController.ShowError(const Text: string);
begin
  FHasMessage := True;
  FView.ShowBanner(Text);
end;

// The end of the session says so on the login screen.
procedure TTaskReportController.ShowFailure(const Failure: TApiFailure);
begin
  if Failure.Kind = fkSessionEnded then
    Exit;
  if (Failure.Status = HttpBadRequest) and ShowFieldErrors(Failure.FieldErrors) then
    Exit;
  FView.FocusGenerate;
  ShowError(FailureText(Failure));
end;

// False when an error names no field of this screen: then the whole failure goes to the banner.
function TTaskReportController.ShowFieldErrors(const Errors: TArray<TFieldError>): Boolean;
var
  Error: TFieldError;
  Field: TReportField;
  Focused: Boolean;
begin
  Result := Errors <> nil;
  for Error in Errors do
    Result := Result and FieldNamed(Error.Field, Field);
  if not Result then
    Exit;
  FHasMessage := True;
  Focused := False;
  for Error in Errors do
  begin
    FieldNamed(Error.Field, Field);
    FView.ShowFieldError(Field, Error.Message);
    if not Focused then
      FView.FocusField(Field);
    Focused := True;
  end;
end;

procedure TTaskReportController.Abandon;
begin
  Inc(FRequest);
  if FCancellation <> nil then
    FCancellation.Cancel;
  FCancellation := nil;
  FIsGenerating := False;
end;

procedure TTaskReportController.Cancel;
begin
  if not FIsGenerating then
    Exit;
  Abandon;
  FView.ShowGenerating(False);
  FView.FocusGenerate;
end;

procedure TTaskReportController.Back;
begin
  if not FIsShown then
    Exit;
  Abandon;
  FIsShown := False;
  if FView <> nil then
    FView.Dismiss;
end;

procedure TTaskReportController.Escape;
begin
  if FIsGenerating then
    Cancel
  else
    Back;
end;

end.
