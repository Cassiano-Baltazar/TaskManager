object TaskToolbarView: TTaskToolbarView
  Left = 0
  Top = 0
  Width = 1200
  Height = 120
  TabOrder = 0
  inline SearchInput: TUIInput
    Left = 0
    Top = 0
    Width = 460
    Height = 68
    TabOrder = 0
  end
  inline StatusSelect: TUISelect
    Left = 476
    Top = 0
    Width = 160
    Height = 68
    TabOrder = 1
  end
  inline PrioritySelect: TUISelect
    Left = 652
    Top = 0
    Width = 160
    Height = 68
    TabOrder = 2
  end
  inline SortSelect: TUISelect
    Left = 828
    Top = 0
    Width = 220
    Height = 68
    TabOrder = 3
  end
  inline PeriodFields: TUIPeriodFields
    Left = 0
    Top = 76
    Width = 464
    Height = 68
    TabOrder = 5
  end
  object NewButton: TButton
    Left = 1064
    Top = 24
    Width = 136
    Height = 44
    Caption = 'New task'
    TabOrder = 4
    OnClick = NewClick
  end
  object ReportButton: TButton
    Left = 1064
    Top = 76
    Width = 136
    Height = 44
    Caption = 'Report'
    TabOrder = 7
    OnClick = ReportClick
  end
  object ClearButton: TButton
    Left = 0
    Top = 76
    Width = 120
    Height = 44
    Caption = 'Clear filters'
    TabOrder = 6
    Visible = False
    OnClick = ClearClick
  end
  object CountText: TLabel
    Left = 908
    Top = 88
    Width = 140
    Height = 20
    Alignment = taRightJustify
    AutoSize = False
    ShowAccelChar = False
    Transparent = True
  end
  object ReloadIndicator: TActivityIndicator
    Left = 880
    Top = 88
    IndicatorSize = aisCustom
  end
  object SearchTimer: TTimer
    Enabled = False
    Interval = 400
    OnTimer = SearchTimerTimer
    Left = 8
    Top = 80
  end
end
