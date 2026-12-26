unit PasswordHasherTests;

interface

uses
  DUnitX.TestFramework, PasswordHasher;

type
  [TestFixture]
  TPasswordHasherTests = class
  private
    FHasher: IPasswordHasher;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure Verify_ContractTestVector_Matches;
    [Test]
    procedure Verify_WrongPassword_DoesNotMatch;
    [Test]
    procedure Hash_NewPassword_HasContractFormatAndUniqueSalt;
    [Test]
    [TestCase('Empty', '')]
    [TestCase('OldMd5', '21232f297a57a5a743894a0e4a801fc3')]
    [TestCase('WrongPrefix', 'pbkdf2-sha1$600000$AAECAwQFBgcICQoLDA0ODw==$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=')]
    [TestCase('MissingHash', 'pbkdf2-sha256$600000$AAECAwQFBgcICQoLDA0ODw==')]
    [TestCase('BadIterations', 'pbkdf2-sha256$abc$AAECAwQFBgcICQoLDA0ODw==$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=')]
    [TestCase('ZeroIterations', 'pbkdf2-sha256$0$AAECAwQFBgcICQoLDA0ODw==$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=')]
    [TestCase('ShortSalt', 'pbkdf2-sha256$600000$AAEC$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=')]
    [TestCase('NotBase64', 'pbkdf2-sha256$600000$!!!!$????')]
    procedure Verify_MalformedStoredText_DoesNotMatch(const AStoredHash: string);
    [Test]
    procedure Verify_DummyHash_IsWellFormedAndNeverMatches;
    [Test]
    procedure Verify_MalformedStoredText_TakesAsLongAsARealOne;
  end;

implementation

uses
  System.SysUtils, System.Diagnostics;

const
  VECTOR = 'pbkdf2-sha256$600000$AAECAwQFBgcICQoLDA0ODw==$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=';
  STORED_LENGTH = 90;

procedure TPasswordHasherTests.Setup;
begin
  FHasher := TPbkdf2PasswordHasher.Create;
end;

procedure TPasswordHasherTests.Verify_ContractTestVector_Matches;
begin
  Assert.IsTrue(FHasher.Verify('password', VECTOR));
end;

procedure TPasswordHasherTests.Verify_WrongPassword_DoesNotMatch;
begin
  Assert.IsFalse(FHasher.Verify('Password', VECTOR));
end;

procedure TPasswordHasherTests.Hash_NewPassword_HasContractFormatAndUniqueSalt;
var
  LFirst, LSecond: string;
begin
  LFirst := FHasher.Hash('S3nha-' + #$00E7);
  LSecond := FHasher.Hash('S3nha-' + #$00E7);

  Assert.StartsWith('pbkdf2-sha256$600000$', LFirst);
  Assert.AreEqual<Integer>(STORED_LENGTH, Length(LFirst));
  Assert.AreNotEqual(LFirst, LSecond);
  Assert.IsTrue(FHasher.Verify('S3nha-' + #$00E7, LFirst));
end;

procedure TPasswordHasherTests.Verify_MalformedStoredText_DoesNotMatch(const AStoredHash: string);
begin
  Assert.IsFalse(FHasher.Verify('password', AStoredHash));
end;

procedure TPasswordHasherTests.Verify_DummyHash_IsWellFormedAndNeverMatches;
begin
  Assert.AreEqual<Integer>(STORED_LENGTH, Length(DUMMY_PASSWORD_HASH));
  Assert.IsFalse(FHasher.Verify('password', DUMMY_PASSWORD_HASH));
end;

// A fast refusal would tell that the user exists and has a broken password.
procedure TPasswordHasherTests.Verify_MalformedStoredText_TakesAsLongAsARealOne;
var
  LReal, LMalformed: TStopwatch;
begin
  LReal := TStopwatch.StartNew;
  FHasher.Verify('password', VECTOR);
  LReal.Stop;

  LMalformed := TStopwatch.StartNew;
  FHasher.Verify('password', 'not a stored hash');
  LMalformed.Stop;

  Assert.IsTrue(LMalformed.ElapsedMilliseconds > LReal.ElapsedMilliseconds div 3,
    Format('malformed %d ms, real %d ms', [LMalformed.ElapsedMilliseconds, LReal.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TPasswordHasherTests);

end.
