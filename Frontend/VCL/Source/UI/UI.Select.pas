/// <summary> Select with label, design system section 3.3: a native combo box whose closed field is
/// drawn by us; the list that drops down is the one of Windows. </summary>
unit UI.Select;

// The combo class has the name of the VCL one: a .dfm holds a plain TComboBox, which the IDE opens
// without a package, and at run time this one is created. In a uses clause this unit must come
// after Vcl.StdCtrls, or the VCL class is the one seen.

interface

uses
  System.Classes, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, UI.WrapLabel;

const
  // Material "expand more", on the grid of the other icons.
  IconChevronDown = 'M16.59 8.59L12 13.17 7.41 8.59 6 10l6 6 6-6z';

type
  TComboBox = class(Vcl.StdCtrls.TComboBox)
  private
    FHasError: Boolean;
    procedure SetHasError(Value: Boolean);
    procedure FitHeight;
    procedure PaintField(Canvas: TCanvas);
    procedure WMPaint(var Message: TWMPaint); message WM_PAINT;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
    procedure CNCommand(var Message: TWMCommand); message CN_COMMAND;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
  protected
    procedure CreateWnd; override;
    procedure AdjustDropDown; override;
  public
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    /// <summary> Draws the field as one in error. </summary>
    property HasError: Boolean read FHasError write SetHasError;
  protected
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  end;

  TUISelect = class(TFrame)
    Combo: TComboBox;
    CaptionText: TStaticText;
    ErrorIcon: TPaintBox;
    ErrorText: TLabel;
    procedure ErrorIconPaint(Sender: TObject);
    procedure ComboChange(Sender: TObject);
    procedure ComboCloseUp(Sender: TObject);
    procedure ComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FOnChanged: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    FError: string;
    procedure SetError(const Value: string);
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure ApplyTheme;
    procedure Report;
    function GetItemIndex: Integer;
    procedure SetItemIndex(Value: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary> The frame must be on a window: the options go to the combo box itself. </summary>
    procedure Setup(const Caption: string; const Options: array of string);
    /// <summary> Gives the frame this width and the height of its parts. </summary>
    procedure Arrange(AvailableWidth: Integer);
    property ItemIndex: Integer read GetItemIndex write SetItemIndex;
    /// <summary> Under the field; Arrange gives it room. </summary>
    property Error: string read FError write SetError;
    /// <summary> The user chose; setting ItemIndex does not tell. </summary>
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    /// <summary> Enter on the closed list, where it submits the form instead of opening it.
    /// </summary>
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

{$R *.dfm}

uses
  UI.Theme, UI.Drawing, UI.Controls, UI.Icons, UI.ActivationKey;

type
  TControlAccess = class(TControl);

// Windows adds its own frame to the height asked for the closed field.
procedure TComboBox.FitHeight;
var
  Window: TRect;
  Frame: Integer;
begin
  if not HandleAllocated then
    Exit;
  // The window itself: Height may still hold what a change of scale asked for.
  GetWindowRect(Handle, Window);
  Frame := Window.Height - Integer(Perform(CB_GETITEMHEIGHT, WPARAM(-1), 0));
  Perform(CB_SETITEMHEIGHT, WPARAM(-1), ScaleValue(HeightControl) - Frame);
end;

procedure TComboBox.CreateWnd;
begin
  inherited;
  FitHeight;
end;

// A new width of a window that already exists takes the closed field back to the height of its
// font.
procedure TComboBox.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  inherited;
  FitHeight;
end;

// Sizing the list that drops down takes the closed field back to the height of its font.
procedure TComboBox.AdjustDropDown;
begin
  inherited;
  FitHeight;
end;

procedure TComboBox.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  FitHeight;
end;

procedure TComboBox.PaintField(Canvas: TCanvas);
var
  Area: TRect;
  Border: TAlphaColor;
  BorderSize, Size: Integer;
  Value: string;
begin
  Area := ClientRect;
  Canvas.Brush.Color := TControlAccess(Parent).Color;
  Canvas.FillRect(Area);
  Border := ColorBorderStrong;
  if not Enabled then
    Border := ColorBorder;
  BorderSize := UI.Theme.BorderWidth;
  if Focused then
  begin
    Border := ColorPrimary;
    BorderSize := FocusWidth;
  end;
  // A disabled field looks disabled, in error or not, as the inputs do.
  if FHasError and Enabled then
  begin
    Border := ColorDanger;
    BorderSize := FocusWidth;
  end;
  DrawSurface(Canvas.Handle, Area, ScaleValue(RadiusMd), ColorSurface, Border,
    ScaleValue(BorderSize));
  Size := ScaleValue(SizeIcon);
  DrawIcon(Canvas.Handle, Bounds(Area.Right - Size - ScaleValue(Space2),
    (Area.Height - Size) div 2, Size, Size), IconChevronDown, ColorTextMuted);
  Inc(Area.Left, ScaleValue(Space3));
  Dec(Area.Right, Size + ScaleValue(Space3));
  Canvas.Font := Font;
  if not Enabled then
    Canvas.Font.Color := ToColor(ColorTextMuted);
  Canvas.Brush.Style := bsClear;
  Value := '';
  if ItemIndex >= 0 then
    Value := Items[ItemIndex];
  DrawText(Canvas.Handle, PChar(Value), Length(Value), Area,
    DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TComboBox.SetHasError(Value: Boolean);
begin
  FHasError := Value;
  Invalidate;
end;

procedure TComboBox.WMPaint(var Message: TWMPaint);
var
  Paint: TPaintStruct;
  Buffer: Vcl.Graphics.TBitmap;
  DC: HDC;
begin
  DC := Message.DC;
  if DC = 0 then
    DC := BeginPaint(Handle, Paint);
  Buffer := Vcl.Graphics.TBitmap.Create;
  try
    Buffer.SetSize(ClientWidth, ClientHeight);
    PaintField(Buffer.Canvas);
    BitBlt(DC, 0, 0, Buffer.Width, Buffer.Height, Buffer.Canvas.Handle, 0, 0, SRCCOPY);
  finally
    Buffer.Free;
    if Message.DC = 0 then
      EndPaint(Handle, Paint);
  end;
end;

procedure TComboBox.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

// Windows draws over the field by itself on these changes.
procedure TComboBox.WMSetFocus(var Message: TWMSetFocus);
begin
  inherited;
  Invalidate;
end;

procedure TComboBox.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited;
  Invalidate;
end;

procedure TComboBox.CNCommand(var Message: TWMCommand);
begin
  inherited;
  Invalidate;
end;

procedure TComboBox.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

// The wheel over a closed field must not change the filter.
procedure TComboBox.WMMouseWheel(var Message: TWMMouseWheel);
begin
  if DroppedDown then
    inherited
  else
    Message.Result := 1;
end;

// Or the combo box would be painted as usable under a disabled frame.
procedure TUISelect.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Combo.Enabled := Enabled;
  CaptionText.Enabled := Enabled;
end;

constructor TUISelect.Create(AOwner: TComponent);
begin
  inherited;
  ApplyTheme;
end;

procedure TUISelect.ApplyTheme;
begin
  CaptionText.Font.Height := -ScaleValue(FontSizeLabel);
  // The .dfm turns Transparent off: a transparent static text of a themed app is always black.
  CaptionText.Font.Color := ToColor(ColorText);
  Combo.Font.Height := -ScaleValue(FontSizeBody);
  Combo.Font.Color := ToColor(ColorText);
  Combo.Cursor := crHandPoint;
  ErrorText.Font.Height := -ScaleValue(FontSizeCaption);
  ErrorText.Font.Color := ToColor(ColorDanger);
end;

procedure TUISelect.SetError(const Value: string);
begin
  FError := Value;
  ErrorText.Caption := Value;
  ErrorText.Visible := Value <> '';
  ErrorIcon.Visible := Value <> '';
  Combo.HasError := Value <> '';
end;

procedure TUISelect.ErrorIconPaint(Sender: TObject);
begin
  DrawIcon(ErrorIcon.Canvas.Handle, ErrorIcon.ClientRect, IconError, ColorDanger);
end;

procedure TUISelect.Setup(const Caption: string; const Options: array of string);
var
  Option: string;
begin
  CaptionText.Caption := Caption;
  Combo.Items.BeginUpdate;
  try
    Combo.Items.Clear;
    for Option in Options do
      Combo.Items.Add(Option);
  finally
    Combo.Items.EndUpdate;
  end;
  ItemIndex := 0;
end;

// The height depends on the width: a long error wraps.
procedure TUISelect.Arrange(AvailableWidth: Integer);
var
  Needed: Integer;
begin
  CaptionText.SetBounds(0, 0, AvailableWidth, ScaleValue(LineHeightLabel));
  Combo.SetBounds(0, ScaleValue(LineHeightLabel + Space1), AvailableWidth, Combo.Height);
  Needed := ScaleValue(LineHeightLabel + Space1 + HeightControl);
  if FError <> '' then
    Needed := Needed + ScaleValue(Space1) + ArrangeFieldError(ErrorIcon, ErrorText,
      Needed + ScaleValue(Space1), AvailableWidth, 0);
  SetBounds(Left, Top, AvailableWidth, Needed);
end;

function TUISelect.GetItemIndex: Integer;
begin
  Result := Combo.ItemIndex;
end;

procedure TUISelect.SetItemIndex(Value: Integer);
begin
  Combo.ItemIndex := Value;
  Combo.Invalidate;
end;

procedure TUISelect.Report;
begin
  if (Combo.ItemIndex >= 0) and Assigned(FOnChanged) then
    FOnChanged(Self);
end;

// Arrowing through the open list is not a choice yet: it tells when the list closes.
procedure TUISelect.ComboChange(Sender: TObject);
begin
  if not Combo.DroppedDown then
    Report;
end;

procedure TUISelect.ComboCloseUp(Sender: TObject);
begin
  Report;
end;

// Enter picks from the open list by itself; on a closed one it submits the form, or opens the
// list where there is nothing to submit. A held key does none of this.
procedure TUISelect.ComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  IsNewPress: Boolean;
  Character: TMsg;
begin
  if Key <> VK_RETURN then
    Exit;
  IsNewPress := TActivationKey.Press;
  if IsNewPress and Combo.DroppedDown then
    Exit;
  Key := 0;
  if not IsNewPress then
    Exit;
  if Assigned(FOnSubmitKey) then
    FOnSubmitKey(Self)
  else
  begin
    Combo.DroppedDown := True;
    // The character of this very key press is on its way and would close the list again.
    PeekMessage(Character, Combo.Handle, WM_CHAR, WM_CHAR, PM_REMOVE);
  end;
end;

end.
