unit HealthControl;

interface

uses
  ControlApi, GBSwagger.Path.Attributes, AuthDto;

type
  [SwagPath('health', 'Health')]
  THealthControl = class(TControlApi)
  public
    [SwagGET('Check that the API is answering', True)]
    [SwagResponse(200, THealthDto)]
    [SwagResponse(413, TErrorDto)]
    procedure Check;
  end;

implementation

uses
  System.JSON, HttpJson;

procedure THealthControl.Check;
begin
  SendJson(FResponse, TJSONObject.Create.AddPair('status', 'ok'));
end;

end.
