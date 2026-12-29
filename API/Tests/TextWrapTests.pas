unit TextWrapTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextWrapTests = class
  public
    [Test]
    [TestCase('Fits', 'one two|one two', '|')]
    [TestCase('ByWords', 'one two three four|one two/three four', '|')]
    [TestCase('LongWord', 'abcdefghijklmnopqrstuvw|abcdefghij/klmnopqrst/uvw', '|')]
    [TestCase('LongWordAfterAShortOne', 'ab cdefghijklmnop|ab/cdefghijkl/mnop', '|')]
    [TestCase('SpacesKeptInsideALine', 'a  b|a  b', '|')]
    [TestCase('SpacesDroppedAtALineBreak', 'abcdefghij  b|abcdefghij/b', '|')]
    [TestCase('Empty', '|', '|')]
    procedure WrapText_TenCharactersALine(const AText, AExpected: string);
    [Test]
    procedure WrapText_DoesNotSplitASurrogatePairOrACombiningMark;
    [Test]
    procedure WrapText_CharacterWiderThanTheLine_StillEnds;
  end;

implementation

uses
  System.SysUtils, TextWrap;

function OnePerCharacter(const AText: string): Single;
begin
  Result := Length(AText);
end;

function Wrapped(const AText: string; AWidth: Single): string;
begin
  Result := string.Join('/', WrapText(AText, AWidth, OnePerCharacter));
end;

procedure TTextWrapTests.WrapText_TenCharactersALine(const AText, AExpected: string);
begin
  Assert.AreEqual(AExpected, Wrapped(AText, 10));
end;

procedure TTextWrapTests.WrapText_DoesNotSplitASurrogatePairOrACombiningMark;
const
  ROCKET = #$D83D#$DE80;
  ACCENTED = 'e'#$0301;
begin
  Assert.AreEqual('abc/' + ROCKET, Wrapped('abc' + ROCKET, 4));
  Assert.AreEqual('abc/' + ACCENTED, Wrapped('abc' + ACCENTED, 4));
end;

procedure TTextWrapTests.WrapText_CharacterWiderThanTheLine_StillEnds;
begin
  Assert.AreEqual('a/b', Wrapped('ab', 0.5));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextWrapTests);

end.
