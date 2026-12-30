object UIPeriodFields: TUIPeriodFields
  Left = 0
  Top = 0
  Width = 464
  Height = 68
  TabOrder = 0
  inline DateSelect: TUISelect
    Left = 0
    Top = 0
    Width = 128
    Height = 68
    TabOrder = 0
    inherited CaptionText: TStaticText
      Width = 128
      Caption = 'Date'
    end
    inherited Combo: TComboBox
      Width = 128
    end
  end
  object FromCaption: TStaticText
    Left = 144
    Top = 0
    Width = 152
    Height = 20
    AutoSize = False
    Caption = 'From'
    ShowAccelChar = False
    TabOrder = 3
    Transparent = False
  end
  object FromPicker: TCalendarPicker
    Left = 144
    Top = 24
    Width = 152
    Height = 44
    Color = clWindow
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    TabOrder = 1
    TextHint = ''
  end
  object ToCaption: TStaticText
    Left = 312
    Top = 0
    Width = 152
    Height = 20
    AutoSize = False
    Caption = 'To'
    ShowAccelChar = False
    TabOrder = 4
    Transparent = False
  end
  object ToPicker: TCalendarPicker
    Left = 312
    Top = 24
    Width = 152
    Height = 44
    Color = clWindow
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    TabOrder = 2
    TextHint = ''
  end
  object ErrorIcon: TPaintBox
    Left = 144
    Top = 73
    Width = 14
    Height = 14
    Visible = False
    OnPaint = ErrorIconPaint
  end
  object ErrorText: TLabel
    Left = 162
    Top = 72
    Width = 302
    Height = 16
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
    Visible = False
    WordWrap = True
  end
  object NoteText: TLabel
    Left = 144
    Top = 92
    Width = 320
    Height = 16
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
    Visible = False
    WordWrap = True
  end
  object ApplyTimer: TTimer
    Enabled = False
    Interval = 400
    OnTimer = ApplyTimerTimer
    Left = 8
    Top = 72
  end
end
