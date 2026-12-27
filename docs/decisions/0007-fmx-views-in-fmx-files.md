# 0007 - FMX views in .fmx files

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decided by:** user

## Context
The first version of the login and home screens was built entirely in code. Every color, size and text came from the
design system units, but the IDE designer could not show the screens, and their positions were calculated by hand. The
task list and the editor, the largest screens, come next.

## Decision
The main form and every screen have an `.fmx` file: the main form is a `TForm`, each screen is a `TFrame`. Structure,
alignment, margins and tab order live in the `.fmx`. Colors, font sizes and texts are still applied in code from
`UI.Theme` and `UI.Texts`, so the design system keeps a single source.

## Rejected alternatives
- **Views only in code:** readable diffs and a single source for the tokens, but no designer, which a Delphi developer
  expects, and more position arithmetic with each new screen.
- **Colors and texts in the `.fmx` or in a StyleBook:** a second copy of the design system, to be kept in step by hand.

## Consequences
- A screen can be opened and adjusted in the IDE. The designer does not show the final colors and texts; the running
  app does.
- Custom controls need an installed package to appear in an `.fmx`, so shared controls are frames or are created in code.
- Controllers and services do not depend on this choice.
