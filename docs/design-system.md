# TaskManager design system

**Status: Accepted** by the user on 2026-12-26. The Kanban board additions of 2026-12-27 (mainly sections 3.11 to 3.14 and
4.6 to 4.9) follow decision 0008: scope by the user, screen details by ui-designer.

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
| Filter / sort | Change **Status**, **Priority** or **Sort by** | Applied at once, back to page 1. **Clear filters** resets search, status and priority (not sort). |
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
| Secondary | fill surface, border border-strong, text primary (padding 12 in the task status action, so "Complete" fits in 96) | fill primary-subtle | Cancel, Filters, paging, Start / Complete / Reopen, Move back, Load more |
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

### 3.11 View switch (List / Board)

In the app bar, on the task screen only (not on the login, nor in the phone editor, whose app bar shows back and title).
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
| Search, Priority, Sort by | Kept. |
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
| Empty | `board.emptyColumn`, or `noResults.title` when search or priority is active: `font-label` muted, centered, padding 24. No button (**New task** and **Clear filters** are in the toolbar). |
| Load failed, no cards | State block (3.8): `loadError.title`, API message or `error.network`, **Try again**, which reloads all three columns. |
| Reload failed, has cards | Keeps them; error toast (section 1). |

The columns load and fail independently.

**Load more** (secondary, full width of the body): shown while the column has fewer tasks than its total. It asks for the
next page of that status (20, same search, priority and sort) and adds it at the end; a task already in the column is not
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
+ TaskManager [#List#|Board] [logout]+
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

### 4.6 Board, desktop

```
+ TaskManager [ List |#Board#] ----------------------------------- maria [Sign out] +
  Search                                    Priority     Sort by
  [______________________________________]  [All     v]  [Newest first   v]  [+ New task]
  Clear filters                                                                 23 tasks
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
| [Filters (1)]            23 tasks  |
|  (open: Priority, Sort by,         |
|   Clear filters, stacked)          |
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

- Search, Priority and Sort by apply to the three columns: each goes back to its first 20, scrolled to the top. The API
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

## 7. Mapping to Angular, FMX and VCL

| Item | Angular | FMX | VCL |
|---|---|---|---|
| Tokens | `src/styles/_tokens.scss`, `:root` custom properties | `Frontend/DelphiShared/Source/UI/UI.Theme.pas` constants | `Frontend/DelphiShared/Source/UI/UI.Theme.pas`, the same as FMX |
| Texts | `shared/ui-texts.ts` | `Frontend/DelphiShared/Source/UI/UI.Texts.pas` | `Frontend/DelphiShared/Source/UI/UI.Texts.pas`, the same as FMX |
| Button, icon button | `shared/` component or class on `<button>` | frame: `TRectangle` (`CanFocus`, Enter / Space) + `TText` / `TPath` | native `TButton`, owner-drawn (`UI.Button`) |
| Input | `<input>` with CSS | `TRectangle` + `TEdit` (`StyleLookup = 'transparentedit'`), `MaxLength` | frame: `TEdit` with no border over a painted box (`UI.Input`) |
| Select | native `<select>` | `TComboBox`, styled in the shared `TStyleBook` | `TComboBox` (`csDropDownList`), closed field painted (`UI.Select`) |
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
| Toast | toast service + component | frame on the main form + `TTimer` | frame + `TTimer` |
| Breakpoint | SCSS media query | form `OnResize`: `Width >= BreakpointDesktop` | none (minimum window 900 x 440) |
| Search delay | `debounceTime(400)` + `switchMap` | `TTimer` 400 ms + request sequence number | `TTimer` 400 ms + request sequence number |
| Calls off the UI | `HttpClient` | `TTask` + `TThread.Queue` | `TTask` + `TThread.Queue` |
| Keyboard / back | `keydown`, dialog `cancel` event | `OnKeyUp` (`vkReturn`, `vkEscape`, `vkHardwareBack`), `OnVirtualKeyboardShown` | `OnKeyDown` (Escape), `CM_DIALOGKEY` and `OnKeyDown` (Enter) |

Check early on a real Android screen: combo box styling, icon paths, two-line ellipsis, and that the app bar and bottom
bar stay clear of the system bars. For the board, try the drag first on each client (copy, Escape, refused column).

## 8. Out of scope

Dark theme, animations beyond button feedback and spinner, infinite scroll, swipe gestures, page-size selector, bulk
actions, "discard changes?" prompt. On the board: order by hand inside a column, drag on the phone, on Android or by
keyboard, sort by finished date, work-in-progress limits, hiding or reordering columns.
