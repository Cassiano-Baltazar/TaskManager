/// <summary> The one place that knows the classes behind the interfaces. </summary>
unit App.Composition;

interface

uses
  Controllers.App, Controllers.Login, Controllers.TaskList, Controllers.TaskActions,
  Controllers.TaskEditor, Controllers.TaskBoard, Controllers.TaskScreen, Controllers.Messages,
  Services.Api, Services.Background, Services.Http, Services.Session, Services.Settings;

type
  /// <summary> The screens the controllers drive. </summary>
  TAppViews = record
    App: IAppView;
    Login: ILoginView;
    TaskList: ITaskListView;
    Board: ITaskBoardView;
    TaskScreen: ITaskScreenView;
    DeleteQuestion: IDeleteView;
    Editor: ITaskEditorView;
    Notifier: INotifier;
  end;

  /// <summary> What reaches outside the app, so that a test can stand in for it. </summary>
  TAppServices = record
    Transport: IHttpTransport;
    Settings: ISettings;
    Store: ISessionStore;
    Runner: IBackgroundRunner;
    class function ForTheDevice: TAppServices; static;
  end;

  TAppComposition = class
  private
    FRunner: IBackgroundRunner;
    FLogin: ILoginController;
    FApp: IAppController;
    FTransport: IHttpTransport;
    FStore: ISessionStore;
    FTaskList: ITaskListController;
    FBoard: ITaskBoardController;
    FTaskScreen: ITaskScreenController;
    FTaskActions: ITaskActionsController;
    FTaskEditor: ITaskEditorController;
    procedure ComposeTasks(const Api: IApiClient; const Views: TAppViews;
      const Settings: ISettings);
  public
    constructor Create(const Views: TAppViews; const Services: TAppServices);
    destructor Destroy; override;
    property Login: ILoginController read FLogin;
    property App: IAppController read FApp;
    property TaskList: ITaskListController read FTaskList;
    property Board: ITaskBoardController read FBoard;
    property TaskScreen: ITaskScreenController read FTaskScreen;
    property TaskActions: ITaskActionsController read FTaskActions;
    property TaskEditor: ITaskEditorController read FTaskEditor;
  end;

implementation

uses
  Services.Http.Net, Services.Auth, Services.Tasks, Controllers.Screens, Controllers.TaskChanges,
  Controllers.TaskFilters;

const
  // Android blocks plain HTTP in a Release build (contract 2.8).
  RequireHttps = {$IF Defined(ANDROID) and not Defined(DEBUG)}True{$ELSE}False{$ENDIF};

class function TAppServices.ForTheDevice: TAppServices;
begin
  Result.Transport := TNetHttpTransport.Create;
  Result.Settings := TIniSettings.Create(TIniSettings.DefaultFileName);
  Result.Store := TSessionStore.Create;
  Result.Runner := TBackgroundRunner.Create;
end;

constructor TAppComposition.Create(const Views: TAppViews; const Services: TAppServices);
var
  Api: IApiClient;
  Auth: IAuthService;
begin
  inherited Create;
  FTransport := Services.Transport;
  FStore := Services.Store;
  FRunner := Services.Runner;
  Api := TApiClient.Create(FTransport, FStore);
  Auth := TAuthService.Create(Api, Services.Settings, FStore, FRunner);
  FLogin := TLoginController.Create(Auth, Services.Settings, FRunner, RequireHttps);
  FLogin.Attach(Views.Login);
  FApp := TAppController.Create(FStore, Auth, FRunner, FLogin);
  FApp.Attach(Views.App);
  ComposeTasks(Api, Views, Services.Settings);
end;

// The list and the board share the filters and what is being sent; a change of a task goes
// through the screen, to the view on it.
procedure TAppComposition.ComposeTasks(const Api: IApiClient; const Views: TAppViews;
  const Settings: ISettings);
var
  Service: ITaskService;
  Filters: ITaskFilters;
  Sending: ISendingTasks;
begin
  Service := TTaskService.Create(Api);
  Filters := TTaskFilters.Create;
  Sending := TSendingTasks.Create;
  FTaskList := TTaskListController.Create(Service, FRunner, Views.Notifier, Filters, Sending);
  FTaskList.Attach(Views.TaskList);
  FBoard := TTaskBoardController.Create(Service, FRunner, Views.Notifier, Filters, Sending);
  FBoard.Attach(Views.Board);
  FTaskScreen := TTaskScreenController.Create(FTaskList, FBoard, Filters, Sending, Settings);
  FTaskScreen.Attach(Views.TaskScreen);
  FTaskActions := TTaskActionsController.Create(Service, FRunner, Views.Notifier, FTaskScreen);
  FTaskActions.Attach(Views.DeleteQuestion);
  FBoard.SendThrough(FTaskActions as ITaskMover);
  FTaskEditor := TTaskEditorController.Create(Service, FRunner, Views.Notifier, FTaskScreen);
  FTaskEditor.Attach(Views.Editor);
  FApp.Follow(FTaskScreen as ISignedInScreen);
  FApp.Follow(FTaskActions);
  FApp.Follow(FTaskEditor);
end;

// Calls still running are waited for, so that no task is left for finalization. Ending the
// session first stops a chain of request, renewal and repeat at the request in flight, which the
// transport then cancels.
destructor TAppComposition.Destroy;
begin
  FLogin.Detach;
  FApp.Detach;
  FTaskEditor.Detach;
  FTaskActions.Detach;
  FTaskScreen.Detach;
  FBoard.Detach;
  FTaskList.Detach;
  FStore.Finish(FStore.Current.Id, seSignedOut);
  FTransport.Shutdown;
  FRunner.WaitUntilIdle;
  inherited;
end;

end.
