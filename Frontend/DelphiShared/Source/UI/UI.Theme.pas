/// <summary> The tokens of the design system, section 2. </summary>
unit UI.Theme;

interface

uses
  System.UITypes;

const
  ColorPrimary = TAlphaColor($FF1D4ED8);
  ColorPrimaryHover = TAlphaColor($FF1E40AF);
  ColorPrimarySubtle = TAlphaColor($FFEFF6FF);
  ColorOnPrimary = TAlphaColor($FFFFFFFF);
  ColorBackground = TAlphaColor($FFF3F4F6);
  ColorSurface = TAlphaColor($FFFFFFFF);
  ColorText = TAlphaColor($FF111827);
  ColorTextMuted = TAlphaColor($FF4B5563);
  ColorBorder = TAlphaColor($FFD1D5DB);
  ColorBorderStrong = TAlphaColor($FF6B7280);
  ColorSuccess = TAlphaColor($FF166534);
  ColorWarning = TAlphaColor($FF92400E);
  ColorWarningSubtle = TAlphaColor($FFFEF3C7);
  ColorDanger = TAlphaColor($FFB91C1C);
  ColorDangerHover = TAlphaColor($FF991B1B);
  ColorDangerSubtle = TAlphaColor($FFFEE2E2);
  ColorStatusTodo = TAlphaColor($FF374151);
  ColorStatusTodoBg = TAlphaColor($FFE5E7EB);
  ColorStatusDoing = TAlphaColor($FF1E40AF);
  ColorStatusDoingBg = TAlphaColor($FFDBEAFE);
  ColorStatusDone = TAlphaColor($FF166534);
  ColorStatusDoneBg = TAlphaColor($FFDCFCE7);
  ColorPriorityLow = TAlphaColor($FF475569);
  ColorPriorityMedium = TAlphaColor($FF92400E);
  ColorPriorityHigh = TAlphaColor($FF991B1B);
  ColorScrim = TAlphaColor($80111827);
  ColorSelection = TAlphaColor($FFDBEAFE);

  FontSizeDisplay = 24;
  FontSizeTitle = 20;
  FontSizeBody = 16;
  FontSizeLabel = 14;
  FontSizeCaption = 12;

  // Heights of one-line text boxes, so that rows align on both platforms.
  LineHeightDisplay = 32;
  LineHeightBody = 24;
  LineHeightLabel = 20;
  LineHeightCaption = 16;

  Space1 = 4;
  Space2 = 8;
  Space3 = 12;
  Space4 = 16;
  Space5 = 24;
  Space6 = 32;

  RadiusSm = 4;
  RadiusMd = 8;
  RadiusLg = 12;

  ElevationFlatBorder = 1;
  ElevationOverlayScrim = ColorScrim;

  BorderWidth = 1;
  FocusWidth = 2;
  // How far a focus ring stands out of its control.
  FocusRingRoom = Space1;
  DisabledOpacity = 0.5;

  HeightControl = 44;
  TouchTargetMin = 44;
  HeightChip = 24;
  WidthChip = 96;
  RadiusPill = HeightChip / 2;
  HeightAppBar = 56;
  /// <summary> Room the vertical scroll bar of a list takes. </summary>
  WidthScrollBar = 16;
  HeightBottomBar = 68;
  WidthMoveBack = 128;
  HeightRow = 56;
  HeightCard = 180;
  /// <summary> Each half of the view switch. </summary>
  WidthSegment = 64;
  HeightColumnHeader = HeightControl;
  /// <summary> How far the pointer goes with a card pressed before it is a drag. </summary>
  DragThreshold = 5;
  WidthDialog = 480;
  WidthLogin = 360;
  SizeIcon = 20;
  SizeIconChip = 14;
  /// <summary> The Date select of the period and its From and To, on the desktop. </summary>
  WidthDateKind = 128;
  WidthDate = 152;
  /// <summary> The clear button of a date field on the desktop, and its icon. </summary>
  WidthDateClear = 24;
  SizeIconDateClear = 16;
  WidthContent = 1200;
  BreakpointDesktop = 1024;

  // Size of the window when the app opens on Windows.
  WidthWindow = 1366;
  HeightWindow = 768;

implementation

end.
