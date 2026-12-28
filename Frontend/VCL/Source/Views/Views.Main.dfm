object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'TaskManager'
  ClientHeight = 768
  ClientWidth = 1366
  Color = clBtnFace
  DoubleBuffered = True
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  OnClose = FormClose
  OnKeyDown = FormKeyDown
  OnKeyPress = FormKeyPress
  OnKeyUp = FormKeyUp
  OnShow = FormShow
  PixelsPerInch = 96
  TextHeight = 15
  inline HomeView: THomeView
    Left = 0
    Top = 0
    Width = 1366
    Height = 768
    Align = alClient
    TabOrder = 0
    Visible = False
  end
  inline LoginView: TLoginView
    Left = 0
    Top = 0
    Width = 1366
    Height = 768
    Align = alClient
    TabOrder = 1
  end
  object ApplicationEvents: TApplicationEvents
    OnDeactivate = ApplicationDeactivate
    OnShowHint = ApplicationShowHint
  end
end
