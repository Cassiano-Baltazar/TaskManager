/// <summary> The reports on the device: saved in a temporary folder of the app, opened in the
/// PDF viewer of the system and deleted after a day (decision 0012). </summary>
unit Services.PdfFile;

interface

uses
  System.SysUtils;

type
  /// <summary> A report that could not be handed to a viewer, though there may be one. </summary>
  EReportNotOpened = class(Exception);

  IReportFiles = interface
    ['{6B1E9C53-04D7-4A2F-9E68-C3A75F12D8B4}']
    /// <summary> Writes a new file and deletes the old ones; answers its full path. </summary>
    function Save(const Content: TBytes): string;
    /// <summary> Hands the file to the viewer; false when no app opens a PDF, and
    /// EReportNotOpened for any other failure. On the UI thread. </summary>
    function Open(const FileName: string): Boolean;
    /// <summary> Of a report nobody will see; a file in use stays. </summary>
    procedure Delete(const FileName: string);
    /// <summary> Deletes the reports older than a day, those in use aside. </summary>
    procedure DeleteOld;
  end;

  TReportFiles = class(TInterfacedObject, IReportFiles)
  private
    FFolder: string;
    procedure DeleteIfOlder(const FileName: string; Limit: TDateTime);
  public
    constructor Create(const Folder: string);
    /// <summary> %TEMP%\TaskManager on Windows; on Android, a folder in the private cache of the
    /// app, which the FileProvider shares one file at a time. </summary>
    class function DefaultFolder: string; static;
    /// <summary> Reads the answer of ShellExecute: false when no app opens a PDF, and
    /// EReportNotOpened for any other failure. </summary>
    class function ShellOpened(Code: NativeUInt): Boolean; static;
    function Save(const Content: TBytes): string;
    function Open(const FileName: string): Boolean;
    procedure Delete(const FileName: string);
    procedure DeleteOld;
  end;

implementation

uses
  System.IOUtils, System.DateUtils,
{$IFDEF MSWINDOWS}
  Winapi.Windows, Winapi.ShellAPI,
{$ENDIF}
{$IFDEF ANDROID}
  Androidapi.Helpers, Androidapi.JNIBridge, Androidapi.JNI.GraphicsContentViewText,
  Androidapi.JNI.JavaTypes, Androidapi.JNI.Net, Androidapi.JNI.App, Androidapi.JNI.Support,
  Posix.Unistd,
{$ENDIF}
  Services.DebugLog;

const
  AppFolder = 'TaskManager';
  NamePrefix = 'tasks-';
  NameExtension = '.pdf';
  HoursKept = 24;

constructor TReportFiles.Create(const Folder: string);
begin
  inherited Create;
  FFolder := Folder;
end;

class function TReportFiles.DefaultFolder: string;
begin
{$IFDEF ANDROID}
  Result := TPath.Combine(TPath.GetCachePath, AppFolder);
{$ELSE}
  Result := TPath.Combine(TPath.GetTempPath, AppFolder);
{$ENDIF}
end;

// The name is the client's own, never one a server sent. A new one each time: a viewer may
// still hold the last.
function TReportFiles.Save(const Content: TBytes): string;
var
  Unique: string;
begin
  DeleteOld;
  TDirectory.CreateDirectory(FFolder);
  Unique := TGUID.NewGuid.ToString.Substring(1, 8);
  Result := TPath.Combine(FFolder,
    NamePrefix + FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + Unique + NameExtension);
  TFile.WriteAllBytes(Result, Content);
end;

class function TReportFiles.ShellOpened(Code: NativeUInt): Boolean;
const
  LowestSuccess = 33;
  IncompleteAssociation = 27;
  NoAssociation = 31;
begin
  if Code >= LowestSuccess then
    Exit(True);
  if (Code <> NoAssociation) and (Code <> IncompleteAssociation) then
    raise EReportNotOpened.CreateFmt('ShellExecute answered %u', [Code]);
  Result := False;
end;

procedure TReportFiles.Delete(const FileName: string);
begin
  // False for a file in use, which the next cleaning finds again.
  System.SysUtils.DeleteFile(FileName);
end;

// A cleaning that fails never stops a report, and one file never keeps the rest.
procedure TReportFiles.DeleteOld;
var
  FileName: string;
  Limit: TDateTime;
begin
  if not TDirectory.Exists(FFolder) then
    Exit;
  Limit := IncHour(Now, -HoursKept);
  try
    for FileName in TDirectory.GetFiles(FFolder, NamePrefix + '*' + NameExtension) do
      DeleteIfOlder(FileName, Limit);
  except
    on E: EInOutError do
      LogDiagnostic(E.ClassName + ': ' + E.Message);
  end;
end;

procedure TReportFiles.DeleteIfOlder(const FileName: string; Limit: TDateTime);
begin
  try
    if TFile.GetLastWriteTime(FileName) < Limit then
      Delete(FileName);
  except
    on E: EInOutError do
      LogDiagnostic(E.ClassName + ': ' + E.Message);
  end;
end;

{$IF Defined(MSWINDOWS)}
// The whole path as the file, never as part of a command line.
function TReportFiles.Open(const FileName: string): Boolean;
begin
  Result := ShellOpened(ShellExecute(0, 'open', PChar(FileName), nil, nil, SW_SHOWNORMAL));
end;
{$ELSEIF Defined(ANDROID)}
// The content URI of the FileProvider of the app, on every version: below Android 7,
// TAndroidHelper.JFileToJURI gives a file URI, which the viewer may not read.
function SharedUri(const FileName: string): Jnet_Uri;
var
  Authority: JString;
begin
  Authority := TAndroidHelper.Context.getPackageName.concat(StringToJString('.fileprovider'));
  Result := TJcontent_FileProvider.JavaClass.getUriForFile(TAndroidHelper.Context, Authority,
    TJFile.JavaClass.init(StringToJString(FileName)));
end;

// The viewer may read this one file, and only that.
function TReportFiles.Open(const FileName: string): Boolean;
var
  Intent: JIntent;
  Target: Jnet_Uri;
begin
  try
    Target := SharedUri(FileName);
    Intent := TJIntent.JavaClass.init(TJIntent.JavaClass.ACTION_VIEW);
    Intent.setDataAndType(Target, StringToJString('application/pdf'));
    Intent.setFlags(TJIntent.JavaClass.FLAG_GRANT_READ_URI_PERMISSION);
    TAndroidHelper.Activity.startActivity(Intent);
    Result := True;
  except
    on E: EJNIException do
    begin
      // Only this one says that no app views a PDF.
      if not E.ExceptionClassName.EndsWith('ActivityNotFoundException') then
        raise EReportNotOpened.Create(E.ExceptionClassName + ': ' + E.Message);
      LogDiagnostic(E.ExceptionClassName + ': ' + E.Message);
      Result := False;
    end;
  end;
end;
{$ELSE}
function TReportFiles.Open(const FileName: string): Boolean;
begin
  Result := False;
end;
{$ENDIF}

end.
