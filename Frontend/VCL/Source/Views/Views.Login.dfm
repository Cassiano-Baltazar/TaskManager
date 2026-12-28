object LoginView: TLoginView
  Left = 0
  Top = 0
  Width = 1366
  Height = 768
  ParentBackground = False
  ParentColor = False
  TabOrder = 0
  object Scroll: TScrollBox
    Left = 0
    Top = 0
    Width = 1366
    Height = 768
    Align = alClient
    BorderStyle = bsNone
    ParentColor = True
    TabOrder = 0
    UseWheelForScrolling = True
    object Card: TPanel
      Left = 503
      Top = 182
      Width = 360
      Height = 404
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object TitleText: TLabel
        Left = 32
        Top = 32
        Width = 296
        Height = 32
        AutoSize = False
        Caption = 'TaskManager'
        ShowAccelChar = False
        Transparent = True
      end
      object SubtitleText: TLabel
        Left = 32
        Top = 68
        Width = 296
        Height = 24
        AutoSize = False
        Caption = 'Sign in to manage your tasks'
        ShowAccelChar = False
        Transparent = True
      end
      inline Banner: TUIBanner
        Left = 32
        Top = 108
        Width = 296
        Height = 44
        TabOrder = 0
        Visible = False
      end
      inline UserNameInput: TUIInput
        Left = 32
        Top = 108
        Width = 296
        Height = 68
        TabOrder = 1
      end
      inline PasswordInput: TUIInput
        Left = 32
        Top = 192
        Width = 296
        Height = 68
        TabOrder = 2
        inherited Edit: TEdit
          PasswordChar = #9679
        end
        inherited CaptionText: TStaticText
          Caption = 'Password'
        end
      end
      object SignInButton: TButton
        Left = 32
        Top = 276
        Width = 296
        Height = 44
        Caption = 'Sign in'
        TabOrder = 3
        OnClick = SignInClick
      end
      object SettingsLink: TButton
        Left = 32
        Top = 328
        Width = 296
        Height = 44
        Caption = 'Server settings'
        TabOrder = 4
        OnClick = SettingsClick
      end
      inline AddressInput: TUIInput
        Left = 32
        Top = 380
        Width = 296
        Height = 68
        TabOrder = 5
        Visible = False
        inherited CaptionText: TStaticText
          Caption = 'Server address'
        end
      end
    end
  end
end
