/// <summary> Input with label and error message, design system section 3.2. The colours and texts
/// seen in the designer are samples: ApplyTheme and Setup give the real ones. </summary>
unit UI.Input;

interface

uses
  System.Classes, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, UI.WrapLabel;

type
  TUIInput = class(TFrame)
    Box: TPaintBox;
    ErrorIcon: TPaintBox;
    ErrorText: TLabel;
    Edit: TEdit;
    CaptionText: TStaticText;
    procedure BoxPaint(Sender: TObject);
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure ErrorIconPaint(Sender: TObject);
    procedure EditChange(Sender: TObject);
    procedure EditFocusChanged(Sender: TObject);
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FError: string;
    FReservedErrorWidth: Integer;
    FOnChanged: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    procedure ApplyTheme;
    function HasInputFocus: Boolean;
    function ArrangeError(AvailableWidth: Integer): Integer;
    function GetText: string;
    procedure SetText(const Value: string);
    procedure SetError(const Value: string);
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Setup(const Caption: string; MaxLength: Integer);
    /// <summary> Gives the frame this width and the height its parts need. </summary>
    procedure Arrange(AvailableWidth: Integer);
    procedure FocusInput;
    /// <summary> Empties the field so that undo cannot bring the text back. </summary>
    procedure Clear;
    property Text: string read GetText write SetText;
    property Error: string read FError write SetError;
    /// <summary> Room left at the right of the error, in units of 96 PPI. </summary>
    property ReservedErrorWidth: Integer read FReservedErrorWidth write FReservedErrorWidth;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

{$R *.dfm}

uses
  System.Math, UI.Theme, UI.Drawing, UI.Controls, UI.Icons, UI.ActivationKey;

constructor TUIInput.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

procedure TUIInput.ApplyTheme;
begin
  CaptionText.Font.Height := -ScaleValue(FontSizeLabel);
  // The .dfm turns Transparent off: a transparent static text of a themed app is always black.
  CaptionText.Font.Color := ToColor(ColorText);
  Edit.Font.Height := -ScaleValue(FontSizeBody);
  Edit.Font.Color := ToColor(ColorText);
  Edit.Color := ToColor(ColorSurface);
  ErrorText.Font.Height := -ScaleValue(FontSizeCaption);
  ErrorText.Font.Color := ToColor(ColorDanger);
end;

procedure TUIInput.Setup(const Caption: string; MaxLength: Integer);
begin
  CaptionText.Caption := Caption;
  Edit.MaxLength := MaxLength;
end;

function TUIInput.ArrangeError(AvailableWidth: Integer): Integer;
var
  Left, Top, TextWidth: Integer;
begin
  Left := ScaleValue(SizeIconChip + Space1);
  TextWidth := AvailableWidth - Left - ScaleValue(FReservedErrorWidth);
  Top := Box.BoundsRect.Bottom + ScaleValue(Space1);
  Result := Max(ScaleValue(LineHeightCaption),
    WrappedHeight(FError, ErrorText.Font, TextWidth));
  ErrorIcon.SetBounds(0, Top + ScaleValue(1), ScaleValue(SizeIconChip),
    ScaleValue(SizeIconChip));
  ErrorText.SetBounds(Left, Top, TextWidth, Result);
end;

// The height depends on the width: a long error wraps.
procedure TUIInput.Arrange(AvailableWidth: Integer);
var
  Needed, TextHeight: Integer;
begin
  CaptionText.SetBounds(0, 0, AvailableWidth, ScaleValue(LineHeightLabel));
  Box.SetBounds(0, ScaleValue(LineHeightLabel + Space1), AvailableWidth,
    ScaleValue(HeightControl));
  // A borderless edit writes at its top, so it is only as high as its text.
  TextHeight := WrappedHeight('A', Edit.Font, AvailableWidth);
  Edit.SetBounds(ScaleValue(Space3), Box.Top + (Box.Height - TextHeight) div 2,
    AvailableWidth - 2 * ScaleValue(Space3), TextHeight);
  Needed := Box.BoundsRect.Bottom;
  if FError <> '' then
    Needed := Needed + ScaleValue(Space1) + ArrangeError(AvailableWidth);
  SetBounds(Left, Top, AvailableWidth, Needed);
end;

function TUIInput.HasInputFocus: Boolean;
var
  Form: TCustomForm;
begin
  Form := GetParentForm(Self);
  Result := (Form <> nil) and (Form.ActiveControl = Edit);
end;

procedure TUIInput.BoxPaint(Sender: TObject);
var
  Border: TAlphaColor;
  Width: Integer;
begin
  Width := UI.Theme.BorderWidth;
  Border := ColorBorderStrong;
  if FError <> '' then
    Border := ColorDanger
  else if HasInputFocus then
    Border := ColorPrimary;
  if (FError <> '') or HasInputFocus then
    Width := FocusWidth;
  if not Enabled then
    Border := ColorBorder;
  DrawSurface(Box.Canvas.Handle, Box.ClientRect, ScaleValue(RadiusMd), ColorSurface, Border,
    ScaleValue(Width));
end;

// The box around the edit is part of the field.
procedure TUIInput.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  if Button = mbLeft then
    FocusInput;
end;

procedure TUIInput.ErrorIconPaint(Sender: TObject);
begin
  DrawIcon(ErrorIcon.Canvas.Handle, ErrorIcon.ClientRect, IconError, ColorDanger);
end;

procedure TUIInput.EditChange(Sender: TObject);
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TUIInput.EditFocusChanged(Sender: TObject);
begin
  Box.Invalidate;
end;

procedure TUIInput.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key <> VK_RETURN) or not Assigned(FOnSubmitKey) then
    Exit;
  Key := 0;
  if TActivationKey.Press then
    FOnSubmitKey(Self);
end;

procedure TUIInput.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Edit.Enabled := Enabled;
  CaptionText.Enabled := Enabled;
  Box.Invalidate;
end;

procedure TUIInput.FocusInput;
begin
  FocusIfPossible(Edit);
  Box.Invalidate;
end;

// Setting the text keeps the undo history when the field already is empty.
procedure TUIInput.Clear;
begin
  Edit.Text := '';
  Edit.Perform(EM_EMPTYUNDOBUFFER, 0, 0);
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
  ErrorText.Caption := Value;
  ErrorText.Visible := Value <> '';
  ErrorIcon.Visible := Value <> '';
  Box.Invalidate;
end;

end.
