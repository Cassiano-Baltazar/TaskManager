# TaskManager design system

**Status: Accepted** by the user on 2026-12-26. The Kanban board additions of 2026-12-27 (mainly sections 3.11 to 3.14 and
4.6 to 4.9) follow decision 0008: scope by the user, screen details by ui-designer. The task report additions of
2026-12-28 (mainly sections 3.15, 4.10 and 4.11) follow decision 0012: scope by the user, details by ui-designer.
The period filter additions of 2026-12-29 (mainly sections 3.16 and 4.12) follow decision 0013: scope by the user,
details by ui-designer, approved by the user on 2026-12-29.

Single visual reference for the three clients: Angular (web), Delphi 13 FMX (Windows + Android) and Delphi 13 VCL
(Windows, desktop layout only). They have the same features, layouts, tokens and texts. Light theme only.
API behaviour is defined in `docs/api-contract.md`; where a screen depends on it, this document says "per contract".

Rule: a screen never hard-codes a color, size or text. It uses a token (section 2) or a text key (section 6).

## 1. User flows

| Flow | Steps | Result |
|---|---|---|
| Login | Open app > enter username and password > **Sign in** (or Enter) | Task list. Wrong credentials: error banner, password cleared, focus on password. |
| Session renewal | The access token expires (60 minutes) > the client renews it and repeats the call (contract 2.5) | Nothing visible: the control that started the call just stays in progress. No text, no message, typed data untouched. |
| Session expired | The session reaches its limit (8 hours after login) or was ended > the next call cannot be renewed (contract 2.5) > discard both tokens > close dialog / editor | Login screen with the warning banner `login.sessionExpired`, no error toast. Unsaved edits are lost. |
| Logout | **Sign out** in the app bar (no confirmation) | Tokens discarded and login screen with empty fields and no banner, at once. The server is told in the background (contract 2.4); the user never waits for it nor sees its errors. |
| List | After login, page 1, default sort, no filters | Tasks, total count, paging. |
| Search | Type in **Search**; runs 400 ms after the last key, or at once on Enter | Back to page 1. |
| Filter / sort | Change **Status**, **Priority** or **Sort by** | Applied at once, back to page 1. **Clear filters** resets search, status, priority and period (not sort). |
| Filter by period | Choose **Date** (**Created** or **Finished**) and fill **From**, **To** or both | List, board and report hold only the tasks of those days (4.12). |
| Paging | **Previous** / **Next** | Same search, filters and sort; list scrolls to the top. |
| Create | **New task** > description, priority > **Save** | Editor closes, toast `toast.created`, list reloads. New task is To do (per contract). |
| Edit | **Edit** on a task > change > **Save** | Editor closes, toast `toast.updated`, current page reloads. |
| Change status | **Start** (To do > Doing) or **Complete** (Doing > Done) on the task | No confirmation. Toast `toast.status`, current page reloads. `finished` is set / cleared by the API. |
| Reopen | **Reopen** on a Done task | Done > Doing (contract 3.4). Same feedback as **Change status**; the API clears `finished`. |
| Move back | **Edit** on a Doing task > **Move back** in the editor | Doing > To do. No confirmation. Editor closes, toast `toast.status`, current page reloads. |
| Delete | **Delete** on a task > confirmation dialog > **Delete** | Toast `toast.deleted`, page reloads. |
| Switch view | **List** / **Board** in the app bar | The task screen changes between the list and the board (3.11). The choice is remembered on the device. |
| Move on the board | **Start**, **Complete**, **Reopen** or **Move back** on the card | Same as **Change status**; the task goes to the column of its new status. |
| Drag (desktop) | Drag a card to the next column, forward or back | The card moves at once; toast `toast.status`, or it returns with an error toast (4.8). |
| More tasks | **Load more** at the end of a column | The next 20 tasks of that status are added to the column. |
| Open the report | **Report** on the task screen, list or board | The Report screen (4.10), filled with the search, filters, period and sorting on screen. |
| Generate the report | Change the options or the time zone if wanted > **Generate PDF** | The API makes the PDF (4.11), which opens in the viewer or a new tab. The Report screen stays. |
| Leave the report | **Back** | The list or board as it was left: filters, page or column tab, and scroll. |

On the board, "the list" and "page" in this section mean its three columns and what each has loaded (4.9).

General rules for every call:

- While it runs, the control that started it is disabled and shows progress; a second click does nothing.
- A status change answered with 409 (another user changed the task first): error toast with the API message, list reloads.
- A 404 on edit, status change or delete: error toast `error.notFound`, list reloads.
- A status change that fails with 500 or a network error: error toast with the API message or `error.network`, list
  unchanged. **Move back** in the editor uses the editor banner instead (4.4).
- A reload that fails while a list is on screen: keep the list and show an error toast. The "Load failed" block is only
  for when there is no list to show.
- A 400 on the list: show the first `errors[].message`, or `message` when there is none.
- If a page comes back empty and `pageIndex` is above 1, load page `max(totalPages, 1)`.
- A late answer never overwrites a newer one (search, filters and paging).
- A page change that fails keeps the loaded page: the next reload asks for that page, not for the one that failed.
- After a status change, Move back or delete, the actions of that task stay disabled until the list reload ends, whatever
  its result.
- A double click or a held Enter on the status action counts once, because the button turns into the opposite action.
- Keyboard focus is never lost: after a status change it stays on the status action of that task; after a delete, or when
  the task left the list, it goes to **New task**; after a failed save, to the first invalid field, or to **Save** when no
  field is to blame; **Previous** and **Next** keep it, also while disabled; after
  **Clear filters** and **Try again** it goes to **New task**; closing a toast returns it to
  where it was; after a failed sign-in, to **Password** when no field is to blame; after signing in, to **Search** on desktop (on phone nothing, so the keyboard does not open).
- A renewal that fails by network or 500 is shown like any other failure of the call that needed it; the user stays signed
  in and can try again.
- Tokens and password are never written to disk (decision 0003). Refreshing the web page (F5) or restarting the app
  requires a new login, without a banner.

## 2. Design tokens

Naming: token `color-primary` is CSS `--color-primary` and Delphi `ColorPrimary` (in `UI.Theme.pas`). In Delphi a color
`#RRGGBB` is `$FFRRGGBB` (`TAlphaColor`). Sizes are CSS `px` = FMX logical units (dp on Android). VCL converts the
colors to `TColor` (`UI.Drawing.ToColor`) and scales the sizes from 96 PPI (`ScaleValue`).

### 2.1 Colors

| Token | Angular | FMX | Value | Use |
|---|---|---|---|---|
| color-primary | `--color-primary` | `ColorPrimary` | `#1D4ED8` | Primary button, links, focus ring, secondary button text |
| color-primary-hover | `--color-primary-hover` | `ColorPrimaryHover` | `#1E40AF` | Primary button hover / pressed |
| color-primary-subtle | `--color-primary-subtle` | `ColorPrimarySubtle` | `#EFF6FF` | Secondary button hover / pressed |
| color-on-primary | `--color-on-primary` | `ColorOnPrimary` | `#FFFFFF` | Text and icons on primary, success and danger fills |
| color-background | `--color-background` | `ColorBackground` | `#F3F4F6` | Page |
| color-surface | `--color-surface` | `ColorSurface` | `#FFFFFF` | App bar, cards, table, dialog, inputs |
| color-text | `--color-text` | `ColorText` | `#111827` | Main text |
| color-text-muted | `--color-text-muted` | `ColorTextMuted` | `#4B5563` | Secondary text, column headers, dates |
| color-border | `--color-border` | `ColorBorder` | `#D1D5DB` | Card edges and dividers (decorative) |
| color-border-strong | `--color-border-strong` | `ColorBorderStrong` | `#6B7280` | Input, select and secondary button border |
| color-success | `--color-success` | `ColorSuccess` | `#166534` | Success toast fill |
| color-warning | `--color-warning` | `ColorWarning` | `#92400E` | Warning banner text |
| color-warning-subtle | `--color-warning-subtle` | `ColorWarningSubtle` | `#FEF3C7` | Warning banner fill |
| color-danger | `--color-danger` | `ColorDanger` | `#B91C1C` | Danger button, error toast, field error text and border |
| color-danger-hover | `--color-danger-hover` | `ColorDangerHover` | `#991B1B` | Danger button hover / pressed |
| color-danger-subtle | `--color-danger-subtle` | `ColorDangerSubtle` | `#FEE2E2` | Error banner fill |
| color-status-todo | `--color-status-todo` | `ColorStatusTodo` | `#374151` | To do chip text and icon |
| color-status-todo-bg | `--color-status-todo-bg` | `ColorStatusTodoBg` | `#E5E7EB` | To do chip fill |
| color-status-doing | `--color-status-doing` | `ColorStatusDoing` | `#1E40AF` | Doing chip text and icon |
| color-status-doing-bg | `--color-status-doing-bg` | `ColorStatusDoingBg` | `#DBEAFE` | Doing chip fill |
| color-status-done | `--color-status-done` | `ColorStatusDone` | `#166534` | Done chip text and icon |
| color-status-done-bg | `--color-status-done-bg` | `ColorStatusDoneBg` | `#DCFCE7` | Done chip fill |
| color-priority-low | `--color-priority-low` | `ColorPriorityLow` | `#475569` | Low chip text, icon and border |
| color-priority-medium | `--color-priority-medium` | `ColorPriorityMedium` | `#92400E` | Medium chip text, icon and border |
| color-priority-high | `--color-priority-high` | `ColorPriorityHigh` | `#991B1B` | High chip text, icon and border |
| color-selection | (browser default) | `ColorSelection` | `#DBEAFE` | Selected text in inputs, FMX on Android only |
| color-scrim | `--color-scrim` | `ColorScrim` | `#111827` at 50% | Behind dialogs (`$80111827`) |

### 2.2 Contrast (WCAG 2.1)

Computed from the values above. Text needs at least 4.5:1; borders, focus ring and other non-text parts need 3:1.
`color-border` is decorative only and never the sole boundary of a control. Disabled controls are exempt from WCAG.

| Foreground | Background | Ratio | Minimum | Use |
|---|---|---|---|---|
| color-text | color-surface | 17.73:1 | 4.5:1 | Body text, inputs, table |
| color-text | color-background | 16.11:1 | 4.5:1 | Text on the page |
| color-text | color-selection | 14.54:1 | 4.5:1 | Selected text (FMX on Android) |
| color-text-muted | color-surface | 7.55:1 | 4.5:1 | Headers, dates, username, icons |
| color-text-muted | color-background | 6.86:1 | 4.5:1 | Task count, state messages |
| color-text-muted | color-primary-subtle | 6.94:1 | 4.5:1 | Icon button hover |
| color-on-primary | color-primary | 6.70:1 | 4.5:1 | Primary button |
| color-on-primary | color-primary-hover | 8.72:1 | 4.5:1 | Primary button hover |
| color-primary | color-surface | 6.70:1 | 4.5:1 | Secondary button, link |
| color-primary | color-background | 6.08:1 | 4.5:1 | Clear filters link |
| color-primary | color-primary-subtle | 6.15:1 | 4.5:1 | Secondary button hover |
| color-on-primary | color-danger | 6.47:1 | 4.5:1 | Danger button, error toast |
| color-on-primary | color-danger-hover | 8.31:1 | 4.5:1 | Danger button hover |
| color-on-primary | color-success | 7.13:1 | 4.5:1 | Success toast |
| color-danger | color-surface | 6.47:1 | 4.5:1 | Field error |
| color-danger | color-background | 5.87:1 | 4.5:1 | Field error on the page |
| color-danger | color-danger-subtle | 5.29:1 | 4.5:1 | Error banner |
| color-warning | color-warning-subtle | 6.36:1 | 4.5:1 | Warning banner |
| color-status-todo | color-status-todo-bg | 8.32:1 | 4.5:1 | To do chip |
| color-status-doing | color-status-doing-bg | 7.14:1 | 4.5:1 | Doing chip |
| color-status-done | color-status-done-bg | 6.49:1 | 4.5:1 | Done chip |
| color-priority-low | color-surface | 7.57:1 | 4.5:1 | Low chip (text and border) |
| color-priority-medium | color-surface | 7.09:1 | 4.5:1 | Medium chip (text and border) |
| color-priority-high | color-surface | 8.31:1 | 4.5:1 | High chip (text and border) |
| color-border-strong | color-surface | 4.83:1 | 3:1 | Control border (non-text) |
| color-border-strong | color-background | 4.39:1 | 3:1 | Control border on the page (non-text) |
| color-primary | color-background | 6.08:1 | 3:1 | Focus ring, drop target outline (non-text) |
| color-status-todo | color-surface | 10.31:1 | 4.5:1 | To do in the report PDF |
| color-status-doing | color-surface | 8.72:1 | 4.5:1 | Doing in the report PDF |
| color-status-done | color-surface | 7.13:1 | 4.5:1 | Done in the report PDF |

### 2.3 Typography

System font on each platform: FMX default family (Segoe UI on Windows, Roboto on Android); CSS
`--font-family: "Segoe UI", Roboto, system-ui, sans-serif`. No bundled font. Only two weights: regular and bold.
No line-height token (FMX text has none): text boxes have fixed heights where alignment matters.

| Token | Angular | FMX | Size / weight | Use |
|---|---|---|---|---|
| font-display | `--font-display` | `FontSizeDisplay` | 24 bold | Login title |
| font-title | `--font-title` | `FontSizeTitle` | 20 bold | App bar, dialog and editor title |
| font-body | `--font-body` | `FontSizeBody` | 16 regular | Task description, inputs |
| font-label | `--font-label` | `FontSizeLabel` | 14 regular (bold on buttons and column headers) | Labels, cells, buttons |
| font-caption | `--font-caption` | `FontSizeCaption` | 12 regular (bold on chips) | Chips, dates on cards, errors, counter |

The CSS variable holds the size only; weight is set by the component.

### 2.4 Spacing, radius, elevation, sizes

| Token | Angular | FMX | Value |
|---|---|---|---|
| space-1 | `--space-1` | `Space1` | 4 |
| space-2 | `--space-2` | `Space2` | 8 |
| space-3 | `--space-3` | `Space3` | 12 |
| space-4 | `--space-4` | `Space4` | 16 |
| space-5 | `--space-5` | `Space5` | 24 |
| space-6 | `--space-6` | `Space6` | 32 |
| radius-sm | `--radius-sm` | `RadiusSm` | 4 (banners) |
| radius-md | `--radius-md` | `RadiusMd` | 8 (buttons, inputs, cards) |
| radius-lg | `--radius-lg` | `RadiusLg` | 12 (dialogs, login card) |
| radius-pill | `--radius-pill` | `RadiusPill` | half of the height (chips; CSS value 999px) |
| elevation-flat | `--elevation-flat` | `ElevationFlatBorder` | 1 border in `color-border`, no shadow (cards, table, app bar) |
| elevation-overlay | `--elevation-overlay` | `ElevationOverlayScrim` | `color-scrim` behind the panel, no shadow (dialogs) |
| height-control | `--height-control` | `HeightControl` | 44 (buttons, inputs, selects, icon buttons) |
| touch-target-min | `--touch-target-min` | `TouchTargetMin` | 44 x 44 |
| height-chip | `--height-chip` | `HeightChip` | 24 |
| width-chip | `--width-chip` | `WidthChip` | 96 |
| width-segment | `--width-segment` | `WidthSegment` | 64 (each half of the view switch) |
| height-app-bar | `--height-app-bar` | `HeightAppBar` | 56 |
| height-row | `--height-row` | `HeightRow` | 56 (desktop table row) |
| height-card | `--height-card` | `HeightCard` | 180 (phone task card, board card) |
| width-dialog | `--width-dialog` | `WidthDialog` | 480 (maximum) |
| width-login | `--width-login` | `WidthLogin` | 360 (maximum) |
| size-icon | `--size-icon` | `SizeIcon` | 20 (14 inside chips) |
| width-content | `--width-content` | `WidthContent` | 1200 (maximum, centered) |
| width-date-kind | `--width-date-kind` | `WidthDateKind` | 128 (the **Date** select of the period, desktop) |
| width-date | `--width-date` | `WidthDate` | 152 (**From** and **To**, desktop) |
| breakpoint-desktop | (media query `1024px`) | `BreakpointDesktop` | 1024 |

No shadows: FMX `TShadowEffect` renders differently per platform and is slow in scrolling lists. CSS custom properties
do not work inside media queries, so the breakpoint is an SCSS variable in Angular.

### 2.5 Icons

Material Icons (Apache 2.0), 24x24 grid, copied as SVG path data: inline `<svg>` in Angular, `TPath.Data.Data` in FMX, a
GDI+ path (`UI.IconPath`) in VCL. No icon font or library.

| Use | Material icon |
|---|---|
| New task / Search | `add` / `search` |
| Edit / Delete | `edit` / `delete` |
| Close / Back | `close` / `arrow_back` |
| Sign out / Filters | `logout` / `filter_list` |
| Previous / Next | `chevron_left` / `chevron_right` |
| To do / Doing / Done | `radio_button_unchecked` / `radio_button_checked` / `check_circle` |
| Low / Medium / High | `arrow_downward` / `remove` / `arrow_upward` |
| Error / Warning / Success | `error` / `warning` / `check` |
| Report | `description` |
| Calendar (date field) | `event` |

`description` path: `M14 2H6c-1.1 0-1.99.9-1.99 2L4 20c0 1.1.89 2 1.99 2H18c1.1 0 2-.9 2-2V8l-6-6zm2 16H8v-2h8v2zm0-4H8v-2h8v2zm-3-5V3.5L18.5 9H13z`

`event` path: `M17 12h-5v5h5v-5zM16 1v2H8V1H6v2H5c-1.11 0-1.99.9-1.99 2L3 19c0 1.1.89 2 2 2h14c1.1 0 2-.9 2-2V5c0-1.1-.9-2-2-2h-1V1h-2zm3 18H5V8h14v11z`

`TPath` scales the bounds of the glyph, not the 24x24 grid (`remove` would be stretched). The FMX icon helper must keep
the grid; check this and the path parsing with all icons on the first screen. The VCL helper scales the 24x24 grid
itself.

## 3. Components

All components are built from plain elements: own CSS in Angular (no component library), and `TRectangle` + `TText` +
`TPath` in FMX, so both render the same. VCL uses native buttons, edits and combo boxes, painted by the client with GDI+
and GDI (the open list of a select is the one of Windows). Hover applies to desktop only. Focus (keyboard): 2 border in
`color-primary` (on filled buttons, a 2 ring outside the button; in VCL the ring is inside the button, with a 2 gap in
surface color). Disabled: 50% opacity, not clickable (in FMX set it once; disabled controls may already be dimmed).

### 3.1 Button

Height 44, radius-md, horizontal padding 16, `font-label` bold, one line.

| Variant | Normal | Hover / pressed | Use |
|---|---|---|---|
| Primary | fill primary, text on-primary | fill primary-hover | Sign in, New task, Save, Try again |
| Secondary | fill surface, border border-strong, text primary (padding 12 in the task status action, so "Complete" fits in 96) | fill primary-subtle | Cancel, Filters, Report, paging, Start / Complete / Reopen, Move back, Load more |
| Danger | fill danger, text on-primary | fill danger-hover | Confirm delete only |

Loading: the button is disabled and its text changes (`Signing in...`, `Saving...`, `Deleting...`, `Moving back...`).

Icon button: 44x44, icon 20 in `color-text-muted`, fill primary-subtle on hover / press. Always has a tooltip on desktop
and an accessible name (`aria-label` / `Hint`): Edit, Delete, Sign out, Close, Back, Report (phone). In Angular, the
`aria-label` of Edit and Delete includes the task (`action.editTask`, `action.deleteTask`), so a screen reader tells the
rows apart.

### 3.2 Input

- Label above (`font-label`, space-1 gap). Never placeholder-only.
- Box: height 44, fill surface, 1 border border-strong, radius-md, padding 12, `font-body`.
- Focus: 2 border primary. Error: 2 border danger, message below in `font-caption` `color-danger` with the `error` icon.
- Errors appear on submit, then update while typing. The first invalid field gets the focus.
- Maximum length: Username 100, Password 128, Search 100.
- Description: single line, max length 100, counter `{count}/100` right aligned below (`color-text-muted`).

### 3.3 Select

Same box, label and states as the input, with the platform's drop-down list (native `<select>` / `TComboBox`). The open
list may look different per platform; the closed field must look the same.

### 3.4 Status chip and priority chip

Both 96 x 24, radius-pill, icon 14 + text `font-caption` bold, centered, one line. Fixed width avoids measuring text on
Android. Every chip has icon and text, so color is never the only information. The two kinds also differ in shape:
**status is filled, priority is outlined**.

| Chip | Text | Icon | Style |
|---|---|---|---|
| Status 0 | To do | `radio_button_unchecked` | fill status-todo-bg, content status-todo |
| Status 1 | Doing | `radio_button_checked` | fill status-doing-bg, content status-doing |
| Status 2 | Done | `check_circle` | fill status-done-bg, content status-done |
| Priority 0 | Low | `arrow_downward` | fill surface, 1 border and content priority-low |
| Priority 1 | Medium | `remove` | fill surface, 1 border and content priority-medium |
| Priority 2 | High | `arrow_upward` | fill surface, 1 border and content priority-high |

### 3.5 Task row (desktop) and task card (phone)

Status action by status: To do = **Start**, Doing = **Complete**, Done = **Reopen**. Doing > To do is rarer, so in the
list its button, **Move back**, is only in the task editor (4.4). The board card also has it (3.13).

Row: height 56, divider color-border, padding 16, column gap 12. No row hover and no row click: actions are explicit.

| Column | Width | Content |
|---|---|---|
| Description | fill | `font-label`, one line, ellipsis; full text as tooltip |
| Priority | 112 | priority chip |
| Status | 112 | status chip |
| Created | 104 | date |
| Finished | 104 | date, or `-` |
| Actions | 200 | status action (secondary, width 96), Edit, Delete (icon buttons), gap 8 |

Card: height 180, surface, elevation-flat, radius-md, padding 12, gap 8 between cards. From top:

1. Description: `font-body`, box of 48 (2 lines), ellipsis.
2. Status chip, priority chip (gap 8).
3. `font-caption` muted: `Created 26 Dec 2026`, plus `  |  Finished 27 Dec 2026` when finished.
4. Status action (left); Edit and Delete icon buttons (right).

Dates arrive as ISO 8601 UTC (per contract) and are shown in local time with English month names: list `d MMM yyyy`
(`26 Dec 2026`), editor `d MMM yyyy, HH:mm`. Delphi: `d mmm yyyy, hh:nn` with `en-US` format settings.

### 3.6 Dialog

Centered panel on the scrim: width 480 max (screen - 32 on phone), surface, radius-lg, padding 24, gap 16. Title
`font-title`, buttons right aligned (gap 8): secondary first, then primary or danger. Esc (desktop) and the Android back
button cancel. A click on the scrim does nothing. While saving, deleting or moving back, it cannot be closed.

Delete confirmation: title `delete.title`, text `delete.message` (wraps), buttons **Cancel** (focused by default) and
**Delete** (danger). If it fails: dialog closes and an error toast is shown.

### 3.7 Toast and banner

Toast: bottom center, 16 from the bottom (above the phone bottom bar), max width 480, radius-md, padding 12, icon + text
on-primary (`font-label`, wraps). Success: fill success, 4 s. Error: fill danger, 6 s, with a close icon button. Only one
at a time (a new one replaces it). It is always above an open dialog or editor, and its close button works there. No animation required. No shadow.

Banner (login, editor): full width of its container, radius-sm, padding 12, icon + text `font-label`. Warning:
warning-subtle / warning. Error: danger-subtle / danger.

### 3.8 Empty, error and loading states

State block: centered in the list area, padding 32, title `font-body` bold, message `font-label` muted, one button.

| State | Title / message | Button |
|---|---|---|
| No tasks at all | `empty.title` / `empty.message` | New task (primary) |
| No match | `noResults.title` / `noResults.message` | Clear filters (secondary) |
| Load failed | `loadError.title` / API message or `error.network` | Try again (primary) |
| First load | 32 spinner + `list.loading` | none |

Reload (search, filter, page, after a change): keep the current list, show a 20 spinner beside the task count and disable
paging. Spinner: CSS ring / `TAniIndicator`, in `color-primary` where the platform allows. The board shows these states
per column (3.12).

### 3.9 Paging

List only (the board uses **Load more**). Row under the list, centered: **Previous**, `paging.position`, **Next**
(secondary; on phone icon buttons with the chevrons). Disabled at the first / last page. Hidden when there is one page or
none. Page size: 20, the contract default (no selector).
The total (`list.count`) is shown above the list.

### 3.10 App bar

Height 56, surface, bottom border color-border, padding 16. Left: `app.title` in `font-title`. Right: `user.userName`
from the login response (desktop only, muted) and **Sign out** (desktop: secondary button; phone: icon button). On the phone editor:
back icon button and the editor title.
On the task screen, the view switch (3.11) stands space-2 to the right of `app.title`.
On the Report screen, desktop and phone: back icon button and `report.title`, nothing else.

### 3.11 View switch (List / Board)

In the app bar, on the task screen only (not on the login, the phone editor or the Report screen, whose app bar shows
back and title).
Same place on desktop and phone, and it does not scroll away. It fits at 360 wide.

- Two joined segments, `view.list` then `view.board`, each `width-segment` x 44, `font-label` bold. 1 border
  border-strong around the pair, radius-md on the outer corners only.
- Selected: fill primary, text on-primary. Not selected: fill surface, text primary, fill primary-subtle on hover / press.
- Keyboard: each segment is a Tab stop, Enter / Space presses it (order: **List**, **Board**, **Sign out**). Pressing the
  selected one does nothing. Focus as in the introduction of this section.
- Web: a `role="group"` with `aria-label` `view.label`; each button has `aria-pressed`.
- Default **List**. The choice is remembered on the device (web: `localStorage` key `taskmanager.view`, `list` or `board`;
  FMX and VCL: `[View] Mode` in the settings ini, the same file for both on Windows), so it survives reload, sign out, session expiry and restart. It is not per user.
  It is written only when a segment is pressed. A missing, unknown or unreadable value means **List**.

On switching:

| Item | Behaviour |
|---|---|
| Search, Priority, Sort by, period | Kept. |
| Status filter | The board has none (the columns are the statuses). Opening the board sets it to `list.all`, and it is still All back in the list. So **Clear filters** and `Filters (n)` count only what is on screen. |
| Tasks | The view opened loads anew, scrolled to the top: list at page 1; board with the first 20 of each column, on the phone tab To do. |
| Focus | Stays on the segment pressed. |
| A change still being sent | Not cancelled: its toast appears and the view on screen reloads. |

### 3.12 Board column (desktop)

Panel with 1 border color-border, radius-md, padding 8, no fill of its own (the page background shows). One per status, in
the order To do, Doing, Done.

- Header, height 44: status chip (3.4), 8, total of the column (`font-label`, muted), which is `totalResults` of its call.
  No total before the first answer. The header is a heading whose accessible name is `board.columnLabel`, for example
  `To do: 12 tasks`.
- Body: the cards (3.13), gap 8, in a list named by the heading; **Load more** after the last one. The body scrolls; the
  header stays.

| State | Body |
|---|---|
| First load | 32 spinner and `list.loading`, centered. |
| Reload | Keeps its cards; the spinner is the one beside the task count (3.8). |
| Empty | `board.emptyColumn`, or `noResults.title` when search, priority or period is active (`period.onlyDone` in the case of 4.12): `font-label` muted, centered, padding 24. No button (**New task** and **Clear filters** are in the toolbar). |
| Load failed, no cards | State block (3.8): `loadError.title`, API message or `error.network`, **Try again**, which reloads all three columns. |
| Reload failed, has cards | Keeps them; error toast (section 1). |

The columns load and fail independently.

**Load more** (secondary, full width of the body): shown while the column has fewer tasks than its total. It asks for the
next page of that status (20, same search, priority, period and sort) and adds it at the end; a task already in the column is not
added twice. If the column still holds a moved card that was not reloaded since (its reload failed), **Load more**
reloads the column instead of asking for the next page, which would skip a task. While it runs it is disabled and
reads `board.loadingMore`. If it fails: error toast, button enabled again.

### 3.13 Board card

Height `height-card` (180), surface, elevation-flat, radius-md, padding 12. No status chip: the column (desktop) or the
tab (phone) says the status. From top:

| Part | Height | Content |
|---|---|---|
| Description | 48 | `font-body`, 2 lines, ellipsis; full text as tooltip (desktop). |
| Priority and icons | 44 | Priority chip (left); 20 spinner while busy, **Edit**, **Delete** icon buttons (right). |
| Date | 16 | `font-caption` muted: `card.finished` on a Done task, else `card.created`. |
| Gap | 4 | |
| Status buttons | 44 | Two equal halves, gap 8, both secondary. |

The button stands on the side of the column it sends the task to:

| Status | Left half (back) | Right half (forward) |
|---|---|---|
| To do | empty | **Start** |
| Doing | **Move back** (`editor.moveBack`) | **Complete** |
| Done | **Reopen** | empty |

- Busy (a change of this task is being sent, or the columns are behind it): the buttons and icons are disabled, keep
  their texts and keep the focus, and the spinner shows. After a button the card stays in its column until the columns
  reload; only a drag moves it at once (4.8).
- **Move back** on a card: no confirmation, toast `toast.status`, and failures behave as for any status change (section 1),
  not as in the editor.
- A double click or a held Enter counts once on every status button.
- **Edit** and **Delete** have the accessible names of 3.1. The editor is the same as in the list, **Move back** included.

### 3.14 Column tabs (phone)

Three tabs of equal width across the content, height 44, `font-label` bold, text `board.tab` (`To do (12)`); only the
status name until the total is known. Selected: text primary, 2 bottom border primary. Not selected: text muted, 1 bottom
border color-border, fill primary-subtle on press. Web: a group of buttons with `aria-pressed`, like the view switch.
The three columns are loaded on the phone too, for their totals.

### 3.15 Report button

On the task screen, list and board. Icon `description`, text `list.report`.

| Layout | Look | Place |
|---|---|---|
| Desktop | Secondary button with icon, width 136 (as **New task**) | Second toolbar row, at the right edge, under **New task**. The task count ends space-4 to its left. |
| Phone | Icon button 44x44; accessible name and tooltip `list.report` | Row of **Filters**, space-3 to its right. The task count takes the rest of the row. |

- The first toolbar row does not change. The desktop second row also holds the period (4.12), which comes first.
- Phone at 360: 136 + 12 + 44 of 328, which leaves 124 for the count and its spinner. The count box takes what is left
  and never covers the button (it is not a fixed 140 here).
- Always enabled, also while the tasks load and when there are none: the report then says so (4.11). The client does not
  repeat the API's rules, the 1000 task limit included.
- Tab order: last of the toolbar on desktop (after **Clear filters**), after **Filters** on phone.
- A search still waiting for its 400 ms goes to the report as typed.

### 3.16 Date field

For **From** and **To** (4.12). Same box, label and states as the input (3.2): height 44, 1 border border-strong,
radius-md, focus 2 primary, error 2 danger, disabled 50% (VCL: as the disabled select beside it). Width `width-date` on
the desktop, half of the column on the phone and on the Report screen.

- Inside, from the left: padding 8, the date (`font-body`), the clear button when there is a date (`close` 16, muted), the
  calendar icon (`event` 20, muted).
- Clear button: desktop 24 x 44, beside the calendar icon (WCAG 2.2 asks for 24; there is no room for 44). Phone layout:
  44 x 44 in the place of the calendar icon, and a tap anywhere else on the field opens the picker. It is not a Tab stop:
  Delete does the same. Accessible name and tooltip `period.clearFrom` / `period.clearTo`. Focus goes to (stays on) its
  field, and on a phone nothing opens.
- Empty: what the control shows for no date (web: the browser's `dd/mm/yyyy`; FMX: `__/__/____`; VCL: nothing), with no
  clear button. Never today's date.
- **Format:** the field shows and takes the machine's short date format (web: the browser's locale, which a page cannot
  change; Delphi: `FormatSettings.ShortDateFormat`). Everywhere else dates stay `d MMM yyyy` (3.5). What is sent is
  `YYYY-MM-DD` (per contract), never the text of the field.
- **Typing:** web as the native input does; FMX on Windows part by part (digits, arrows, or a whole date pasted in the
  same format). VCL and Android have no typing: the calendar only, whose header goes to months and years.
- Delete or Backspace empties the field.
- The calendar offers 2000-01-01 to 2099-12-31 where the control can limit it (contract 4.1.1).
- Keys: Space opens the calendar (VCL also Alt+Down; web as the browser does); **Enter** applies and does not open it.
  Escape, and Android back, close only an open calendar.
- The calendar that opens is the platform's and may look different, as the open list of a select (3.3).

## 4. Screens

Desktop layout: width >= 1024. Phone layout: width < 1024 (also narrow windows and tablets). Angular and FMX switch on
resize without losing what was typed. Must work at 390 wide. Content is never wider than 1200 (centered). VCL has the
desktop layout only, with a minimum window of 900 x 440.

### 4.1 Login

```
Desktop and phone: one centered column
+--------------------------------------+
|  TaskManager                         |  font-display
|  Sign in to manage your tasks        |  muted
|  [banner: session expired / error]   |
|  Username  [____________________]    |
|  Password  [____________________]    |
|  [            Sign in            ]   |  primary, full width
+--------------------------------------+
```

- Desktop: card (surface, elevation-flat, radius-lg, padding 32), width 360, centered on background.
- Phone (below `breakpoint-desktop`): no card, content at most `width-login`, background surface, padding 24, inside a scroll box so the keyboard never hides fields.
- Focus starts on Username; Enter goes to the next field, then submits.
- States: loading (`login.submitting`, fields disabled); field errors `validation.username` / `validation.password`, or the
  API's field errors, under each field;
  banner for invalid credentials, network or server error, and session expired.
- **Delphi clients only:** a link **Server settings** below the button shows the input **Server address** (decision
  0002: the phone needs the PC's LAN address). Saved on the device. Angular takes the address from its configuration.

### 4.2 Task list, desktop

```
+ TaskManager [#List#| Board] ---------------------------- maria [Sign out] +
  Search            Status       Priority     Sort by
  [______________]  [All     v]  [All     v]  [Newest first   v]  [+ New task]
  Date            From               To
  [Created  v]    [___________ #]    [___________ #]   23 tasks     [Report]
  +----------------------------------------------------------------------+
  | Description       Priority   Status    Created   Finished   Actions   |
  | Prepare the demo  [^ High]   [o Doing] 26 Dec..  -   [Complete] E  D  |
  +----------------------------------------------------------------------+
                      [Previous]  Page 1 of 3  [Next]
```

- Search shows `list.searchHint` as placeholder (both layouts), in addition to its label.
- Page padding 24, gap 16. Selects 160 (status, priority) and 220 (sort); search fills. Second row, 8 under the first:
  the period (4.12), **Clear filters**, the task count and **Report**; the last three in line with the field boxes.
- The table is a surface panel with elevation-flat and a fixed header row (`font-label` bold, muted). It scrolls
  vertically; no horizontal scroll.
- Sorting is only through **Sort by** (no clickable headers), so phone and desktop behave the same. Options: section 6,
  `sort.*`, sent as `sortBy` / `sortDirection` (contract 4.1).
- **Clear filters** is a text link after **To**, shown only when search or a filter is active or a date is filled.

### 4.3 Task list, phone

```
+ TaskManager [#List#|Board] [logout]+
| Search [______________]            |
| [Filters (2)] [R]        23 tasks  |
|  (open: Status, Priority, Sort by, |
|   Date, From | To, Clear filters)  |
| +--------------------------------+ |
| | Prepare the demo               | |
| | [o Doing] [^ High]             | |
| | Created 26 Dec 2026            | |
| | [Complete]               E   D | |
| +--------------------------------+ |
|      [<]  Page 1 of 3  [>]         |
+------------------------------------+
| [          + New task            ] |  fixed bottom bar, 68 high
+------------------------------------+
```

- Padding 16. **Filters** (secondary) expands / collapses the panel under it; the number counts active status and
  priority filters and the period (4.12), and is omitted when zero.
- Search, filters, cards and paging scroll together; app bar and bottom bar are fixed.
- States: as in 3.8, inside the scroll area. The bottom bar stays visible.

### 4.4 Task editor (create and edit)

```
Desktop: dialog 480                       Phone: full screen
+----------------------------------+      + [<-] New task --------------+
| New task                         |      | Description [___________]   |
| Description [__________________] |      |                      12/100 |
|                           12/100 |      | Priority    [Low        v]  |
| Priority    [Low             v]  |      |                             |
| Status      [o To do]            | edit |                             |
| Created ... | Finished ...       | edit +-----------------------------+
|                [Cancel]  [Save]  |      | [  Cancel  ]  [   Save    ] |
+----------------------------------+      +-----------------------------+
```

- Fields: Description (required, trimmed, max 100), Priority (default Low), Status (edit only, read-only chip).
- **Save** never changes the status, because `PUT` does not (contract 4.4). The status is changed with the action on the
  task row or card, and with **Move back**.
- Edit shows `Created {date}` and `Finished {date}` (`-` if none), read only, `font-caption` muted. No ID field.
- Enter saves; Esc / back / Cancel closes without asking.
- Phone: content in a scroll box aware of the virtual keyboard; Save and Cancel in a bottom bar, equal widths.
- States: opening an existing task loads it with `GET /tasks/{id}` (spinner), so an old list does not
  overwrite another user's change; saving shows
  `editor.saving` and disables the form; API field errors appear under their field, other errors in an error banner and
  the typed data stays. Task not found: close, error toast `error.notFound`, reload. If loading the task fails for another
  reason: close, error toast with the API message or `error.network`, list unchanged.

**Move back** (Doing > To do, `PATCH /tasks/{id}/status` with 0). Edit mode, Doing task, with unsaved edits:

```
Desktop                                   Phone
| Priority    [Low             v]  |      | Priority    [Low        v]  |
| Status      [o Doing] [Move back]|      | Status [o Doing] [Move back]|
| Save your changes before moving  |      | Save your changes before    |
| the task back.                   |      | moving the task back.       |
| Created ... | Finished ...       |      | Created ... | Finished ...  |
```

- Secondary button, width 128, padding 12, 8 to the right of the status chip. Shown only in edit mode when the loaded
  status is Doing; otherwise it is absent, not disabled.
- Disabled while there are unsaved edits (description or priority differ from the loaded task), so that they are not lost.
  Only then, `editor.moveBackHint` is shown below it (`font-caption` muted). Undoing the edits enables it again.
- No confirmation: **Start** undoes it.
- While it runs: text `editor.movingBack`, the whole form and Save / Cancel disabled, the editor cannot be closed.
- Success: the editor closes, toast `toast.status` (`Task moved to To do.`), current page reloads.
- 409 (another user changed the status first): the editor closes, error toast with the API message, list reloads.
- 404: the editor closes, error toast `error.notFound`, list reloads.
- 500 or network error: the editor stays open and enabled, error banner with the API message or `error.network`.

### 4.5 Delete confirmation and toasts

Same dialog on desktop and phone (3.6, 3.7). On Android the back button closes, in order: date picker, dialog, editor, Report screen
(4.10), filter panel; on the list it sends the app to the background.

### 4.6 Board, desktop

```
+ TaskManager [ List |#Board#] ----------------------------------- maria [Sign out] +
  Search                                    Priority     Sort by
  [______________________________________]  [All     v]  [Newest first   v]  [+ New task]
  Date            From               To
  [Created  v]    [___________ #]    [___________ #]                          23 tasks      [Report]
  +------------------------+   +------------------------+   +------------------------+
  | [o To do]  12          |   | [o Doing]  3           |   | [v Done]  8            |
  | +--------------------+ |   | +--------------------+ |   | +--------------------+ |
  | | Prepare the demo   | |   | | Fix the login      | |   | | Write the README   | |
  | | [^ High]      E  D | |   | | [- Medium]    E  D | |   | | [v Low]       E  D | |
  | | Created 26 Dec 2026| |   | | Created 26 Dec 2026| |   | | Finished 27 Dec .. | |
  | |          [ Start ] | |   | | [Move back][Compl.]| |   | | [Reopen]           | |
  | +--------------------+ |   | +--------------------+ |   | +--------------------+ |
  | [     Load more      ] |   |                        |   |                        |
  +------------------------+   +------------------------+   +------------------------+
```

- Page padding and toolbar as in 4.2, without **Status**: **Search** takes its room. **Clear filters** as in 4.2.
- The task count is the sum of the three totals; it is empty until all three are known.
- Three equal columns, gap 16: about 314 wide at 1024, 389 from 1248 on (so at 1366 and wider; content max 1200).
  On the web the page keeps the width of its scrollbar free, so the columns can be about 5 narrower at 1024.
- The columns fill the height under the toolbar; each body scrolls on its own and the page does not. A column is never
  lower than its header and one card; in a lower window the page scrolls.

### 4.7 Board, phone

```
+ TaskManager [List|#Board#] [logout]+
| Search [______________]            |
| [Filters (1)] [R]        23 tasks  |
|  (open: Priority, Sort by, Date,   |
|   From | To, Clear filters)        |
|  To do (12)   Doing (3)   Done (8) |
|  ==========                        |
| +--------------------------------+ |
| | Prepare the demo               | |
| | [^ High]                 E   D | |
| | Created 26 Dec 2026            | |
| |                 [    Start   ] | |
| +--------------------------------+ |
| [            Load more           ] |
+------------------------------------+
| [          + New task            ] |
+------------------------------------+
```

- One column at a time, chosen with the tabs (3.14). No column panel or header: the tab is the header. The states and
  **Load more** of 3.12 apply to the column shown.
- As in 4.3, search, filters, tabs, cards and **Load more** scroll together; app bar and bottom bar are fixed.
- The board opens on To do. The tab stays as chosen, also after a status change; creating a task selects To do, where it
  is.
- No swipe between tabs and no drag: status changes only with the card buttons (and the editor).
- Crossing 1024 keeps the loaded tasks: nothing is reloaded.

### 4.8 Moving cards by drag (desktop)

Web from 1024 wide, FMX on Windows from 1024 wide, and VCL. Never FMX on Android (a wide tablet uses the buttons). On a touch
screen the web starts a drag only after a press of 300 ms, so that swiping still scrolls.

| Moment | Behaviour |
|---|---|
| Start | Press on a card, outside its buttons, and move 5. Cursor grab / grabbing (FMX and VCL have neither: hand over a card that can be dragged, four arrows during the drag). A busy card cannot be dragged, and until a dragged move ends (answer and reload) no other card can. |
| Lifted | A copy of the card follows the pointer: same size, 2 border primary, no shadow. Its place in the source column stays as an empty slot (1 dashed border-strong, radius-md). |
| Allowed column | The next status, forward or back (contract 3.4). The whole panel, header included, gets a 2 dashed primary border; under the pointer also fill primary-subtle. |
| Refused column | Two steps away (To do and Done, either way): no highlight, cursor not-allowed, and its header shows `board.dropRefused` (`font-label` muted) instead of the total, for the whole drag and not only while the pointer is over it. |
| Drop on an allowed column | The card goes to the **top** of that column, which scrolls to the top; totals change by one; the card shows the buttons of the new status, busy. The status is sent. |
| Drop anywhere else | The card returns. Nothing is sent. |
| Escape, window loses focus or narrows below 1024, or the system takes the touch over | The drag is cancelled: the card returns, nothing is sent. |
| Auto-scroll | None: the whole column is the target and the three are always on screen. |
| Success | Toast `toast.status`; the columns reload and the card takes its place in the sort order. If that is beyond what the column has loaded, it is not shown (the total includes it). If the reload fails, it stays at the top of the new column. |
| 409 | Card back, totals restored, error toast with the API message; columns reload, which shows where another user put it. |
| 404 | Card back, error toast `error.notFound`; columns reload, which removes it. |
| 500 or network error | Card back to its place, totals restored, error toast with the API message or `error.network`. No reload. |

There is no order by hand: where a card is dropped inside a column does not matter. A drag of a card that does not hold
the keyboard focus never moves it; when the dragged card holds it, the focus stays with that task (its status button in
the new column, or where it was after a cancel or a rollback), as in 4.9.
There is no drag by keyboard: the card buttons do the same.

### 4.9 Board behaviour

- Search, Priority, Sort by and the period apply to the three columns: each goes back to its first 20, scrolled to the top. The API
  has no sort by finished date, so Done is sorted like the others.
- After a successful status change, create, edit or delete, and after a 409 or 404, **all three** columns reload. Each keeps its
  scroll position and asks in one call for as many pages of 20 as it had loaded, up to 100 tasks (contract 4.1); a column
  that had more goes back to 100.
- A late answer never overwrites a newer one, column by column.
- Changes of other users are handled as in the list (section 1): 409 and 404 show the toast and reload.
- Screen reader (web): no new live region. Every result is a toast, which is already announced, and the task count
  announces the total after a search or filter.

Keyboard focus:

| After | Focus goes to |
|---|---|
| Status button, or **Move back** in the editor | The status button of the new status (**Start**, **Complete** or **Reopen**) of that task, scrolled into view. Phone: **New task**, as the task left the tab. |
| Edit | **Edit** of that task; **New task** if it is no longer shown. |
| Create, delete, **Try again**, **Clear filters** | **New task**. |
| Failed status change | Where it was. After a 409 on the board the card changes column, so **Edit** of that task. |
| **Load more** | Stays on it; **New task** when it goes away. |

### 4.10 Report screen

A screen of its own inside the signed-in area, over the task screen, which keeps its state underneath and cannot be
reached while covered. No preview of the PDF, table or totals: only the options.

```
Desktop                                              Phone
+ [<-] Task report ------------------------------+   + [<-] Task report ------------+
|          +--------------------------------+    |   | One PDF with every task that |
|          | One PDF with every task that   |    |   | matches, up to 1000.         |
|          | matches, up to 1000.           |    |   | Search                       |
|          | Search                         |    |   | [__________________________] |
|          | [____________________________] |    |   | Status        Priority       |
|          | Status          Priority       |    |   | [All      v]  [All       v]  |
|          | [All        v]  [All        v] |    |   | Sort by                      |
|          | Sort by                        |    |   | [Newest first             v] |
|          | [Newest first               v] |    |   | Date                         |
|          | Date                           |    |   | [Finished                 v] |
|          | [Finished                   v] |    |   | From          To             |
|          | From            To             |    |   | [01/12/2026x] [31/12/2026x]  |
|          | [01/12/2026 x #][31/12/2026 x#]|    |   | Time zone                    |
|          | Time zone                      |    |   | [America/Sao_Paulo (UTC.. v] |
|          | [America/Sao_Paulo (UTC-03.. v]|    |   | [banner: error]              |
|          | [banner: error]                |    |   |     (o) [Cancel] [Generate..]|
|          |   (o) [Cancel] [Generate PDF]  |    |   +------------------------------+
|          +--------------------------------+    |
+------------------------------------------------+
```

**Layout.** One column, the same order in both layouts, gap 16, in a scroll box aware of the virtual keyboard.

- Desktop: card (surface, elevation-flat, radius-lg, padding 24), at most `width-dialog`, centered horizontally, space-5
  from the app bar. Phone: no card, background surface, padding 16.
- `report.hint` (`font-label`, muted), **Search**, **Status** and **Priority** (two equal halves, gap 16, also on the
  phone), **Sort by**, **Date**, **From** and **To** (two equal halves, gap 16), **Time zone**, banner, actions.
- Actions, right aligned: **Generate PDF** (primary, width 160). While generating, a 20 spinner and **Cancel**
  (secondary) appear to its left, so nothing moves under the pointer.

**Options.** The same inputs, selects, labels and option texts as the task screen.

- Filled on every opening from the task screen: the text of **Search**, Status, Priority, Sort by, Date, From and To.
  From the board, Status is **All**. The period behaves as in 4.12; there is no **Clear filters** here.
- Changes here apply to the report only: the list and the board keep their own, and nothing is remembered.
- **Time zone** starts as the zone of the machine. It sets the dates in the PDF and where the days of the period begin and
  end, not anything on screen: with another zone the PDF may hold a task more or less than the list for the same dates.

**Time zone list.** One select with every zone, sorted by name. The value is the zone name, sent as the contract says.

- Option text `report.zoneOption`, for example `America/Sao_Paulo (UTC-03:00)`: the name first, so that typing it jumps
  to it (in the FMX client on Windows a letter jumps by first letter only, section 7); the offset is today's and comes with the list (per contract). Without one, the name alone, in all three clients.
- If the machine's zone is unknown or not in the list, `UTC` is selected, with `report.zoneNotFound` below (`font-caption`
  muted) until the user chooses.
- If the list comes from the API (per contract), the field is disabled and shows the machine's zone until it arrives. If
  it fails, it stays enabled with the machine's zone and `UTC`; the next opening asks again.

**States.**

| State | Behaviour |
|---|---|
| Ready | All fields enabled, no banner. |
| Generating | Button reads `report.generating` and does nothing but keeps the focus; fields disabled; spinner and **Cancel** shown; banner removed. |
| Cancel | The call is abandoned and a late answer ignored. Back to Ready, no message. |
| Success | The PDF opens; toast `toast.report`; options kept, ready to generate again. |
| Period in error (4.12) | The message under the two dates, also on opening. **Generate PDF** makes no request and puts the focus on the first date in error. |
| More than 1000 tasks | Error banner with the API message. Options kept, to filter more. |
| Field error from the API | Under its field (3.2). Any other 400 or a 500: error banner with the API message or `error.generic`. |
| Network failure or timeout | Error banner `error.network`. **Generate PDF** tries again. |
| Session expired | As everywhere (section 1): login screen with `login.sessionExpired`; the report is discarded. A renewal is not visible. |
| No app opens a PDF (Delphi clients) | Error banner `report.noViewer`. |
| The viewer could not be started (Delphi clients) | Error banner `error.generic`. **Generate PDF** tries again. |
| Browser blocked the new tab (web) | Warning banner `report.blocked` with a link `report.openPdf` to the same PDF; no toast. |

A banner stays until the next **Generate PDF** or a change of option, and is scrolled into view.

**Back and Escape.**

| Input | Ready | Generating |
|---|---|---|
| **Back** in the app bar, browser Back (web) | Returns to the task screen | Cancels and returns |
| Escape, Android back | Returns to the task screen | Cancels and stays |

With a select list or a calendar open, Escape closes only that. Returning reloads nothing.

**Keyboard and focus.**

- Tab order: **Back**, Search, Status, Priority, Sort by, Date, From, To, Time zone, **Cancel** (when shown),
  **Generate PDF**.
- Enter in **Search**, on a date field or on a closed select generates. On an open list it picks; on **Back** and **Cancel** it presses
  them. A held Enter or a double click counts once.

| After | Focus goes to |
|---|---|
| Opening the screen | Desktop: **Search**. Phone: **Back**, so that the keyboard does not open. |
| **Generate PDF**, success, **Cancel**, error | **Generate PDF** |
| Field error from the API | That field |
| Blocked tab (web) | **Open PDF** |
| Returning to the task screen | **Report** |

**Screen reader.** The title is the heading of the screen; every control is named by its label (**Back** by
`action.back`). `report.generating` is announced as a status, a banner as an alert; the spinner is hidden from it. The
toast is announced already.

### 4.11 Report PDF

Made by the API, so it looks the same from every client. A4 portrait (595 x 842 pt), margins 36 pt, printable width
523 pt. Font **Arial**, regular and bold (part of Windows Server, 10 and 11), embedded in the file. A character that
Arial lacks may show as a box.

```
+--------------------------------------------------------------------+
| Task report                                            TaskManager |
| Generated 28 Dec 2026, 14:05 by maria  |  Time zone: America/S...  |
| Status: All  |  Priority: All  |  Sort by: Newest first            |
| ------------------------------------------------------------------ |
| Total: 23 tasks                                                    |
| Status: To do 12  |  Doing 3  |  Done 8                            |
| Priority: Low 5  |  Medium 11  |  High 7                           |
|                                                                    |
| Description       Priority  Status  Created          Finished      |
| ------------------------------------------------------------------ |
| Prepare the demo  High      Doing   26 Dec 2026,     -             |
|                                     09:10                          |
| ------------------------------------------------------------------ |
|                            Page 1 of 3                             |
+--------------------------------------------------------------------+
(the sketch is narrower than the page: the generation line, and a date with its time, fit on one line)
```

| Part | Font | Color | Text |
|---|---|---|---|
| Title | 18 bold | color-text | `Task report`, and `TaskManager` (10 regular, color-text-muted) at the right |
| Generation line | 9 | color-text-muted | `Generated {date} by {user}  \|  Time zone: {zone}`. Wraps. |
| Filters line | 9 | color-text | `Status: {..}  \|  Priority: {..}  \|  Sort by: {..}`, plus `  \|  {Created or Finished}: {period}` when a date is given, then `  \|  Search: "{text}"` when there is a search. Wraps. |
| Rule | 0.5 line | color-border-strong | |
| Summary | total 11 bold, the rest 9 | color-text | `Total: {count}` (`1 task` / `{count} tasks`), then a line by status and one by priority, zeros included |
| Table header | 9 bold | color-text-muted on color-background | Labels `list.column*`; 0.5 line color-border-strong below |
| Cells | 9 | color-text; Priority and Status in their `color-priority-*` / `color-status-*` | The words of section 5; `-` when not finished |
| Row divider | 0.5 line | color-border | |
| Footer, every page | 8 | color-text-muted | `Page {page} of {total}`, centered |

Priority and status are words, so the page reads the same in black and white. No chips or icons.

| Column | Width (pt) |
|---|---|
| Description | 239 |
| Priority | 52 |
| Status | 48 |
| Created | 92 |
| Finished | 92 |
| **Total** | **523** |

- `{period}` (contract 4.8): `1 Dec 2026 to 31 Dec 2026`; `1 Dec 2026` when both are that day; `from 1 Dec 2026` with
  From only; `up to 31 Dec 2026` with To only. `d MMM yyyy`, the days as chosen (they are days of the report's zone, so they
  are not converted). No date, no part.
- Text left aligned, cell padding 4, line height 11. Only the description wraps, never cut: by words, and inside a word
  longer than the line. 100 characters take 2 to 4 lines, and the row grows with them.
- The table header repeats on every page. A row is never split across pages. Title, filters and summary are on page 1
  only.
- Dates are `d MMM yyyy, HH:mm` with English month names (the editor's format, 3.5), in the chosen time zone, so that the
  choice can be seen.
- No tasks: title, lines and summary (zeros), then `No tasks match these filters.` in place of the table, header
  included; `Page 1 of 1`.
- The rows follow the sort chosen.

### 4.12 Period filter

Tasks by the day they were created or finished, for example those finished in December. One period, on the list, the
board and the Report screen.

```
Desktop, second toolbar row
  Date            From               To
  [Finished v]    [01/12/2026 x #]   [31/12/2026 x #]   Clear filters      6 tasks     [Report]

From after To
  [Finished v]    [20/12/2026 x #]   [01/12/2026 x #]   Clear filters      2 tasks     [Report]
                  (!) End date must not be before the start date.

Phone, end of the Filters panel
| Date                               |
| [Finished                       v] |
| From              To               |
| [01/12/2026   x]  [31/12/2026   x] |
| Clear filters                      |
```

**Place.** The first toolbar row is full, so the period starts the second one.

| Option | Verdict |
|---|---|
| Three fields in the second row | **Chosen.** Fits the VCL minimum window: of 852, 128 + 16 + 152 + 16 + 152 for the fields, then 16 + 96 **Clear filters**, 16 + 108 count, 16 + 136 **Report**. The values are always visible and no new kind of component is needed. The list starts 24 lower (the row is 68 high, not 44). |
| A **Period** button that opens a panel | No height, but a panel with date controls in three clients, another layer for focus, Escape and back, and a summary on the button to say what is applied. |
| Fields in the first row | Overflows: at 1024 **Search** is 236 and the three fields need 464. |

The count takes what is left and ends space-4 before **Report**; **Clear filters** takes the width of its text. The
board has the same second row. On the phone the three fields close the **Filters** panel: **Date** full width, **From**
and **To** side by side (space-3).

**Fields.** **Date** (`period.field`): select with `list.columnCreated` (default) and `list.columnFinished`. **From** and
**To**: date fields (3.16), each optional. Days are whole and both ends count, in the zone of the machine (on the Report
screen, the zone chosen there), contract 4.1.1. The four parameters are sent only when at least one date is filled.

| Case | Behaviour |
|---|---|
| Only From / only To | From that day on / up to that day. The same day in both: that day. |
| Neither | No period. Changing **Date** alone does nothing. |
| When it applies | 400 ms after the last change of From or To (typing goes through other dates, so it waits as Search does); at once on Enter, on a clear button, and on a change of **Date** with a date filled. Enter also loads again when nothing changed, as in **Search**, for example after a failure. Back to page 1; on the board, the first 20 of each column. |
| Date half typed | Incomplete, or a year below 1000: nothing is applied and nothing is said; the last period stays. (Web: `validity.badInput` tells an incomplete date from an empty one.) |
| Date outside 2000 to 2099 | That field in error, `validation.periodStart` or `validation.periodEnd` under the two. No request; the last period stays. |
| From after To | Both fields in error and `validation.periodOrder` under them, from **From** to the end of **To** (`font-caption` `color-danger` with the `error` icon; the list moves 20 down). It appears when the wait ends and goes as soon as the two agree. **No request** for it: the last valid period stays applied, also when search, filters or sorting change. |
| Zone not known | The machine gives no zone name, or the API refuses it: the client uses `UTC` (contract 4.1.1) and shows `period.utcDays` under the dates (`font-caption` muted) while a period is applied. Not on the Report screen, which has its own list. |
| **Clear filters** | Empties From and To, puts **Date** back to **Created** and removes the error, with search, status and priority. A date filled, valid or not, is enough to show it. |
| Phone **Filters** button | An applied period counts 1, with one date or two. |
| Nothing matches | `noResults.title` / `noResults.message` (3.8). By **Finished** with Status **To do** or **Doing**, the message is `period.onlyDone`. |
| Board by **Finished**, with a date | **To do** and **Doing** show 0 and `period.onlyDone` in place of their cards. The columns stay, and on the phone the tab does not change. |
| **Reopen** by **Finished** | The task has no finish date any more, so it leaves the list, or the board: the toast says where it went. Focus as for any task no longer shown. |
| Switch view, sign out | Kept on a switch of view. Where the other view has fields of its own (FMX, VCL), a date half typed or impossible (31/02) is dropped, and that end has no limit: what is on screen is what is applied. Reset at sign out and restart, as the other filters. |
| **Report** | The Report screen takes Date, From and To as on screen, also when still waiting or wrong (4.10). A date half typed or impossible goes as empty. |

**Keyboard and screen reader.**

- Tab order follows the reading order. Desktop: Search, Status, Priority, Sort by, **New task**, Date, From, To,
  **Clear filters**, **Report**. Phone: the three period fields come after **Sort by**.
- Filling a date never moves the focus.
- The three fields are a group named `period.label`; each is named by its label. The error is tied to both fields, which
  are marked invalid, and is announced as an alert.

## 5. Status and priority values

| Value | Status | Priority |
|---|---|---|
| 0 | To do | Low |
| 1 | Doing | Medium |
| 2 | Done | High |

## 6. UI texts

All clients use exactly these texts, one constant per key: Angular `UI_TEXTS` (`shared/ui-texts.ts`), Delphi
`UI.Texts.pas` (key `login.submit` = `STextLoginSubmit`). `{x}` is replaced at run time. Use only plain ASCII
punctuation. Error messages returned by the API are shown as received; the texts below are for the client's own checks and
as fallbacks.

| Key | Text |
|---|---|
| app.title | TaskManager |
| login.subtitle | Sign in to manage your tasks |
| login.username | Username |
| login.password | Password |
| login.submit | Sign in |
| login.submitting | Signing in... |
| login.invalid | Invalid username or password. |
| login.sessionExpired | Your session has expired. Please sign in again. |
| login.serverSettings (Delphi clients) | Server settings |
| login.serverAddress (Delphi clients) | Server address |
| appBar.signOut | Sign out |
| list.search | Search |
| list.searchHint | Search by description |
| list.status | Status |
| list.priority | Priority |
| list.sort | Sort by |
| list.all | All |
| list.filters | Filters |
| list.filtersActive | Filters ({count}) |
| list.clearFilters | Clear filters |
| list.newTask | New task |
| list.countOne | 1 task |
| list.count | {count} tasks |
| list.loading | Loading tasks... |
| list.columnDescription | Description |
| list.columnPriority | Priority |
| list.columnStatus | Status |
| list.columnCreated | Created |
| list.columnFinished | Finished |
| list.columnActions | Actions |
| list.noDate | - |
| sort.newest | Newest first |
| sort.oldest | Oldest first |
| sort.priorityHigh | Priority: high to low |
| sort.priorityLow | Priority: low to high |
| sort.description | Description: A to Z |
| status.todo | To do |
| status.doing | Doing |
| status.done | Done |
| priority.low | Low |
| priority.medium | Medium |
| priority.high | High |
| action.start | Start |
| action.complete | Complete |
| action.reopen | Reopen |
| action.edit | Edit |
| action.delete | Delete |
| action.editTask | Edit "{description}" |
| action.deleteTask | Delete "{description}" |
| action.close | Close |
| action.back | Back |
| paging.previous | Previous |
| paging.next | Next |
| paging.position | Page {page} of {total} |
| paging.label | Pages |
| card.created | Created {date} |
| card.finished | Finished {date} |
| editor.titleNew | New task |
| editor.titleEdit | Edit task |
| editor.loading | Loading task... |
| editor.description | Description |
| editor.priority | Priority |
| editor.status | Status |
| editor.counter | {count}/100 |
| editor.save | Save |
| editor.saving | Saving... |
| editor.cancel | Cancel |
| editor.moveBack | Move back |
| editor.movingBack | Moving back... |
| editor.moveBackHint | Save your changes before moving the task back. |
| delete.title | Delete task? |
| delete.message | "{description}" will be permanently deleted. This cannot be undone. |
| delete.confirm | Delete |
| delete.deleting | Deleting... |
| delete.cancel | Cancel |
| empty.title | No tasks yet |
| empty.message | Create your first task to get started. |
| noResults.title | No tasks found |
| noResults.message | Try another search or clear the filters. |
| loadError.title | Could not load tasks |
| loadError.retry | Try again |
| toast.created | Task created. |
| toast.updated | Task updated. |
| toast.deleted | Task deleted. |
| toast.status | Task moved to {status}. |
| validation.username | Enter your username. |
| validation.password | Enter your password. |
| validation.descriptionRequired | Description is required. |
| validation.descriptionLength | Description must be at most 100 characters. |
| validation.descriptionControl | Description must not contain control characters. |
| validation.serverAddress | Enter a valid address, for example http://192.168.0.10:9000 |
| validation.serverAddressSecure (FMX only) | Enter a valid https address, for example https://tasks.example.com |
| error.network | Cannot reach the server. Check your connection and try again. |
| error.notFound | This task no longer exists. |
| error.generic | Something went wrong. Please try again. |
| view.label | View |
| view.list | List |
| view.board | Board |
| board.columnLabel | {status}: {count} (`{count}` is `list.countOne` or `list.count`) |
| board.tab | {status} ({count}) |
| board.loadMore | Load more |
| board.loadingMore | Loading... |
| board.emptyColumn | No tasks |
| board.dropRefused | Move to Doing first. |
| list.report | Report |
| report.title | Task report |
| report.hint | One PDF with every task that matches, up to 1000. |
| report.timeZone | Time zone |
| report.zoneOption | {zone} (UTC{offset}) |
| report.zoneNotFound | Your time zone was not found. Choose it in the list. |
| report.generate | Generate PDF |
| report.generating | Generating... |
| report.cancel | Cancel |
| report.blocked (Angular only) | Your browser blocked the new tab. |
| report.openPdf (Angular only) | Open PDF |
| report.noViewer (Delphi clients) | No app on this device can open a PDF. Install a PDF viewer and try again. |
| toast.report | Report generated. |
| period.label | Period (name of the group, for screen readers) |
| period.field | Date |
| period.from | From |
| period.to | To |
| period.clearFrom | Clear From date |
| period.clearTo | Clear To date |
| period.onlyDone | Only Done tasks have a finish date. |
| period.utcDays | Days are in UTC: your time zone was not recognized. |
| validation.periodStart | Start date must be a valid date from 2000-01-01 to 2099-12-31. |
| validation.periodEnd | End date must be a valid date from 2000-01-01 to 2099-12-31. |
| validation.periodOrder | End date must not be before the start date. |

The options of **Date** are `list.columnCreated` and `list.columnFinished`. The fixed texts inside the PDF (4.11) are
constants of the API, not of the clients.

## 7. Mapping to Angular, FMX and VCL

| Item | Angular | FMX | VCL |
|---|---|---|---|
| Tokens | `src/styles/_tokens.scss`, `:root` custom properties | `Frontend/DelphiShared/Source/UI/UI.Theme.pas` constants | `Frontend/DelphiShared/Source/UI/UI.Theme.pas`, the same as FMX |
| Texts | `shared/ui-texts.ts` | `Frontend/DelphiShared/Source/UI/UI.Texts.pas` | `Frontend/DelphiShared/Source/UI/UI.Texts.pas`, the same as FMX |
| Button, icon button | `shared/` component or class on `<button>` | frame: `TRectangle` (`CanFocus`, Enter / Space) + `TText` / `TPath` | native `TButton`, owner-drawn (`UI.Button`) |
| Input | `<input>` with CSS | `TRectangle` + `TEdit` (`StyleLookup = 'transparentedit'`), `MaxLength` | frame: `TEdit` with no border over a painted box (`UI.Input`) |
| Select | native `<select>` | `TComboBox`, styled in the shared `TStyleBook` | `TComboBox` (`csDropDownList`), closed field painted (`UI.Select`) |
| Date field (3.16) | native `<input type="date">` with `min` and `max`, in a box with our clear button over it; the calendar icon and picker are the browser's (under 1024 the icon is hidden while there is a date) | `TDateEdit` (`IsEmpty`) in a painted box like the other fields; Android: the native date dialog, which has no "clear", hence our button; Windows: typing and drop-down calendar; Delete is added by the client | `TCalendarPicker` (`Vcl.WinXCalendars`, standard VCL: it can be empty; `MinYear` / `MaxYear`), painted as the select by overriding `Paint`, `TextHint` empty. Not `TDateTimePicker`: unchecked it still shows a date, and its frame cannot be painted |
| Chips | `app-status-chip`, `app-priority-chip` | frames: `TRectangle` (`XRadius` = height / 2) + `TPath` + `TText` | `TPaintBox` + `UI.Drawing.DrawChip` |
| Table / cards | `<table>` / list of cards (media query) | `TVertScrollBox` with one frame per task (row frame and card frame) | `TScrollBox` with one `UI.TaskRow` frame per task; no cards |
| View switch | two buttons with `aria-pressed` in the app bar | two button frames; `TRectangle.Corners` for the joined look | two native `TButton`, owner-drawn as segments (`UI.Button`) |
| View choice | `localStorage` | `ISettings` (settings ini) | `ISettings`, the same as FMX |
| Board columns | three `<section>` with `<h2>` and `<ul>`; tabs by media query | three panels, each a `TVertScrollBox`; below 1024 the content of the column of the tab moves into the page scroll (no nested scroll) | three `Views.BoardColumn` frames, each with a `TScrollBox`; no tabs |
| Board card | own component, same buttons and facades as the list | own frame (`UI.BoardCard`): it shares no part with the row layout | own frame (`UI.BoardCard`) |
| Drag and drop | `@angular/cdk/drag-drop`: one `cdkDropList` per column, not connected, so the empty slot stays in the source (`cdkDropListSortingDisabled`, auto-scroll disabled); the target column is found by the pointer position, header included; `cdkDragStartDelay` for touch. Escape and blur are not built in: the drag is forgotten and released through `DragDropRegistry.pointerUp` (@docs-private: check on CDK upgrades) | RTL / FMX only: mouse capture on the card, a bitmap of the card as the copy, hit test of the column rectangles; `crNo`; Escape handled before what `Views.Main` closes; any other mouse button cancels the drag; FMX turns a cancelled mouse mode (`WM_CANCELMODE`) into a left button up, so the card is dropped where it is: accepted, no Windows API in the client | a control of the board holds the mouse capture and draws a bitmap of the card (`PaintTo`) as the copy; hit test of the column rectangles; `Screen.Cursor` `crNo` / `crSizeAll`; Escape, any other button, lost capture, `WM_CANCELMODE` and window deactivation cancel the drag |
| Text | CSS | `TText` (or `TLabel` with `StyledSettings` cleared); ellipsis with `Trimming` | `TLabel` (`ShowAccelChar = False` for what the user typed); ellipsis with `EllipsisPosition` |
| Dialog | native `<dialog>` + `showModal()`; `::backdrop` = scrim | overlay `TLayout`: scrim `TRectangle` + centered panel (not `TDialogService`) | translucent `TPanel` scrim + frame above it (not `TForm.ShowModal`) |
| Phone editor | the same form component, full screen under 1024 | the same editor frame, aligned `Client` | none (desktop only) |
| Report screen | child route `tasks/report`: the task page stays alive and `inert` under it, so its scroll is kept | `Views.Report` frame in `Views.Home`, over the task screen | `Views.Report` frame, the same way |
| Time zone list | native `<select>`: typing jumps by name; phones show the system picker | `TUISelect`: native picker on Android; on Windows the drop-down, where a letter jumps by first letter only | `TUISelect`: typing jumps by name (`TComboBox.AutoComplete`) |
| Machine's zone | `Intl.DateTimeFormat().resolvedOptions().timeZone` | per decision 0012 | per decision 0012 |
| Open the PDF | `Blob` URL and `window.open` (without `noopener`, which always returns null); revoke it on the next generation or at the end of the session, not on leaving the Report screen: the open tab may still save it | temporary file, a new name each time (a viewer may hold the last one); Windows `ShellExecute`, Android view intent with a `FileProvider` | temporary file, a new name each time; `ShellExecute` |
| Toast | toast service + component | frame on the main form + `TTimer` | frame + `TTimer` |
| Breakpoint | SCSS media query | form `OnResize`: `Width >= BreakpointDesktop` | none (minimum window 900 x 440) |
| Search delay | `debounceTime(400)` + `switchMap` | `TTimer` 400 ms + request sequence number | `TTimer` 400 ms + request sequence number |
| Calls off the UI | `HttpClient` | `TTask` + `TThread.Queue` | `TTask` + `TThread.Queue` |
| Keyboard / back | `keydown`, dialog `cancel` event | `OnKeyUp` (`vkReturn`, `vkEscape`, `vkHardwareBack`), `OnVirtualKeyboardShown` | `OnKeyDown` (Escape), `CM_DIALOGKEY` and `OnKeyDown` (Enter) |

Check early on a real Android screen: combo box styling, icon paths, two-line ellipsis, and that the app bar and bottom
bar stay clear of the system bars. For the board, try the drag first on each client (copy, Escape, refused column).
For the date field, try first: `TDateEdit` on Android and Windows (empty, clear, open again, typing) and
`TCalendarPicker` at 125% and 150% (height 44, empty, keyboard in the calendar).

## 8. Out of scope

Dark theme, animations beyond button feedback and spinner, infinite scroll, swipe gestures, page-size selector, bulk
actions, "discard changes?" prompt. On the board: order by hand inside a column, drag on the phone, on Android or by
keyboard, sort by finished date, work-in-progress limits, hiding or reordering columns. On the report: preview inside the
app, charts, CSV, e-mail, remembering the time zone. On the period: presets such as "this month" or "last 7 days" (each
needs a text, a rule for where it starts and tests in three clients, and two picks do the same), times of day, both
dates at once, remembering the period.
