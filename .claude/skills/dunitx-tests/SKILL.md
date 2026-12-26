---
name: dunitx-tests
description: How to write and run DUnitX tests for the TaskManager Delphi code (API models / services and FMX controllers), test-first. Use when adding a rule, an endpoint, a controller or fixing a bug in Delphi.
---

# DUnitX tests

- Projects: `API/Tests/TaskManagerAPITests.dproj` and `FrontendFMX/Tests/TaskManagerFMXTests.dproj` (console runner,
  Win64). Create them the first time they are needed, following the DUnitX console template.
- **Test first:** write the failing test, then the code, then refactor. A bug fix starts with a test that reproduces it.
- Unit tests use **fakes** of the interfaces (repository, API service) — no database, no network.
- API integration tests (endpoint + Docker database) are a separate fixture category, run by `api-tester` with the
  environment from `run-local-env`.
- Names describe behaviour: `ChangeStatus_ToDone_SetsFinishedDate`, `Login_WithWrongPassword_Returns401`.
- Run: build the test project with `delphi-build`, then run the exe; it must exit with code 0. Show the summary
  (tests, passed, failed).
- `ReportMemoryLeaksOnShutdown` on in the test projects: a leak fails the run.
