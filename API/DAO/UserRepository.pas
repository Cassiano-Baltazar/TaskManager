unit UserRepository;

interface

uses
  AuthEntity, Repositories;

type
  TUserRepository = class(TInterfacedObject, IUserRepository)
  public
    function TryFindByName(const AUserName: string; out ACredentials: TUserCredentials): Boolean;
  end;

implementation

uses
  Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, Database;

function TUserRepository.TryFindByName(const AUserName: string; out ACredentials: TUserCredentials): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'SELECT ID_USERS, USER_NAME, USER_PASS FROM dbo.USERS WHERE USER_NAME = :USER_NAME';
    LQuery.ParamByName('USER_NAME').AsWideString := AUserName;
    LQuery.Open;

    Result := not LQuery.IsEmpty;
    if Result then
    begin
      ACredentials.User.Id := LQuery.FieldByName('ID_USERS').AsLargeInt;
      ACredentials.User.UserName := LQuery.FieldByName('USER_NAME').AsString;
      ACredentials.PasswordHash := LQuery.FieldByName('USER_PASS').AsString;
    end;
  finally
    LQuery.Free;
  end;
end;

end.
