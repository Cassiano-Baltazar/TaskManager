object frmDebug: TfrmDebug
  Left = 0
  Top = 0
  Caption = 'Task Manager API - Debug'
  ClientHeight = 604
  ClientWidth = 840
  Color = clBtnFace
  Constraints.MinHeight = 643
  Constraints.MinWidth = 700
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnClose = FormClose
  OnCreate = FormCreate
  TextHeight = 15
  object pnlSettings: TPanel
    Left = 0
    Top = 44
    Width = 260
    Height = 560
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 0
    object grpDatabase: TGroupBox
      Left = 8
      Top = 8
      Width = 244
      Height = 356
      Caption = 'Database connection'
      TabOrder = 0
      object lblServer: TLabel
        Left = 12
        Top = 24
        Width = 32
        Height = 15
        Caption = 'Server'
        FocusControl = edtServer
      end
      object lblServerPort: TLabel
        Left = 12
        Top = 72
        Width = 95
        Height = 15
        Caption = 'Port (0 = not set)'
        FocusControl = edtServerPort
      end
      object lblDatabase: TLabel
        Left = 12
        Top = 120
        Width = 48
        Height = 15
        Caption = 'Database'
        FocusControl = edtDatabase
      end
      object lblUser: TLabel
        Left = 12
        Top = 168
        Width = 196
        Height = 15
        Caption = 'User (empty = Windows authentication)'
        FocusControl = edtUser
      end
      object lblPassword: TLabel
        Left = 12
        Top = 216
        Width = 50
        Height = 15
        Caption = 'Password'
        FocusControl = edtPassword
      end
      object lblApiPort: TLabel
        Left = 12
        Top = 264
        Width = 43
        Height = 15
        Caption = 'API port'
        FocusControl = edtApiPort
      end
      object edtServer: TEdit
        Left = 12
        Top = 42
        Width = 220
        Height = 23
        TabOrder = 0
      end
      object edtServerPort: TEdit
        Left = 12
        Top = 90
        Width = 220
        Height = 23
        NumbersOnly = True
        TabOrder = 1
      end
      object edtDatabase: TEdit
        Left = 12
        Top = 138
        Width = 220
        Height = 23
        TabOrder = 2
      end
      object edtUser: TEdit
        Left = 12
        Top = 186
        Width = 220
        Height = 23
        TabOrder = 3
      end
      object edtPassword: TEdit
        Left = 12
        Top = 234
        Width = 220
        Height = 23
        PasswordChar = '*'
        TabOrder = 4
      end
      object edtApiPort: TEdit
        Left = 12
        Top = 282
        Width = 220
        Height = 23
        NumbersOnly = True
        TabOrder = 5
      end
      object btnSaveIni: TButton
        Left = 12
        Top = 316
        Width = 220
        Height = 28
        Caption = 'Save ini'
        TabOrder = 6
        OnClick = btnSaveIniClick
      end
    end
    object grpService: TGroupBox
      Left = 8
      Top = 372
      Width = 244
      Height = 178
      Caption = 'Windows service'
      TabOrder = 1
      object btnServiceInstall: TButton
        Left = 12
        Top = 24
        Width = 220
        Height = 28
        Caption = 'Install service'
        TabOrder = 0
        OnClick = btnServiceInstallClick
      end
      object btnServiceUninstall: TButton
        Left = 12
        Top = 60
        Width = 220
        Height = 28
        Caption = 'Uninstall service'
        TabOrder = 1
        OnClick = btnServiceUninstallClick
      end
      object btnServiceStart: TButton
        Left = 12
        Top = 96
        Width = 220
        Height = 28
        Caption = 'Start service'
        TabOrder = 2
        OnClick = btnServiceStartClick
      end
      object btnServiceStop: TButton
        Left = 12
        Top = 132
        Width = 220
        Height = 28
        Caption = 'Stop service'
        TabOrder = 3
        OnClick = btnServiceStopClick
      end
    end
  end
  object pnlApi: TPanel
    Left = 0
    Top = 0
    Width = 840
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object btnApiStart: TButton
      Left = 4
      Top = 8
      Width = 90
      Height = 28
      Caption = 'Start API'
      TabOrder = 0
      OnClick = btnApiStartClick
    end
    object btnApiStop: TButton
      Left = 100
      Top = 8
      Width = 90
      Height = 28
      Caption = 'Stop API'
      TabOrder = 1
      OnClick = btnApiStopClick
    end
    object btnSwagger: TButton
      Left = 196
      Top = 8
      Width = 90
      Height = 28
      Caption = 'Swagger'
      TabOrder = 2
      OnClick = btnSwaggerClick
    end
    object btnClearLog: TButton
      Left = 292
      Top = 8
      Width = 90
      Height = 28
      Caption = 'Clear log'
      TabOrder = 3
      OnClick = btnClearLogClick
    end
  end
  object memLog: TMemo
    AlignWithMargins = True
    Left = 264
    Top = 47
    Width = 568
    Height = 549
    Margins.Left = 4
    Margins.Right = 8
    Margins.Bottom = 8
    Align = alClient
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 2
  end
end
