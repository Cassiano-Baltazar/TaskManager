---
name: vcl-ui-guidelines
description: How the TaskManager VCL client (Windows) is built in Delphi 13: standard VCL painted with GDI+, DPI, layout in code, keyboard, accessibility and the traps found. Use when writing or reviewing Frontend/VCL/.
---

# VCL guidelines

Decision 0010. Standard VCL only (no third-party component or package), Win32 and Win64, desktop layout only with a
minimum client size of 900 x 440.

## Structure
- `Frontend/DelphiShared/`: composition, controllers, services, models, theme, texts and icons, shared with the FMX client. No
  VCL or FMX unit there. See `fmx-ui-guidelines`.
- `Frontend/VCL/Source/Views/`: `TMainForm` and the screen frames. `Frontend/VCL/Source/UI/`: shared frames, controls and drawing.
- Views only show and forward. No HTTP or business rule in an event.
- Closing: free the composition before `inherited` in the destructor, so controllers let go of the views first.

## Controls that open without a package
`UI.Button`, `UI.Surface`, `UI.Select` and `UI.WrapLabel` declare `TButton`, `TPanel`, `TComboBox` and
`TLabel` descendants with the VCL names. The `.dfm` holds the standard class, so the IDE opens it; at run time ours is created.
- In `uses`, our unit comes **after** `Vcl.StdCtrls` / `Vcl.ExtCtrls`.

## Drawing
- GDI+ (`UI.Drawing`, `UI.IconPath`) for rounded shapes and icons, GDI for text. Paint into a bitmap, then `BitBlt`.
- Theme colors are `TAlphaColor`: convert with `ToColor`.
- **Trap:** inside a method of a control, `BorderWidth` is the VCL property. Write `UI.Theme.BorderWidth`.
- The owner-drawn button overrides `SetButtonStyle` to do nothing, or the native look returns on a focus change.
- The closed field of a select is painted in `WM_PAINT`; its height must be set again after `SetBounds`, the drop-down
  sizing and a change of scale.

## Layout and DPI
- PerMonitorV2; `.dfm` files at 96 PPI. Every theme size used in code goes through `ScaleValue`; font sizes are pixels
  (`Font.Height := -ScaleValue(...)`, never `Font.Size`).
- **Layout is in code** (`Arrange`, `TColumnStack`), not in anchors or `Align`: call it from `Resize` and `ChangeScale`,
  and again when a hidden screen is shown, which misses the changes made meanwhile. Do not lay out in a constructor; skip
  while `csLoading` or without a parent.
- A `TStaticText` label has `Transparent = False` in the `.dfm`: transparent, a themed app always draws it black.

- Each change of a `TActivityIndicator` color loads every frame (about 0.1 s): use `ShowSpinning`, never in the set-up of a
  card or row.
- `TActivityIndicator` has no `Visible` in a `.dfm`: hide it in code.
- To show two controls of a `TScrollBox`, call `ScrollInView` for the less important one first.
- `WM_DPICHANGED` sent by hand does not scale the form: to see 150%, use `ScaleForPPI` in a harness.
- A `TScrollBox` inside another: the wheel moves both. Handle `OnMouseWheel` in the inner one while it can scroll.

## Keyboard and focus
- `SetFocus` on a hidden or disabled control raises: change the focus with `FocusIfPossible`.
- No `Default` or `Cancel` button. Enter goes through `TActivationKey`, so a held key acts once; the form releases it on
  key up and on deactivate. Escape closes the dialog or the editor, unless a list is open.
- Under the scrim, the app bar and the list are disabled.
- `CountsOnce` on actions that a double click must not repeat. `Available := False` looks disabled but keeps the focus.
- The wheel over a closed select does not change it.
- A screen that disables its fields must be enabled again before it takes the focus, which a disabled control refuses:
  the controller calls `ShowGenerating(False)` before `Present`.
- A held Escape acts once: the form remembers it until the key up (also with a list open), or it closes the list and then
  what is behind.
- A closed `TComboBox` already finds an option by the typed prefix, and tells of it (`OnChange`).
- A busy row or card uses `Available`, never `Enabled := False`, which throws the focus away.
- A `TTabOrder` is at most 32767: use `ControlCount - 1` to put a control last.

## Drag and drop (board)
- The dragged preview holds the capture, without `csCaptureMouse`, or the button up releases it before `MouseUp`.
- `SetCapture` posts a mouse move with the real button state: a test that sends messages and then pumps them must
  filter the posted mouse messages, or the drag is cancelled.

## Accessibility and user text
- A `TEdit` / `TComboBox` takes its accessible name from the `TStaticText` label placed right after it in the `.dfm`.
- Icon buttons: the caption is the accessible name, with the task, and `&` escaped as `&&`.
- `ShowAccelChar = False` on labels. A hint is cut at `|`: `OnShowHint` gives the whole text.
- `TUIInput.Clear` also empties the undo buffer (password).

## Tests
`Frontend/VCL/Tests/TaskManagerVCLTests.dproj` (see `dunitx-tests`). Check focus with `Form.ActiveControl`.
