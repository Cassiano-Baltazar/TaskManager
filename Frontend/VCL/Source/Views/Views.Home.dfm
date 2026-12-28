object HomeView: THomeView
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
    OnResize = AppBarResize
    object TitleText: TLabel
      Left = 16
      Top = 14
      Width = 123
      Height = 28
      Caption = 'TaskManager'
      ShowAccelChar = False
      Transparent = True
    end
    object ListSegment: TButton
      Left = 147
      Top = 6
      Width = 64
      Height = 44
      Caption = 'List'
      TabOrder = 0
      OnClick = SegmentClick
    end
    object BoardSegment: TButton
      Left = 211
      Top = 6
      Width = 64
      Height = 44
      Caption = 'Board'
      TabOrder = 1
      OnClick = SegmentClick
    end
    object UserNameText: TLabel
      Left = 998
      Top = 18
      Width = 240
      Height = 20
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'user'
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
      Transparent = True
    end
    object SignOutButton: TButton
      Left = 1254
      Top = 6
      Width = 96
      Height = 44
      Caption = 'Sign out'
      TabOrder = 2
      OnClick = SignOutClick
    end
  end
  inline TaskList: TTaskListView
    Left = 0
    Top = 56
    Width = 1366
    Height = 712
    Align = alClient
    TabOrder = 1
  end
  inline Board: TTaskBoardView
    Left = 0
    Top = 56
    Width = 1366
    Height = 712
    Align = alClient
    TabOrder = 2
    Visible = False
  end
  object Scrim: TPanel
    Left = 0
    Top = 0
    Width = 1366
    Height = 768
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 4
    Visible = False
  end
  inline Editor: TTaskEditorView
    Left = 443
    Top = 148
    Width = 480
    Height = 472
    TabOrder = 5
    Visible = False
  end
  inline DeleteDialog: TUIDeleteDialog
    Left = 443
    Top = 292
    Width = 480
    Height = 184
    TabOrder = 6
    Visible = False
  end
  inline ReportScreen: TReportView
    Left = 0
    Top = 0
    Width = 1366
    Height = 768
    TabOrder = 7
    Visible = False
  end
  inline Toast: TUIToast
    Left = 443
    Top = 708
    Width = 480
    Height = 44
    TabOrder = 3
    Visible = False
  end
end
