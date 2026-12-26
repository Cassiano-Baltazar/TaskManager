unit WinCrypto;

// The few functions of Windows bcrypt.dll the API needs.

interface

uses
  System.SysUtils;

function RandomBytes(ACount: Integer): TBytes;
function Pbkdf2Sha256(const APassword, ASalt: TBytes; AIterations, AKeyLength: Integer): TBytes;

implementation

uses
  Winapi.Windows;

const
  BCRYPT_LIBRARY = 'bcrypt.dll';
  SHA256_ALGORITHM = 'SHA256';
  ALGORITHM_HANDLE_HMAC_FLAG = $00000008;
  USE_SYSTEM_PREFERRED_RNG = $00000002;

function BCryptOpenAlgorithmProvider(out AAlgorithm: Pointer; AAlgorithmId, AImplementation: PWideChar;
  AFlags: ULONG): Integer; stdcall; external BCRYPT_LIBRARY;
function BCryptCloseAlgorithmProvider(AAlgorithm: Pointer; AFlags: ULONG): Integer; stdcall; external BCRYPT_LIBRARY;
function BCryptDeriveKeyPBKDF2(APrf: Pointer; APassword: PByte; APasswordLength: ULONG; ASalt: PByte;
  ASaltLength: ULONG; AIterations: UInt64; ADerivedKey: PByte; ADerivedKeyLength: ULONG; AFlags: ULONG): Integer;
  stdcall; external BCRYPT_LIBRARY;
function BCryptGenRandom(AAlgorithm: Pointer; ABuffer: PByte; ALength, AFlags: ULONG): Integer; stdcall;
  external BCRYPT_LIBRARY;

procedure Check(AStatus: Integer; const AOperation: string);
begin
  if AStatus < 0 then
    raise EOSError.CreateFmt('%s failed with status %.8x', [AOperation, AStatus]);
end;

function RandomBytes(ACount: Integer): TBytes;
begin
  SetLength(Result, ACount);
  Check(BCryptGenRandom(nil, PByte(Result), ACount, USE_SYSTEM_PREFERRED_RNG), 'BCryptGenRandom');
end;

function Pbkdf2Sha256(const APassword, ASalt: TBytes; AIterations, AKeyLength: Integer): TBytes;
var
  LAlgorithm: Pointer;
begin
  SetLength(Result, AKeyLength);
  Check(BCryptOpenAlgorithmProvider(LAlgorithm, SHA256_ALGORITHM, nil, ALGORITHM_HANDLE_HMAC_FLAG),
    'BCryptOpenAlgorithmProvider');
  try
    Check(BCryptDeriveKeyPBKDF2(LAlgorithm, PByte(APassword), Length(APassword), PByte(ASalt), Length(ASalt),
      AIterations, PByte(Result), AKeyLength, 0), 'BCryptDeriveKeyPBKDF2');
  finally
    BCryptCloseAlgorithmProvider(LAlgorithm, 0);
  end;
end;

end.
