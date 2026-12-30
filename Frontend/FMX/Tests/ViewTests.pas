/// <summary> The screens as they are streamed from their .fmx files: what the designer holds must
/// match the tokens and texts, and the parts must stack in the designed order. </summary>
unit ViewTests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, FMX.Types, FMX.Controls, FMX.Forms,
  Controllers.Login, Views.Login, Views.Home, UI.Button, UI.Input, Fakes;

type
  [TestFixture]
  TViewTests = class
  private
    FLogin: TLoginView;
    FHome: THomeView;
    FWindow: TForm;
    FSignOuts: Integer;
    function View: ILoginView;
    function AttachController: TFakeLoginController;
    procedure PlaceLoginOnWindow(Width, Height: Integer);
    procedure CountSignOut(Sender: TObject);
    procedure PressKey(Control: TControl; Key: Word; KeyChar: WideChar = #0);
    procedure AssertReachableByTab(Control, View: TControl);
    procedure AssertStacked(const Controls: array of TControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FmxColours_AreTokensOfTheTheme;
    [Test]
    procedure FmxCaptions_AreTheTextsOfTheTheme;
    [Test]
    procedure Geometry_FollowsTheTokens;
    [Test]
    procedure Login_TabOrder_IsTheOrderOfTheFields;
    [Test]
    procedure Focusable_Parts_AreInTheTabListsUpToTheirScreen;
    [Test]
    procedure Login_TabKey_WalksTheFieldsAndButtonsInOrder;
    [Test]
    [TestCase('desktop', '1366,768')]
    [TestCase('phone', '390,700')]
    procedure Login_PartsShownLater_StackInTheDesignedOrder(Width, Height: Integer);
    [Test]
    procedure Login_LongErrorAndBanner_GrowTheCard;
    [Test]
    [TestCase('desktop', '1366,True')]
    [TestCase('phone', '390,False')]
    procedure Home_SignOut_FollowsTheWidth(Width: Integer; Desktop: Boolean);
    [Test]
    procedure Home_SignOutButtons_RaiseOnSignOut;
    [Test]
    procedure Login_Fields_HaveTheKeyboardsOfTheirContent;
    [Test]
    procedure Login_Password_StaysMaskedAfterItIsCleared;
    [Test]
    procedure Login_Buttons_ReachTheController;
    [Test]
    procedure Login_EnterInTheFields_MovesOnAndSubmits;
    [Test]
    procedure Login_Typing_ReachesTheController;
    [Test]
    procedure Screens_ApplyTheme_GivesWhatTheDesignerDoesNotHold;
    [Test]
    procedure Button_Focus_ShowsTheRing;
    [Test]
    procedure Login_Busy_DisablesTheForm;
    [Test]
    procedure Login_Keyboard_KeepsTheFocusedFieldAboveIt;
    [Test]
    procedure Input_HasNoStyleBackgroundInsideItsBorder;
    [Test]
    procedure Input_Focus_MarksItsBorder;
  end;

implementation

uses
  System.IOUtils, System.StrUtils, System.RegularExpressions, System.UITypes, System.Types,
  System.Generics.Collections, FMX.Edit, FMX.Edit.Style.New, UI.Theme, UI.Texts, UI.Controls, UI.Icons,
  UI.ActivationKey;

type
  // Reaches what a click, a key or the focus call on a control.
  TControlAccess = class(TControl);

const
  // The test exe is in Tests\Bin\<platform>\<config>.
  SourceFolder = '..\..\..\..\Source\';

function FmxFiles: TArray<string>;
var
  Folder: string;
begin
  Folder := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), SourceFolder));
  Result := TDirectory.GetFiles(Folder, '*.fmx', TSearchOption.soAllDirectories);
end;

procedure TViewTests.Setup;
begin
  TActivationKey.Release;
  FLogin := TLoginView.Create(nil);
  FHome := THomeView.Create(nil);
end;

procedure TViewTests.TearDown;
begin
  if FWindow <> nil then
  begin
    FWindow.Focused := nil;
    FLogin.Parent := nil;
    FreeAndNil(FWindow);
  end;
  FHome.Free;
  FLogin.Free;
end;

function TViewTests.AttachController: TFakeLoginController;
begin
  Result := TFakeLoginController.Create;
  FLogin.Attach(Result);
end;

// A real window, which is never shown, gives the view focus and keys.
procedure TViewTests.PlaceLoginOnWindow(Width, Height: Integer);
begin
  FWindow := TForm.CreateNew(nil);
  FLogin.Parent := FWindow;
  FLogin.SetBounds(0, 0, Width, Height);
end;

procedure TViewTests.CountSignOut(Sender: TObject);
begin
  Inc(FSignOuts);
end;

procedure TViewTests.PressKey(Control: TControl; Key: Word; KeyChar: WideChar);
begin
  TControlAccess(Control).KeyDown(Key, KeyChar, []);
  // Each a press of its own.
  TActivationKey.Release;
end;

function TViewTests.View: ILoginView;
begin
  Result := FLogin;
end;

// The form walks these lists. A control streamed without TabOrder is in none of them.
procedure TViewTests.AssertReachableByTab(Control, View: TControl);
var
  Child: TControl;
begin
  Child := Control;
  while Child <> View do
  begin
    // The content of a scroll box is not listed itself.
    if not Supports(Child, IContent) then
      Assert.IsTrue((Child.ParentControl as ITabStopController).TabList.GetTabOrder(Child) >= 0,
        Control.Name + ': ' + Child.ClassName + ' ' + Child.Name + ' is not listed');
    Child := Child.ParentControl;
  end;
end;

procedure TViewTests.Focusable_Parts_AreInTheTabListsUpToTheirScreen;
begin
  AssertReachableByTab(FLogin.UserNameInput.Edit, FLogin);
  AssertReachableByTab(FLogin.PasswordInput.Edit, FLogin);
  AssertReachableByTab(FLogin.SignInButton, FLogin);
  AssertReachableByTab(FLogin.SettingsLink, FLogin);
  AssertReachableByTab(FLogin.AddressInput.Edit, FLogin);
  AssertReachableByTab(FHome.SignOutButton, FHome);
  AssertReachableByTab(FHome.SignOutIconButton, FHome);
end;

// The keys go to a real window, which is never shown: the walk is the one of the framework.
procedure TViewTests.Login_TabKey_WalksTheFieldsAndButtonsInOrder;
var
  Walk: string;

  procedure PressTab(Shift: TShiftState = []);
  var
    Key: Word;
    KeyChar: WideChar;
    Current: TFmxObject;
  begin
    Key := vkTab;
    KeyChar := #0;
    FWindow.KeyDown(Key, KeyChar, Shift);
    Current := FWindow.Focused.GetObject;
    // An edit is named after the input that holds it.
    if Current is TEdit then
      Walk := Walk + Current.Owner.Name + ' '
    else
      Walk := Walk + Current.Name + ' ';
  end;

var
  Step: Integer;
begin
  PlaceLoginOnWindow(1366, 768);
  View.SetServerSettingsVisible(True);
  FLogin.UserNameInput.Edit.SetFocus;
  Walk := '';
  // The fifth press goes round to the start.
  for Step := 1 to 5 do
    PressTab;
  Assert.AreEqual('PasswordInput SignInButton SettingsLink AddressInput UserNameInput ', Walk);
  Walk := '';
  for Step := 1 to 5 do
    PressTab([ssShift]);
  Assert.AreEqual('AddressInput SettingsLink SignInButton PasswordInput UserNameInput ', Walk);
end;

procedure TViewTests.AssertStacked(const Controls: array of TControl);
var
  Index: Integer;
begin
  for Index := 1 to High(Controls) do
    Assert.IsTrue(Controls[Index].Position.Y >=
      Controls[Index - 1].Position.Y + Controls[Index - 1].Height,
      Controls[Index].Name + ' is not below ' + Controls[Index - 1].Name);
end;

procedure TViewTests.FmxColours_AreTokensOfTheTheme;
const
  Tokens: array[0..6] of TAlphaColor = (ColorPrimary, ColorOnPrimary, ColorBackground,
    ColorSurface, ColorText, ColorTextMuted, ColorBorder);
  MoreTokens: array[0..7] of TAlphaColor = (ColorBorderStrong, ColorDanger, ColorDangerSubtle,
    ColorPrimarySubtle, ColorStatusDoing, ColorStatusDoingBg, ColorSuccess, ColorScrim);
var
  FileName: string;
  Match: TMatch;
  Known: TList<TAlphaColor>;
begin
  Assert.AreEqual(21, Integer(Length(FmxFiles)));
  Known := TList<TAlphaColor>.Create;
  try
    Known.AddRange(Tokens);
    Known.AddRange(MoreTokens);
    for FileName in FmxFiles do
      for Match in TRegEx.Matches(TFile.ReadAllText(FileName), 'Color = x([0-9A-F]{8})') do
        Assert.IsTrue(Known.Contains(TAlphaColor(StrToUInt('$' + Match.Groups[1].Value))),
          FileName + ': ' + Match.Value);
  finally
    Known.Free;
  end;
end;

procedure TViewTests.FmxCaptions_AreTheTextsOfTheTheme;
const
  Texts: array[0..44] of string = (STextAppTitle, STextLoginSubtitle, STextLoginUsername,
    STextLoginPassword, STextLoginSubmit, STextLoginServerSettings, STextLoginServerAddress,
    STextLoginInvalid, STextAppBarSignOut, STextListSearch, STextListStatus, STextListPriority,
    STextListAll, STextListFilters, STextListClearFilters, STextListColumnDescription,
    STextListColumnCreated, STextListColumnFinished, STextListColumnActions,
    STextPagingPrevious, STextPagingNext, STextDeleteTitle, STextDeleteConfirm,
    STextDeleteCancel, STextListNewTask, STextEditorStatus, STextEditorSave, STextEditorCancel,
    STextEditorMoveBack, STextEditorMoveBackHint, STextActionComplete, STextViewList,
    STextViewBoard, STextStatusTodo, STextStatusDone, STextBoardEmptyColumn,
    STextBoardLoadMore, STextListReport, STextReportTitle, STextReportHint, STextReportCancel,
    STextReportGenerate, STextPeriodField, STextPeriodFrom, STextPeriodTo);
  Samples: array[0..6] of string = (STextValidationUsername, STextStatusDoing, 'user',
    STextListNoDate, '0/100', 'Created -', '');
var
  FileName, Text: string;
  Match: TMatch;
  Known: TList<string>;
begin
  Known := TList<string>.Create;
  try
    Known.AddRange(Texts);
    Known.AddRange(Samples);
    for FileName in FmxFiles do
      for Match in TRegEx.Matches(TFile.ReadAllText(FileName), '(?:Text|Caption) = ''([^'']*)''') do
      begin
        Text := Match.Groups[1].Value;
        Assert.IsTrue(Known.Contains(Text), FileName + ': ' + Text);
      end;
  finally
    Known.Free;
  end;
end;

procedure TViewTests.Geometry_FollowsTheTokens;
var
  Button: Single;
begin
  Button := HeightControl;
  Assert.AreEqual(Button, FLogin.SignInButton.Height);
  Assert.AreEqual(Button, FLogin.SettingsLink.Height);
  Assert.AreEqual(Button, FLogin.UserNameInput.Box.Height);
  Assert.AreEqual(Single(RadiusMd), FLogin.UserNameInput.Box.XRadius);
  Assert.AreEqual(Single(RadiusMd), FLogin.SignInButton.Surface.XRadius);
  Assert.AreEqual(Single(RadiusSm), FLogin.Banner.Surface.XRadius);
  Assert.AreEqual(Single(-2 * FocusWidth), FLogin.SignInButton.FocusRing.Margins.Left);
  Assert.AreEqual(Single(FocusWidth), FLogin.SignInButton.FocusRing.Stroke.Thickness);
  Assert.AreEqual(Single(HeightAppBar), FHome.AppBar.Height);
  Assert.AreEqual(Single(TouchTargetMin), FHome.SignOutIconButton.Width);
end;

procedure TViewTests.Login_TabOrder_IsTheOrderOfTheFields;
begin
  Assert.IsTrue(FLogin.UserNameInput.TabOrder < FLogin.PasswordInput.TabOrder);
  Assert.IsTrue(FLogin.PasswordInput.TabOrder < FLogin.SignInButton.TabOrder);
  Assert.IsTrue(FLogin.SignInButton.TabOrder < FLogin.SettingsLink.TabOrder);
  Assert.IsTrue(FLogin.SettingsLink.TabOrder < FLogin.AddressInput.TabOrder);
end;

procedure TViewTests.Login_PartsShownLater_StackInTheDesignedOrder(Width, Height: Integer);
var
  Pass: Integer;
begin
  FLogin.SetBounds(0, 0, Width, Height);
  // Twice, so that parts that were already shown and hidden are shown again.
  for Pass := 1 to 2 do
  begin
    View.HideBanner;
    View.SetServerSettingsVisible(False);
    View.ShowFieldError(lfUserName, '');
    View.ShowBanner(bkError, STextLoginInvalid);
    View.ShowFieldError(lfUserName, STextValidationUsername);
    View.SetServerSettingsVisible(True);
    AssertStacked([FLogin.TitleText, FLogin.SubtitleText, FLogin.Banner, FLogin.UserNameInput,
      FLogin.PasswordInput, FLogin.SignInButton, FLogin.SettingsLink, FLogin.AddressInput]);
    AssertStacked([FLogin.UserNameInput.CaptionText, FLogin.UserNameInput.Box,
      FLogin.UserNameInput.ErrorRow]);
  end;
end;

procedure TViewTests.Login_LongErrorAndBanner_GrowTheCard;
var
  Before: Single;
begin
  FLogin.SetBounds(0, 0, 390, 700);
  Before := FLogin.Card.Height;
  View.ShowBanner(bkError, DupeString(STextLoginInvalid + ' ', 6));
  Assert.IsTrue(FLogin.Banner.Height > 2 * LineHeightLabel + 2 * Space3 - 1);
  Assert.AreEqual(Before + FLogin.Banner.Height + Space4, FLogin.Card.Height, 0.5);
  View.HideBanner;
  Assert.AreEqual(Before, FLogin.Card.Height, 0.5);
end;

procedure TViewTests.Home_SignOut_FollowsTheWidth(Width: Integer; Desktop: Boolean);
begin
  FHome.SetBounds(0, 0, Width, 700);
  Assert.AreEqual(Desktop, FHome.SignOutButton.Visible);
  Assert.AreEqual(Desktop, FHome.UserNameText.Visible);
  Assert.AreEqual(not Desktop, FHome.SignOutIconButton.Visible);
end;

procedure TViewTests.Home_SignOutButtons_RaiseOnSignOut;
begin
  FHome.OnSignOut := CountSignOut;
  FSignOuts := 0;
  TControlAccess(FHome.SignOutButton).Click;
  Assert.AreEqual(1, FSignOuts);
  TControlAccess(FHome.SignOutIconButton).Click;
  Assert.AreEqual(2, FSignOuts);
end;

procedure TViewTests.Login_Fields_HaveTheKeyboardsOfTheirContent;
begin
  // The email keyboard neither capitalises nor suggests; the user name is often one.
  Assert.IsTrue(FLogin.UserNameInput.Edit.KeyboardType = TVirtualKeyboardType.EmailAddress);
  Assert.IsFalse(FLogin.UserNameInput.Edit.Password);
  Assert.IsTrue(FLogin.PasswordInput.Edit.Password);
  Assert.IsTrue(FLogin.AddressInput.Edit.KeyboardType = TVirtualKeyboardType.URL);
  Assert.IsTrue(FLogin.UserNameInput.Edit.ReturnKeyType = TReturnKeyType.Next);
  Assert.IsTrue(FLogin.PasswordInput.Edit.ReturnKeyType = TReturnKeyType.Go);
  Assert.IsTrue(FLogin.AddressInput.Edit.ReturnKeyType = TReturnKeyType.Go);
end;

// What is drawn follows the editor of the presentation, not only the property of the edit.
procedure TViewTests.Login_Password_StaysMaskedAfterItIsCleared;

  function IsMasked: Boolean;
  begin
    FLogin.PasswordInput.Edit.ApplyStyleLookup;
    Result := (FLogin.PasswordInput.Edit.Presentation as TStyledEdit).Editor.IsPassword;
  end;

begin
  PlaceLoginOnWindow(1366, 768);
  Assert.IsTrue(IsMasked, 'as loaded');
  View.ClearPassword;
  Assert.IsTrue(IsMasked, 'cleared');
  View.ClearCredentials;
  Assert.IsTrue(IsMasked, 'cleared again');
  Assert.IsTrue(FLogin.PasswordInput.Edit.Password);
end;

procedure TViewTests.Login_Buttons_ReachTheController;
var
  Controller: TFakeLoginController;
  Keeper: ILoginController;
begin
  Controller := AttachController;
  Keeper := Controller;
  TControlAccess(FLogin.SignInButton).Click;
  PressKey(FLogin.SignInButton, vkReturn);
  PressKey(FLogin.SignInButton, 0, ' ');
  Assert.AreEqual('submit submit submit ', Controller.Calls);
  Controller.Calls := '';
  TControlAccess(FLogin.SettingsLink).Click;
  PressKey(FLogin.SettingsLink, vkReturn);
  PressKey(FLogin.SettingsLink, 0, ' ');
  Assert.AreEqual('toggle toggle toggle ', Controller.Calls);
end;

procedure TViewTests.Login_EnterInTheFields_MovesOnAndSubmits;
var
  Controller: TFakeLoginController;
  Keeper: ILoginController;
begin
  Controller := AttachController;
  Keeper := Controller;
  PlaceLoginOnWindow(1366, 768);
  FLogin.UserNameInput.Edit.SetFocus;
  PressKey(FLogin.UserNameInput.Edit, vkReturn);
  Assert.IsTrue(FWindow.Focused.GetObject = FLogin.PasswordInput.Edit);
  Assert.AreEqual('', Controller.Calls);
  PressKey(FLogin.PasswordInput.Edit, vkReturn);
  PressKey(FLogin.AddressInput.Edit, vkReturn);
  Assert.AreEqual('submit submit ', Controller.Calls);
end;

procedure TViewTests.Login_Typing_ReachesTheController;
var
  Controller: TFakeLoginController;
  Keeper: ILoginController;
begin
  Controller := AttachController;
  Keeper := Controller;
  FLogin.UserNameInput.Edit.Text := 'a';
  FLogin.PasswordInput.Edit.Text := 'b';
  FLogin.AddressInput.Edit.Text := 'c';
  Assert.AreEqual('changed:userName changed:password changed:serverAddress ', Controller.Calls);
end;

procedure TViewTests.Screens_ApplyTheme_GivesWhatTheDesignerDoesNotHold;
begin
  Assert.AreEqual(100, FLogin.UserNameInput.Edit.MaxLength);
  Assert.AreEqual(128, FLogin.PasswordInput.Edit.MaxLength);
  Assert.AreEqual(260, FLogin.AddressInput.Edit.MaxLength);
  Assert.AreEqual(STextLoginPassword, FLogin.PasswordInput.Edit.Hint);
  Assert.AreEqual(Single(UI.Theme.DisabledOpacity),
    TControlAccess(FLogin.UserNameInput).DisabledOpacity);
  Assert.AreEqual(Single(UI.Theme.DisabledOpacity),
    TControlAccess(FLogin.SignInButton).DisabledOpacity);
  Assert.AreEqual(STextAppBarSignOut, FHome.SignOutIconButton.Hint);
  Assert.IsTrue(FHome.SignOutIconButton.IconPath.Data.Data <> '');
  Assert.IsTrue(FLogin.SignInButton.CaptionText.TextSettings.FontColor = ColorOnPrimary);
end;

procedure TViewTests.Button_Focus_ShowsTheRing;
begin
  Assert.IsFalse(FLogin.SignInButton.FocusRing.Visible);
  TControlAccess(FLogin.SignInButton).DoEnter;
  Assert.IsTrue(FLogin.SignInButton.FocusRing.Visible);
  TControlAccess(FLogin.SignInButton).DoExit;
  Assert.IsFalse(FLogin.SignInButton.FocusRing.Visible);
end;

procedure TViewTests.Login_Busy_DisablesTheForm;
begin
  View.SetBusy(True);
  Assert.IsFalse(FLogin.SignInButton.Enabled);
  Assert.IsFalse(FLogin.SettingsLink.Enabled);
  Assert.IsFalse(FLogin.UserNameInput.Enabled);
  Assert.AreEqual(STextLoginSubmitting, FLogin.SignInButton.Text);
  View.SetBusy(False);
  Assert.IsTrue(FLogin.SignInButton.Enabled);
  Assert.AreEqual(STextLoginSubmit, FLogin.SignInButton.Text);
end;

procedure TViewTests.Login_Keyboard_KeepsTheFocusedFieldAboveIt;
const
  Keyboard = 450;
var
  Edit: TEdit;
  Bottom: Single;
begin
  PlaceLoginOnWindow(390, 700);
  Edit := FLogin.PasswordInput.Edit;
  Edit.SetFocus;
  Bottom := Edit.LocalToAbsolute(PointF(0, Edit.Height)).Y;
  FLogin.KeyboardChanged(Keyboard);
  Assert.AreEqual(Single(Keyboard), FLogin.Scroll.Margins.Bottom);
  // Scrolled by what was hidden, plus the gap. A window never shown does not move the content.
  Assert.AreEqual(Single(Bottom + Space4 - (700 - Keyboard)), FLogin.Scroll.ViewportPosition.Y, 0.5);
  FLogin.KeyboardChanged(0);
  Assert.AreEqual(Single(0), FLogin.Scroll.Margins.Bottom);
end;

// The Android style draws an underline there.
procedure TViewTests.Input_HasNoStyleBackgroundInsideItsBorder;
var
  Edit: TEdit;
  Background: TControl;
begin
  PlaceLoginOnWindow(1366, 768);
  Edit := FLogin.UserNameInput.Edit;
  // The desktop style of this input has no background; the plain one has, as the Android one does.
  Edit.StyleLookup := 'editstyle';
  Edit.ApplyStyleLookup;
  Assert.IsTrue(Edit.FindStyleResource<TControl>('background', Background), 'no style background');
  Assert.IsFalse(Background.Visible);
end;

procedure TViewTests.Input_Focus_MarksItsBorder;
begin
  PlaceLoginOnWindow(1366, 768);
  FLogin.UserNameInput.Edit.SetFocus;
  Assert.IsTrue(FLogin.UserNameInput.Box.Stroke.Color = ColorPrimary);
  Assert.AreEqual(Single(FocusWidth), FLogin.UserNameInput.Box.Stroke.Thickness);
  FLogin.PasswordInput.Edit.SetFocus;
  Assert.IsTrue(FLogin.UserNameInput.Box.Stroke.Color = ColorBorderStrong);
  Assert.AreEqual(Single(BorderWidth), FLogin.UserNameInput.Box.Stroke.Thickness);
end;

initialization
  TDUnitX.RegisterTestFixture(TViewTests);

end.
