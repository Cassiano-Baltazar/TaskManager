unit PasswordHasher;

// Stored form (contract section 7): pbkdf2-sha256$<iterations>$<salt>$<hash>

interface

uses
  System.SysUtils;

const
  // Verified when the user name is unknown, so both failures take the same time.
  DUMMY_PASSWORD_HASH = 'pbkdf2-sha256$600000$AAAAAAAAAAAAAAAAAAAAAA==$AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';

type
  IPasswordHasher = interface
    ['{B3A1E6D8-2C74-4F95-8E0B-6A7D13C5F249}']
    function Hash(const APassword: string): string;
    function Verify(const APassword, AStoredHash: string): Boolean;
  end;

  TPbkdf2PasswordHasher = class(TInterfacedObject, IPasswordHasher)
  public
    function Hash(const APassword: string): string;
    function Verify(const APassword, AStoredHash: string): Boolean;
  end;

implementation

uses
  System.NetEncoding, WinCrypto;

const
  SCHEME = 'pbkdf2-sha256';
  SEPARATOR = '$';
  ITERATIONS = 600000;
  MAX_ITERATIONS = 10000000;
  SALT_LENGTH = 16;
  KEY_LENGTH = 32;
  PART_COUNT = 4;
  // Only spends the time: its result is thrown away.
  DECOY_SALT: array[0..SALT_LENGTH - 1] of Byte = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);

function Derive(const APassword: string; const ASalt: TBytes; AIterations: Integer): TBytes;
begin
  Result := Pbkdf2Sha256(TEncoding.UTF8.GetBytes(APassword), ASalt, AIterations, KEY_LENGTH);
end;

function TryParse(const AStoredHash: string; out AIterations: Integer; out ASalt, AKey: TBytes): Boolean;
var
  LParts: TArray<string>;
begin
  LParts := AStoredHash.Split([SEPARATOR]);
  Result := (Length(LParts) = PART_COUNT) and (LParts[0] = SCHEME) and TryStrToInt(LParts[1], AIterations)
    and (AIterations > 0) and (AIterations <= MAX_ITERATIONS);
  if not Result then
    Exit;

  try
    ASalt := TNetEncoding.Base64String.DecodeStringToBytes(LParts[2]);
    AKey := TNetEncoding.Base64String.DecodeStringToBytes(LParts[3]);
  except
    on E: Exception do
      Exit(False); // text that is not Base64 is just another malformed value
  end;
  Result := (Length(ASalt) = SALT_LENGTH) and (Length(AKey) = KEY_LENGTH);
end;

// Looks at every byte, so the time does not tell how many of them matched.
function SameBytesInConstantTime(const ALeft, ARight: TBytes): Boolean;
var
  I, LDifference: Integer;
begin
  LDifference := Length(ALeft) xor Length(ARight);
  for I := 0 to High(ALeft) do
    if I <= High(ARight) then
      LDifference := LDifference or (ALeft[I] xor ARight[I]);
  Result := LDifference = 0;
end;

function TPbkdf2PasswordHasher.Hash(const APassword: string): string;
var
  LSalt: TBytes;
begin
  LSalt := RandomBytes(SALT_LENGTH);
  Result := string.Join(SEPARATOR, [SCHEME, ITERATIONS.ToString,
    TNetEncoding.Base64String.EncodeBytesToString(LSalt),
    TNetEncoding.Base64String.EncodeBytesToString(Derive(APassword, LSalt, ITERATIONS))]);
end;

function TPbkdf2PasswordHasher.Verify(const APassword, AStoredHash: string): Boolean;
var
  LIterations: Integer;
  LSalt, LKey, LDecoy: TBytes;
begin
  if not TryParse(AStoredHash, LIterations, LSalt, LKey) then
  begin
    SetLength(LDecoy, SALT_LENGTH);
    Move(DECOY_SALT, LDecoy[0], SALT_LENGTH);
    Derive(APassword, LDecoy, ITERATIONS);
    Exit(False);
  end;
  Result := SameBytesInConstantTime(Derive(APassword, LSalt, LIterations), LKey);
end;

end.
