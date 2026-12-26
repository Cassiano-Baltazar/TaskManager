unit AuthEntity;

interface

type
  TLoginRequest = record
    UserName: string;
    Password: string;
  end;

  TUser = record
    Id: Int64;
    UserName: string;
  end;

  TUserCredentials = record
    User: TUser;
    PasswordHash: string;
  end;

  TSession = record
    User: TUser;
    ExpiresAt: TDateTime; // UTC, whole seconds
  end;

  TAccessToken = record
    Token: string;
    ExpiresAt: TDateTime; // UTC
    SessionExpiresAt: TDateTime; // UTC
  end;

  TLoginResult = record
    Access: TAccessToken;
    RefreshToken: string;
    User: TUser;
  end;

implementation

end.
