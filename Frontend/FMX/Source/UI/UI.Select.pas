/// <summary> Select with label and error message, design system section 3.3: the closed field
/// is drawn here, the list that drops down is the one of the platform, from a combo box kept
/// invisible over the field.
/// </summary>
unit UI.Select;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.Objects,
  FMX.ListBox;

type
  TUISelect = class(TFrame)
    CaptionText: TText;
    Box: TRectangle;
    ValueText: TText;
    Chevron: TPath;
    Combo: TComboBox;
    ErrorRow: TLayout;
    ErrorIcon: TPath;
    ErrorText: TText;
    procedure ComboChanged(Sender: TObject);
    procedure ComboEntered(Sender: TObject);
    procedure ComboExited(Sender: TObject);
    procedure ComboKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
  private
    FOnChanged: TNotifyEvent;
    FOnSubmitKey: TNotifyEvent;
    FError: string;
    FHasFocus: Boolean;
    procedure ApplyTheme;
    procedure SetError(const Value: string);
    procedure UpdateBorder;
    procedure ShowFocus(Value: Boolean);
    procedure ShowValue;
    function GetItemIndex: Integer;
    procedure SetItemIndex(Value: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    function QueryInterface(const IID: TGUID; out Obj): HResult; override; stdcall;
    procedure Setup(const Caption: string; const Options: array of string);
    /// <summary> Gives the frame the height its parts need at this width. </summary>
    procedure Arrange(AvailableWidth: Single);
    property ItemIndex: Integer read GetItemIndex write SetItemIndex;
    property Error: string read FError write SetError;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    /// <summary> Enter on the closed field, for a form that it submits. </summary>
    property OnSubmitKey: TNotifyEvent read FOnSubmitKey write FOnSubmitKey;
  end;

implementation

{$R *.fmx}

uses
  UI.Theme, UI.Controls, UI.Icons, UI.ActivationKey;

constructor TUISelect.Create(AOwner: TComponent);
begin
  inherited;
  // A shape has no TabOrder in the .fmx, and unlisted it would hide the combo from the Tab key.
  Box.TabOrder := 0;
  ApplyTheme;
end;

function TUISelect.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  if QueryFrameAsControl(Self, IID, Obj) then
    Exit(S_OK);
  Result := inherited QueryInterface(IID, Obj);
end;

procedure TUISelect.ApplyTheme;
begin
  DisabledOpacity := UI.Theme.DisabledOpacity;
  CaptionText.TextSettings.Font.Size := FontSizeLabel;
  CaptionText.TextSettings.FontColor := ColorText;
  Box.Fill.Color := ColorSurface;
  ValueText.TextSettings.Font.Size := FontSizeBody;
  ValueText.TextSettings.FontColor := ColorText;
  SetIcon(Chevron, IconChevronRight, ColorTextMuted);
  StyleFieldError(ErrorIcon, ErrorText);
  UpdateBorder;
end;

procedure TUISelect.Setup(const Caption: string; const Options: array of string);
var
  Option: string;
begin
  CaptionText.Text := Caption;
  Combo.Hint := Caption;
  Combo.Items.BeginUpdate;
  try
    Combo.Items.Clear;
    for Option in Options do
      Combo.Items.Add(Option);
  finally
    Combo.Items.EndUpdate;
  end;
  ItemIndex := 0;
  // The combo does not tell of a choice made while the screen is being loaded.
  ShowValue;
end;

procedure TUISelect.ShowValue;
begin
  if Combo.ItemIndex >= 0 then
    ValueText.Text := Combo.Items[Combo.ItemIndex];
end;

procedure TUISelect.ShowFocus(Value: Boolean);
begin
  FHasFocus := Value;
  UpdateBorder;
end;

procedure TUISelect.UpdateBorder;
begin
  ShowFieldBorder(Box, FHasFocus, FError <> '');
end;

procedure TUISelect.SetError(const Value: string);
begin
  FError := Value;
  ShowFieldErrorText(ErrorRow, ErrorText, Value);
  UpdateBorder;
end;

procedure TUISelect.Arrange(AvailableWidth: Single);
begin
  SetBounds(Position.X, Position.Y, AvailableWidth, CaptionText.Height + Box.Margins.Top +
    Box.Height + ArrangeFieldError(ErrorRow, ErrorText, AvailableWidth));
end;

function TUISelect.GetItemIndex: Integer;
begin
  Result := Combo.ItemIndex;
end;

procedure TUISelect.SetItemIndex(Value: Integer);
begin
  Combo.ItemIndex := Value;
end;

procedure TUISelect.ComboChanged(Sender: TObject);
begin
  ShowValue;
  if (Combo.ItemIndex >= 0) and Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TUISelect.ComboEntered(Sender: TObject);
begin
  ShowFocus(True);
end;

procedure TUISelect.ComboExited(Sender: TObject);
begin
  ShowFocus(False);
end;

procedure TUISelect.ComboKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
var
  IsNewPress: Boolean;
begin
  if Key <> vkReturn then
    Exit;
  IsNewPress := TActivationKey.Press;
  // The key is the combo's own to pick from the open list, or to open it where nothing submits.
  if IsNewPress and (Combo.DroppedDown or not Assigned(FOnSubmitKey)) then
    Exit;
  Key := 0;
  if IsNewPress then
    FOnSubmitKey(Self);
end;

end.
