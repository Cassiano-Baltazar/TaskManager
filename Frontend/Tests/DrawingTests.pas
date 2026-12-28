unit DrawingTests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDrawingTests = class
  public
    [Test]
    procedure EveryIcon_ParsesInsideItsGrid;
    [Test]
    procedure RemoveIcon_KeepsItsPlaceOnTheGrid;
    [Test]
    procedure JoinedNumbers_AreReadApart;
    [Test]
    procedure UnknownCommand_Raises;
    [Test]
    procedure ToColor_SwapsRedAndBlue;
  end;

implementation

uses
  System.UITypes, Winapi.GDIPAPI, Winapi.GDIPOBJ, UI.IconPath, UI.Drawing, UI.Icons, UI.Select;

const
  AllIcons: array[0..18] of string = (IconAdd, IconEdit, IconDelete, IconClose, IconFilterList,
    IconArrowBack, IconLogout, IconChevronLeft, IconChevronRight, IconRadioUnchecked,
    IconRadioChecked, IconCheckCircle, IconArrowDown, IconRemove, IconArrowUp, IconError,
    IconWarning, IconCheck, IconChevronDown);

function BoundsOf(const PathData: string): TGPRectF;
var
  Path: TGPGraphicsPath;
begin
  Path := CreateIconPath(PathData);
  try
    Path.GetBounds(Result);
  finally
    Path.Free;
  end;
end;

procedure TDrawingTests.EveryIcon_ParsesInsideItsGrid;
var
  Icon: string;
  Area: TGPRectF;
begin
  for Icon in AllIcons do
  begin
    Area := BoundsOf(Icon);
    Assert.IsTrue((Area.Width > 0) and (Area.Height > 0), 'empty: ' + Icon);
    Assert.IsTrue((Area.X >= 0) and (Area.Y >= 0) and (Area.X + Area.Width <= 24.01) and
      (Area.Y + Area.Height <= 24.01), 'outside the grid: ' + Icon);
  end;
end;

procedure TDrawingTests.RemoveIcon_KeepsItsPlaceOnTheGrid;
var
  Area: TGPRectF;
begin
  Area := BoundsOf(IconRemove);
  Assert.AreEqual(5, Area.X, 0.01);
  Assert.AreEqual(11, Area.Y, 0.01);
  Assert.AreEqual(14, Area.Width, 0.01);
  Assert.AreEqual(2, Area.Height, 0.01);
end;

procedure TDrawingTests.JoinedNumbers_AreReadApart;
var
  Area: TGPRectF;
begin
  Area := BoundsOf('M1.5.5L4-4');
  Assert.AreEqual(1.5, Area.X, 0.01);
  Assert.AreEqual(-4, Area.Y, 0.01);
  Assert.AreEqual(2.5, Area.Width, 0.01);
  Assert.AreEqual(4.5, Area.Height, 0.01);
end;

procedure TDrawingTests.UnknownCommand_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      BoundsOf('M0 0Q1 1 2 2');
    end, EIconPathError);
end;

procedure TDrawingTests.ToColor_SwapsRedAndBlue;
begin
  Assert.AreEqual(Integer($00D84E1D), Integer(ToColor(TAlphaColor($FF1D4ED8))));
end;

initialization
  TDUnitX.RegisterTestFixture(TDrawingTests);

end.
