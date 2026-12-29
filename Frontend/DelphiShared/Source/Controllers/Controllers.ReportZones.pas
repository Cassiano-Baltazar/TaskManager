/// <summary> The time zones of the Report screen: the list of the API, asked until it comes once
/// in a session, the options made of it and the one chosen. </summary>
unit Controllers.ReportZones;

interface

uses
  Services.Reports;

type
  TReportZones = class
  private
    FListed: TArray<TTimeZoneOption>;
    FNames: TArray<string>;
    FSelected: Integer;
    FSession: Integer;
    FIsLoading: Boolean;
    function IndexOf(const Name: string): Integer;
    procedure OfferListed(const Device: string; out Captions: TArray<string>; out Note: string);
    procedure OfferDevice(const Device: string; out Captions: TArray<string>; out Note: string);
  public
    /// <summary> True when the list is to be asked now; it counts as on the way from then on.
    /// </summary>
    function StartLoading: Boolean;
    /// <summary> The answer to what was asked in this session, an empty list when it failed.
    /// False for an answer of a session that has ended, which is dropped. </summary>
    function Loaded(Session: Integer; const Zones: TArray<TTimeZoneOption>): Boolean;
    /// <summary> The end of the session. </summary>
    procedure Forget;
    /// <summary> Makes the options and selects the zone of the device among them; the note is
    /// empty when there is nothing to tell. </summary>
    procedure Offer(const Device: string; out Captions: TArray<string>; out Note: string);
    /// <summary> False when the index is no option or the one already selected. </summary>
    function Select(Index: Integer): Boolean;
    function SelectedName: string;
    property Selected: Integer read FSelected;
    property IsLoading: Boolean read FIsLoading;
    property Session: Integer read FSession;
  end;

implementation

uses
  System.SysUtils, UI.Texts;

const
  UtcZone = 'UTC';

function ZoneCaption(const Zone: TTimeZoneOption): string;
begin
  if Zone.Offset = '' then
    Result := Zone.Name
  else
    Result := STextReportZoneOption.Replace('{zone}', Zone.Name).Replace('{offset}',
      Zone.Offset);
end;

function TReportZones.StartLoading: Boolean;
begin
  Result := (FListed = nil) and not FIsLoading;
  FIsLoading := FIsLoading or Result;
end;

function TReportZones.Loaded(Session: Integer; const Zones: TArray<TTimeZoneOption>): Boolean;
begin
  Result := Session = FSession;
  if not Result then
    Exit;
  FIsLoading := False;
  FListed := Zones;
end;

procedure TReportZones.Forget;
begin
  Inc(FSession);
  FListed := nil;
  FIsLoading := False;
end;

procedure TReportZones.Offer(const Device: string; out Captions: TArray<string>;
  out Note: string);
begin
  if FListed <> nil then
    OfferListed(Device, Captions, Note)
  else
    OfferDevice(Device, Captions, Note);
end;

// The names are written exactly as the API lists them.
procedure TReportZones.OfferListed(const Device: string; out Captions: TArray<string>;
  out Note: string);
var
  Index: Integer;
begin
  SetLength(FNames, Length(FListed));
  SetLength(Captions, Length(FListed));
  for Index := 0 to High(FListed) do
  begin
    FNames[Index] := FListed[Index].Name;
    Captions[Index] := ZoneCaption(FListed[Index]);
  end;
  Note := '';
  FSelected := IndexOf(Device);
  if FSelected >= 0 then
    Exit;
  if IndexOf(UtcZone) < 0 then
  begin
    FNames := FNames + [UtcZone];
    Captions := Captions + [UtcZone];
  end;
  FSelected := IndexOf(UtcZone);
  Note := STextReportZoneNotFound;
end;

// Without the list: the zone of the device, and UTC once it is known there is none to wait for.
procedure TReportZones.OfferDevice(const Device: string; out Captions: TArray<string>;
  out Note: string);
begin
  if Device = '' then
    FNames := [UtcZone]
  else if FIsLoading or (Device = UtcZone) then
    FNames := [Device]
  else
    FNames := [Device, UtcZone];
  Captions := Copy(FNames);
  FSelected := 0;
  if Device = '' then
    Note := STextReportZoneNotFound
  else
    Note := '';
end;

function TReportZones.IndexOf(const Name: string): Integer;
begin
  for Result := 0 to High(FNames) do
    if FNames[Result] = Name then
      Exit;
  Result := -1;
end;

function TReportZones.Select(Index: Integer): Boolean;
begin
  Result := (Index >= 0) and (Index <= High(FNames)) and (Index <> FSelected);
  if Result then
    FSelected := Index;
end;

function TReportZones.SelectedName: string;
begin
  Result := FNames[FSelected];
end;

end.
