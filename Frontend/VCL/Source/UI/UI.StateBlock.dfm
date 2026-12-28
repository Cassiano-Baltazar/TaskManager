object UIStateBlock: TUIStateBlock
  Left = 0
  Top = 0
  Width = 480
  Height = 180
  TabOrder = 0
  object TitleText: TLabel
    Left = 32
    Top = 32
    Width = 416
    Height = 24
    Alignment = taCenter
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
  end
  object MessageText: TLabel
    Left = 32
    Top = 68
    Width = 416
    Height = 20
    Alignment = taCenter
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
    WordWrap = True
  end
  object Spinner: TActivityIndicator
    Left = 224
    Top = 32
    IndicatorSize = aisMedium
  end
  object ActionButton: TButton
    Left = 160
    Top = 104
    Width = 160
    Height = 44
    TabOrder = 1
    OnClick = ActionClick
  end
end
