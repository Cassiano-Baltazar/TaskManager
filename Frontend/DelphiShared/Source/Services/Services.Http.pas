unit Services.Http;

interface

type
  THttpRequest = record
    Method: string;
    Url: string;
    Body: string;
    /// <summary> Empty for a call without authentication. </summary>
    BearerToken: string;
  end;

  THttpResponse = record
    Status: Integer;
    Body: string;
    function IsSuccess: Boolean;
  end;

  /// <summary> The only contact with the network. Without an answer it raises EApiFailure. </summary>
  IHttpTransport = interface
    ['{8E0B3C41-6A5F-4B72-9D1E-2F4C7A8B9C10}']
    function Execute(const Request: THttpRequest): THttpResponse;
    /// <summary> Cancels the calls in flight and refuses new ones. </summary>
    procedure Shutdown;
  end;

implementation

function THttpResponse.IsSuccess: Boolean;
begin
  Result := (Status >= 200) and (Status < 300);
end;

end.
