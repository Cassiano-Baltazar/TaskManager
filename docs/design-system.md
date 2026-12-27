# TaskManager design system

**Status: Accepted** by the user on 2026-12-26

Single visual reference for the two clients: Angular (web) and Delphi 13 FMX (Windows + Android). Both have the same
features, layouts, tokens and texts. Light theme only. API behaviour is defined in `docs/api-contract.md`; where a screen
depends on it, this document says "per contract".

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
| Filter / sort | Change **Status**, **Priority** or **Sort by** | Applied at once, back to page 1. **Clear filters** resets search, status and priority (not sort). |
| Paging | **Previous** / **Next** | Same search, filters and sort; list scrolls to the top. |
| Create | **New task** > description, priority > **Save** | Editor closes, toast `toast.created`, list reloads. New task is To do (per contract). |
| Edit | **Edit** on a task > change > **Save** | Editor closes, toast `toast.updated`, current page reloads. |
| Change status | **Start** (To do > Doing) or **Complete** (Doing > Done) on the task | No confirmation. Toast `toast.status`, current page reloads. `finished` is set / cleared by the API. |
| Reopen | **Reopen** on a Done task | Done > Doing (contract 3.4). Same feedback as **Change status**; the API clears `finished`. |
| Move back | **Edit** on a Doing task > **Move back** in the editor | Doing > To do. No confirmation. Editor closes, toast `toast.status`, current page reloads. |
| Delete | **Delete** on a task > confirmation dialog > **Delete** | Toast `toast.deleted`, page reloads. |

General rules for every call:

- While it runs, the control that started it is disabled and shows progress; a second click does nothing.
- A status change answered with 409 (another user changed the task first): error toast with the API message, list reloads.
- A 404 on edit, status change or delete: error toast `error.notFound`, list reloads.
- A status change that fails with 500 or a network error: error toast with the API message or `error.network`, list
  unchanged. **Move back** uses the editor banner instead (4.4).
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
`#RRGGBB` is `$FFRRGGBB` (`TAlphaColor`). Sizes are CSS `px` = FMX logical units (dp on Android).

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
| color-primary | color-background | 6.08:1 | 3:1 | Focus ring (non-text) |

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
| height-app-bar | `--height-app-bar` | `HeightAppBar` | 56 |
| height-row | `--height-row` | `HeightRow` | 56 (desktop table row) |
| height-card | `--height-card` | `HeightCard` | 180 (phone task card) |
| width-dialog | `--width-dialog` | `WidthDialog` | 480 (maximum) |
| width-login | `--width-login` | `WidthLogin` | 360 (maximum) |
| size-icon | `--size-icon` | `SizeIcon` | 20 (14 inside chips) |
| width-content | `--width-content` | `WidthContent` | 1200 (maximum, centered) |
| breakpoint-desktop | (media query `1024px`) | `BreakpointDesktop` | 1024 |

No shadows: FMX `TShadowEffect` renders differently per platform and is slow in scrolling lists. CSS custom properties
do not work inside media queries, so the breakpoint is an SCSS variable in Angular.

### 2.5 Icons

Material Icons (Apache 2.0), 24x24 grid, copied as SVG path data: inline `<svg>` in Angular, `TPath.Data.Data` in FMX.
No icon font or library.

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

`TPath` scales the bounds of the glyph, not the 24x24 grid (`remove` would be stretched). The FMX icon helper must keep
the grid; check this and the path parsing with all icons on the first screen.

## 3. Components

All components are built from plain elements: own CSS in Angular (no component library), and `TRectangle` + `TText` +
`TPath` in FMX, so both render the same. Hover applies to desktop only. Focus (keyboard): 2 border in `color-primary`
(on filled buttons, a 2 ring outside the button). Disabled: 50% opacity, not clickable (in FMX set it once; disabled
controls may already be dimmed).

### 3.1 Button

Height 44, radius-md, horizontal padding 16, `font-label` bold, one line.

| Variant | Normal | Hover / pressed | Use |
|---|---|---|---|
| Primary | fill primary, text on-primary | fill primary-hover | Sign in, New task, Save, Try again |
| Secondary | fill surface, border border-strong, text primary (padding 12 in the task status action, so "Complete" fits in 96) | fill primary-subtle | Cancel, Filters, paging, Start / Complete / Reopen, Move back |
| Danger | fill danger, text on-primary | fill danger-hover | Confirm delete only |

Loading: the button is disabled and its text changes (`Signing in...`, `Saving...`, `Deleting...`, `Moving back...`).

Icon button: 44x44, icon 20 in `color-text-muted`, fill primary-subtle on hover / press. Always has a tooltip on desktop
and an accessible name (`aria-label` / `Hint`): Edit, Delete, Sign out, Close, Back. In Angular, the `aria-label` of Edit and
Delete includes the task (`action.editTask`, `action.deleteTask`), so a screen reader tells the rows apart.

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

Status action by status: To do = **Start**, Doing = **Complete**, Done = **Reopen**. Doing > To do is rarer, so its
button, **Move back**, is only in the task editor (4.4).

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
paging. Spinner: CSS ring / `TAniIndicator`, in `color-primary` where the platform allows.

### 3.9 Paging

Row under the list, centered: **Previous**, `paging.position`, **Next** (secondary; on phone icon buttons with the
chevrons). Disabled at the first / last page. Hidden when there is one page or none. Page size: 20, the contract default (no selector).
The total (`list.count`) is shown above the list.

### 3.10 App bar

Height 56, surface, bottom border color-border, padding 16. Left: `app.title` in `font-title`. Right: `user.userName`
from the login response (desktop only, muted) and **Sign out** (desktop: secondary button; phone: icon button). On the phone editor:
back icon button and the editor title.

## 4. Screens

Desktop layout: width >= 1024. Phone layout: width < 1024 (also narrow windows and tablets). Both clients switch on
resize without losing what was typed. Must work at 390 wide. Content is never wider than 1200 (centered).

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
- **FMX only:** a link **Server settings** below the button shows the input **Server address** (decision 0002: the phone
  needs the PC's LAN address). Saved on the device. Angular takes the address from its configuration.

### 4.2 Task list, desktop

```
+ TaskManager ------------------------------------------- maria [Sign out] +
  Search            Status       Priority     Sort by
  [______________]  [All     v]  [All     v]  [Newest first   v]  [+ New task]
  Clear filters                                        23 tasks
  +----------------------------------------------------------------------+
  | Description       Priority   Status    Created   Finished   Actions   |
  | Prepare the demo  [^ High]   [o Doing] 26 Dec..  -   [Complete] E  D  |
  +----------------------------------------------------------------------+
                      [Previous]  Page 1 of 3  [Next]
```

- Search shows `list.searchHint` as placeholder (both layouts), in addition to its label.
- Page padding 24, gap 16. Selects 160 (status, priority) and 220 (sort); search fills.
- The table is a surface panel with elevation-flat and a fixed header row (`font-label` bold, muted). It scrolls
  vertically; no horizontal scroll.
- Sorting is only through **Sort by** (no clickable headers), so phone and desktop behave the same. Options: section 6,
  `sort.*`, sent as `sortBy` / `sortDirection` (contract 4.1).
- **Clear filters** is a text link, shown only when search or a filter is active.

### 4.3 Task list, phone

```
+ TaskManager               [logout] +
| Search [______________]            |
| [Filters (2)]            23 tasks  |
|  (open: Status, Priority, Sort by, |
|   Clear filters, stacked)          |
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
  priority filters, and is omitted when zero.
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

Same dialog on desktop and phone (3.6, 3.7). On Android the back button closes, in order: dialog, editor, filter panel;
on the list it sends the app to the background.

## 5. Status and priority values

| Value | Status | Priority |
|---|---|---|
| 0 | To do | Low |
| 1 | Doing | Medium |
| 2 | Done | High |

## 6. UI texts

Both clients use exactly these texts, one constant per key: Angular `UI_TEXTS` (`shared/ui-texts.ts`), FMX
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
| login.serverSettings (FMX only) | Server settings |
| login.serverAddress (FMX only) | Server address |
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

## 7. Mapping to Angular and FMX

| Item | Angular | FMX |
|---|---|---|
| Tokens | `src/styles/_tokens.scss`, `:root` custom properties | `Source/UI/UI.Theme.pas` constants |
| Texts | `shared/ui-texts.ts` | `Source/UI/UI.Texts.pas` |
| Button, icon button | `shared/` component or class on `<button>` | frame: `TRectangle` (`CanFocus`, Enter / Space) + `TText` / `TPath` |
| Input | `<input>` with CSS | `TRectangle` + `TEdit` (`StyleLookup = 'transparentedit'`), `MaxLength` |
| Select | native `<select>` | `TComboBox`, styled in the shared `TStyleBook` |
| Chips | `app-status-chip`, `app-priority-chip` | frames: `TRectangle` (`XRadius` = height / 2) + `TPath` + `TText` |
| Table / cards | `<table>` / list of cards (media query) | `TVertScrollBox` with one frame per task (row frame and card frame) |
| Text | CSS | `TText` (or `TLabel` with `StyledSettings` cleared); ellipsis with `Trimming` |
| Dialog | native `<dialog>` + `showModal()`; `::backdrop` = scrim | overlay `TLayout`: scrim `TRectangle` + centered panel (not `TDialogService`) |
| Phone editor | the same form component, full screen under 1024 | the same editor frame, aligned `Client` |
| Toast | toast service + component | frame on the main form + `TTimer` |
| Breakpoint | SCSS media query | form `OnResize`: `Width >= BreakpointDesktop` |
| Search delay | `debounceTime(400)` + `switchMap` | `TTimer` 400 ms + request sequence number |
| Calls off the UI | `HttpClient` | `TTask` + `TThread.Queue` |
| Keyboard / back | `keydown`, dialog `cancel` event | `OnKeyUp` (`vkReturn`, `vkEscape`, `vkHardwareBack`), `OnVirtualKeyboardShown` |

Check early on a real Android screen: combo box styling, icon paths, two-line ellipsis, and that the app bar and bottom
bar stay clear of the system bars.

## 8. Out of scope

Dark theme, drag-and-drop board, animations beyond button feedback and spinner, infinite scroll, swipe gestures,
page-size selector, bulk actions, "discard changes?" prompt.
