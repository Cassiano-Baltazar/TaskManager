# 0008 - Kanban board with status columns

- **Status:** Accepted
- **VCL:** the VCL client (decision 0010) got the board too, on 2026-12-28
- **Date:** 2026-12-27
- **Decided by:** user (scope); ui-designer (screen details, in `docs/design-system.md`)

## Context
The task screen is a list. The user wants a Kanban view as well, in both clients, without changing the API or the
database. The API offers `GET /tasks` with a status filter and paging, and `PATCH /tasks/{id}/status`, which moves a task
one step at a time (contract 3.4).

## Decision
- The task screen gets a **List / Board** switch in the Angular and the FMX client.
- The board has one column per status (To do, Doing, Done), each with its total. It makes three `GET /tasks` calls, one
  per status, 20 tasks each, with "Load more". A move uses `PATCH /tasks/{id}/status`.
- **Drag and drop on desktop only**, one step at a time. On the phone one column is shown at a time, with tabs, and the
  status changes with the card buttons, because dragging fights with scrolling. The cards keep their buttons everywhere,
  so everything works by keyboard and without dragging.
- **No API change, so no order by hand** inside a column: the sort option orders all three columns.
- The web client uses **`@angular/cdk`** (drag and drop): it is maintained by the Angular team in step with Angular, works
  with mouse and touch, and gives the drag preview, the empty slot and the scrolling rules on touch, which would otherwise
  be our code to write and test. Which column accepts a card is our rule (contract 3.4).
- The FMX client uses only the RTL and FMX.

## Rejected alternatives
- **Order by hand:** needs a position column, a new endpoint, rules for concurrent reordering and paging by position.
- **One call for all tasks, grouped in the client:** the totals and the paging per column would be wrong beyond one page.
- **Native HTML drag and drop:** no touch support in every browser, little control of the preview, more code.
- **Another drag library:** one more publisher to trust, with no benefit over the CDK.
- **Drag on the phone, or swipe between columns:** conflicts with scrolling and needs gestures of our own in FMX.

## Consequences
- One new web dependency, `@angular/cdk`, and its size in the bundle of the task screen.
- Every board load and every change costs three requests.
- Done is ordered by the sort option, not by finished date: with "Newest first", a task created long ago and just completed
  can fall outside the first 20.
- A column that loaded more than 100 tasks goes back to 100 after a change (the largest `pageSize`).
- **Move back** is no longer only in the task editor: the board card has it too. The status rules do not change.
