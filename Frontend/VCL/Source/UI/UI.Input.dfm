object UIInput: TUIInput
  Left = 0
  Top = 0
  Width = 296
  Height = 68
  TabOrder = 0
  object Box: TPaintBox
    Left = 0
    Top = 24
    Width = 296
    Height = 44
    Cursor = crIBeam
    OnMouseDown = BoxMouseDown
    OnPaint = BoxPaint
  end
  object ErrorIcon: TPaintBox
    Left = 0
    Top = 73
    Width = 14
    Height = 14
    Visible = False
    OnPaint = ErrorIconPaint
  end
  object ErrorText: TLabel
    Left = 18
    Top = 72
    Width = 278
    Height = 16
    AutoSize = False
    Caption = 'Enter your username.'
    ShowAccelChar = False
    Transparent = True
    Visible = False
    WordWrap = True
  end
  object Edit: TEdit
    Left = 12
    Top = 35
    Width = 272
    Height = 22
    AutoSize = False
    BorderStyle = bsNone
    DoubleBuffered = False
    ParentDoubleBuffered = False
    TabOrder = 0
    OnChange = EditChange
    OnEnter = EditFocusChanged
    OnExit = EditFocusChanged
    OnKeyDown = EditKeyDown
  end
  object CaptionText: TStaticText
    Left = 0
    Top = 0
    Width = 296
    Height = 20
    AutoSize = False
    Caption = 'Username'
    ShowAccelChar = False
    TabOrder = 1
    Transparent = False
  end
end
