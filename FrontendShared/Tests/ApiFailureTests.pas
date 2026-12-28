unit ApiFailureTests;

interface

uses
  DUnitX.TestFramework, Models.ApiFailure, Services.Json, Services.Http;

type
  [TestFixture]
  TApiFailureTests = class
  public
    [Test]
    procedure ParseHttpFailure_ApiBody_KeepsMessageAndFieldErrors;
    [Test]
    [TestCase('plain text', 'Not Found')]
    [TestCase('html', '<html></html>')]
    [TestCase('empty', '')]
    [TestCase('array', '[1]')]
    [TestCase('null', 'null')]
    [TestCase('wrong types', '{"message":5,"errors":"x"}')]
    [TestCase('wrong item types', '{"errors":[1,null,{"field":2}]}')]
    procedure ParseHttpFailure_UnexpectedBody_HasNoMessage(const Body: string);
    [Test]
    procedure ParseHttpFailure_VeryLongMessages_AreCut;
    [Test]
    [TestCase('redirect', '302')]
    [TestCase('not modified', '304')]
    procedure IsSuccess_3xx_IsNot(Status: Integer);
  end;

implementation

procedure TApiFailureTests.ParseHttpFailure_ApiBody_KeepsMessageAndFieldErrors;
var
  Failure: TApiFailure;
begin
  Failure := ParseHttpFailure(400, '{"success":false,"message":"Validation failed.",' +
    '"errors":[{"field":"userName","message":"Username is required."}]}');
  Assert.IsTrue(Failure.Kind = fkHttp);
  Assert.AreEqual(400, Failure.Status);
  Assert.AreEqual('Validation failed.', Failure.Message);
  Assert.AreEqual('Username is required.', Failure.FieldMessage('userName'));
  Assert.AreEqual('', Failure.FieldMessage('password'));
end;

procedure TApiFailureTests.ParseHttpFailure_UnexpectedBody_HasNoMessage(const Body: string);
var
  Failure: TApiFailure;
begin
  Failure := ParseHttpFailure(405, Body);
  Assert.AreEqual(405, Failure.Status);
  Assert.AreEqual('', Failure.Message);
  Assert.AreEqual('', Failure.FieldMessage('userName'));
end;

procedure TApiFailureTests.ParseHttpFailure_VeryLongMessages_AreCut;
var
  Long: string;
  Failure: TApiFailure;
begin
  Long := StringOfChar('m', 5000);
  Failure := ParseHttpFailure(400, '{"message":"' + Long + '","errors":[{"field":"userName",' +
    '"message":"' + Long + '"}]}');
  Assert.AreEqual(300, Length(Failure.Message));
  Assert.AreEqual(300, Length(Failure.FieldMessage('userName')));
end;

procedure TApiFailureTests.IsSuccess_3xx_IsNot;
var
  Response: THttpResponse;
begin
  Response.Status := Status;
  Assert.IsFalse(Response.IsSuccess);
end;

initialization
  TDUnitX.RegisterTestFixture(TApiFailureTests);

end.
