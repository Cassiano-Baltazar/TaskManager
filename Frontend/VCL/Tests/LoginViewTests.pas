/// <summary> The login view as it is streamed from its .dfm, with a controller that writes down
/// what it is asked. </summary>
unit LoginViewTests;

interface

uses
  DUnitX.TestFramework, System.Classes, Vcl.Forms, Vcl.Controls, Winapi.Windows, Winapi.Messages,
  Vcl.StdCtrls, Views.Login, UI.Input, Controllers.Login, Fakes;

type
  [TestFixture]
  TLoginViewTests = class
  private
    FForm: TForm;
    FView: TLoginView;
    FController: TFakeLoginController;
    FControllerHold: ILoginController;
    function View: ILoginView;
    procedure TypeInto(Input: TUIInput; const Text: string);
    procedure PressEnter(Control: TWinControl);
    function AccessibleName(Control: TWinControl): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Typing_ReachesTheController;
    [Test]
    procedure Enter_GoesToThePasswordAndThenSubmits;
    [Test]
    procedure Buttons_ReachTheController;
    [Test]
    procedure Busy_DisablesTheForm;
    [Test]
    procedure ErrorsAndBanner_GrowTheCard;
    [Test]
    procedure Settings_ShowTheAddressInsideTheCard;
    [Test]
    procedure Password_IsMasked;
    [Test]
    procedure Clear_LeavesNothingToUndo;
    [Test]
    procedure Fields_AreReadByTheirLabels;
    [Test]
    procedure CardAndFields_DrawTheirBorders;
    [Test]
    procedure DoubleClick_OnAButton_ClicksTwice;
    [Test]
    procedure FieldLabels_AreDrawnInTheTextColor;
  end;

implementation

uses
  Winapi.ActiveX, Winapi.oleacc, System.SysUtils, System.Win.ComObj, Vcl.Graphics,
  UI.ActivationKey, UI.Texts, UI.Theme, UI.Drawing;

procedure TLoginViewTests.Setup;
begin
  TActivationKey.Release;
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1000, 800);
  FView := TLoginView.Create(FForm);
  FView.Parent := FForm;
  FView.Align := alClient;
  FController := TFakeLoginController.Create;
  FControllerHold := FController;
  FView.Attach(FControllerHold);
end;

procedure TLoginViewTests.TearDown;
begin
  FForm.Free;
  FControllerHold := nil;
end;

function TLoginViewTests.View: ILoginView;
begin
  Result := FView;
end;

procedure TLoginViewTests.TypeInto(Input: TUIInput; const Text: string);
var
  Character: Char;
begin
  Input.Edit.HandleNeeded;
  for Character in Text do
    Input.Edit.Perform(WM_CHAR, Ord(Character), 0);
end;

// A button gets Enter as a dialog key, a field as a key down.
procedure TLoginViewTests.PressEnter(Control: TWinControl);
begin
  FForm.ActiveControl := Control;
  Control.HandleNeeded;
  if Control = FView.SignInButton then
    Control.Perform(CM_DIALOGKEY, VK_RETURN, 0)
  else
    Control.Perform(WM_KEYDOWN, VK_RETURN, 0);
  TActivationKey.Release;
end;

procedure TLoginViewTests.Typing_ReachesTheController;
begin
  TypeInto(FView.UserNameInput, 'a');
  TypeInto(FView.PasswordInput, 'b');
  Assert.AreEqual('changed:userName changed:password ', FController.Calls);
  Assert.AreEqual('a', View.UserName);
  Assert.AreEqual('b', View.Password);
end;

procedure TLoginViewTests.Enter_GoesToThePasswordAndThenSubmits;
begin
  PressEnter(FView.UserNameInput.Edit);
  Assert.IsTrue(FForm.ActiveControl = FView.PasswordInput.Edit);
  PressEnter(FView.PasswordInput.Edit);
  PressEnter(FView.SignInButton);
  Assert.AreEqual('submit submit ', FController.Calls);
end;

procedure TLoginViewTests.Buttons_ReachTheController;
begin
  FView.SignInButton.Click;
  FView.SettingsLink.Click;
  Assert.AreEqual('submit toggle ', FController.Calls);
end;

procedure TLoginViewTests.Busy_DisablesTheForm;
begin
  View.SetBusy(True);
  Assert.IsFalse(FView.UserNameInput.Edit.Enabled);
  Assert.IsFalse(FView.PasswordInput.Edit.Enabled);
  Assert.IsFalse(FView.SignInButton.Enabled);
  Assert.IsFalse(FView.SettingsLink.Enabled);
  Assert.AreEqual(STextLoginSubmitting, FView.SignInButton.Caption);
  View.SetBusy(False);
  Assert.IsTrue(FView.PasswordInput.Edit.Enabled);
  Assert.AreEqual(STextLoginSubmit, FView.SignInButton.Caption);
end;

procedure TLoginViewTests.ErrorsAndBanner_GrowTheCard;
var
  Plain, WithError: Integer;
begin
  Plain := FView.Card.Height;
  View.ShowFieldError(lfUserName, STextValidationUsername);
  WithError := FView.Card.Height;
  Assert.IsTrue(WithError > Plain);
  View.ShowBanner(bkError, STextErrorNetwork);
  Assert.IsTrue(FView.Card.Height > WithError);
  Assert.IsTrue(FView.Banner.BoundsRect.Bottom <= FView.UserNameInput.Top);
  Assert.IsTrue(FView.UserNameInput.BoundsRect.Bottom <= FView.PasswordInput.Top);
  View.HideBanner;
  View.ShowFieldError(lfUserName, '');
  Assert.AreEqual(Plain, FView.Card.Height);
end;

procedure TLoginViewTests.Settings_ShowTheAddressInsideTheCard;
var
  Plain: Integer;
begin
  Plain := FView.Card.Height;
  View.SetServerSettingsVisible(True);
  Assert.IsTrue(FView.AddressInput.Visible);
  Assert.IsTrue(FView.AddressInput.Top >= FView.SettingsLink.BoundsRect.Bottom);
  Assert.IsTrue(FView.AddressInput.BoundsRect.Bottom <= FView.Card.Height);
  View.SetServerSettingsVisible(False);
  Assert.AreEqual(Plain, FView.Card.Height);
end;

procedure TLoginViewTests.Password_IsMasked;
begin
  Assert.IsTrue(FView.PasswordInput.Edit.PasswordChar <> #0);
  Assert.IsTrue(FView.UserNameInput.Edit.PasswordChar = #0);
end;

procedure TLoginViewTests.Clear_LeavesNothingToUndo;
begin
  TypeInto(FView.PasswordInput, 'secret');
  View.ClearPassword;
  Assert.AreEqual('', View.Password);
  Assert.AreEqual(0, Integer(FView.PasswordInput.Edit.Perform(EM_CANUNDO, 0, 0)));
  // Typed and erased: the field is empty and still has something to undo.
  TypeInto(FView.PasswordInput, 'x'#8);
  View.ClearPassword;
  Assert.AreEqual(0, Integer(FView.PasswordInput.Edit.Perform(EM_CANUNDO, 0, 0)));
end;

function TLoginViewTests.AccessibleName(Control: TWinControl): string;
var
  Accessible: IAccessible;
  Name: WideString;
begin
  // The label of a field is the window next to it, so the siblings need theirs.
  for var Index := 0 to Control.Parent.ControlCount - 1 do
    if Control.Parent.Controls[Index] is TWinControl then
      TWinControl(Control.Parent.Controls[Index]).HandleNeeded;
  OleCheck(AccessibleObjectFromWindow(Control.Handle, DWORD(OBJID_CLIENT), IID_IAccessible,
    Accessible));
  OleCheck(Accessible.Get_accName(CHILDID_SELF, Name));
  Result := Name;
end;

procedure TLoginViewTests.Fields_AreReadByTheirLabels;
begin
  FForm.HandleNeeded;
  Assert.AreEqual(STextLoginUsername, AccessibleName(FView.UserNameInput.Edit));
  Assert.AreEqual(STextLoginPassword, AccessibleName(FView.PasswordInput.Edit));
end;

// The pixel in the middle of the left edge.
function LeftEdgeOf(Control: TControl): TColor;
var
  Image: Vcl.Graphics.TBitmap;
begin
  Image := Vcl.Graphics.TBitmap.Create;
  try
    Image.SetSize(Control.Width, Control.Height);
    Image.Canvas.Lock;
    try
      if Control is TWinControl then
        TWinControl(Control).PaintTo(Image.Canvas.Handle, 0, 0)
      else
        Control.Perform(WM_PAINT, Image.Canvas.Handle, 0);
      Result := Image.Canvas.Pixels[0, Control.Height div 2];
    finally
      Image.Canvas.Unlock;
    end;
  finally
    Image.Free;
  end;
end;

procedure TLoginViewTests.CardAndFields_DrawTheirBorders;
begin
  View.SetServerSettingsVisible(False);
  Assert.AreEqual(Integer(ToColor(ColorBorder)), Integer(LeftEdgeOf(FView.Card)), 'card');
  Assert.AreEqual(Integer(ToColor(ColorBorderStrong)),
    Integer(LeftEdgeOf(FView.PasswordInput.Box)), 'field');
end;

// What Windows asks before a static text draws itself. A transparent one of a themed app is left
// with the black of the system.
procedure TLoginViewTests.FieldLabels_AreDrawnInTheTextColor;
var
  FieldLabel: TStaticText;
  DC: HDC;
begin
  FForm.HandleNeeded;
  FieldLabel := FView.PasswordInput.CaptionText;
  FieldLabel.HandleNeeded;
  DC := CreateCompatibleDC(0);
  try
    FieldLabel.Perform(CN_CTLCOLORSTATIC, DC, FieldLabel.Handle);
    Assert.AreEqual(Integer(ToColor(ColorText)), Integer(GetTextColor(DC)));
  finally
    DeleteDC(DC);
  end;
end;

// An owner drawn button reports the second click as a double click.
procedure TLoginViewTests.DoubleClick_OnAButton_ClicksTwice;
var
  Inside: LPARAM;
begin
  FForm.HandleNeeded;
  FView.SignInButton.HandleNeeded;
  Inside := MakeLParam(10, 10);
  FView.SignInButton.Perform(WM_LBUTTONDOWN, MK_LBUTTON, Inside);
  FView.SignInButton.Perform(WM_LBUTTONUP, 0, Inside);
  FView.SignInButton.Perform(WM_LBUTTONDBLCLK, MK_LBUTTON, Inside);
  FView.SignInButton.Perform(WM_LBUTTONUP, 0, Inside);
  Assert.AreEqual('submit submit ', FController.Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TLoginViewTests);

end.
