unit TimeZoneDto;

interface

uses
  System.Generics.Collections, GBSwagger.Model.Attributes;

type
  TTimeZoneDto = class
  private
    FName: string;
    FOffset: string;
  public
    property name: string read FName write FName;
    [SwagProp('offset', 'Of now, as +HH:MM or -HH:MM; only for display')]
    property offset: string read FOffset write FOffset;
  end;

  TTimeZoneListDto = class
  private
    FData: TList<TTimeZoneDto>;
  public
    property data: TList<TTimeZoneDto> read FData write FData;
  end;

implementation

end.
