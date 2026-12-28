unit Controllers.Screens;

interface

type
  /// <summary> Screen logic that lives as long as a user is signed in. </summary>
  ISignedInScreen = interface
    ['{B2E94D17-05AC-4F63-8A2E-9C71F4D0B538}']
    /// <summary> Starts anew for the user who signed in. </summary>
    procedure Open;
    /// <summary> Forgets what it held; late answers are ignored. </summary>
    procedure Close;
  end;

implementation

end.
