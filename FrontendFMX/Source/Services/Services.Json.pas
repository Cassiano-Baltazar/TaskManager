unit Services.Json;

interface

uses
  System.JSON, Models.ApiFailure;

const
  /// <summary> Longest text of a server that is put on the screen. </summary>
  MaxDisplayTextLength = 300;

/// <summary> A JSON object with string members, given as name and value in turns. </summary>
function JsonBody(const NamesAndValues: array of string): string;

/// <summary> Nil unless the text is a JSON object. The caller frees it. </summary>
function ParseJsonObject(const Text: string): TJSONObject;

/// <summary> The string member at the path; empty when it is missing or is not text. </summary>
function JsonText(Source: TJSONValue; const Path: string): string;

/// <summary> Error bodies are not always JSON (contract 6), so nothing is taken for granted. </summary>
function ParseHttpFailure(Status: Integer; const Body: string): TApiFailure;

implementation

function JsonBody(const NamesAndValues: array of string): string;
var
  Body: TJSONObject;
  Index: Integer;
begin
  Body := TJSONObject.Create;
  try
    Index := 0;
    while Index < High(NamesAndValues) do
    begin
      Body.AddPair(NamesAndValues[Index], NamesAndValues[Index + 1]);
      Inc(Index, 2);
    end;
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function ParseJsonObject(const Text: string): TJSONObject;
var
  Value: TJSONValue;
begin
  Value := TJSONObject.ParseJSONValue(Text);
  if Value is TJSONObject then
    Exit(TJSONObject(Value));
  Value.Free;
  Result := nil;
end;

function JsonText(Source: TJSONValue; const Path: string): string;
var
  Value: TJSONValue;
begin
  Result := '';
  if (Source <> nil) and Source.TryGetValue<TJSONValue>(Path, Value) and (Value is TJSONString) and
    not (Value is TJSONNumber) then
    Result := TJSONString(Value).Value;
end;

function DisplayText(Source: TJSONValue; const Path: string): string;
begin
  Result := Copy(JsonText(Source, Path), 1, MaxDisplayTextLength);
end;

function ParseFieldErrors(Source: TJSONObject): TArray<TFieldError>;
var
  Items: TJSONArray;
  Item: TJSONValue;
  Error: TFieldError;
begin
  Result := nil;
  if (Source = nil) or not Source.TryGetValue<TJSONArray>('errors', Items) then
    Exit;
  for Item in Items do
  begin
    Error.Field := JsonText(Item, 'field');
    Error.Message := DisplayText(Item, 'message');
    if (Error.Field <> '') and (Error.Message <> '') then
      Result := Result + [Error];
  end;
end;

function ParseHttpFailure(Status: Integer; const Body: string): TApiFailure;
var
  Source: TJSONObject;
begin
  Source := ParseJsonObject(Body);
  try
    Result := TApiFailure.Http(Status, DisplayText(Source, 'message'), ParseFieldErrors(Source));
  finally
    Source.Free;
  end;
end;

end.
