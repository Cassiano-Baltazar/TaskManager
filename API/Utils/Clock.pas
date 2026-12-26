unit Clock;

interface

type
  IClock = interface
    ['{2F4D9A60-8B17-4C39-B7E2-04A1C6D95B83}']
    function UtcNow: TDateTime;
  end;

  TSystemClock = class(TInterfacedObject, IClock)
  public
    function UtcNow: TDateTime;
  end;

implementation

uses
  System.SysUtils, System.DateUtils;

function TSystemClock.UtcNow: TDateTime;
begin
  Result := TDateTime.NowUTC;
end;

end.
