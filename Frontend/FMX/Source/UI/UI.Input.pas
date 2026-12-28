/// <summary> Input with label and error message, design system section 3.2. The colours and texts
/// seen in the designer are samples: ApplyTheme and Setup give the real ones. </summary>
unit UI.Input;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Controls.Presentation, FMX.Forms,
  FMX.Layouts, FMX.Edit, FMX.Objects, FMX.StdCtrls;

type
  TUIInput = class(TFrame)
    CaptionText: TText;
    Box: TRectangle;
    Edit: TEdit;
    ErrorRow: TLayout;
    ErrorIcon: TPath;
    ErrorText: TText;
    procedure EditStyled(Sender: TObject);
    procedure EditChanged(Sender: TObject);
    procedure EditEntered(Sender: TObject);
    procedure EditExited(Sender: TObject);
    procedure EditKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
  private
    FError: string;
    FHasFocus: Boolean;
    FOnChanged: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    procedure ApplyTheme;
    procedure UpdateBorder;
    function GetText: string;
    procedure SetText(const Value: string);
    procedure SetError(const Value: string);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Setup(const Caption: string; MaxLength: Integer);
    /// <summary> Gives the frame the height its parts need at this width. </summary>
    procedure Arrange(AvailableWidth: Single);
    procedure FocusInput;
    /// <summary> Empties the field so that undo cannot bring the text back. </summary>
    procedure Clear;
    property Text: string read GetText write SetText;
    property Error: string read FError write SetError;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

{$R *.fmx}

uses
  System.Math, FMX.Graphics, UI.Theme, UI.Controls, UI.Icons, UI.ActivationKey;

constructor TUIInput.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the edit from the Tab key.
  Box.TabOrder := 0;
  ApplyTheme;
end;

function TUIInput.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUIInput.ApplyTheme;
begin
  DisabledOpacity := UI.Theme.DisabledOpacity;
  CaptionText.TextSettings.Font.Size := FontSizeLabel;
  CaptionText.TextSettings.FontColor := ColorText;
  Box.Fill.Color := ColorSurface;
  Edit.TextSettings.Font.Size := FontSizeBody;
  Edit.TextSettings.FontColor := ColorText;
  SetIcon(ErrorIcon, IconError, ColorDanger);
  ErrorText.TextSettings.Font.Size := FontSizeCaption;
  ErrorText.TextSettings.FontColor := ColorDanger;
  UpdateBorder;
end;

procedure TUIInput.Setup(const Caption: string; MaxLength: Integer);
begin
  CaptionText.Text := Caption;
  Edit.Hint := Caption;
  Edit.MaxLength := MaxLength;
end;

// The height depends on the width: a long error wraps.
procedure TUIInput.Arrange(AvailableWidth: Single);
var
  Needed, ErrorHeight: Single;
begin
  Needed := CaptionText.Height + Box.Margins.Top + Box.Height;
  if FError <> '' then
  begin
    ErrorHeight := Max(LineHeightCaption,
      WrappedHeight(FError, FontSizeCaption, AvailableWidth - ErrorRow.Margins.Right - ErrorText.Margins.Left));
    ErrorRow.Height := ErrorHeight;
    Needed := Needed + ErrorRow.Margins.Top + ErrorHeight;
  end;
  SetBounds(Position.X, Position.Y, AvailableWidth, Needed);
end;

procedure TUIInput.UpdateBorder;
begin
  if FError <> '' then
    Box.Stroke.Color := ColorDanger
  else if FHasFocus then
    Box.Stroke.Color := ColorPrimary
  else
    Box.Stroke.Color := ColorBorderStrong;
  if FHasFocus or (FError <> '') then
    Box.Stroke.Thickness := FocusWidth
  else
    Box.Stroke.Thickness := BorderWidth;
end;

procedure TUIInput.FocusInput;
begin
  Edit.SetFocus;
end;

// The box is the border of this input, so the background of the style goes: on Android it is an
// underline, green with the focus. The colours of caret and selection are the platform's there too.
procedure TUIInput.EditStyled(Sender: TObject);
var
  Background: TControl;
begin
  if Edit.FindStyleResource<TControl>('background', Background) then
    Background.Visible := False;
{$IFDEF ANDROID}
  Edit.Caret.Color := ColorPrimary;
  Edit.Model.SelectionFill.Color := ColorSelection;
{$ENDIF}
end;

procedure TUIInput.EditChanged(Sender: TObject);
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TUIInput.EditEntered(Sender: TObject);
begin
  FHasFocus := True;
  UpdateBorder;
end;

procedure TUIInput.EditExited(Sender: TObject);
begin
  FHasFocus := False;
  UpdateBorder;
end;

procedure TUIInput.EditKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if (Key <> vkReturn) or not Assigned(FOnSubmitKey) then
    Exit;
  // Both: the handler may replace the presentation, which must then get nothing of this key.
  Key := 0;
  KeyChar := #0;
  if TActivationKey.Press then
    FOnSubmitKey(Self);
end;

// The undo history belongs to the presentation and keeps what was typed, also after the text is
// set. A new presentation has none; a focused field takes the focus again, for it to be set up.
procedure TUIInput.Clear;
var
  WasFocused: Boolean;
begin
  WasFocused := Edit.IsFocused;
  if WasFocused then
    Edit.ResetFocus;
  Edit.Text := '';
  Edit.ReloadPresentation;
  // The new presentation reads the text of a password field but not that it is one, and would
  // draw what is typed next. Only a change of the property tells it.
  if Edit.Password then
  begin
    Edit.Password := False;
    Edit.Password := True;
  end;
  if WasFocused then
    Edit.SetFocus;
end;

function TUIInput.GetText: string;
begin
  Result := Edit.Text;
end;

procedure TUIInput.SetText(const Value: string);
begin
  Edit.Text := Value;
end;

procedure TUIInput.SetError(const Value: string);
begin
  FError := Value;
  ErrorText.Text := Value;
  ErrorRow.Visible := Value <> '';
  UpdateBorder;
end;

end.
