object UISelect: TUISelect
  Left = 0
  Top = 0
  Width = 160
  Height = 68
  TabOrder = 0
  object Combo: TComboBox
    Left = 0
    Top = 24
    Width = 160
    Height = 23
    Style = csDropDownList
    DoubleBuffered = False
    ParentDoubleBuffered = False
    TabOrder = 0
    OnChange = ComboChange
    OnCloseUp = ComboCloseUp
    OnKeyDown = ComboKeyDown
  end
  object CaptionText: TStaticText
    Left = 0
    Top = 0
    Width = 160
    Height = 20
    AutoSize = False
    Caption = 'Status'
    ShowAccelChar = False
    TabOrder = 1
    Transparent = False
  end
end
