# 0013 - Filter by period

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** user (period on the list and the report); taskmanager-architect (technical choices)

## Context
The user wants to see the tasks of a period, for example those finished in December, in the list, the board and the report,
in the three clients. Dates are stored in UTC, but a person thinks in days of their own zone, and a day starts at a
different instant in each zone. The report already takes a zone by name and converts its dates in the API (decision 0012).

## Decision
What the user chooses: the date (**Created** or **Finished**), a first and a last day. Each day is optional, whole and
included.

API (contract 4.1.1, 4.8 and 5):
- `GET /tasks` and `GET /tasks/report` take `dateField`, `dateFrom` and `dateTo` (`YYYY-MM-DD`); `GET /tasks` also takes the
  `timeZone` that the report has. All are optional: a request without them behaves as before.
- **The client sends days and a zone; the API finds the instants**, with the Windows rules that also convert the printed
  dates, so the rows of a report never contradict its period. One Win32 call (`TzSpecificLocalTimeToSystemTimeEx`) gives the
  start of a day, also where midnight is skipped or happens twice.
- The rules of the one zone are read from the `TZI` value of its registry key: Win32 still applies the rules of each year
  through `TimeZoneKeyName`, and enumerating every zone to find it took about 30 ms.
- SQL: `>=` the start of the first day and `<` the start of the day after the last, as parameters.
- **No index.** The search already reads the whole table, which is small. One on `CREATED` or `FINISHED` can come when
  a measurement asks for it.
- The PDF names the period in its filters line, only when there is one.

Clients:
- The period belongs to the existing filter class and query model, so the list, the board and the copy that opens the report
  get it together. In the report it can be changed like the other options.
- It counts as **one** active filter when a day is set, whichever the date. **Clear filters** empties both days and goes back
  to Created. Changing the date with no day set asks the API nothing.
- The list and the board use the zone of the device. If the API does not know it, the client falls back to UTC and says so.
- **Board:** the period applies to the three columns, like every filter. On Finished, To do and Doing are empty: those tasks
  have no finish date, and the total stays equal to that of the list and of the report.

## Rejected alternatives
- **UTC instants from the client:** needs no zone on the list, but the report can use a zone that is not the one of the
  device. Each client would then need its own conversion for any zone, with rules that can differ from those of the printed
  dates.
- **An offset instead of a zone:** wrong when the clocks change inside the period.
- **`createdFrom`, `createdTo`, `finishedFrom`, `finishedTo`:** allows both dates at once, which nobody asked for, with twice
  the parameters and fields.
- **An unknown zone taken as UTC by the API:** other days than those asked for, without a word.
- **The list of zones before the first period:** one more request and one more way to fail, for the few devices it helps.
- **On the board, the period on Finished only for the Done column:** a filter that some columns ignore, and totals that
  disagree with the report.
- **Sort by finished date:** useful with this filter, but not asked for; it needs a rule for tasks without the date, and
  a new option in three clients.
- **"Last 7 days", "This month":** depend on today, so a list left open past midnight would need care. Two dates do the same.

## Consequences
- The days are fixed, so nothing changes at midnight in a list left open.
- The same period can give other tasks in the list and in the report, if another zone is chosen there.
- The API reads the rules of the one zone from the registry of Windows (`TZI`, a documented layout), on each request: no
  cache to go stale, and no measurable cost.
- A task that leaves the period, by **Reopen** with a period on Finished, disappears from the screen after the reload, as with
  the status filter today.
- For the few zones where Windows is behind (contract 9), days start at the wrong hour, in the same way as the printed dates.
- An older API ignores the new parameters and answers with every task: update the API before the clients.
- Tasks finished in a period come in the order of the existing sort options.
