/// <summary> Status or priority chip, design system section 3.4. The colours and text seen in the
/// designer are samples: ShowStatus and ShowPriority give the real ones. </summary>
unit UI.Chip;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Objects, Models.Task, UI.TaskLooks;

type
  TUIChip = class(TFrame)
    Surface: TRectangle;
    IconPath: TPath;
    CaptionText: TText;
  private
    procedure ShowLook(const Look: TTaskLook);
  public
    procedure ShowStatus(Status: TTaskStatus);
    procedure ShowPriority(Priority: TTaskPriority);
  end;

implementation

{$R *.fmx}

uses
  System.UITypes, FMX.Graphics, UI.Theme, UI.Controls;

procedure TUIChip.ShowLook(const Look: TTaskLook);
begin
  Surface.Fill.Color := Look.Fill;
  if Look.Border = TAlphaColors.Null then
    Surface.Stroke.Kind := TBrushKind.None
  else
  begin
    Surface.Stroke.Kind := TBrushKind.Solid;
    Surface.Stroke.Color := Look.Border;
  end;
  SetIcon(IconPath, Look.Icon, Look.Color);
  CaptionText.Text := Look.Caption;
  CaptionText.TextSettings.Font.Size := FontSizeCaption;
  CaptionText.TextSettings.FontColor := Look.Color;
  SetBold(CaptionText);
end;

procedure TUIChip.ShowStatus(Status: TTaskStatus);
begin
  ShowLook(StatusLook(Status));
end;

procedure TUIChip.ShowPriority(Priority: TTaskPriority);
begin
  ShowLook(PriorityLook(Priority));
end;

end.
