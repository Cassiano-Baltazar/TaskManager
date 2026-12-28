unit TimeZoneControl;

interface

uses
  ControlApi, GBSwagger.Path.Attributes, AuthDto, TimeZoneDto;

type
  [SwagPath('time-zones', 'Time zones')]
  TTimeZoneControl = class(TControlApi)
  public
    [SwagGET('List the time zones a report can use, sorted by name, with their offsets of now')]
    [SwagResponse(200, TTimeZoneListDto)]
    [SwagResponse(401, TErrorDto)]
    [SwagResponse(413, TErrorDto)]
    [SwagResponse(500, TErrorDto)]
    procedure GetList;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, HttpJson, ServiceFactory, TimeZones;

function TimeZonesToJson(const AZones: TArray<TTimeZoneOffset>): TJSONObject;
var
  LData: TJSONArray;
  LZone: TTimeZoneOffset;
begin
  LData := TJSONArray.Create;
  for LZone in AZones do
    LData.AddElement(TJSONObject.Create
      .AddPair('name', LZone.Name)
      .AddPair('offset', FormatUtcOffset(LZone.OffsetMinutes)));

  Result := TJSONObject.Create;
  Result.AddPair('data', LData);
end;

procedure TTimeZoneControl.GetList;
begin
  SendJson(FResponse, TimeZonesToJson(NewTimeZones.List(TDateTime.NowUTC)));
end;

end.
