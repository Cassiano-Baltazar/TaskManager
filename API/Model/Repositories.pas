unit Repositories;

interface

uses
  AuthEntity, TaskEntity;

type
  IUserRepository = interface
    ['{5E0B7C51-4A53-4E0B-9C1F-7D4B2F0D6A11}']
    function TryFindByName(const AUserName: string; out ACredentials: TUserCredentials): Boolean;
  end;

  // Sessions are keyed by the hash of the refresh token; the token itself is never stored.
  ISessionRepository = interface
    ['{9C8A3B74-61D2-4F4B-A0C5-2E8D5B917F42}']
    procedure DeleteExpired(ANowUtc: TDateTime);
    procedure Insert(const ATokenHash: string; const ASession: TSession);
    function TryFind(const ATokenHash: string; out ASession: TSession): Boolean;
    procedure Delete(const ATokenHash: string);
  end;

  // Status and finish time change only through TryChangeStatus, and only from the status the caller saw.
  ITaskRepository = interface
    ['{2D9E47B0-8A15-4C72-B3F6-50A9C1E84D27}']
    function Count(const AQuery: TTaskQuery): Int64;
    function List(const AQuery: TTaskQuery): TArray<TTaskItem>;
    function TryFind(AId: Int64; out ATask: TTaskItem): Boolean;
    function Insert(const AData: TTaskData): TTaskItem;
    function TryUpdate(AId: Int64; const AData: TTaskData; out ATask: TTaskItem): Boolean;
    function TryChangeStatus(AId: Int64; AFrom, ATo: TTaskStatus; AFinished: TFinishedChange;
      out ATask: TTaskItem): Boolean;
    function TryDelete(AId: Int64): Boolean;
  end;

implementation

end.
