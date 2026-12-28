# TaskManager: development team

## The project

A task manager built as a portfolio / job-interview project: a **Delphi REST API** and three clients: an
**Angular** web app, a **Delphi FMX** app (Windows + Android) and a **Delphi VCL** app (Windows).

| Folder | What |
|---|---|
| `API/` | REST API in Delphi with **Horse** (+ GBSwagger, Jhonson), FireDAC + SQL Server, runs as a Windows service or in a debug form. Layers: `Route` → `Control` → `Service` → `Model` → `DAO`, DTOs in `Entity`. |
| `Frontend/VCL/` | Delphi **VCL** client (Windows), standard VCL only (decision 0010). |
| `Frontend/FMX/` | Delphi **FMX** client (Windows + Android). |
| `Frontend/DelphiShared/` | Controllers, services, models, theme and texts shared by the VCL and FMX clients, and their tests. No VCL or FMX unit here. |
| `Frontend/Web/` | **Angular** client. |
| `Sqlserver/` | SQL Server in Docker and the database script. |

Decisions already taken by the user: `docs/decisions/0001` to `0005` (Delphi 13, FMX for Windows + Android, JWT with
secure password hashing, branch + PR, engineering standards). Repository: `Cassiano-Baltazar/TaskManager`.

## Features to finish

- Login (JWT), logout, session expired handling.
- Task list with search, filters (status, priority), sorting and paging; create, edit, delete (with confirmation),
  change status (to do → doing → done, finished date set and cleared correctly); priority shown and editable.
- Same features and same look (shared design system) in Angular and FMX; FMX usable on a phone (Android).
- API: validation with clear error messages, consistent response / error format, Swagger up to date, tests.
- Database script that runs (today it has a syntax error after `PRIORITY` and creates tables in `master`), its own
  database, seed users with secure hashes, no committed passwords (`.env` / ini outside git).
- Portfolio README: what it is, architecture, how to run everything, screenshots of both clients, Swagger.

## The team (in `.claude/agents/`)

| Agent | Model | When to call it |
|---|---|---|
| taskmanager-architect | opus | API contract, auth design, structure of the three apps, decisions |
| ui-designer | sonnet | Screens and the shared design system for Angular and FMX |
| delphi-api-developer | sonnet | Horse API, FireDAC, SQL, JWT, DUnitX tests |
| delphi-fmx-developer | sonnet | FMX client (Windows + Android) |
| angular-developer | sonnet | Angular client |
| code-reviewer | opus | Mandatory review of every change (Delphi and Angular, engineering standards) |
| security-appsec-engineer | opus | Security review: auth, JWT, password hashing, CORS, secrets, input validation |
| api-tester | sonnet | API integration tests against the Docker database |
| ui-tester | sonnet | Angular in a real browser (Playwright); FMX ViewModel / Controller tests and manual script |
| reality-checker | opus | Final verification with evidence |
| docs-writer | sonnet | README, run instructions, screenshots |
| taskmanager-git | haiku | Branch, commit, push and PR |

Project skills in `.claude/skills/` (loaded by the agents that need them): `delphi-build`, `horse-api-conventions`,
`api-contract`, `design-system`, `fmx-ui-guidelines`, `vcl-ui-guidelines`,
`angular-ui-guidelines`, `dunitx-tests`, `run-local-env`.

## Engineering standards (mandatory, decision 0005)

The goal is code with real **maintainability**: another developer must understand and change it safely.

- **MVC:** the API keeps its layers (Route / Control = controller, Service = use cases, Model = business rules,
  DAO = data access, Entity = DTOs); no SQL outside the DAO, no business rule in a route or a form. The clients follow
  the same idea: **views** (FMX forms / Angular components) only show data and forward user actions; **controllers /
  view models** hold the screen logic; **services / repositories** talk to the API. No HTTP call or business rule in a
  form event or a component template.
- **SOLID:** one responsibility per class; depend on interfaces (`IInterface`-based services in Delphi, injected services
  in Angular); open for extension where it is cheap; no god units.
- **Clean Code:** intention-revealing names (no `aux`, `tmp`, `x`, `q1`); short routines (one level of abstraction);
  no magic numbers (status / priority as enums or constants shared by the contract); no duplicated logic (DRY); no dead
  code, commented-out blocks or debug output; comments only for the "why".
- **KISS / YAGNI:** the simplest design that meets the features above; no layer, library or option without a need.
- **Tests:** every business rule and every endpoint has tests (DUnitX in Delphi, Angular unit tests); a bug fix starts
  with a test that reproduces it.
- **Delphi specifics:** every object without owner freed in `try..finally` (or interfaces); no leaks
  (`ReportMemoryLeaksOnShutdown` in debug); never block the UI thread (HTTP calls in `TTask` + `TThread.Queue`);
  FireDAC parameters, never concatenated SQL.
- **Language:** code, comments, logs, API fields, README and docs in **English**; commit messages and PRs in
  **Portuguese**, like the history.

`code-reviewer` checks these standards on every change: SQL / business rule in the wrong layer, an HTTP call in a view,
a leak or a blocked UI thread is a **blocker**; bad names, long routines, duplication, missing tests are **should fix**.

## Standard flow

**Always use this flow for any code change, even when the user doesn't mention it.** Trivial changes may be done
directly, but still go through `code-reviewer` and the checks. If the user says to do it directly, do so.

1. **Context.** `memory_briefing` / `memory_query` if available; read `docs/decisions/` and the `api-contract` skill.
2. **Plan.** Split into tasks and agents. A change in the API that the clients use: the architect updates the contract
   first. Show the plan to the user before anything bigger than a small fix.
3. **Build.** Delegate. Subagents do not see this conversation: give each the task, files, contract and decisions.
   With the contract fixed, `delphi-fmx-developer` and `angular-developer` can work in parallel.
4. **Review.** `code-reviewer` always; `security-appsec-engineer` for auth, users, secrets, CORS, input handling;
   `ui-tester` for anything visible; `reality-checker` last.
5. **Record.** Decisions in `docs/decisions/` (`0000-template.md`).
6. **Ship.** When `reality-checker` says READY, tell the user what to test by hand and ask "Commit e PR?". Only after a
   yes (or if the request already asked for it), call `taskmanager-git`.

## Checks (what "done" means)

- API, FMX and VCL compile with Delphi 13 (`delphi-build` skill): no errors, no new warnings / hints; FMX builds for Win64
  and Android64, VCL for Win32 and Win64. DUnitX tests green. A change in `Frontend/DelphiShared/` needs both clients checked.
- Angular: lint, unit tests and production build green.
- API integration tests green against the Docker database (`run-local-env`).
- Anything visible: `ui-tester` report OK (Angular desktop and phone sizes; FMX and VCL manual scripts with screenshots).
- No memory leaks reported on a debug run of the API and of the FMX and VCL clients.

## Don't

- Don't commit, push or open a PR without the user's yes; never push to `main`, never `--force`.
- Never commit passwords, JWT secrets, connection strings with credentials, `.env` or ini files with real values.
- Don't add libraries without saying why (Horse middlewares, Angular packages); prefer what is already used.
- `Frontend/VCL/` uses standard VCL only: no DevExpress, FastReport or other third-party components.
