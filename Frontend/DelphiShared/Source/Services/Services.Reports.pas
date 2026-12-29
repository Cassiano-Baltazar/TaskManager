/// <summary> The report endpoints of the API (contract 4.8 and 4.9). </summary>
unit Services.Reports;

interface

uses
  System.SysUtils, Models.TaskQuery, Services.Api;

type
  TTimeZoneOption = record
    Name: string;
    /// <summary> Today's, "+HH:MM" or "-HH:MM", for display only; empty when not sent.
    /// </summary>
    Offset: string;
  end;

  IReportService = interface
    ['{2D9F6B41-8C07-4E5A-A3B2-6F1D84C9E053}']
    function TimeZones: TArray<TTimeZoneOption>;
    /// <summary> The bytes of the PDF with every task of the selection, its dates in the zone.
    /// </summary>
    function Download(const Query: TTaskQuery; const TimeZone: string): TBytes;
  end;

  TReportService = class(TInterfacedObject, IReportService)
  private
    FApi: IApiClient;
  public
    constructor Create(const Api: IApiClient);
    function TimeZones: TArray<TTimeZoneOption>;
    function Download(const Query: TTaskQuery; const TimeZone: string): TBytes;
  end;

implementation

uses
  System.JSON, System.Generics.Collections, Models.ApiFailure, Services.Json;

const
  ReportPath = '/tasks/report';
  TimeZonesPath = '/time-zones';
  PdfSignature = '%PDF-';
  // About 480 are expected; far more would hold the screen while the list is filled.
  MaxTimeZones = 1000;

procedure RefuseAnswer;
begin
  raise EApiFailure.Create(TApiFailure.Unexpected);
end;

function IsPdf(const Content: TBytes): Boolean;
var
  Index: Integer;
begin
  Result := Length(Content) > Length(PdfSignature);
  if Result then
    for Index := 1 to Length(PdfSignature) do
      if Content[Index - 1] <> Ord(PdfSignature[Index]) then
        Exit(False);
end;

function ParseZones(Source: TJSONObject): TArray<TTimeZoneOption>;
var
  Data: TJSONArray;
  Index: Integer;
begin
  if (Source = nil) or not Source.TryGetValue<TJSONArray>('data', Data) or (Data.Count = 0) or
    (Data.Count > MaxTimeZones) then
    RefuseAnswer;
  SetLength(Result, Data.Count);
  for Index := 0 to Data.Count - 1 do
  begin
    Result[Index].Name := Copy(JsonText(Data.Items[Index], 'name'), 1, MaxDisplayTextLength);
    Result[Index].Offset := Copy(JsonText(Data.Items[Index], 'offset'), 1, MaxDisplayTextLength);
    if Result[Index].Name = '' then
      RefuseAnswer;
  end;
end;

constructor TReportService.Create(const Api: IApiClient);
begin
  inherited Create;
  FApi := Api;
end;

function TReportService.TimeZones: TArray<TTimeZoneOption>;
var
  Answer: TJSONObject;
begin
  Answer := ParseJsonObject(FApi.Execute('GET', TimeZonesPath, ''));
  try
    Result := ParseZones(Answer);
  finally
    Answer.Free;
  end;
end;

// What is not a PDF, such as the page of a proxy, is never saved nor handed to a viewer.
function TReportService.Download(const Query: TTaskQuery; const TimeZone: string): TBytes;
begin
  Result := FApi.Download(ReportPath + Query.SelectionQueryString + '&timeZone=' +
    EncodedQueryValue(TimeZone));
  if not IsPdf(Result) then
    RefuseAnswer;
end;

end.
