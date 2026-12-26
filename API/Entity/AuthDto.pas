unit AuthDto;

// Shapes of the authentication bodies, used to document them in Swagger.
// The property names are the JSON names of docs/api-contract.md.

interface

uses
  System.Generics.Collections;

type
  TLoginBody = class
  private
    FUserName: string;
    FPassword: string;
  public
    property userName: string read FUserName write FUserName;
    property password: string read FPassword write FPassword;
  end;

  TRefreshTokenBody = class
  private
    FRefreshToken: string;
  public
    property refreshToken: string read FRefreshToken write FRefreshToken;
  end;

  TUserDto = class
  private
    FId: Int64;
    FUserName: string;
  public
    property id: Int64 read FId write FId;
    property userName: string read FUserName write FUserName;
  end;

  TLoginDto = class
  private
    FToken: string;
    FExpiresAt: string;
    FRefreshToken: string;
    FSessionExpiresAt: string;
    FUser: TUserDto;
  public
    property token: string read FToken write FToken;
    property expiresAt: string read FExpiresAt write FExpiresAt;
    property refreshToken: string read FRefreshToken write FRefreshToken;
    property sessionExpiresAt: string read FSessionExpiresAt write FSessionExpiresAt;
    property user: TUserDto read FUser write FUser;
  end;

  TTokenDto = class
  private
    FToken: string;
    FExpiresAt: string;
    FSessionExpiresAt: string;
  public
    property token: string read FToken write FToken;
    property expiresAt: string read FExpiresAt write FExpiresAt;
    property sessionExpiresAt: string read FSessionExpiresAt write FSessionExpiresAt;
  end;

  THealthDto = class
  private
    FStatus: string;
  public
    property status: string read FStatus write FStatus;
  end;

  TFieldErrorDto = class
  private
    FField: string;
    FMessage: string;
  public
    property field: string read FField write FField;
    property message: string read FMessage write FMessage;
  end;

  TErrorDto = class
  private
    FSuccess: Boolean;
    FMessage: string;
    FErrors: TList<TFieldErrorDto>;
  public
    property success: Boolean read FSuccess write FSuccess;
    property message: string read FMessage write FMessage;
    property errors: TList<TFieldErrorDto> read FErrors write FErrors;
  end;

implementation

end.
