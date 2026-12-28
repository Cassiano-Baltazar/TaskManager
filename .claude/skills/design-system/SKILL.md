---
name: design-system
description: The TaskManager visual design system shared by the Angular, FMX and VCL clients (colors, status and priority colors, typography, spacing, components, states). Use when designing or building any screen in either client.
---

# Design system

Lives in **`docs/design-system.md`** (owned by `ui-designer`). All clients implement the same tokens:
- Angular: CSS custom properties in `src/styles/_tokens.scss` (or the theme of the chosen component library).
- Delphi: `Frontend/DelphiShared/Source/UI/UI.Theme.pas` with the same color and spacing constants, used by FMX and VCL
  (VCL has the desktop layout only).

It defines:
- **Colors:** primary, surface, text, border, success / warning / danger, and one color per **status** (To do, Doing,
  Done) and per **priority** (Low, Medium, High), all with readable contrast.
- **Typography** scale, **spacing** scale (e.g. 4 / 8 / 12 / 16 / 24), radius, elevation.
- **Components:** button (primary / secondary / danger), input with label and error message, select, status chip,
  priority chip, task row / card, dialog, toast, empty state, loading indicator.
- **Layouts:** desktop (list + side or modal editor) and phone (list of cards, full-screen editor, bottom actions).
- **Texts:** the same labels and messages in all clients (English).

Rule: no hard-coded colors, sizes or texts in a screen; use the tokens.
