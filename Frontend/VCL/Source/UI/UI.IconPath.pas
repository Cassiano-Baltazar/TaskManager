/// <summary> Turns the path data of UI.Icons into a GDI+ path on the same 24 x 24 grid. </summary>
unit UI.IconPath;

interface

uses
  System.SysUtils, Winapi.Windows, Winapi.GDIPOBJ;

type
  EIconPathError = class(Exception);

/// <summary> Understands M L H V C S Z, absolute and relative. The caller frees the path.
/// </summary>
function CreateIconPath(const PathData: string): TGPGraphicsPath;

implementation

uses
  System.Types, System.Character, Winapi.GDIPAPI;

type
  TIconPathReader = record
  private
    FData: string;
    FNext: Integer;
    FPath: TGPGraphicsPath;
    FCurrent: TPointF;
    FFigureStart: TPointF;
    FLastControl: TPointF;
    FAfterCurve: Boolean;
    function HasNumber: Boolean;
    function ReadNumber: Single;
    function ReadPoint(Relative: Boolean): TPointF;
    procedure SkipSeparators;
    procedure MoveTo(const Target: TPointF);
    procedure LineTo(const Target: TPointF);
    procedure CurveTo(const First, Second, Target: TPointF);
    function SmoothControl: TPointF;
    procedure CloseFigure;
    procedure ApplyValues(var Command: Char);
  public
    procedure Read(const PathData: string; Path: TGPGraphicsPath);
  end;

procedure TIconPathReader.SkipSeparators;
begin
  while (FNext <= Length(FData)) and CharInSet(FData[FNext], [' ', ',']) do
    Inc(FNext);
end;

function TIconPathReader.HasNumber: Boolean;
begin
  SkipSeparators;
  Result := (FNext <= Length(FData)) and CharInSet(FData[FNext], ['0'..'9', '-', '.']);
end;

// Numbers may be joined: a second dot or a minus starts the next one.
function TIconPathReader.ReadNumber: Single;
var
  Start: Integer;
  HasDot: Boolean;
begin
  if not HasNumber then
    raise EIconPathError.CreateFmt('Number expected at %d in "%s"', [FNext, FData]);
  Start := FNext;
  HasDot := False;
  if FData[FNext] = '-' then
    Inc(FNext);
  while (FNext <= Length(FData)) and (FData[FNext].IsDigit or
    ((FData[FNext] = '.') and not HasDot)) do
  begin
    HasDot := HasDot or (FData[FNext] = '.');
    Inc(FNext);
  end;
  Result := StrToFloat(Copy(FData, Start, FNext - Start), TFormatSettings.Invariant);
end;

function TIconPathReader.ReadPoint(Relative: Boolean): TPointF;
begin
  Result.X := ReadNumber;
  Result.Y := ReadNumber;
  if Relative then
    Result := Result + FCurrent;
end;

procedure TIconPathReader.MoveTo(const Target: TPointF);
begin
  FPath.StartFigure;
  FCurrent := Target;
  FFigureStart := Target;
end;

procedure TIconPathReader.LineTo(const Target: TPointF);
begin
  FPath.AddLine(FCurrent.X, FCurrent.Y, Target.X, Target.Y);
  FCurrent := Target;
end;

procedure TIconPathReader.CurveTo(const First, Second, Target: TPointF);
begin
  FPath.AddBezier(FCurrent.X, FCurrent.Y, First.X, First.Y, Second.X, Second.Y, Target.X,
    Target.Y);
  FLastControl := Second;
  FCurrent := Target;
end;

// The first control point of S mirrors the last one, but only after a curve.
function TIconPathReader.SmoothControl: TPointF;
begin
  Result := FCurrent;
  if FAfterCurve then
    Result := FCurrent + (FCurrent - FLastControl);
end;

procedure TIconPathReader.CloseFigure;
begin
  FPath.CloseFigure;
  FCurrent := FFigureStart;
  FAfterCurve := False;
end;

procedure TIconPathReader.ApplyValues(var Command: Char);
var
  Relative, IsCurve: Boolean;
  First, Second: TPointF;
begin
  Relative := Command.IsLower;
  IsCurve := False;
  case Command.ToUpper of
    'M':
      begin
        MoveTo(ReadPoint(Relative));
        // The values that follow are lines.
        if Relative then
          Command := 'l'
        else
          Command := 'L';
      end;
    'L':
      LineTo(ReadPoint(Relative));
    'H':
      if Relative then
        LineTo(PointF(FCurrent.X + ReadNumber, FCurrent.Y))
      else
        LineTo(PointF(ReadNumber, FCurrent.Y));
    'V':
      if Relative then
        LineTo(PointF(FCurrent.X, FCurrent.Y + ReadNumber))
      else
        LineTo(PointF(FCurrent.X, ReadNumber));
    'C', 'S':
      begin
        if Command.ToUpper = 'C' then
          First := ReadPoint(Relative)
        else
          First := SmoothControl;
        Second := ReadPoint(Relative);
        CurveTo(First, Second, ReadPoint(Relative));
        IsCurve := True;
      end;
  else
    raise EIconPathError.CreateFmt('Unknown path command "%s" in "%s"', [Command, FData]);
  end;
  FAfterCurve := IsCurve;
end;

procedure TIconPathReader.Read(const PathData: string; Path: TGPGraphicsPath);
var
  Command: Char;
begin
  FData := PathData;
  FNext := 1;
  FPath := Path;
  SkipSeparators;
  while FNext <= Length(FData) do
  begin
    Command := FData[FNext];
    Inc(FNext);
    if Command.ToUpper = 'Z' then
      CloseFigure
    else
      repeat
        ApplyValues(Command);
      until not HasNumber;
    SkipSeparators;
  end;
end;

function CreateIconPath(const PathData: string): TGPGraphicsPath;
var
  Reader: TIconPathReader;
begin
  Reader := Default(TIconPathReader);
  Result := TGPGraphicsPath.Create(FillModeWinding);
  try
    Reader.Read(PathData, Result);
  except
    Result.Free;
    raise;
  end;
end;

end.
