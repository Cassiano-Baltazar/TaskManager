unit Controllers.Login;

interface

uses
  System.SysUtils, Models.ApiFailure, Services.Auth, Services.Settings, Services.Background;

type
  /// <summary> In the order in which the fields are checked and focused. </summary>
  TLoginField = (lfUserName, lfPassword, lfServerAddress);

  TBannerKind = (bkWarning, bkError);

  ILoginView = interface
    ['{B8A4D2F1-6C09-4E75-93B8-1D7F0A5C4E29}']
    function UserName: string;
    function Password: string;
    function ServerAddress: string;
    procedure SetServerAddress(const Value: string);
    procedure SetServerSettingsVisible(Visible: Boolean);
    procedure ClearCredentials;
    procedure ClearPassword;
    procedure SetBusy(Value: Boolean);
    /// <summary> An empty text removes the error. </summary>
    procedure ShowFieldError(Field: TLoginField; const Text: string);
    procedure ShowBanner(Kind: TBannerKind; const Text: string);
    procedure HideBanner;
    procedure Focus(Field: TLoginField);
  end;

  ILoginController = interface
    ['{1E9C5B37-8D42-4A60-A7F3-2B6D0C8E9F14}']
    procedure Attach(const View: ILoginView);
    procedure Detach;
    procedure OnSignedIn(const Handler: TProc);
    procedure Open(SessionExpired: Boolean);
    procedure Submit;
    procedure FieldChanged(Field: TLoginField);
    procedure ToggleServerSettings;
  end;

  TLoginController = class(TInterfacedObject, ILoginController)
  private
    FAuth: IAuthService;
    FSettings: ISettings;
    FRunner: IBackgroundRunner;
    FRequireHttps: Boolean;
    FView: ILoginView;
    FSignedIn: TProc;
    FSubmitted: Boolean;
    FBusy: Boolean;
    FSettingsVisible: Boolean;
    function ValidationError(Field: TLoginField): string;
    function ValidateAll: Boolean;
    procedure ShowSettings(Visible: Boolean);
    procedure SetBusy(Value: Boolean);
    procedure SignIn;
    procedure Finished(const Failure: TApiFailure);
    procedure ShowFailure(const Failure: TApiFailure);
    function ShowApiFieldErrors(const Failure: TApiFailure): Boolean;
  public
    constructor Create(const Auth: IAuthService; const Settings: ISettings;
      const Runner: IBackgroundRunner; RequireHttps: Boolean);
    procedure Attach(const View: ILoginView);
    procedure Detach;
    procedure OnSignedIn(const Handler: TProc);
    procedure Open(SessionExpired: Boolean);
    procedure Submit;
    procedure FieldChanged(Field: TLoginField);
    procedure ToggleServerSettings;
  end;

implementation

uses
  Models.ServerAddress, Controllers.Messages, UI.Texts;

const
  /// <summary> Names of the request fields, as the API reports them (contract 5). </summary>
  ApiFieldNames: array[lfUserName..lfPassword] of string = ('userName', 'password');

// A refused login without a message still says what was wrong.
function LoginFailureText(const Failure: TApiFailure): string;
begin
  if (Failure.Status = HttpUnauthorized) and (Failure.Message = '') then
    Result := STextLoginInvalid
  else
    Result := FailureText(Failure);
end;

constructor TLoginController.Create(const Auth: IAuthService; const Settings: ISettings;
  const Runner: IBackgroundRunner; RequireHttps: Boolean);
begin
  inherited Create;
  FAuth := Auth;
  FSettings := Settings;
  FRunner := Runner;
  FRequireHttps := RequireHttps;
end;

procedure TLoginController.Attach(const View: ILoginView);
begin
  FView := View;
end;

procedure TLoginController.Detach;
begin
  FView := nil;
  FSignedIn := nil;
end;

procedure TLoginController.OnSignedIn(const Handler: TProc);
begin
  FSignedIn := Handler;
end;

procedure TLoginController.Open(SessionExpired: Boolean);
var
  Field: TLoginField;
begin
  FSubmitted := False;
  SetBusy(False);
  FView.ClearCredentials;
  FView.SetServerAddress(FSettings.ServerAddress);
  ShowSettings(False);
  for Field := Low(TLoginField) to High(TLoginField) do
    FView.ShowFieldError(Field, '');
  if SessionExpired then
    FView.ShowBanner(bkWarning, STextLoginSessionExpired)
  else
    FView.HideBanner;
  FView.Focus(lfUserName);
end;

function TLoginController.ValidationError(Field: TLoginField): string;
var
  Address: string;
begin
  Result := '';
  case Field of
    lfUserName:
      if FView.UserName.Trim = '' then
        Result := STextValidationUsername;
    lfPassword:
      if FView.Password = '' then
        Result := STextValidationPassword;
    lfServerAddress:
      if not TryNormalizeServerAddress(FView.ServerAddress, FRequireHttps, Address) then
        if FRequireHttps then
          Result := STextValidationServerAddressSecure
        else
          Result := STextValidationServerAddress;
  end;
end;

procedure TLoginController.FieldChanged(Field: TLoginField);
begin
  if FView = nil then
    Exit;
  if FSubmitted then
    FView.ShowFieldError(Field, ValidationError(Field))
  else
    FView.ShowFieldError(Field, '');
end;

// Shows every error and focuses the first invalid field.
function TLoginController.ValidateAll: Boolean;
var
  Field: TLoginField;
  Error: string;
begin
  Result := True;
  for Field := Low(TLoginField) to High(TLoginField) do
  begin
    Error := ValidationError(Field);
    FView.ShowFieldError(Field, Error);
    if Error = '' then
      Continue;
    // The address is inside the settings, which have to be open to show its error.
    if Field = lfServerAddress then
      ShowSettings(True);
    if Result then
      FView.Focus(Field);
    Result := False;
  end;
end;

procedure TLoginController.ShowSettings(Visible: Boolean);
begin
  FSettingsVisible := Visible;
  FView.SetServerSettingsVisible(Visible);
end;

procedure TLoginController.ToggleServerSettings;
begin
  ShowSettings(not FSettingsVisible);
end;

procedure TLoginController.SetBusy(Value: Boolean);
begin
  FBusy := Value;
  FView.SetBusy(Value);
end;

procedure TLoginController.Submit;
var
  Address: string;
begin
  if FBusy or (FView = nil) then
    Exit;
  FSubmitted := True;
  if not ValidateAll then
    Exit;
  TryNormalizeServerAddress(FView.ServerAddress, FRequireHttps, Address);
  FSettings.SetServerAddress(Address);
  SignIn;
end;

procedure TLoginController.SignIn;
var
  KeepAlive: ILoginController;
  Auth: IAuthService;
  UserName, Password: string;
begin
  KeepAlive := Self;
  Auth := FAuth;
  UserName := FView.UserName.Trim;
  Password := FView.Password;
  SetBusy(True);
  FView.HideBanner;
  FRunner.Run(
    procedure
    begin
      Auth.Login(UserName, Password);
    end,
    procedure(Failure: TApiFailure)
    begin
      // The captured reference keeps the controller alive until the call ends.
      if KeepAlive <> nil then
        Finished(Failure);
    end);
end;

// The screen stays busy after a success, until it is opened again.
procedure TLoginController.Finished(const Failure: TApiFailure);
begin
  if FView = nil then
    Exit;
  if Failure.Kind = fkNone then
  begin
    // Nothing typed stays behind a screen that is hidden.
    FSubmitted := False;
    FView.ClearCredentials;
    if Assigned(FSignedIn) then
      FSignedIn();
  end
  else
    ShowFailure(Failure);
end;

procedure TLoginController.ShowFailure(const Failure: TApiFailure);
begin
  SetBusy(False);
  if Failure.Status = HttpUnauthorized then
  begin
    FSubmitted := False;
    FView.ClearPassword;
  end;
  if ShowApiFieldErrors(Failure) then
    Exit;
  FView.ShowBanner(bkError, LoginFailureText(Failure));
  FView.Focus(lfPassword);
end;

function TLoginController.ShowApiFieldErrors(const Failure: TApiFailure): Boolean;
var
  Field: TLoginField;
  Error: string;
begin
  Result := False;
  for Field := Low(ApiFieldNames) to High(ApiFieldNames) do
  begin
    Error := Failure.FieldMessage(ApiFieldNames[Field]);
    if Error = '' then
      Continue;
    FView.ShowFieldError(Field, Error);
    if not Result then
      FView.Focus(Field);
    Result := True;
  end;
end;

end.
