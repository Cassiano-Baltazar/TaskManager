object UIToast: TUIToast
  Left = 0
  Top = 0
  Width = 480
  Height = 44
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  Visible = False
  object IconBox: TPaintBox
    Left = 12
    Top = 12
    Width = 20
    Height = 20
    OnPaint = IconBoxPaint
  end
  object MessageText: TLabel
    Left = 40
    Top = 12
    Width = 384
    Height = 20
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
    WordWrap = True
  end
  object CloseButton: TButton
    Left = 436
    Top = 0
    Width = 44
    Height = 44
    TabOrder = 0
    OnClick = CloseClick
  end
  object HideTimer: TTimer
    Enabled = False
    Interval = 4000
    OnTimer = HideTimerTimer
    Left = 392
  end
end
