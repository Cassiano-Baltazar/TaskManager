# VCL client: manual test

Windows only, about 25 minutes. Each step says what you should see. Setup and the development users are in the
[README](../README.md#running-the-vcl-client).

## Preparation

1. Start the database and the API (README, "Running the API"). The API window shows it as started.
2. For the paging step, add 25 tasks: run this on the `TaskManager` database (development database only).

   ```sql
   INSERT INTO dbo.TASK (DESCRIPTION, PRIORITY, STATUS, CREATED)
   SELECT TOP (25) CONCAT('Paging sample ', ROW_NUMBER() OVER (ORDER BY (SELECT NULL))), 0, 0, GETUTCDATE()
   FROM sys.all_objects;
   ```

3. Run the app (README, "Running the VCL client"). The login screen opens: **TaskManager**, "Sign in to manage your
   tasks".

## Sign in

1. Press **Sign in** with both fields empty. "Enter your username." and "Enter your password." appear.
2. Enter `admin` and a wrong password, then press Enter. A banner says "Invalid username or password.", the password is
   cleared and has the focus.
3. Press Ctrl+Z in the password field. Nothing comes back.
4. Click **Server settings**. **Server address** appears with `http://localhost:9000` (or the address saved before).
5. Enter the right password and press Enter. The list opens, with the user name and **Sign out** at the top and the focus
   in **Search**. The app bar has the **List** / **Board** switch, on the view used last (**List** the first time).

## Tasks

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
10. Open the editor or the delete dialog and click on the list or on **Sign out** behind it. Nothing happens.
11. Create a task `R&D | web <test>`. The text shows as typed, in the row and in its tooltip.
12. Create a task `Manualtest` followed by 90 letters `x`, with no space, and click its delete icon. The dialog wraps the
    text inside its width, nothing is cut and **Cancel** and **Delete** stay below it. Click **Cancel**. On the board the
    card shows it in two lines.

## Search, filters, sorting and paging

1. Note the task count. The list has pages: "Page 1 of 2" or more. **Previous** does nothing on page 1.
2. Click **Next**, then **Previous**. The page number and the tasks change, then return.
3. Type `sample 1` in **Search** and wait. The list shows only matching tasks and **Clear filters** appears.
4. Type `zzzz`. "No tasks found" and "Try another search or clear the filters." appear. Click **Clear filters**.
5. Set **Status** to Done, then **Priority** to Low. Only matching tasks show (or "No tasks found"). Click
   **Clear filters**.
6. Choose each option of **Sort by**: Newest first, Oldest first, Priority: high to low, Priority: low to high,
   Description: A to Z. The order follows.
7. Turn the mouse wheel over a closed select: its value does not change. Over the list: the list scrolls.

## Period

1. Click the calendar icon of **From** and pick today, then the same in **To**. The list shows only the tasks created
   today, back on page 1, and **Clear filters** appears. Escape closes an open calendar and changes nothing.
2. Set **Date** to Finished. Only the tasks finished today show.
3. Pick a day in **To** that is before **From**. Both fields turn red with "End date must not be before the start date."
   and the list stays. Click the x of **From**: the error goes away and the focus stays in **From**.
4. In **To**, press Delete: the field empties. Press the arrow keys: the focus stays. Press Alt+Down: the calendar opens
   on today. Move with the arrows and press Enter: that day is taken.
5. Set **Status** to To do and pick a day in **From**, with **Date** still on Finished. No task shows, and the message says
   that only done tasks have a finish date.
6. Click **Board**: the period stays, and **To do** and **Doing** say the same. Click **Clear filters**: the dates are
   empty and **Date** is back to Created.

## Board

Start on the list, with the 25 paging tasks of the preparation in the database.

### Switch and columns

1. In **Search** type `sample`, set **Priority** to Low and **Status** to To do, then click **Board**. Three columns,
   **To do**, **Doing** and **Done**, each with its number of tasks. The search and **Priority** are kept, there is no
   **Status** filter, and the task count is the sum of the three columns. The focus stays on **Board**.
2. An empty column says "No tasks found". Click **Clear filters**: an empty column now says "No tasks".
3. Click **List**. **Status** is **All**. Click **Board** again.
4. Close the app, open it and sign in: the board is shown. The FMX Windows client opens on the board too. Click **List**
   there, then start this app again: the list is shown. Click **Board**.

### Load more

1. **To do** shows 20 cards and **Load more** at its end. Turn the wheel over the column: only that column scrolls.
2. Click **Load more**. The button reads "Loading..." and the next tasks are added. The button goes away when all are
   shown.

### Buttons

1. Click **New task**, type `Manual test board` and press Enter. The task is in **To do**.
2. On that card click **Start**, **Complete**, **Reopen** and **Move back**. Each shows its toast, the card goes to the
   column of the new status and the focus stays with that task. A Done card says "Finished" with today's date; after
   **Reopen** it says "Created" again.
3. Click **Edit**, change nothing and click **Cancel**: the focus returns to **Edit** of that card.
4. Click the delete icon, then **Cancel**, then the icon again and **Delete**. Toast "Task deleted."; the focus goes to
   **New task**.

### Drag with a real mouse

1. Point at a card, outside its buttons: the pointer is a hand. Drag it from **To do** to **Doing**. A copy follows the
   pointer, an empty slot stays behind, **Doing** has a dashed border and **Done** says "Move to Doing first.". Drop it:
   toast "Task moved to Doing.", and the card is in **Doing**.
2. Drag that card back to **To do**, and then to **Doing** again. Both moves are accepted.
3. Drag a **To do** card over **Done**: the pointer shows that it cannot be dropped. Release: the card returns, no toast.
4. Drag a card and press Escape. Drag again and press the right button. Drag again and press Alt+Tab. Each time the card
   returns and nothing changes.
5. Drag a card outside the window and release. Release another one over the toolbar. Both return.
6. Press on a button of a card, move away and release: no drag, and nothing happens.

### Keyboard and focus

1. Without the mouse, Tab through the app bar (**List**, **Board**, **Sign out**), the toolbar and the columns. In a
   card the order is **Edit**, delete, then the status buttons from left to right. A column scrolls to the focused card.
2. Press **List** and **Board** with Enter and Space. The focus stays on the segment pressed.
3. Tab to **Start** of a card and hold Enter for a second. The task moves one step only, and the focus is on
   **Complete**.
4. Tab to **Load more** (reload the view if it is gone) and press Enter: the focus stays on it, or goes to **New task**
   when the button goes away.

### API stopped on the board

1. Stop the API in its window. Change **Sort by**. A red toast says the server cannot be reached and the cards stay.
2. Drag a card to the next column. It moves at once, then returns with the same message.
3. Click **List**, then **Board**. Each column says that its tasks could not be loaded, with **Try again**.
4. Start the API and click **Try again** in one column: all three load.

## Report

The PDF opens in the PDF viewer of Windows; close it to go on. The files are in `%TEMP%\TaskManager`.

### Open, generate and return

1. On the list, set **Priority** to Low, type `sample` in **Search** and click **Report**, under **New task**. **Task
   report** covers the screen, with the focus in **Search** and the same search, status, priority and sorting.
2. **Time zone** shows the zone of the machine, for example `America/Sao_Paulo (UTC-03:00)`.
3. Click **Generate PDF**. The PDF opens, the toast says "Report generated." and the focus is on **Generate PDF**. Only
   the tasks of the search and the filters are in it.
4. Change **Status**, then click the arrow at the top left. The list is as it was, on the same page and scroll position,
   with its own status, and the focus is on **Report**.
5. Click **Board**, then **Report**. **Status** is **All**. The arrow returns to the board.
6. On the list, pick a period and click **Report**. **Date**, **From** and **To** are the same there. Generate: the PDF
   names the period above its totals and has as many tasks as the list.

### Time zone

1. Open the report, Tab to **Time zone** and type `asia/tok` without opening the list: it shows `Asia/Tokyo (UTC+09:00)`.
2. Press Alt+Down. The list shows many zones and scrolls. Press Escape: only the list closes.
3. Generate. The dates in the PDF are those of Tokyo, and its second line says `Time zone: Asia/Tokyo`.

### Errors and cancel

1. With more than 1000 tasks that match (development database only), click **Generate PDF**. A red banner says that the
   report is limited to 1000 tasks. Change an option: the banner goes away.
2. Stop the API and click **Generate PDF**: "Cannot reach the server. Check your connection and try again.". Start the API
   and click again.
3. To see the report being made, hold the table in SQL Server Management Studio with
   `BEGIN TRAN; SELECT COUNT(*) FROM dbo.TASK WITH (TABLOCKX);` and click **Generate PDF**. The fields are disabled, the
   button says "Generating..." and a spinner and **Cancel** are at its left. Click **Cancel**: the screen is ready again
   and no PDF opens. Run `ROLLBACK;`.

### Keyboard

1. Tab goes through the arrow, **Search**, **Status**, **Priority**, **Sort by**, **Date**, **From**, **To**, **Time
   zone** and **Generate PDF**, and never to the list behind.
2. Press Enter in **Search**, on a closed select or on a date: the report is generated.
3. Tab to the arrow and hold Enter for a second: you return to the list and the report does not open again. Hold Enter
   on **Report**: the screen opens and no PDF is made.
4. Press Escape: you return to the list. While generating, Escape only cancels, also when held down. With the list
   of **Time zone** open, holding Escape closes only the list.

## API stopped and retry

1. Stop the API in its window. Change **Sort by**. A red toast says "Cannot reach the server. Check your connection and
   try again." and the list stays.
2. Click **New task**, type `Offline test` and click **Save**. The same message appears in the editor and the text stays.
3. Start the API and click **Save** again. Toast "Task created.".

## Closing an error toast

The toast stays 6 seconds; repeat the step if it goes away first. Stop the API.

1. Click in **Search**, then change **Sort by** and click in **Search** again. Click the close button of the red toast:
   it closes and the focus stays in **Search**.
2. Change **Sort by** with the keyboard, then press Shift+Tab until the focus ring is on the close button of the toast,
   and press Enter. The toast closes and the focus returns to the control that had it before the button. Repeat with
   Space.
3. Start the API again.

## Keyboard only

1. Without the mouse, use Tab and Shift+Tab. The focus ring moves through the toolbar, the task buttons and the paging,
   and the list scrolls to the focused row.
2. Tab to **New task** and press Enter. The editor opens. Press Escape: it closes without saving.
3. Tab to a delete icon and press Enter. The dialog opens. Press Escape: it closes and the task stays.
4. Open the editor again, type `Manual test keyboard` and press Enter. The task is created.
5. Open a select with Alt+Down and press Escape: only the list closes.

## Window size

1. Make the window as small as it goes. Nothing overlaps; the list scrolls.
2. In that window open a task with **Edit**. The title, **Cancel** and **Save** stay visible.
3. Maximize. The content stays centered and no wider than the design (1200 at 100%).

## Scaling

Set the scale in Windows (Settings > System > Display). Run the steps with the app closed and then with it open, so that
both the start and the change of scale are seen.

1. At 125% and at 150%, sign in and open the list, the board, the report, the editor, the delete dialog and a toast,
   and drag a card. No text is cut, nothing overlaps, selects are as high as the fields, icons are sharp.
2. With two monitors of different scaling, move the window from one to the other, on the login, on the list, on the
   board and with the editor open. The same checks apply.

## Forms in the IDE

Open `Frontend/VCL/TaskManager.dproj` in Delphi 13 and open each of these in the designer (View as form): `Views.Main`,
`Views.Login`, `Views.Home`, `Views.TaskToolbar`, `Views.TaskList`, `Views.TaskBoard`, `Views.BoardColumn`,
`Views.TaskEditor`, `Views.Report`, `UI.Input`, `UI.Select`, `UI.PeriodFields`, `UI.Banner`, `UI.StateBlock`,
`UI.TaskRow`, `UI.BoardCard`, `UI.Toast`, `UI.DeleteDialog`. Each opens with no error and no missing class.
Buttons, panels and selects look like plain Windows controls there. Close without saving.

## Sign out

1. Click **Sign out**. The login screen opens with empty fields and no banner.
2. Stop the API, sign in: a banner says the server cannot be reached. Start the API and press **Sign in** again: the list
   opens.

## Cleanup

Delete the sample tasks on the development database:

```sql
DELETE FROM dbo.TASK WHERE DESCRIPTION LIKE N'Paging sample %' OR DESCRIPTION LIKE N'Manual test%'
  OR DESCRIPTION LIKE N'Manualtest%' OR DESCRIPTION = N'Offline test' OR DESCRIPTION = N'R&D | web <test>';
```
