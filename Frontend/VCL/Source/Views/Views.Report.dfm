object ReportView: TReportView
  Left = 0
  Top = 0
  Width = 1366
  Height = 768
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object AppBar: TPanel
    Left = 0
    Top = 0
    Width = 1366
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object BackButton: TButton
      Left = 8
      Top = 6
      Width = 44
      Height = 44
      Caption = 'Back'
      TabOrder = 0
      OnClick = BackClick
    end
    object TitleText: TLabel
      Left = 60
      Top = 14
      Width = 120
      Height = 28
      AutoSize = False
      Caption = 'Task report'
      ShowAccelChar = False
      Transparent = True
    end
  end
  object Scroll: TScrollBox
    Left = 0
    Top = 56
    Width = 1366
    Height = 712
    VertScrollBar.Tracking = True
    Align = alClient
    BorderStyle = bsNone
    ParentColor = True
    TabOrder = 1
    UseWheelForScrolling = True
    object Card: TPanel
      Left = 443
      Top = 24
      Width = 480
      Height = 560
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object HintText: TLabel
        Left = 24
        Top = 24
        Width = 432
        Height = 20
        AutoSize = False
        Caption = 'One PDF with every task that matches, up to 1000.'
        ShowAccelChar = False
        Transparent = True
        WordWrap = True
      end
      inline SearchInput: TUIInput
        Left = 24
        Top = 60
        Width = 432
        Height = 68
        TabOrder = 0
        inherited CaptionText: TStaticText
          Caption = 'Search'
        end
      end
      inline StatusSelect: TUISelect
        Left = 24
        Top = 144
        Width = 208
        Height = 68
        TabOrder = 1
      end
      inline PrioritySelect: TUISelect
        Left = 248
        Top = 144
        Width = 208
        Height = 68
        TabOrder = 2
        inherited CaptionText: TStaticText
          Caption = 'Priority'
        end
      end
      inline SortSelect: TUISelect
        Left = 24
        Top = 228
        Width = 432
        Height = 68
        TabOrder = 3
        inherited CaptionText: TStaticText
          Caption = 'Sort by'
        end
      end
      inline PeriodFields: TUIPeriodFields
        Left = 24
        Top = 312
        Width = 432
        Height = 152
        TabOrder = 4
      end
      inline ZoneSelect: TUISelect
        Left = 24
        Top = 480
        Width = 432
        Height = 68
        TabOrder = 5
        inherited CaptionText: TStaticText
          Caption = 'Time zone'
        end
      end
      object ZoneNoteText: TLabel
        Left = 24
        Top = 384
        Width = 432
        Height = 16
        AutoSize = False
        ShowAccelChar = False
        Transparent = True
        Visible = False
        WordWrap = True
      end
      inline Banner: TUIBanner
        Left = 24
        Top = 416
        Width = 432
        Height = 44
        TabOrder = 6
        Visible = False
      end
      object Spinner: TActivityIndicator
        Left = 108
        Top = 488
        IndicatorSize = aisCustom
      end
      object CancelButton: TButton
        Left = 184
        Top = 476
        Width = 100
        Height = 44
        Caption = 'Cancel'
        TabOrder = 7
        Visible = False
        OnClick = CancelClick
      end
      object GenerateButton: TButton
        Left = 296
        Top = 476
        Width = 160
        Height = 44
        Caption = 'Generate PDF'
        TabOrder = 8
      end
    end
  end
end
