object TaskEditorView: TTaskEditorView
  Left = 0
  Top = 0
  Width = 480
  Height = 472
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object TitleText: TLabel
    Left = 24
    Top = 24
    Width = 89
    Height = 32
    AutoSize = False
    Caption = 'Edit task'
    ShowAccelChar = False
    Transparent = True
  end
  object LoadingIndicator: TActivityIndicator
    Left = 121
    Top = 30
    IndicatorSize = aisCustom
  end
  object Scroll: TScrollBox
    Left = 24
    Top = 72
    Width = 432
    Height = 316
    VertScrollBar.Tracking = True
    BorderStyle = bsNone
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    UseWheelForScrolling = True
    object Body: TPanel
      Left = 0
      Top = 0
      Width = 432
      Height = 316
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      inline Banner: TUIBanner
        Left = 0
        Top = 0
        Width = 432
        Height = 44
        TabOrder = 3
        Visible = False
      end
      inline DescriptionInput: TUIInput
        Left = 0
        Top = 0
        Width = 432
        Height = 68
        TabOrder = 0
      end
      object CounterText: TStaticText
        Left = 376
        Top = 72
        Width = 56
        Height = 16
        Alignment = taRightJustify
        AutoSize = False
        Caption = '41/100'
        ShowAccelChar = False
        TabOrder = 4
        Transparent = False
      end
      inline PrioritySelect: TUISelect
        Left = 0
        Top = 104
        Width = 432
        Height = 68
        TabOrder = 1
      end
      object StatusCaption: TLabel
        Left = 0
        Top = 200
        Width = 40
        Height = 20
        AutoSize = False
        Caption = 'Status'
        ShowAccelChar = False
        Transparent = True
      end
      object StatusChip: TPaintBox
        Left = 48
        Top = 198
        Width = 96
        Height = 24
        OnPaint = StatusChipPaint
      end
      object MoveBackButton: TButton
        Left = 152
        Top = 188
        Width = 128
        Height = 44
        Caption = 'Move back'
        TabOrder = 2
        OnClick = MoveBackClick
      end
      object HintText: TLabel
        Left = 0
        Top = 240
        Width = 432
        Height = 16
        AutoSize = False
        Caption = 'Save your changes before moving the task back.'
        ShowAccelChar = False
        Transparent = True
        WordWrap = True
      end
      object DatesText: TLabel
        Left = 0
        Top = 272
        Width = 432
        Height = 16
        AutoSize = False
        Caption = 'Created 27 Dec 2026, 17:28  |  Finished -'
        EllipsisPosition = epEndEllipsis
        ShowAccelChar = False
        Transparent = True
      end
    end
  end
  object CancelButton: TButton
    Left = 224
    Top = 404
    Width = 112
    Height = 44
    Caption = 'Cancel'
    TabOrder = 1
    OnClick = CancelClick
  end
  object SaveButton: TButton
    Left = 344
    Top = 404
    Width = 112
    Height = 44
    Caption = 'Save'
    TabOrder = 2
    OnClick = SaveClick
  end
end
