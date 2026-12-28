# VCL client: manual test

Windows only, about 15 minutes. Each step says what you should see. Setup and the development users are in the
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
   in **Search**. There is no **List** / **Board** switch.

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

## API stopped and retry

1. Stop the API in its window. Change **Sort by**. A red toast says "Cannot reach the server. Check your connection and
   try again." and the list stays.
2. Click **New task**, type `Offline test` and click **Save**. The same message appears in the editor and the text stays.
3. Start the API and click **Save** again. Toast "Task created.".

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

1. At 125% and at 150%, sign in and open the list, the editor, the delete dialog and a toast. No text is cut, nothing
   overlaps, selects are as high as the fields, icons are sharp.
2. With two monitors of different scaling, move the window from one to the other, on the login, on the list and with the
   editor open. The same checks apply.

## Forms in the IDE

Open `Frontend/VCL/TaskManager.dproj` in Delphi 13 and open each of these in the designer (View as form): `Views.Main`,
`Views.Login`, `Views.Home`, `Views.TaskToolbar`, `Views.TaskList`, `Views.TaskEditor`, `UI.Input`, `UI.Select`,
`UI.Banner`, `UI.StateBlock`, `UI.TaskRow`, `UI.Toast`, `UI.DeleteDialog`. Each opens with no error and no missing class.
Buttons, panels and selects look like plain Windows controls there. Close without saving.

## Sign out

1. Click **Sign out**. The login screen opens with empty fields and no banner.
2. Stop the API, sign in: a banner says the server cannot be reached. Start the API and press **Sign in** again: the list
   opens.

## Cleanup

Delete the sample tasks on the development database:

```sql
DELETE FROM dbo.TASK WHERE DESCRIPTION LIKE N'Paging sample %' OR DESCRIPTION LIKE N'Manual test%'
  OR DESCRIPTION = N'Offline test' OR DESCRIPTION = N'R&D | web <test>';
```
