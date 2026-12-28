---
name: fmx-ui-guidelines
description: How to build the TaskManager FMX client in Delphi 13 for Windows and Android: MVC structure, threading, responsive layouts, styles, API service. Use when writing or reviewing Frontend/FMX/.
---

# FMX guidelines

## Structure (MVC)
```
Frontend/DelphiShared/   logic without FMX units, listed one by one in the .dpr of each project that uses it
  Source/
    App.Composition.pas   builds the services and controllers
    Controllers/  one per screen: state, commands, validation for the screen
    Services/     IAuthService, ITaskService (HTTP + JSON), ISettings (API base URL)
    Models/       TTask, enums matching api-contract
    UI/           UI.Theme (design tokens), UI.Texts, UI.TaskLooks, UI.Icons, UI.ActivationKey
  Tests/          DUnitX tests of controllers and services (fake services)
Frontend/FMX/
  Source/
    Views/        forms and frames (UI only)
    UI/           shared frames (task row, chips, dialogs) and FMX helpers
  Tests/          DUnitX view tests; TaskManagerFMXTests also runs the shared tests
```
- Views call controller methods and react to controller events / callbacks; they never call `THTTPClient` or parse
  JSON. Controllers depend on service interfaces (injected), so they are testable.

## Threads
API calls never on the UI thread: `TTask.Run(procedure begin ... TThread.Queue(nil, procedure begin {update UI} end); end)`.
Show a loading indicator, disable actions while running, show errors from the API's message.

## Windows + Android
- Layouts with `Align`, `TLayout`, `TGridPanelLayout`, `TFlowLayout`, `TScrollBox`; test widths of 1366 and 390.
- Touch-friendly sizes (min ~44 px height), `TListView` or a list of frames for tasks, virtual keyboard aware
  (`TVertScrollBox` + `OnVirtualKeyboardShown`).
- No Windows-only units (`Winapi.*`, `Vcl.*`) in the client. API base URL from settings (the phone uses the PC's LAN IP).
- Android permission `INTERNET`; HTTP to a LAN API needs cleartext allowed in debug (or HTTPS).

## Traps and shared parts
- The border and the error under a field are in `UI.Controls` (`ShowFieldBorder`, `ArrangeFieldError`): use them
  in a new field.
- Filling a select (`Setup`, `ItemIndex`) raises its change event: the controller ignores what is reported while
  it fills the screen. `TUISelect.Setup` needs at least one option.
- A disabled control refuses the focus: enable the fields before the view gives the focus.
- A file handed to another app on Android goes through the `FileProvider`
  (`FileProvider.getUriForFile`, never `TAndroidHelper.JFileToJURI`, which gives `file://` below Android 7).

## Memory
Frames created at runtime have an owner or are freed; lists of objects use `TObjectList<T>`; JSON values freed.
