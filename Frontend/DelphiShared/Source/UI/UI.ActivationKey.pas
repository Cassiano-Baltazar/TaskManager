/// <summary> The key that activates a control (Enter, and Space on a button) while it is held.
/// </summary>
unit UI.ActivationKey;

interface

type
  /// <summary> The platform repeats the key down of a held key, and a repeat must not act again,
  /// wherever the focus went meanwhile. The window releases it: the key up reaches it from any
  /// control. </summary>
  TActivationKey = class
  strict private
    class var FIsHeld: Boolean;
  public
    /// <summary> False for a repeat of the key already held. </summary>
    class function Press: Boolean; static;
    class procedure Release; static;
  end;

implementation

class function TActivationKey.Press: Boolean;
begin
  Result := not FIsHeld;
  FIsHeld := True;
end;

class procedure TActivationKey.Release;
begin
  FIsHeld := False;
end;

end.
