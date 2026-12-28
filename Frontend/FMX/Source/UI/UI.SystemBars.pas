/// <summary> What a form needs from the system windows of Android; nothing elsewhere. </summary>
unit UI.SystemBars;

interface

uses
  FMX.Forms;

/// <summary> Keeps the icons of the system bars readable on the light app and stops the grey tint
/// Android gives the whole view after a hardware key, when no edit has the focus. </summary>
procedure AdaptSystemWindow(Form: TCommonCustomForm);
/// <summary> Leaves the app running behind the others, as Android does with the back button of
/// a first screen since Android 12. </summary>
procedure MoveToBackground;

implementation

{$IFDEF ANDROID}
uses
  System.SysUtils, System.UITypes, Androidapi.Helpers, Androidapi.JNI.App, Androidapi.JNI.GraphicsContentViewText,
  FMX.Platform.Android, FMX.Helpers.Android, UI.Theme;

procedure RemoveFocusHighlight(const View: JView);
begin
  if TOSVersion.Check(8) then
    View.setDefaultFocusHighlightEnabled(False);
end;

// Up to Android 15 the status bar has a colour of its own, which becomes the one of the window;
// from then on the window shows through it. The navigation bar is only drawn over from
// Android 16, which ignores the opt out.
procedure UseDarkBarIcons(const Window: JWindow);
var
  Appearance, Flags: Integer;
begin
  Window.setStatusBarColor(TAndroidHelper.AlphaColorToJColor(ColorBackground));
  if TOSVersion.Check(11) then
  begin
    Appearance := TJWindowInsetsController.JavaClass.APPEARANCE_LIGHT_STATUS_BARS;
    if TOSVersion.Check(16) then
      Appearance := Appearance or
        TJWindowInsetsController.JavaClass.APPEARANCE_LIGHT_NAVIGATION_BARS;
    Window.getInsetsController.setSystemBarsAppearance(Appearance, Appearance);
  end
  else
  begin
    Flags := Window.getDecorView.getSystemUiVisibility;
    Window.getDecorView.setSystemUiVisibility(
      Flags or TJView.JavaClass.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
  end;
end;

procedure MoveToBackground;
begin
  CallInUIThread(
    procedure
    begin
      TAndroidHelper.Activity.moveTaskToBack(True);
    end);
end;

procedure AdaptSystemWindow(Form: TCommonCustomForm);
var
  View: JView;
  Window: JWindow;
begin
  View := WindowHandleToPlatform(Form.Handle).View;
  Window := TAndroidHelper.Activity.getWindow;
  CallInUIThread(
    procedure
    begin
      RemoveFocusHighlight(View);
      UseDarkBarIcons(Window);
    end);
end;
{$ELSE}
procedure MoveToBackground;
begin
end;

procedure AdaptSystemWindow(Form: TCommonCustomForm);
begin
end;
{$ENDIF}

end.
