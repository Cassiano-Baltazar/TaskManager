unit TokenService;

interface

uses
  AuthEntity;

type
  ITokenService = interface
    ['{7D25F0C3-9A41-4B6E-91D7-3C8E54A2B60F}']
    function CreateAccessToken(const AUser: TUser; AIssuedUtc, AExpiresUtc: TDateTime): string;
    function NewRefreshToken: string;
    function HashRefreshToken(const ARefreshToken: string): string;
  end;

  TJwtTokenService = class(TInterfacedObject, ITokenService)
  private
    FSecret: string;
  public
    constructor Create(const ASecret: string);
    function CreateAccessToken(const AUser: TUser; AIssuedUtc, AExpiresUtc: TDateTime): string;
    function NewRefreshToken: string;
    function HashRefreshToken(const ARefreshToken: string): string;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, System.NetEncoding, System.Hash,
  JOSE.Core.JWT, JOSE.Core.Builder, WinCrypto;

const
  REFRESH_TOKEN_BYTES = 32;

constructor TJwtTokenService.Create(const ASecret: string);
begin
  inherited Create;
  FSecret := ASecret;
end;

function UnixSeconds(AUtc: TDateTime): TJSONNumber;
begin
  Result := TJSONNumber.Create(DateTimeToUnix(AUtc, True));
end;

function TJwtTokenService.CreateAccessToken(const AUser: TUser; AIssuedUtc, AExpiresUtc: TDateTime): string;
var
  LToken: TJWT;
begin
  LToken := TJWT.Create;
  try
    LToken.Claims.JSON.AddPair('sub', AUser.Id.ToString);
    LToken.Claims.JSON.AddPair('name', AUser.UserName);
    LToken.Claims.JSON.AddPair('iat', UnixSeconds(AIssuedUtc));
    LToken.Claims.JSON.AddPair('exp', UnixSeconds(AExpiresUtc));
    Result := TJOSE.SHA256CompactToken(FSecret, LToken);
  finally
    LToken.Free;
  end;
end;

function TJwtTokenService.NewRefreshToken: string;
begin
  Result := TNetEncoding.Base64URL.EncodeBytesToString(RandomBytes(REFRESH_TOKEN_BYTES));
end;

function TJwtTokenService.HashRefreshToken(const ARefreshToken: string): string;
begin
  Result := THashSHA2.GetHashString(ARefreshToken);
end;

end.
