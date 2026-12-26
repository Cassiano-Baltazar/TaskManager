unit SessionRepository;

interface

uses
  AuthEntity, Repositories;

type
  TSessionRepository = class(TInterfacedObject, ISessionRepository)
  public
    procedure DeleteExpired(ANowUtc: TDateTime);
    procedure Insert(const ATokenHash: string; const ASession: TSession);
    function TryFind(const ATokenHash: string; out ASession: TSession): Boolean;
    procedure Delete(const ATokenHash: string);
  end;

implementation

uses
  Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, Database;

procedure TSessionRepository.DeleteExpired(ANowUtc: TDateTime);
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'DELETE FROM dbo.USER_SESSION WHERE EXPIRES_AT <= :NOW_UTC';
    LQuery.ParamByName('NOW_UTC').AsDateTime := ANowUtc;
    LQuery.ExecSQL;
  finally
    LQuery.Free;
  end;
end;

procedure TSessionRepository.Insert(const ATokenHash: string; const ASession: TSession);
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'INSERT INTO dbo.USER_SESSION (TOKEN_HASH, ID_USERS, EXPIRES_AT) ' +
      'VALUES (:TOKEN_HASH, :ID_USERS, :EXPIRES_AT)';
    LQuery.ParamByName('TOKEN_HASH').AsString := ATokenHash;
    LQuery.ParamByName('ID_USERS').AsLargeInt := ASession.User.Id;
    LQuery.ParamByName('EXPIRES_AT').AsDateTime := ASession.ExpiresAt;
    LQuery.ExecSQL;
  finally
    LQuery.Free;
  end;
end;

function TSessionRepository.TryFind(const ATokenHash: string; out ASession: TSession): Boolean;
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    // The cast lets the legacy "SQL Server" ODBC driver, which reads datetime2 as text, return a date.
    LQuery.SQL.Text := 'SELECT S.ID_USERS, U.USER_NAME, CAST(S.EXPIRES_AT AS datetime) AS EXPIRES_AT ' +
      'FROM dbo.USER_SESSION S INNER JOIN dbo.USERS U ON U.ID_USERS = S.ID_USERS ' +
      'WHERE S.TOKEN_HASH = :TOKEN_HASH';
    LQuery.ParamByName('TOKEN_HASH').AsString := ATokenHash;
    LQuery.Open;

    Result := not LQuery.IsEmpty;
    if Result then
    begin
      ASession.User.Id := LQuery.FieldByName('ID_USERS').AsLargeInt;
      ASession.User.UserName := LQuery.FieldByName('USER_NAME').AsString;
      ASession.ExpiresAt := LQuery.FieldByName('EXPIRES_AT').AsDateTime;
    end;
  finally
    LQuery.Free;
  end;
end;

procedure TSessionRepository.Delete(const ATokenHash: string);
var
  LQuery: TFDQuery;
begin
  LQuery := NewDatabaseQuery;
  try
    LQuery.SQL.Text := 'DELETE FROM dbo.USER_SESSION WHERE TOKEN_HASH = :TOKEN_HASH';
    LQuery.ParamByName('TOKEN_HASH').AsString := ATokenHash;
    LQuery.ExecSQL;
  finally
    LQuery.Free;
  end;
end;

end.
