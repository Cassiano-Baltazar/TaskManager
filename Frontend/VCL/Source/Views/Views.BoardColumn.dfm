object BoardColumnView: TBoardColumnView
  Left = 0
  Top = 0
  Width = 389
  Height = 520
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object Surface: TPanel
    Left = 0
    Top = 0
    Width = 389
    Height = 520
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object StatusChip: TPaintBox
      Left = 8
      Top = 18
      Width = 96
      Height = 24
      OnPaint = StatusChipPaint
    end
    object TotalText: TLabel
      Left = 112
      Top = 20
      Width = 269
      Height = 20
      AutoSize = False
      ShowAccelChar = False
      Transparent = True
    end
    object Body: TScrollBox
      Left = 8
      Top = 60
      Width = 380
      Height = 452
      HorzScrollBar.Visible = False
      VertScrollBar.Tracking = True
      BorderStyle = bsNone
      ParentColor = False
      TabOrder = 0
      UseWheelForScrolling = True
      OnMouseWheel = BodyMouseWheel
      object Content: TPanel
        Left = 0
        Top = 0
        Width = 363
        Height = 244
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        inline StateBlock: TUIStateBlock
          Left = 0
          Top = 0
          Width = 363
          Height = 180
          ParentBackground = False
          ParentColor = False
          TabOrder = 0
          Visible = False
        end
        object EmptyText: TLabel
          Left = 0
          Top = 0
          Width = 363
          Height = 68
          Alignment = taCenter
          AutoSize = False
          ShowAccelChar = False
          Transparent = True
          Layout = tlCenter
          Visible = False
          WordWrap = True
        end
        object MoreButton: TButton
          Left = 0
          Top = 196
          Width = 363
          Height = 44
          Caption = 'Load more'
          TabOrder = 1
          Visible = False
          OnClick = MoreClick
        end
      end
    end
  end
end
