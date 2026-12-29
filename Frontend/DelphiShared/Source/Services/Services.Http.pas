unit Services.Http;

interface

uses
  System.SysUtils;

type
  THttpRequest = record
    Method: string;
    Url: string;
    Body: string;
    /// <summary> Empty for a call without authentication. </summary>
    BearerToken: string;
    /// <summary> What the answer may be; empty for JSON. </summary>
    Accept: string;
  end;

  THttpResponse = record
    Status: Integer;
    /// <summary> The bytes as received: a report is not text. </summary>
    Content: TBytes;
    function IsSuccess: Boolean;
    /// <summary> The content of a text answer, which is UTF-8. </summary>
    function Body: string;
  end;

  /// <summary> The only contact with the network. Without an answer it raises EApiFailure. </summary>
  IHttpTransport = interface
    ['{8E0B3C41-6A5F-4B72-9D1E-2F4C7A8B9C10}']
    function Execute(const Request: THttpRequest): THttpResponse;
    /// <summary> Cancels the calls in flight and refuses new ones. </summary>
    procedure Shutdown;
  end;

implementation

function THttpResponse.Body: string;
begin
  Result := TEncoding.UTF8.GetString(Content);
end;

function THttpResponse.IsSuccess: Boolean;
begin
  Result := (Status >= 200) and (Status < 300);
end;

end.
