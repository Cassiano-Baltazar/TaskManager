unit HttpJsonTests;

interface

uses
  DUnitX.TestFramework, TaskEntity;

type
  [TestFixture]
  THttpJsonTests = class
  public
    [Test]
    [TestCase('Text', '{"a":"x"}|x', '|')]
    [TestCase('Missing', '{}|', '|')]
    [TestCase('Null', '{"a":null}|', '|')]
    [TestCase('Number', '{"a":1}|', '|')]
    [TestCase('Boolean', '{"a":true}|', '|')]
    [TestCase('Object', '{"a":{}}|', '|')]
    [TestCase('OtherCase', '{"A":"x"}|', '|')]
    procedure JsonText_ReadsOnlyStrings(const AJson, AExpected: string);
    [Test]
    procedure StatusForError_EachErrorClass_HasItsHttpStatus;
    [Test]
    [TestCase('Missing', '{}|isMissing|0', '|')]
    [TestCase('Null', '{"a":null}|isMissing|0', '|')]
    [TestCase('Integer', '{"a":2}|isPresent|2', '|')]
    [TestCase('Negative', '{"a":-1}|isPresent|-1', '|')]
    [TestCase('Text', '{"a":"1"}|isNotAnInteger|0', '|')]
    [TestCase('Fraction', '{"a":1.5}|isNotAnInteger|0', '|')]
    [TestCase('WholeFraction', '{"a":1.0}|isNotAnInteger|0', '|')]
    [TestCase('Exponent', '{"a":1e0}|isNotAnInteger|0', '|')]
    [TestCase('TooLarge', '{"a":99999999999999999999}|isNotAnInteger|0', '|')]
    [TestCase('Boolean', '{"a":true}|isNotAnInteger|0', '|')]
    procedure JsonInteger_TakesOnlyWholeNumbers(const AJson: string; AState: TIntegerState; AValue: Integer);
  end;

implementation

uses
  System.JSON, Horse, HttpJson, ApiErrors;

procedure THttpJsonTests.JsonText_ReadsOnlyStrings(const AJson, AExpected: string);
var
  LObject: TJSONObject;
begin
  LObject := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
  try
    Assert.AreEqual(AExpected, JsonText(LObject, 'a'));
  finally
    LObject.Free;
  end;
end;

procedure THttpJsonTests.StatusForError_EachErrorClass_HasItsHttpStatus;

  procedure Check(AError: EApiError; AExpected: THTTPStatus);
  begin
    try
      Assert.AreEqual<Integer>(Integer(AExpected), Integer(StatusForError(AError)), AError.ClassName);
    finally
      AError.Free;
    end;
  end;

begin
  Check(EValidationError.Create(nil), THTTPStatus.BadRequest);
  Check(EInvalidBody.Create, THTTPStatus.BadRequest);
  Check(EUnauthorized.Create, THTTPStatus.Unauthorized);
  Check(ENotFound.Create('Task not found.'), THTTPStatus.NotFound);
  Check(EConflict.Create('Conflict.'), THTTPStatus.Conflict);
  Check(EUnprocessable.Create('Too many.'), THTTPStatus.UnprocessableEntity);
end;

procedure THttpJsonTests.JsonInteger_TakesOnlyWholeNumbers(const AJson: string; AState: TIntegerState;
  AValue: Integer);
var
  LObject: TJSONObject;
  LInput: TIntegerInput;
begin
  LObject := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
  try
    LInput := JsonInteger(LObject, 'a');
    Assert.AreEqual<TIntegerState>(AState, LInput.State);
    Assert.AreEqual<Int64>(AValue, LInput.Value);
  finally
    LObject.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THttpJsonTests);

end.
