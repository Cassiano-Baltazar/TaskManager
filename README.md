# TaskManager

[![Web client](https://github.com/Cassiano-Baltazar/TaskManager/actions/workflows/web.yml/badge.svg?branch=main)](https://github.com/Cassiano-Baltazar/TaskManager/actions/workflows/web.yml)

A task manager with a REST API in Delphi and three clients that share its contract and design: a web app in Angular, an
app in Delphi FMX for Windows and Android, and a desktop app in Delphi VCL for Windows. The two Delphi clients share their
logic.

**Angular (web)**

![Kanban board on desktop](docs/images/web-board.png)

![Task list on desktop](docs/images/web-list.png)

| Board on a phone | List on a phone | Editor on a phone |
|---|---|---|
| <img src="docs/images/web-phone-board.png" alt="Kanban board on a phone" width="260"> | <img src="docs/images/web-phone-list.png" alt="Task list on a phone" width="260"> | <img src="docs/images/web-phone-editor.png" alt="Task editor on a phone" width="260"> |

**Delphi FMX (Windows and Android)**

![Kanban board of the Windows app](docs/images/fmx-board.png)

![Task list of the Windows app](docs/images/fmx-list.png)

| Board on Android | List on Android | Editor on Android |
|---|---|---|
| <img src="docs/images/fmx-android-board.png" alt="Kanban board of the Android app" width="260"> | <img src="docs/images/fmx-android-list.png" alt="Task list of the Android app" width="260"> | <img src="docs/images/fmx-android-editor.png" alt="Task editor of the Android app" width="260"> |

**Delphi VCL (Windows)**

![Kanban board of the VCL app](docs/images/vcl-board.png)

![Task list of the VCL app](docs/images/vcl-list.png)

![Task editor of the VCL app](docs/images/vcl-editor.png)

<details>
<summary>More screens</summary>

![Login](docs/images/web-login.png)

![Task editor on desktop](docs/images/web-editor.png)

![Login of the Windows app](docs/images/fmx-login.png)

![Task editor of the Windows app](docs/images/fmx-editor.png)

![Login of the VCL app](docs/images/vcl-login.png)

</details>

## Features

- Login with a JWT that renews itself during an 8-hour session, and sign out that ends the session on the server.
- Task list with search, filters by status and priority, sorting and paging.
- Filter by period, on the created or finished date, from a first to a last day, in the list, board and report of all
  three clients: whole days in the user's time zone ([decision 0013](docs/decisions/0013-period-filter.md)).
- Kanban board with one column per status, in all three clients: drag a card to the next column in the browser or in the
  Windows apps, or use its buttons on a phone and by keyboard. Long columns grow with **Load more**.
- Create, edit and delete tasks, and move them through To do, Doing and Done, one step at a time.
- [PDF report](#task-report) of the tasks, with search, filters, sorting and a time zone, in all three clients.
- When two people move the same task at once, only one move is accepted and the other person is told.
- The same screens on desktop and phone (the VCL client is desktop only), usable by keyboard only.
- In the FMX client: one code base for Windows and Android, a server address that can be changed on the login screen, and
  support for the Android Back button and soft keyboard.

## Task report

**Report**, on the list or the board, opens a screen of its own, filled with the current search, filters (the period too)
and sorting. Changes made there do not touch the list. The API makes the PDF, so it looks the same from every client; it
opens in a new browser tab or in the PDF viewer of the device. Its dates and the days of its period use the chosen time
zone (at first, the one of the device).

![Report screen of the web client](docs/images/web-report.png)

| Report screen on Android | First page of a PDF |
|---|---|
| <img src="docs/images/fmx-android-report.png" alt="Report screen of the Android app" width="260"> | <img src="docs/images/report-pdf.png" alt="First page of a task report with totals and the table of tasks" width="480"> |

Limits: at most 1000 tasks (above that, an error asks to filter more; the report is never cut), and characters that the
Arial font lacks, such as emoji and Chinese, show as boxes. More in
[decision 0012](docs/decisions/0012-task-report-pdf.md).

## Architecture

```
Angular client ---------------------------------+
                                                |
FMX client ---+                                 +--- HTTP / JSON, JWT ---> Delphi API (Horse) ---> SQL Server
              +--- Frontend/DelphiShared/ ------+     (docs/api-contract.md)
VCL client ---+
```

The API is layered: routes, controllers, services (use cases), models (rules) and DAO (SQL). In the web client, components
only show data, facades hold the screen logic and services call the API. The Delphi clients follow the same split: views
(forms and frames, in `.fmx` or `.dfm` files) only show and forward, controllers hold the screen logic, and services call
the API on background threads. All depend on interfaces, so the screen logic is tested without a server.

For the report, `GET /tasks/report` returns the PDF, made with mORMot2 in the API only, and `GET /time-zones` lists the
zones it accepts. For the period filter, clients send days and a time zone to `GET /tasks` or `GET /tasks/report`, and the
API turns them into UTC ([contract 4.1.1](docs/api-contract.md#411-period)).

The controllers, services, models, theme and texts of the Delphi clients use no UI framework and are in
`Frontend/DelphiShared/`; `Frontend/FMX/` and `Frontend/VCL/` hold their own views and drawing
([decision 0010](docs/decisions/0010-vcl-client-shared-logic.md)).

## Status

| Part | Status |
|---|---|
| `API/`: REST API (Delphi 13, Horse, FireDAC, SQL Server) | ready |
| `Frontend/Web/`: Angular client | ready |
| `Frontend/FMX/`: FMX client for Windows and Android | ready; on Android tried on emulators only, not on a real phone |
| `Frontend/VCL/`: VCL client for Windows | ready |
| `Frontend/DelphiShared/`: logic of the two Delphi clients | used by both |

- [API contract](docs/api-contract.md)
- [Design system](docs/design-system.md)
- [Decisions](docs/decisions)

## Running the API

You need Windows, Delphi 13 and SQL Server (in Docker, or LocalDB).

### 1. Libraries

Clone each one, check out the commit, and add the folders to the library path of the IDE (Tools > Options > Language >
Delphi > Library, Windows 64-bit).

| Repository | Commit | Folders for the library path |
|---|---|---|
| [HashLoad/horse](https://github.com/HashLoad/horse) | `95d29f0` | `src` |
| [HashLoad/jhonson](https://github.com/HashLoad/jhonson) | `375f9b1` | `src` |
| [HashLoad/horse-jwt](https://github.com/HashLoad/horse-jwt) | `ae5bcbb` | `src` |
| [paolo-rossi/delphi-jose-jwt](https://github.com/paolo-rossi/delphi-jose-jwt) | `14b1fe8` | `Source\Common`, `Source\JOSE` |
| [HashLoad/handle-exception](https://github.com/HashLoad/handle-exception) | `5f8c99a` | `src` |
| [HashLoad/horse-compression](https://github.com/HashLoad/horse-compression) | `12b8370` | `src` |
| [HashLoad/horse-logger](https://github.com/HashLoad/horse-logger) | `72c2487` | `src` |
| [HashLoad/horse-logger-provider-logfile](https://github.com/HashLoad/horse-logger-provider-logfile) | `2d2cbe6` | `src` |
| [dliocode/horse-utils-clientip](https://github.com/dliocode/horse-utils-clientip) | `9efde18` | `src` |
| [gabrielbaltazar/gbswagger](https://github.com/gabrielbaltazar/gbswagger) | `e7aa777` | `Source\Core`, `Source\Horse`, `Source\Validator` |
| [synopse/mORMot2](https://github.com/synopse/mORMot2) | `8b73f95600b6b7971f16d225968c376616947c0c` | `src`, `src\core`, `src\lib`, `src\ui` |

Only the API uses mORMot2, for the task report. The API projects define `NO_USE_PDFSECURITY` and `ZLIBRTL`, so the
repository is enough for Win32 and Win64, without the static binaries that mORMot2 distributes apart.

For reports and the period filter, the machine that runs the API needs Windows 10 1903, Windows Server 2022 or later (for
the time zone names of `icu.dll`). Reports also need the Arial font.

### 2. Database

With Docker (Linux containers), in `Sqlserver/`: copy `.env.example` to `.env`, set a strong password in it, then:

```powershell
docker compose up -d --wait
docker compose exec sqlserver sh -c '/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C -b -i /scripts/create.sql'
```

With LocalDB or another SQL Server, run `Sqlserver/Montreal_Test.sql` in SQL Server Management Studio. The script can run
again without losing data.

### 3. Configuration

Open `API/TaskManagerAPI.dproj`, select the platform Windows 64-bit and build it. Copy `API/TaskManagerAPI.example.ini` to the
folder of the executable (`API/Bin/Win64/Debug`) as `TaskManagerAPI.ini`, then fill in:

- `[DATABASE]`: the server and the login. Leave `USER` empty for Windows authentication. For LocalDB, `SERVER` is the pipe (with its `np:`)
  that `sqllocaldb info <instance>` shows after `sqllocaldb start <instance>`, and `PORT` is empty. LocalDB stops when idle
  and gets a new pipe each time it starts: update `SERVER` when the API cannot reach the database.
- `[JWT] SECRET`: random text of at least 32 characters. The API does not start without it.

### 4. Start

Run `TaskManagerAPI.exe`. The window starts and stops the API, and installs it as a Windows service (as administrator).
Swagger is at `http://localhost:9000/TaskManagerAPI/swagger/index.html`.

The first connections can be slow with the old "SQL Server" ODBC driver that comes with Windows. The current Microsoft ODBC
Driver for SQL Server is recommended.

## Running the web client

With Node 24 and the API running:

```powershell
cd Frontend/Web
npm ci
npm start
```

Open `http://localhost:4200` and sign in with a development user. More in [Frontend/Web/README.md](Frontend/Web/README.md).

## Running the FMX client

You need Delphi 13 and the API running. The client uses only the RTL and FMX, so it needs no third-party library. For
Android, the Android SDK, NDK and JDK must be configured in the IDE.

### Server address

The default is `http://localhost:9000`. To change it, use **Server settings** on the login screen and fill in **Server
address** as `http://host:port` or `https://host:port`, with no path. It is saved on the device when you sign in (on
Windows, in `%APPDATA%\TaskManager\settings.ini`). Debug builds and the Windows app accept `http` and `https`. A Release
build for Android accepts only `https`.

### Windows

Open `Frontend/FMX/TaskManagerFMX.dproj`, select the platform Windows 64-bit and run it. Or build it from PowerShell, at
the root of the repository:

```powershell
$rs = "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cmd /c "`"$rs`" && msbuild Frontend\FMX\TaskManagerFMX.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
.\Frontend\FMX\Bin\Win64\Debug\TaskManagerFMX.exe
```

Sign in with a development user. A window narrower than 1024 pixels shows the phone layout.

### Android

Select the platform Android 64-bit and the Debug configuration, then deploy from the IDE (Project > Deploy, or run on a
device). From PowerShell, with `$rs` as above:

```powershell
cmd /c "`"$rs`" && msbuild Frontend\FMX\TaskManagerFMX.dproj /t:Build;Deploy /p:Config=Debug /p:Platform=Android64 /v:minimal"
```

The APK is in `Frontend\FMX\Bin\Android64\Debug\TaskManagerFMX\bin`. The app is 64-bit ARM; it was tried on Android 14
and 16 emulators, with x86_64 Google APIs images, which also run ARM apps. With one emulator running, `adb` (in the
`platform-tools` folder of the Android SDK) installs it and forwards the API port, so the default address works:

```powershell
adb install -r Frontend\FMX\Bin\Android64\Debug\TaskManagerFMX\bin\TaskManagerFMX.apk
adb reverse tcp:9000 tcp:9000
```

The task report needs an app on the device that opens PDFs.

A real phone (not tried yet) needs the PC's address on the local network as the server address, for example
`http://192.168.0.10:9000`, and the PC's firewall must allow incoming connections to the API port. Plain HTTP can be read
on the network, so use it only on a network you trust.

A Release build needs an API behind HTTPS (a TLS proxy, not part of this repository). Its output is an unsigned AAB,
which cannot be installed directly.

## Running the VCL client

You need Delphi 13 and the API running. It is standard VCL with no third-party component, so there is nothing to install in
the IDE. Open `Frontend/VCL/TaskManager.dproj`, select Windows 64-bit (or 32-bit) and run it. Or build it from PowerShell, at
the root of the repository:

```powershell
$rs = "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cmd /c "`"$rs`" && msbuild Frontend\VCL\TaskManager.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
.\Frontend\VCL\Bin\Win64\Debug\TaskManager.exe
```

For 32-bit, use `/p:Platform=Win32`.

- Sign in with a development user. The server address works as in the FMX client, and both Windows apps read and save it in
  the same `%APPDATA%\TaskManager\settings.ini`.
- **List** and **Board** in the app bar switch the view. The choice is remembered in the same `settings.ini`, so the two
  Windows apps open on the view chosen last in either.
- There is no phone layout; the window cannot be made smaller than 900 x 440 (at 100% scaling).
- A screen reader reads the fields, selects and buttons (Edit and Delete with the task), but not the other texts of a row or card.

The [manual test script](docs/vcl-manual-test.md) covers it by hand.

## Development users

The database script creates two users, for local development only. Never use them on a server that other people can reach.

| User | Password |
|---|---|
| `admin` | `Admin@123` |
| `user1` | `User1@123` |

## Tests

In `API/Tests/`, all for Windows 64-bit:

- `TaskManagerAPITests.dproj`: 273 unit tests, without database or network.
- `TaskManagerAPIIntegrationTests.dproj`: 88 tests of the real API over HTTP. Build
  `TaskManagerAPIHost.dproj` first, and set `TASKMANAGER_TEST_DB_SERVER` (for example `localhost,1433`, or the pipe of
  LocalDB). For a SQL Server login, also set `TASKMANAGER_TEST_DB_USER` and `TASKMANAGER_TEST_DB_PASS`.

The Delphi clients have two DUnitX projects, for Windows 64-bit:

- `Frontend/FMX/Tests/TaskManagerFMXTests.dproj`: 722 tests of the shared services and controllers (in
  `Frontend/DelphiShared/Tests/`) and of the FMX screens. 721 pass and 1 is ignored: a network test that only runs when
  `TASKMANAGER_TEST_LAN_NTLM=1`.
- `Frontend/VCL/Tests/TaskManagerVCLTests.dproj`: 236 tests of the VCL screens and drawing.

A memory leak does not change the exit code, so also look for "unexpected memory leak" in the output. The manual test
scripts cover the apps by hand: [FMX](docs/fmx-manual-test.md) (Windows and Android) and [VCL](docs/vcl-manual-test.md).

In `Frontend/Web/`: `npm run lint`, `npm test` (391 unit tests) and `npm run build`. With the API running,
`npm run e2e` tests the screens in Microsoft Edge, in desktop and phone sizes.

GitHub Actions runs the lint, the unit tests and the build of the web client on every pull request and on every push to
`main`. The Delphi tests and the `e2e` tests run locally only
([decision 0009](docs/decisions/0009-automatic-checks-web-only.md)).
