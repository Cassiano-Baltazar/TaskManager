unit TaskDto;

// Shapes of the task bodies, used to document them in Swagger.
// The property names are the JSON names of docs/api-contract.md.

interface

uses
  System.Generics.Collections, GBSwagger.Model.Attributes;

type
  TTaskBody = class
  private
    FDescription: string;
    FPriority: Integer;
  public
    property description: string read FDescription write FDescription;
    property priority: Integer read FPriority write FPriority;
  end;

  TTaskStatusBody = class
  private
    FStatus: Integer;
  public
    property status: Integer read FStatus write FStatus;
  end;

  TTaskDto = class
  private
    FId: Int64;
    FDescription: string;
    FPriority: Integer;
    FStatus: Integer;
    FCreated: string;
    FFinished: string;
  public
    property id: Int64 read FId write FId;
    property description: string read FDescription write FDescription;
    property priority: Integer read FPriority write FPriority;
    property status: Integer read FStatus write FStatus;
    property created: string read FCreated write FCreated;
    [SwagProp('finished', 'UTC date and time; null while the task is not Done')]
    property finished: string read FFinished write FFinished;
  end;

  TTaskPageDto = class
  private
    FData: TList<TTaskDto>;
    FPageIndex: Integer;
    FPageSize: Integer;
    FTotalPages: Int64;
    FTotalResults: Int64;
  public
    property data: TList<TTaskDto> read FData write FData;
    property pageIndex: Integer read FPageIndex write FPageIndex;
    property pageSize: Integer read FPageSize write FPageSize;
    property totalPages: Int64 read FTotalPages write FTotalPages;
    property totalResults: Int64 read FTotalResults write FTotalResults;
  end;

implementation

end.
