/// <summary> A label that also breaks inside a word too long for its line, as an address a user
/// typed or a server sent. </summary>
unit UI.WrapLabel;

// The class has the name of the VCL one: a .dfm holds a plain TLabel, which the IDE opens without
// a package, and at run time this one is created. In a uses clause this unit must come after
// Vcl.StdCtrls, or the VCL class is the one seen.

interface

uses
  System.Types, Winapi.Windows, Vcl.StdCtrls;

const
  /// <summary> For drawing and for measuring: both must break at the same places. </summary>
  WrapTextFlags = DT_WORDBREAK or DT_EDITCONTROL;

type
  TLabel = class(Vcl.StdCtrls.TLabel)
  protected
    procedure DoDrawText(var Rect: TRect; Flags: Longint); override;
  end;

implementation

procedure TLabel.DoDrawText(var Rect: TRect; Flags: Longint);
begin
  if WordWrap then
    Flags := Flags or WrapTextFlags;
  inherited DoDrawText(Rect, Flags);
end;

end.
