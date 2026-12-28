unit GlyphFallbackTests;

// Against the Arial of the Windows that runs the tests.

interface

uses
  DUnitX.TestFramework, GlyphFallback;

type
  [TestFixture]
  TGlyphFallbackTests = class
  private
    FFallback: TGlyphFallback;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Printable_CharactersOfTheFont_AreKept;
    [Test]
    procedure Printable_CharacterTheFontLacks_BecomesABox;
    [Test]
    procedure Printable_SurrogatePairOrLoneHalf_BecomesOneBox;
    [Test]
    procedure Printable_VariationSelector_IsDropped;
  end;

implementation

const
  BOX = #$25A1;

procedure TGlyphFallbackTests.Setup;
begin
  FFallback := TGlyphFallback.Create('Arial');
end;

procedure TGlyphFallbackTests.TearDown;
begin
  FFallback.Free;
end;

procedure TGlyphFallbackTests.Printable_CharactersOfTheFont_AreKept;
const
  // Latin with accents, Greek, Cyrillic, Hebrew, Arabic, a combining mark and a joiner.
  TEXT = 'a'#$00E7#$00E3'o '#$03B1' '#$041F' '#$05E9#$05DC' '#$0645#$0631' e'#$0301#$200D;
begin
  Assert.AreEqual(TEXT, FFallback.Printable(TEXT));
  Assert.AreEqual('', FFallback.Printable(''));
end;

procedure TGlyphFallbackTests.Printable_CharacterTheFontLacks_BecomesABox;
begin
  Assert.AreEqual('a' + BOX + BOX + ' b', FFallback.Printable('a'#$4F60#$597D' b'));
end;

procedure TGlyphFallbackTests.Printable_SurrogatePairOrLoneHalf_BecomesOneBox;
begin
  Assert.AreEqual(BOX + ' ' + BOX + ' ' + BOX, FFallback.Printable(#$D83D#$DE00' '#$D83D' '#$DE00));
end;

procedure TGlyphFallbackTests.Printable_VariationSelector_IsDropped;
begin
  Assert.AreEqual(BOX + 'x', FFallback.Printable(#$2713#$FE0F'x'));
end;

initialization
  TDUnitX.RegisterTestFixture(TGlyphFallbackTests);

end.
