object TaskBoardView: TTaskBoardView
  Left = 0
  Top = 0
  Width = 1366
  Height = 712
  TabOrder = 0
  object Scroll: TScrollBox
    Left = 0
    Top = 0
    Width = 1366
    Height = 712
    HorzScrollBar.Visible = False
    VertScrollBar.Tracking = True
    BorderStyle = bsNone
    ParentColor = False
    TabOrder = 0
    UseWheelForScrolling = True
    object Page: TPanel
      Left = 0
      Top = 0
      Width = 1366
      Height = 712
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      inline Toolbar: TTaskToolbarView
        Left = 83
        Top = 24
        Width = 1200
        Height = 120
        TabOrder = 0
      end
      inline TodoColumn: TBoardColumnView
        Left = 83
        Top = 160
        Width = 389
        Height = 528
        TabOrder = 1
      end
      inline DoingColumn: TBoardColumnView
        Left = 488
        Top = 160
        Width = 389
        Height = 528
        TabOrder = 2
      end
      inline DoneColumn: TBoardColumnView
        Left = 893
        Top = 160
        Width = 389
        Height = 528
        TabOrder = 3
      end
    end
  end
end
