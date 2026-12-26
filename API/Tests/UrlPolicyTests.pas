unit UrlPolicyTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUrlPolicyTests = class
  public
    [Test]
    [TestCase('Plain', 'GET|/tasks/1|search=a', '|')]
    [TestCase('EncodedUtf8', 'GET|/tasks|search=%C3%A9%F0%9F%9A%80', '|')]
    [TestCase('EncodedControlStaysText', 'GET|/a%0A%0D|x=%00', '|')]
    [TestCase('LonePercent', 'GET|/tasks|search=100%', '|')]
    procedure IsValidUrl_Accepts(const AMethod, APath, AQuery: string);
    [Test]
    [TestCase('InvalidByteInQuery', 'GET|/tasks|search=%FF', '|')]
    [TestCase('TruncatedSequence', 'GET|/tasks|search=%C3', '|')]
    [TestCase('InvalidByteInPath', 'GET|/tasks/%FF|', '|')]
    procedure IsValidUrl_RefusesInvalidUtf8(const AMethod, APath, AQuery: string);
    [Test]
    procedure IsValidUrl_RefusesControlCharactersAnywhere;
  end;

implementation

uses
  UrlPolicy;

procedure TUrlPolicyTests.IsValidUrl_Accepts(const AMethod, APath, AQuery: string);
begin
  Assert.IsTrue(IsValidUrl(AMethod, APath, AQuery));
end;

procedure TUrlPolicyTests.IsValidUrl_RefusesInvalidUtf8(const AMethod, APath, AQuery: string);
begin
  Assert.IsFalse(IsValidUrl(AMethod, APath, AQuery));
end;

procedure TUrlPolicyTests.IsValidUrl_RefusesControlCharactersAnywhere;
begin
  Assert.IsFalse(IsValidUrl('GE' + #27 + 'T', '/tasks', ''), 'method');
  Assert.IsFalse(IsValidUrl('GET', '/tasks' + #13 + 'x', ''), 'path');
  Assert.IsFalse(IsValidUrl('GET', '/tasks', 'search=' + #9), 'query');
  Assert.IsFalse(IsValidUrl('GET', '/' + #0, ''), 'nul');
end;

initialization
  TDUnitX.RegisterTestFixture(TUrlPolicyTests);

end.
