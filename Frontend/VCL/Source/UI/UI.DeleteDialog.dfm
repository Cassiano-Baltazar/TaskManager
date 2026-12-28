object UIDeleteDialog: TUIDeleteDialog
  Left = 0
  Top = 0
  Width = 480
  Height = 184
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object TitleText: TLabel
    Left = 24
    Top = 24
    Width = 432
    Height = 32
    AutoSize = False
    Caption = 'Delete task?'
    ShowAccelChar = False
    Transparent = True
  end
  object MessageText: TLabel
    Left = 24
    Top = 72
    Width = 432
    Height = 24
    AutoSize = False
    Caption = '"Task" will be deleted. This cannot be undone.'
    ShowAccelChar = False
    Transparent = True
    WordWrap = True
  end
  object CancelButton: TButton
    Left = 224
    Top = 112
    Width = 112
    Height = 44
    Caption = 'Cancel'
    TabOrder = 0
    OnClick = CancelClick
  end
  object DeleteButton: TButton
    Left = 344
    Top = 112
    Width = 112
    Height = 44
    Caption = 'Delete'
    TabOrder = 1
    OnClick = DeleteClick
  end
end
