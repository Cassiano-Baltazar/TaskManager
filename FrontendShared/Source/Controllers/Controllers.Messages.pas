/// <summary> What the screens say when a call fails, and how a message leaves the screen that
/// caused it. </summary>
unit Controllers.Messages;

interface

uses
  Models.ApiFailure;

type
  /// <summary> Short messages over the screens: design system 3.7. </summary>
  INotifier = interface
    ['{3F7A2C91-6D84-4E0B-95C3-A1B8D4E62F07}']
    procedure Success(const Text: string);
    procedure Error(const Text: string);
  end;

function FailureText(const Failure: TApiFailure): string;
/// <summary> A task that is gone, or that someone else changed first: the list is behind.
/// </summary>
function IsOutdatedTask(const Failure: TApiFailure): Boolean;
/// <summary> What is said about a change of one task that failed. </summary>
function TaskFailureText(const Failure: TApiFailure): string;
/// <summary> The first field message when there is one (design system, "a 400 on the list"). </summary>
function FirstFailureText(const Failure: TApiFailure): string;

implementation

uses
  UI.Texts;

function IsOutdatedTask(const Failure: TApiFailure): Boolean;
begin
  Result := (Failure.Status = HttpNotFound) or (Failure.Status = HttpConflict);
end;

function TaskFailureText(const Failure: TApiFailure): string;
begin
  if Failure.Status = HttpNotFound then
    Result := STextErrorNotFound
  else
    Result := FailureText(Failure);
end;

function FailureText(const Failure: TApiFailure): string;
begin
  if Failure.Kind = fkNetwork then
    Result := STextErrorNetwork
  else if Failure.Message <> '' then
    Result := Failure.Message
  else
    Result := STextErrorGeneric;
end;

function FirstFailureText(const Failure: TApiFailure): string;
begin
  if Failure.FieldErrors <> nil then
    Result := Failure.FieldErrors[0].Message
  else
    Result := FailureText(Failure);
end;

end.
