# FMX client: manual test

About 25 minutes. Each step says what you should see. Setup and the development users are in the
[README](../README.md#running-the-fmx-client).

## Preparation

1. Start the database and the API (README, "Running the API"). The API window shows it as started.
2. For the paging step, add 25 tasks: run this on the `TaskManager` database (development database only).

   ```sql
   INSERT INTO dbo.TASK (DESCRIPTION, PRIORITY, STATUS, CREATED)
   SELECT TOP (25) CONCAT('Paging sample ', ROW_NUMBER() OVER (ORDER BY (SELECT NULL))), 0, 0, GETUTCDATE()
   FROM sys.all_objects;
   ```

3. Run the Windows app (README, "Running the FMX client"). The login screen opens: **TaskManager**, "Sign in to manage
   your tasks".

## Windows desktop

Keep the window at least 1024 pixels wide.

### Sign in

1. Press **Sign in** with both fields empty. "Enter your username." and "Enter your password." appear.
2. Enter `admin` and a wrong password, then press Enter. A banner says "Invalid username or password.", the password is
   cleared and has the focus.
3. Click **Server settings**. **Server address** appears with `http://localhost:9000` (or the address saved before).
4. Enter the right password and press Enter. The list opens, with the user name and **Sign out** at the top and the focus
   in **Search**.

### Tasks

1. Click **New task** and then **Save** with no description. "Description is required." appears.
2. Type `Manual test` (the counter shows `11/100`), choose priority High and press Enter. The toast says "Task created."
   and the task is first in the list: To do, High, no finished date (`-`).
3. Click **Edit**, change the description to `Manual test edited` and click **Save**. Toast "Task updated.".
4. Click **Start**. Toast "Task moved to Doing."; the button is now **Complete**.
5. Click **Complete**. Toast "Task moved to Done."; **Finished** shows today's date.
6. Click **Reopen**. Toast "Task moved to Doing."; **Finished** shows `-` again.
7. Click **Edit**. **Move back** is next to the status. Change the description: the button is disabled and "Save your
   changes before moving the task back." appears. Undo the change and click **Move back**. Toast "Task moved to To do.".
8. Click the delete icon. "Delete task?" opens with the focus on **Cancel**. Click **Cancel**: the task stays.
9. Click the delete icon again and then **Delete**. Toast "Task deleted."; the task is gone.

### Search, filters, sorting and paging

1. Note the task count. The list has pages: "Page 1 of 2" or more. **Previous** does nothing on page 1.
2. Click **Next**, then **Previous**. The page number and the tasks change, then return.
3. Type `sample 1` in **Search** and wait. The list shows only matching tasks and **Clear filters** appears.
4. Type `zzzz`. "No tasks found" and "Try another search or clear the filters." appear. Click **Clear filters**.
5. Set **Status** to Done, then **Priority** to Low. Only matching tasks show (or "No tasks found"). Click
   **Clear filters**.
6. Choose each option of **Sort by**: Newest first, Oldest first, Priority: high to low, Priority: low to high,
   Description: A to Z. The order follows.

### Period

The dates below are for a Windows with the `dd/MM/yyyy` format.

1. Click in **From** and type today's date without the separators, for example `29122026`. The list shows only the tasks
   created since then. Type only the day in **To**: nothing changes and nothing is said.
2. Complete **To** with a day before **From**. Both fields turn red with "End date must not be before the start date." and
   the list stays. Press Delete in **To**: the field empties and the error goes away.
3. Type `31/02/2026` in **To**: a message asks for a valid date. Click **Report**: **To** is empty there. Go back.
4. Click the calendar icon: the calendar opens; click it again: it closes. Escape also closes it.
5. Copy `16/12/2026` from another program and press Ctrl+V in **From**: the date is taken. Copy any other text and press
   Ctrl+V: nothing changes.
6. Set **Date** to Finished and click **Board**. The period stays, and **To do** and **Doing** say that only done tasks have
   a finish date. Click **Clear filters**: the dates are empty and **Date** is back to Created.

### Board

1. Click **Board** in the app bar. Three columns, **To do**, **Doing** and **Done**, each with its number of tasks. The
   search, **Priority** and **Sort by** of the list apply; there is no **Status** filter. An empty column says
   "No tasks".
2. Drag a To do card, by a place outside its buttons, to **Doing**. A copy follows the pointer, an empty slot stays
   behind and **Done** says "Move to Doing first.". Drop it: toast "Task moved to Doing.".
3. Drag a To do card to **Done** and drop it. The pointer shows that it cannot, and the card returns.
4. Drag a card and press Escape, then drag again and press the right mouse button. Both times the card returns and
   nothing changes.
5. Move tasks with the buttons of the cards: **Start**, **Complete**, **Reopen** and **Move back**. Each shows its
   toast and the focus stays with the task.
6. With more than 20 tasks in one status, click **Load more** at the end of the column. The button reads "Loading..."
   and the next tasks are added.
7. Click **List**: the list opens. Close the app, open it and sign in again: the view chosen last
   is shown.

### Report

The PDF opens in the PDF viewer of Windows; close it to go on. The files are in `%TEMP%\TaskManager`.

1. On the list, set **Priority** to Low, type `sample` in **Search** and click **Report**, under **New task**. **Task
   report** covers the screen, with the focus in **Search** and the same search, status, priority and sorting.
2. **Time zone** shows the zone of the machine, for example `America/Sao_Paulo (UTC-03:00)`.
3. Click **Generate PDF**. The PDF opens with only the matching tasks, the toast says "Report generated." and the focus is
   on **Generate PDF**.
4. Choose `Asia/Tokyo` in **Time zone** and generate again. The dates are those of Tokyo and the second line of the PDF
   says `Time zone: Asia/Tokyo`.
5. Change **Status**, then click the arrow at the top left. The list is as it was, with its own status, and the focus is
   on **Report**.
6. Click **Board**, then **Report**. **Status** is **All**. Press Escape: you return to the board.
7. Open the report, stop the API and click **Generate PDF**: "Cannot reach the server. Check your connection and try
   again.". Start the API and click again: the PDF opens.
8. With more than 1000 tasks that match (development database only), generate: a red banner says that the report is
   limited to 1000 tasks. Change an option: the banner goes away.
9. On the list, set a period and click **Report**. **Date**, **From** and **To** are the same there. Generate: the PDF names
   the period above its totals and has as many tasks as the list.

### API stopped and retry

1. Stop the API in its window. Change **Sort by**. A red toast says "Cannot reach the server. Check your connection and
   try again." and the list stays.
2. Click **New task**, type `Offline test` and click **Save**. The same message appears in the editor and the text stays.
3. Start the API and click **Save** again. Toast "Task created.".

### Keyboard only

1. Without the mouse, use Tab and Shift+Tab. The focus ring moves through the toolbar, the task buttons and the paging.
2. Tab to **New task** and press Enter. The editor opens. Press Escape: it closes without saving.
3. Tab to a delete icon and press Enter. The dialog opens. Press Escape: it closes and the task stays.
4. Open the editor again, type `Manual test keyboard` and press Enter. The task is created.

### Sign out

1. Click **Sign out**. The login screen opens with empty fields and no banner.
2. Stop the API, sign in: a banner says the server cannot be reached. Start the API and press **Sign in** again: the list
   opens.

## Narrow window (Windows)

1. Make the window narrower than 1024 pixels. The list becomes cards, **Sign out** becomes an icon, and **New task** moves
   to a bar at the bottom.
2. Click **Filters**, set **Status** to To do. The button reads "Filters (1)". Click **Filters** again to close the panel.
3. Click **New task**, type some text, then widen and narrow the window. The editor changes between dialog and full screen
   and keeps the text. Click **Cancel**.

## Android

1. Install the Debug app and run `adb reverse tcp:9000 tcp:9000` (README, "Android"). Open **TaskManager**: the login
   screen is clear of the status and navigation bars.
2. Sign in with `user1`. The card list opens and the keyboard stays closed. Scroll to the end: paging shows as two arrows.
3. Tap **New task**, then the description. The keyboard opens and **Cancel** and **Save** stay above it.
4. Press Back once: only the keyboard closes. Press Back again: the editor closes.
5. Create the task `Manual test phone`, then tap **Start**, **Complete** and **Reopen** on it. Each shows its toast.
6. Tap the delete icon and press Back: the dialog closes and the task stays. Delete it for real.
7. Tap **Filters**, then press Back: the panel closes.
8. Press Back on the list: the app goes to the background. Open it again: still signed in, same screen.
9. Stop the API and tap **Next**: the red toast says the server cannot be reached and the list stays. Start the API and tap
   **Next** again: the next page loads.
10. Tap the sign out icon. The login screen opens with empty fields.

### Period on the phone

1. Tap **Filters**, then **From**: the calendar of Android opens. Press Back: only the calendar closes.
2. Tap **From** again and pick a day. The list changes and the button says **Filters (1)**.
3. Tap the x of **From**: the field empties, the list is complete again and no calendar opens.
4. Put the finger on **From** and scroll: no calendar opens.
5. Pick a day in **From**, then tap **Board** and the document icon: the period is the same on both screens.

### Board on the phone

1. Sign in and tap **Board** in the app bar. One column shows under the tabs "To do (n)", "Doing (n)" and "Done (n)",
   and **New task** is in the bar at the bottom.
2. Change tabs, tap **Start** on a To do card and **Move back** on it in **Doing**. Each shows its toast.
3. Where a tab has more than 20 tasks, scroll to its end and tap **Load more**.
4. Press on a card and move the finger: the page only scrolls. There is no drag on Android.

### Report on the phone

The device needs an app that opens PDFs.

1. Sign in and tap the document icon next to **Filters**. **Task report** opens with the keyboard closed, the current
   search and filters, and the zone of the device in **Time zone**.
2. Tap **Time zone**: the picker of Android opens. Choose `Asia/Tokyo`.
3. Tap **Generate PDF**. The PDF opens in the viewer, with the dates of Tokyo. Press Back: the report screen is as before.
4. Press Back again: the task screen returns.
5. On a device with no PDF viewer, **Generate PDF** shows "No app on this device can open a PDF. Install a PDF viewer and
   try again.".

## Cleanup

Delete the sample tasks on the development database:

```sql
DELETE FROM dbo.TASK WHERE DESCRIPTION LIKE N'Paging sample %' OR DESCRIPTION LIKE N'Manual test%'
  OR DESCRIPTION = N'Offline test';
```
