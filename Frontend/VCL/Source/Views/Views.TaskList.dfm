object TaskListView: TTaskListView
  Left = 0
  Top = 0
  Width = 1366
  Height = 712
  TabOrder = 0
  inline Toolbar: TTaskToolbarView
    Left = 83
    Top = 24
    Width = 1200
    Height = 120
    TabOrder = 0
  end
  object TableHeader: TPanel
    Left = 83
    Top = 160
    Width = 1200
    Height = 44
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    Visible = False
    object DescriptionHeader: TLabel
      Left = 16
      Top = 12
      Width = 464
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object PriorityHeader: TLabel
      Left = 492
      Top = 12
      Width = 112
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object StatusHeader: TLabel
      Left = 616
      Top = 12
      Width = 112
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object CreatedHeader: TLabel
      Left = 740
      Top = 12
      Width = 104
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object FinishedHeader: TLabel
      Left = 856
      Top = 12
      Width = 104
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object ActionsHeader: TLabel
      Left = 972
      Top = 12
      Width = 200
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
  end
  object Scroll: TScrollBox
    Left = 83
    Top = 204
    Width = 1217
    Height = 484
    HorzScrollBar.Visible = False
    VertScrollBar.Tracking = True
    BorderStyle = bsNone
    ParentColor = False
    TabOrder = 2
    UseWheelForScrolling = True
    object Content: TPanel
      Left = 0
      Top = 0
      Width = 1200
      Height = 240
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      inline StateBlock: TUIStateBlock
        Left = 0
        Top = 0
        Width = 1200
        Height = 180
        TabOrder = 0
        Visible = False
      end
      object Paging: TPanel
        Left = 0
        Top = 196
        Width = 1200
        Height = 44
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 1
        Visible = False
        object PreviousButton: TButton
          Left = 406
          Top = 0
          Width = 112
          Height = 44
          Caption = 'Previous'
          TabOrder = 0
          OnClick = PreviousClick
        end
        object PageText: TLabel
          Left = 530
          Top = 12
          Width = 140
          Height = 20
          Alignment = taCenter
          AutoSize = False
          ShowAccelChar = False
          Transparent = True
        end
        object NextButton: TButton
          Left = 682
          Top = 0
          Width = 112
          Height = 44
          Caption = 'Next'
          TabOrder = 1
          OnClick = NextClick
        end
      end
    end
  end
end
