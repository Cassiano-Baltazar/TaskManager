# 0012 - Task report as a PDF made by the API

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** user (scope); taskmanager-architect (technical choices); ui-designer (screen and page, in
  `docs/design-system.md`, sections 4.10 and 4.11)

## Context
The three clients need the same report of the tasks. The VCL client uses standard VCL only (decision 0010), and the API runs
as a Windows service: no desktop, no printer, several requests at once.

## Decision
Scope, by the user:
- `GET /tasks/report` returns a PDF, with the search, filters and sorting of the list, and at most **1000 tasks**. Above
  that it is an error, never a cut list.
- It is made with **mORMot2** (`mormot.ui.pdf`), in the API only.
- The report is a **screen of its own** in each client. It opens from the task screen, filled with its filters; changes
  there do not touch the list, and **Back** finds the task screen as it was. The PDF opens in the system viewer or in a new
  tab, and the screen stays.
- The dates use the time zone of the user's machine, unless another is chosen on that screen.

API (contract 4.8 and 4.9):
- **The zone travels as an IANA name**, so each date gets its own offset, daylight saving included. `icu.dll` of Windows
  knows the names and their Windows zone; Win32 (`SystemTimeToTzSpecificLocalTimeEx`) converts, because the rules inside
  `icu.dll` were years old on an updated Windows 11.
- **`GET /time-zones` gives the list**, with today's offsets, so that no client keeps one.
- **One read** of at most 1001 rows, with the query of the list, feeds the limit, the totals and the table.
- Too many tasks is **422**: the request is valid, but its result is too large.
- Rules and totals are in the Model. The drawing is behind `ITaskReportRenderer` and the zones behind `ITimeZones`, so the
  service is tested without a PDF.
- `NO_USE_PDFSECURITY` and `ZLIBRTL` are defined in the API projects: a clone of mORMot2 is then enough, without its
  separate binaries, for Win32 and Win64.
- Arial, embedded, with `UseUniscribe` for right-to-left text. Characters it lacks show as boxes.

Clients:
- **Zone of the machine:** `Intl` in Angular; `ucal_getDefaultTimeZone` of `icu.dll` in VCL and FMX on Windows;
  `TimeZone.getDefault` on Android. If it is unknown, or not in the list, `UTC` is selected and the screen says so.
- **Filters:** the report has its own instance of the existing filter class (`TaskFilters`, `TTaskFilters`), started with a
  copy of the one of the task screen.
- **Binary answers** go through the code that already adds and renews the token: the interceptor, and `TApiClient`.
- **Angular:** a child route of the task page, which stays alive under it. The tab opens when the PDF arrives; if the browser
  blocks it, the screen offers a link.
- **Delphi:** the PDF is saved with a new name in `%TEMP%\TaskManager`, or in the cache folder of the app on Android, and
  opened with `ShellExecute`, or with a view intent and the `FileProvider` of Delphi (Secure File Sharing). Each save deletes
  the reports older than a day.

## Rejected alternatives
- **Report made in each client:** three layouts to keep alike, and paging through the API to collect the tasks.
- **FastReport:** paid; a reader of the public repository could not compile the API.
- **PDF with Skia:** one more native library to install with the service, and no line or page breaking either.
- **Offset instead of a zone name:** wrong for half of the dates where there is daylight saving.
- **Zone rules from `icu.dll`:** simpler, but an hour wrong in Mexico and Egypt, for example.
- **Zone list of each platform:** three lists with different names, and names the API may refuse.
- **Counting first, then reading:** two reads that can disagree.
- **Opening an empty tab before the request:** never blocked, but it hides the screen while waiting and has to be closed on
  every error.
- **A second font for Chinese and Japanese:** the file could grow past the 2 MB that the Delphi clients accept.

## Consequences
- One more library in the API, and one more endpoint.
- The API needs Windows 10 1903 or Windows Server 2022, or later (`icu.dll`).
- The right hour depends on Windows Update on the server. A few zones stay wrong until Windows renews its names
  (`America/Chihuahua`, `Asia/Almaty`), and the newest names are not in the list.
- Windows gives one zone name per region, so a machine can start with another city of the same time.
- Reports stay in the temporary folder for a day or more, readable by the same Windows user.
