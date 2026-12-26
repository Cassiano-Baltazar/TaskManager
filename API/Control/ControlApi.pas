unit ControlApi;

// Base of the controls: the GBSwagger registration creates one per request with these two.

interface

uses
  Horse;

type
  TControlApi = class
  protected
    FRequest: THorseRequest;
    FResponse: THorseResponse;
  public
    constructor Create(ARequest: THorseRequest; AResponse: THorseResponse);
  end;

implementation

constructor TControlApi.Create(ARequest: THorseRequest; AResponse: THorseResponse);
begin
  FRequest := ARequest;
  FResponse := AResponse;
end;

end.
