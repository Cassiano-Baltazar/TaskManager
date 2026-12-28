object UIBoardCard: TUIBoardCard
  Left = 0
  Top = 0
  Width = 370
  Height = 180
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object Surface: TPanel
    Left = 0
    Top = 0
    Width = 370
    Height = 180
    BevelOuter = bvNone
    ShowCaption = False
    ShowHint = True
    TabOrder = 0
    OnMouseDown = PartMouseDown
    object DescriptionText: TLabel
      Left = 12
      Top = 12
      Width = 346
      Height = 48
      AutoSize = False
      Caption = 'Task'
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
      Transparent = True
      WordWrap = True
      OnMouseDown = PartMouseDown
    end
    object PriorityChip: TPaintBox
      Left = 12
      Top = 70
      Width = 96
      Height = 24
      OnMouseDown = PartMouseDown
      OnPaint = PriorityChipPaint
    end
    object BusyIndicator: TActivityIndicator
      Left = 234
      Top = 72
      IndicatorSize = aisCustom
    end
    object EditButton: TButton
      Left = 262
      Top = 60
      Width = 44
      Height = 44
      TabOrder = 0
      OnClick = EditClick
    end
    object DeleteButton: TButton
      Left = 314
      Top = 60
      Width = 44
      Height = 44
      TabOrder = 1
      OnClick = DeleteClick
    end
    object DateText: TLabel
      Left = 12
      Top = 104
      Width = 346
      Height = 16
      AutoSize = False
      Caption = '-'
      ShowAccelChar = False
      Transparent = True
      OnMouseDown = PartMouseDown
    end
    object LeftButton: TButton
      Left = 12
      Top = 124
      Width = 169
      Height = 44
      Caption = 'Move back'
      TabOrder = 2
      OnClick = LeftClick
    end
    object RightButton: TButton
      Left = 189
      Top = 124
      Width = 169
      Height = 44
      Caption = 'Complete'
      TabOrder = 3
      OnClick = RightClick
    end
  end
  object SlotPanel: TPanel
    Left = 0
    Top = 0
    Width = 370
    Height = 180
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    Visible = False
  end
end
