---
name: dunitx-tests
description: How to write and run DUnitX tests for the TaskManager Delphi code (API models / services and FMX controllers), test-first. Use when adding a rule, an endpoint, a controller or fixing a bug in Delphi.
---

# DUnitX tests

- Projects: `API/Tests/TaskManagerAPITests.dproj` and `FrontendFMX/Tests/TaskManagerFMXTests.dproj` (console runner,
  Win64). Create them the first time they are needed, following the DUnitX console template.
- **Test first:** write the failing test, then the code, then refactor. A bug fix starts with a test that reproduces it.
- Unit tests use **fakes** of the interfaces (repository, API service) — no database, no network.
- API integration tests are a separate project, `API/Tests/TaskManagerAPIIntegrationTests.dproj`. They start
  `TaskManagerAPIHost.exe`, so build `TaskManagerAPIHost.dproj` first. Set `TASKMANAGER_TEST_DB_SERVER` (for example
  `localhost,1433`) and, if needed, `TASKMANAGER_TEST_DB_DATABASE`, `_USER` and `_PASS` (no user = Windows
  authentication). Without a server they print SKIPPED and exit with code 2: that is not a pass.
- Names describe behaviour: `ChangeStatus_ToDone_SetsFinishedDate`, `Login_WithWrongPassword_Returns401`.
- Run: build the test project with `delphi-build`, then run the exe; it must exit with code 0. Show the summary
  (tests, passed, failed).
- `ReportMemoryLeaksOnShutdown` is on in the test projects, but a leak does **not** fail the run: the exit
  code stays 0 and DUnitX counts 0 leaked. Search the run output for "unexpected memory leak" (ignoring case);
  any hit means the run failed.
- Known RTL leak: a report of only `TDeviceInfo` and `TDictionary<string,string>`, together with the line "known RTL
  leak of TDeviceInfo", comes from `TDeviceInfo.SelectDevices` when the screen size changes during the FMX tests. Run
  them again with the screen left alone.
