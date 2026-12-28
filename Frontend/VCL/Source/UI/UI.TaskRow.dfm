object UITaskRow: TUITaskRow
  Left = 0
  Top = 0
  Width = 1200
  Height = 56
  TabOrder = 0
  object Surface: TPanel
    Left = 0
    Top = 0
    Width = 1200
    Height = 56
    Align = alClient
    BevelOuter = bvNone
    ShowCaption = False
    ShowHint = True
    TabOrder = 0
    object DescriptionText: TLabel
      Left = 16
      Top = 18
      Width = 464
      Height = 20
      AutoSize = False
      Caption = 'Task'
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
      Transparent = True
    end
    object PriorityChip: TPaintBox
      Left = 492
      Top = 16
      Width = 96
      Height = 24
      OnPaint = PriorityChipPaint
    end
    object StatusChip: TPaintBox
      Left = 616
      Top = 16
      Width = 96
      Height = 24
      OnPaint = StatusChipPaint
    end
    object CreatedText: TLabel
      Left = 740
      Top = 18
      Width = 104
      Height = 20
      AutoSize = False
      Caption = '-'
      ShowAccelChar = False
      Transparent = True
    end
    object FinishedText: TLabel
      Left = 856
      Top = 18
      Width = 104
      Height = 20
      AutoSize = False
      Caption = '-'
      ShowAccelChar = False
      Transparent = True
    end
    object ActionButton: TButton
      Left = 972
      Top = 6
      Width = 96
      Height = 44
      TabOrder = 0
      Caption = 'Start'
      OnClick = ActionClick
    end
    object EditButton: TButton
      Left = 1076
      Top = 6
      Width = 44
      Height = 44
      TabOrder = 1
      OnClick = EditClick
    end
    object DeleteButton: TButton
      Left = 1128
      Top = 6
      Width = 44
      Height = 44
      TabOrder = 2
      OnClick = DeleteClick
    end
    object BusyIndicator: TActivityIndicator
      Left = 1010
      Top = 18
      IndicatorSize = aisCustom
    end
  end
end
