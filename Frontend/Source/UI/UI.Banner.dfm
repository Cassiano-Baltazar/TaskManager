object UIBanner: TUIBanner
  Left = 0
  Top = 0
  Width = 296
  Height = 44
  TabOrder = 0
  object Surface: TPaintBox
    Left = 0
    Top = 0
    Width = 296
    Height = 44
    OnPaint = SurfacePaint
  end
  object MessageText: TLabel
    Left = 40
    Top = 12
    Width = 244
    Height = 20
    AutoSize = False
    Caption = 'Invalid username or password.'
    ShowAccelChar = False
    Transparent = True
    WordWrap = True
  end
end
