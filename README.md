# TaskManager

A task manager with a REST API in Delphi and two clients that share its contract and design: a web app in Angular and an
app in Delphi FMX for Windows and Android.

![Task list on desktop](docs/images/web-list.png)

| List on a phone | Editor on a phone |
|---|---|
| <img src="docs/images/web-phone-list.png" alt="Task list on a phone" width="300"> | <img src="docs/images/web-phone-editor.png" alt="Task editor on a phone" width="300"> |

<details>
<summary>More screens</summary>

![Login](docs/images/web-login.png)

![Task editor on desktop](docs/images/web-editor.png)

</details>

## Features

- Login with a JWT that renews itself during an 8-hour session, and sign out that ends the session on the server.
- Task list with search, filters by status and priority, sorting and paging.
- Create, edit and delete tasks, and move them through To do, Doing and Done, one step at a time.
- When two people move the same task at once, only one move is accepted and the other person is told.
- The same screens on desktop and phone, usable by keyboard only.

## Architecture

```
Angular client ---+
                  +--- HTTP / JSON, JWT ---> Delphi API (Horse) ---> SQL Server
FMX client -------+     (docs/api-contract.md)
```

The API is layered: routes, controllers, services (use cases), models (rules) and DAO (SQL). In the web client, components
only show data, facades hold the screen logic and services call the API.

## Status

| Part | Status |
|---|---|
| `API/`: REST API (Delphi 13, Horse, FireDAC, SQL Server) | ready |
| `FrontendWeb/`: Angular client | ready |
| `FrontendFMX/`: FMX client for Windows and Android | not started |
| `Frontend/`: first client, in VCL | kept as reference only; it does not work with the current API |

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
cd FrontendWeb
npm ci
npm start
```

Open `http://localhost:4200` and sign in with a development user. More in [FrontendWeb/README.md](FrontendWeb/README.md).

## Development users

The database script creates two users, for local development only. Never use them on a server that other people can reach.

| User | Password |
|---|---|
| `admin` | `Admin@123` |
| `user1` | `User1@123` |

## Tests

In `API/Tests/`, all for Windows 64-bit:

- `TaskManagerAPITests.dproj`: unit tests, without database or network.
- `TaskManagerAPIIntegrationTests.dproj`: the real API over HTTP. Build `TaskManagerAPIHost.dproj` first, and set
  `TASKMANAGER_TEST_DB_SERVER` (for example `localhost,1433`, or the pipe of LocalDB). For a SQL Server login, also set `TASKMANAGER_TEST_DB_USER`
  and `TASKMANAGER_TEST_DB_PASS`.

In `FrontendWeb/`: `npm run lint`, `npm test` and `npm run build`. With the API running, `npm run e2e` tests the screens in
Microsoft Edge, in desktop and phone sizes.
