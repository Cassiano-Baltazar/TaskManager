import { Page } from '@playwright/test';
import { expect, isPhone, openFilters, search, signIn, taskItem, test, toast } from './support';

const newTask = (page: Page) => page.getByRole('button', { name: 'New task', exact: true }).first();
const dialog = (page: Page) => page.getByRole('dialog');

/** How many times the accessibility tree of the browser holds a text. */
async function timesAnnounced(page: Page, text: string): Promise<number> {
  const session = await page.context().newCDPSession(page);
  const { nodes } = await session.send('Accessibility.getFullAXTree');
  return nodes.filter(
    (node) => !node.ignored && node.role?.value === 'StaticText' && node.name?.value === text,
  ).length;
}

test('focuses the search after signing in, on the desktop only', async ({ page }) => {
  await signIn(page);

  const box = page.getByRole('searchbox', { name: 'Search' });
  if (isPhone(page)) await expect(box).not.toBeFocused();
  else await expect(box).toBeFocused();
});

test('keeps the focus on the status action, or goes to New task', async ({ page, api, marker }) => {
  await api.create(`${marker} focus`);
  await signIn(page);
  await search(page, marker);
  const item = taskItem(page, marker);

  await item.getByRole('button', { name: 'Start' }).press('Enter');
  await expect(toast(page)).toHaveText('Task moved to Doing.');
  await expect(item.getByRole('button', { name: 'Complete' })).toBeFocused();

  await item.getByRole('button', { name: /^Edit/ }).press('Enter');
  await dialog(page).getByRole('button', { name: 'Move back' }).press('Enter');
  await expect(item.getByRole('button', { name: 'Start' })).toBeFocused();

  await openFilters(page);
  await page.getByLabel('Status').selectOption({ label: 'To do' });
  await item.getByRole('button', { name: 'Start' }).press('Enter');
  await expect(item).toHaveCount(0);
  await expect(newTask(page).filter({ visible: true })).toBeFocused();
});

test('moves the status once for a double click or a held Enter', async ({ page, api, marker }) => {
  await api.create(`${marker} double`, 0, 1);
  await api.create(`${marker} held`, 0, 1);
  await signIn(page);
  await search(page, marker);
  let changes = 0;
  page.on('request', (request) => (changes += request.method() === 'PATCH' ? 1 : 0));

  const double = taskItem(page, `${marker} double`);
  await double.getByRole('button', { name: 'Complete' }).dblclick({ delay: 80 });
  await expect(double.getByRole('button', { name: 'Reopen' })).toBeVisible();

  const held = taskItem(page, `${marker} held`);
  await held.getByRole('button', { name: 'Complete' }).focus();
  for (let press = 0; press < 20; press++) {
    await page.keyboard.down('Enter');
    await page.waitForTimeout(40);
  }
  await page.keyboard.up('Enter');
  await expect(held.getByRole('button', { name: 'Reopen' })).toBeVisible();
  expect(changes).toBe(2);
});

test('goes to New task after a delete', async ({ page, api, marker }) => {
  await api.create(`${marker} first`);
  await api.create(`${marker} second`);
  await signIn(page);
  await search(page, marker);

  await taskItem(page, `${marker} first`)
    .getByRole('button', { name: `Delete "${marker} first"` })
    .press('Enter');
  await dialog(page).getByRole('button', { name: 'Delete' }).press('Enter');

  await expect(toast(page)).toHaveText('Task deleted.');
  await expect(page.getByRole('button', { name: 'New task', exact: true })).toBeFocused();
});

test('keeps the focus on the pager, and finds a place for it after Clear filters', async ({
  page,
  api,
  marker,
}) => {
  for (let index = 1; index <= 21; index++) await api.create(`${marker} item ${index}`);
  await signIn(page);
  // The pager does nothing while a page is loading.
  const searched = page.waitForResponse((response) => response.url().includes(`search=${marker}`));
  await search(page, marker);
  await searched;
  const next = page.getByRole('button', { name: 'Next', exact: true });

  await next.press('Enter');
  await expect(page.getByText('Page 2 of 2')).toBeVisible();
  await expect(next).toBeFocused();

  await search(page, `${marker} missing`);
  await expect(page.getByText('No tasks found')).toBeVisible();
  await page.getByRole('button', { name: 'Clear filters' }).last().press('Enter');
  await expect(newTask(page).filter({ visible: true })).toBeFocused();
});

test('shows an error toast above the open editor, once, and lets it be closed', async ({
  page,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  await signIn(page);
  await page.route(/\/v1\/tasks\?.*search=/, (route) => route.abort());

  await page.getByRole('searchbox', { name: 'Search' }).fill('offline');
  await newTask(page).click();

  const inside = dialog(page).locator('.toast');
  await expect(inside).toContainText('Cannot reach the server.');
  expect(await timesAnnounced(page, (await inside.innerText()).trim())).toBe(1);
  await inside.getByRole('button', { name: 'Close' }).click();
  await expect(page.locator('.toast')).toHaveCount(0);
  await expect(dialog(page)).toBeVisible();
});

test('leaves the focus on Save after a failed save', async ({ page, expectsHttpErrors }) => {
  expectsHttpErrors.value = true;
  await signIn(page);
  await newTask(page).click();
  await dialog(page).getByLabel('Description').fill('never stored');
  await page.route(/\/v1\/tasks$/, (route) => route.abort());

  await dialog(page).getByLabel('Description').press('Enter');

  await expect(dialog(page).getByRole('alert')).toBeVisible();
  await expect(dialog(page).getByRole('button', { name: 'Save' })).toBeFocused();
});

test('sizes the dialog of the phone as the screen minus 32', async ({ page, api, marker }) => {
  await api.create(`${marker} dialog`);
  await signIn(page);
  await search(page, marker);

  await taskItem(page, marker)
    .getByRole('button', { name: /^Delete/ })
    .click();

  const box = await dialog(page).boundingBox();
  expect(box!.width).toBe(isPhone(page) ? 390 - 32 : 480);
});
