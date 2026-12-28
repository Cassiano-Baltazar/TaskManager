# 0010 - VCL client on the shared client logic

- **Status:** Accepted
- **Board:** added on 2026-12-28, so the last technical choice (always the list) and the last consequence (no view switch) no
  longer apply
- **Date:** 2026-12-27
- **Folders:** moved by decision 0011 (`Frontend/` is now `Frontend/VCL/`, `FrontendShared/` is `Frontend/DelphiShared/`)
- **Decided by:** user (scope); coordinator (shared folder); taskmanager-architect (technical choices)

## Context
`Frontend/` was the first client, in VCL: unfinished, built on DevExpress and FastReport, with Basic authentication, and
unable to talk to the current API. The rule was to keep it as reference only. The user now wants it redone with the layout
and behaviour of the Angular and FMX clients. The controllers, services and models of the FMX client use no FMX.

## Decision
Scope:
- `Frontend/` is redone, project `TaskManager.dproj`, Windows only. The old units are replaced; git keeps them. This
  replaces the rule "reference only".
- **Standard VCL only**, no third-party library: anyone with Delphi 13 can compile it.
- First pull request: login, task list (search, filters, sorting, paging), editor, delete, status change. The board comes
  in the next one, a report in all three clients in a later one.

Structure:
- The units without a UI framework move to **`FrontendShared/`** (`App.Composition`, controllers, models, services, theme,
  texts, icons), names unchanged. Each Delphi client keeps only its views and drawing.

Technical choices:
- **GDI+** (`Winapi.GDIPAPI`, `Winapi.GDIPOBJ`) draws the rounded shapes and the icons; GDI draws the text.
- Buttons, fields and selects stay **native Windows controls**, painted by us, so keyboard and accessible names come with
  them. In the `.dfm` they are the standard classes, so the IDE opens every form without a package.
- The list is a scroll box with one frame per task (at most 20), as in FMX.
- **Desktop layout only**, with a minimum window of 900 x 440 instead of the phone layout below 1024.
- Until the board exists, the client always opens the list and neither uses nor writes the remembered view, which it
  shares with the FMX client in `settings.ini`.

## Rejected alternatives
- **Keep DevExpress and FastReport:** paid; a reader of the public repository could not compile it.
- **Copy the controllers into the VCL client:** two versions of the same rules to fix and test.
- **Direct2D:** needs a render target per window and handling of a lost device, with no gain for a few shapes.
- **Own components in a package:** must be installed in the IDE before a form opens.
- **`TDBGrid`, `TListView`, `TDrawGrid`, `TControlList`:** the buttons of a row cannot take the keyboard focus.
- **Phone layout in VCL:** Windows only, no touch target; the FMX client covers it.

## Consequences
- A change in `FrontendShared/` affects both Delphi clients: build both and run both test projects.
- Three implementations of the views to keep alike; the design system stays the reference.
- A screen reader reads fields, selects and buttons, with the task in the name of Edit and Delete, but not the other
  texts of a row: standard VCL gives a painted text no accessible name.
- The view switch is missing until the board arrives.
