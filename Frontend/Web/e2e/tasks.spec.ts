import { Page } from '@playwright/test';
import {
  expect,
  isPhone,
  openFilters,
  search,
  signIn,
  taskItem,
  test,
  toast,
  visibleTasks,
} from './support';

const button = (page: Page, name: string) => page.getByRole('button', { name, exact: true });
const editor = (page: Page) => page.getByRole('dialog');

test('creates a task with validation, counter and keyboard', async ({ page, marker }) => {
  await signIn(page);

  await button(page, 'New task').first().click();
  await expect(editor(page).getByLabel('Description')).toBeFocused();
  await expect(editor(page).getByLabel('Priority').locator('option:checked')).toHaveText('Low');
  await button(page, 'Save').click();
  await expect(editor(page).getByText('Description is required.')).toBeVisible();
  await editor(page).getByLabel('Description').fill(`  ${marker} created `);
  await expect(editor(page).getByText('Description is required.')).toHaveCount(0);
  await expect(editor(page).getByText(`${marker.length + 11}/100`)).toBeVisible();
  await editor(page).getByLabel('Priority').selectOption({ label: 'High' });
  await editor(page).getByLabel('Description').press('Enter');

  await expect(toast(page)).toHaveText('Task created.');
  await expect(editor(page)).toHaveCount(0);
  await search(page, marker);
  const item = taskItem(page, `${marker} created`);
  await expect(item.getByText('High')).toBeVisible();
  await expect(item.getByText('To do')).toBeVisible();
});

test('closes the editor with Escape without saving', async ({ page }) => {
  await signIn(page);
  await button(page, 'New task').first().click();
  await editor(page).getByLabel('Description').fill('never saved');

  await page.keyboard.press('Escape');

  await expect(editor(page)).toHaveCount(0);
  await expect(button(page, 'New task').first()).toBeFocused();
});

test('shows the message of the API for a control character', async ({
  page,
  marker,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  await signIn(page);
  await button(page, 'New task').first().click();
  await editor(page).getByLabel('Description').fill(`${marker}\ttab`);

  await button(page, 'Save').click();

  await expect(
    editor(page).getByText('Description must not contain control characters.'),
  ).toBeVisible();
  await button(page, isPhone(page) ? 'Back' : 'Cancel').click();
});

test('searches with a plus sign, at once and after a pause', async ({ page, api, marker }) => {
  await api.create(`${marker} C++ notes`);
  await api.create(`${marker} C notes`);
  await signIn(page);
  const sent = page.waitForRequest((request) => request.url().includes('search='));

  await page.getByRole('searchbox', { name: 'Search' }).fill(`${marker} C++`);

  expect((await sent).url()).toContain('C%2B%2B');
  await expect(visibleTasks(page)).toHaveCount(1);
  await expect(page.getByText('1 task', { exact: true })).toBeVisible();
});

test('edits and walks a task through every status', async ({ page, api, marker }) => {
  await api.create(`${marker} flow`);
  await signIn(page);
  await search(page, marker);
  const item = taskItem(page, marker);

  await item.getByRole('button', { name: 'Start' }).click();
  await expect(toast(page)).toHaveText('Task moved to Doing.');
  await expect(item.getByText('Doing')).toBeVisible();

  await item.getByRole('button', { name: /^Edit / }).click();
  await expect(editor(page).getByRole('heading', { name: 'Edit task' })).toBeVisible();
  await expect(editor(page).getByText('Finished -')).toBeVisible();
  await expect(editor(page).getByLabel('Description')).toHaveValue(`${marker} flow`);
  await editor(page).getByLabel('Description').fill(`${marker} flow edited`);
  await expect(button(page, 'Move back')).toBeDisabled();
  await expect(
    editor(page).getByText('Save your changes before moving the task back.'),
  ).toBeVisible();
  await button(page, 'Save').click();
  await expect(toast(page)).toHaveText('Task updated.');
  await expect(item).toContainText('flow edited');

  await item.getByRole('button', { name: /^Edit / }).click();
  await button(page, 'Move back').click();
  await expect(toast(page)).toHaveText('Task moved to To do.');
  await expect(editor(page)).toHaveCount(0);
  await expect(item.getByText('To do')).toBeVisible();

  await item.getByRole('button', { name: 'Start' }).click();
  await item.getByRole('button', { name: 'Complete' }).click();
  await expect(toast(page)).toHaveText('Task moved to Done.');
  await expect(item.getByRole('button', { name: 'Reopen' })).toBeVisible();
  if (isPhone(page)) await expect(item).toContainText('Finished');
  else await expect(item.locator('td').nth(4)).toHaveText(/^\d{1,2} \w{3} \d{4}$/);

  await item.getByRole('button', { name: 'Reopen' }).click();
  await expect(toast(page)).toHaveText('Task moved to Doing.');
  if (isPhone(page)) await expect(item).not.toContainText('Finished');
  else await expect(item.locator('td').nth(4)).toHaveText('-');
});

test('filters, sorts and clears', async ({ page, api, marker }) => {
  await api.create(`${marker} bravo`, 2);
  await api.create(`${marker} alpha`, 0, 1);
  await signIn(page);
  await search(page, marker);
  await expect(visibleTasks(page)).toHaveCount(2);
  await expect(visibleTasks(page).first()).toContainText('alpha');

  await openFilters(page);
  await page.getByLabel('Sort by').selectOption({ label: 'Priority: high to low' });
  await expect(visibleTasks(page).first()).toContainText('bravo');
  await page.getByLabel('Sort by').selectOption({ label: 'Description: A to Z' });
  await expect(visibleTasks(page).first()).toContainText('alpha');

  await page.getByLabel('Status').selectOption({ label: 'Doing' });
  await expect(visibleTasks(page)).toHaveCount(1);
  await page.getByLabel('Priority').selectOption({ label: 'High' });
  await expect(page.getByRole('heading', { name: 'No tasks found' })).toBeVisible();
  if (isPhone(page)) await expect(button(page, 'Filters (2)')).toBeVisible();

  await page.getByRole('button', { name: 'Clear filters' }).last().click();
  await expect(page.getByRole('searchbox', { name: 'Search' })).toHaveValue('');
  await expect(page.getByLabel('Sort by').locator('option:checked')).toHaveText(
    'Description: A to Z',
  );
  await expect(page.getByRole('button', { name: 'Clear filters' })).toHaveCount(0);
});

test('pages, and steps back when the last page empties', async ({ page, api, marker }) => {
  for (let index = 1; index <= 21; index++) {
    await api.create(`${marker} item ${String(index).padStart(2, '0')}`);
  }
  await signIn(page);
  await search(page, marker);
  await expect(page.getByText('Page 1 of 2')).toBeVisible();
  await expect(page.getByText('21 tasks')).toBeVisible();
  await expect(button(page, 'Previous')).toBeDisabled();
  // On the desktop only the table scrolls: the pager stays on screen.
  if (!isPhone(page)) await expect(button(page, 'Next')).toBeInViewport({ ratio: 1 });

  await button(page, 'Next').click();
  await expect(page.getByText('Page 2 of 2')).toBeVisible();
  await expect(visibleTasks(page)).toHaveCount(1);
  await expect(button(page, 'Next')).toBeDisabled();

  await visibleTasks(page)
    .getByRole('button', { name: /^Delete/ })
    .click();
  await editor(page)
    .getByRole('button', { name: /^Delete/ })
    .click();

  await expect(visibleTasks(page)).toHaveCount(20);
  await expect(page.getByText('Page 1 of 2')).toHaveCount(0);
});

test('deletes only after the confirmation', async ({ page, api, marker }) => {
  await api.create(`${marker} doomed`);
  await signIn(page);
  await search(page, marker);
  const item = taskItem(page, marker);

  await item.getByRole('button', { name: /^Delete/ }).click();
  await expect(editor(page)).toContainText(`"${marker} doomed" will be permanently deleted.`);
  await expect(button(page, 'Cancel')).toBeFocused();
  await page.mouse.click(5, 5);
  await expect(editor(page)).toBeVisible();
  await page.keyboard.press('Escape');
  await expect(editor(page)).toHaveCount(0);
  await expect(item).toBeVisible();

  await item.getByRole('button', { name: /^Delete/ }).click();
  await editor(page)
    .getByRole('button', { name: /^Delete/ })
    .click();
  await expect(toast(page)).toHaveText('Task deleted.');
  await expect(page.getByRole('heading', { name: 'No tasks found' })).toBeVisible();
});

test('reports a change made by someone else (409) and a task that is gone (404)', async ({
  page,
  api,
  marker,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  const task = await api.create(`${marker} shared`);
  await signIn(page);
  await search(page, marker);
  const item = taskItem(page, marker);
  await expect(item).toBeVisible();

  await api.setStatus(task.id, 1);
  await item.getByRole('button', { name: 'Start' }).click();
  await expect(toast(page)).toContainText('Task is already "Doing".');
  await expect(item.getByRole('button', { name: 'Complete' })).toBeVisible();

  await api.delete(task.id);
  await item.getByRole('button', { name: /^Edit / }).click();
  await expect(toast(page)).toContainText('This task no longer exists.');
  await expect(editor(page)).toHaveCount(0);
  await expect(page.getByRole('heading', { name: 'No tasks found' })).toBeVisible();
});

test('shows a network failure and tries again', async ({
  page,
  api,
  marker,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  await api.create(`${marker} offline`);
  await page.route(/\/v1\/tasks\?/, (route) => route.abort(), { times: 1 });

  await signIn(page);

  await expect(page.getByRole('heading', { name: 'Could not load tasks' })).toBeVisible();
  await expect(
    page.getByText('Cannot reach the server. Check your connection and try again.'),
  ).toBeVisible();
  await button(page, 'Try again').click();
  await search(page, marker);
  await expect(taskItem(page, marker)).toBeVisible();
});

test('fits the width of the screen, with long texts', async ({ page, api, marker }) => {
  await api.create(`${marker} ${'W'.repeat(99 - marker.length)}`);
  await signIn(page);
  await search(page, marker);
  await expect(taskItem(page, marker)).toBeVisible();

  const overflow = await page.evaluate(() => {
    const main = document.querySelector('main')!;
    return [document.documentElement.scrollWidth - innerWidth, main.scrollWidth - main.clientWidth];
  });

  expect(overflow).toEqual([0, 0]);
});

test('keeps what was typed when the window changes layout', async ({ page }) => {
  await signIn(page);
  await button(page, 'New task').first().click();
  await editor(page).getByLabel('Description').fill('half written');

  await page.setViewportSize(
    isPhone(page) ? { width: 1280, height: 800 } : { width: 390, height: 844 },
  );

  await expect(editor(page).getByLabel('Description')).toHaveValue('half written');
});
