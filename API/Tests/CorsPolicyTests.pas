unit CorsPolicyTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCorsPolicyTests = class
  public
    [Test]
    [TestCase('Listed', 'http://localhost:4200,True')]
    [TestCase('Unlisted', 'http://evil.test,False')]
    [TestCase('Prefix', 'http://localhost:42000,False')]
    [TestCase('OtherCase', 'HTTP://LOCALHOST:4200,False')]
    [TestCase('Missing', ',False')]
    [TestCase('NullOrigin', 'null,False')]
    [TestCase('Wildcard', '*,False')]
    procedure IsOriginAllowed_DecidesByExactMatch(const AOrigin: string; AExpected: Boolean);
  end;

implementation

uses
  CorsPolicy;

procedure TCorsPolicyTests.IsOriginAllowed_DecidesByExactMatch(const AOrigin: string; AExpected: Boolean);
begin
  // "null" and "*" are listed on purpose: they are never echoed back.
  Assert.AreEqual(AExpected, IsOriginAllowed(AOrigin, ['http://localhost:4200', 'null', '*']));
end;

initialization
  TDUnitX.RegisterTestFixture(TCorsPolicyTests);

end.
