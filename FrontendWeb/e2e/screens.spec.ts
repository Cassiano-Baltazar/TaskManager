import { Page } from '@playwright/test';
import { expect, isPhone, openFilters, search, signIn, taskItem, test, toast } from './support';

/** Screenshots of every screen and state, taken only when E2E_SHOTS_DIR says where to. */
const directory = process.env['E2E_SHOTS_DIR'];
test.skip(!directory, 'E2E_SHOTS_DIR is not set');

const shot = async (page: Page, name: string) =>
  page.screenshot({ path: `${directory}/${isPhone(page) ? 'phone' : 'desktop'}-${name}.png` });

const dialog = (page: Page) => page.getByRole('dialog');

test('login screens', async ({ page, expectsHttpErrors }) => {
  expectsHttpErrors.value = true;
  await page.goto('/login');
  await expect(page.getByLabel('Username')).toBeFocused();
  await shot(page, '01-login');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await shot(page, '02-login-validation');
  await page.getByLabel('Username').fill('admin');
  await page.getByLabel('Password').fill('wrong');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByRole('alert')).toBeVisible();
  await shot(page, '03-login-invalid');

  await signIn(page);
  await page.route(/\/v1\/(tasks\?|auth\/refresh)/, (route) =>
    route.request().method() === 'OPTIONS'
      ? route.fallback()
      : route.fulfill({ status: 401, headers: { 'Access-Control-Allow-Origin': '*' } }),
  );
  await search(page, 'x');
  await expect(page.getByRole('alert')).toBeVisible();
  await shot(page, '04-login-expired');
});

test('list, editor and dialog', async ({ page, api, marker }) => {
  await api.create(`${marker} Prepare the demo for the interview on Friday morning`, 2, 1);
  await api.create(`${marker} Write the README`, 1, 2);
  for (let index = 1; index <= 19; index++)
    await api.create(`${marker} Review item ${index}`, index % 3);
  await signIn(page);
  await search(page, marker);
  await expect(page.getByText('Page 1 of 2')).toBeVisible();
  await page.getByLabel('Search').blur();
  await openFilters(page);
  if (isPhone(page)) await shot(page, '05-list-filters-open');
  if (isPhone(page)) await page.getByRole('button', { name: /^Filters/ }).click();
  await shot(page, '06-list');
  await page.getByRole('button', { name: 'Next', exact: true }).scrollIntoViewIfNeeded();
  await shot(page, '07-list-bottom');

  await search(page, `${marker} Prepare`);
  await taskItem(page, 'Prepare')
    .getByRole('button', { name: /^Edit / })
    .click();
  await expect(dialog(page).getByLabel('Description')).toBeFocused();
  await shot(page, '08-editor-edit');
  await dialog(page).getByLabel('Description').fill(`${marker} changed`);
  await shot(page, '09-editor-unsaved');
  await page.keyboard.press('Escape');

  await page.getByRole('button', { name: 'New task', exact: true }).first().click();
  await dialog(page).getByRole('button', { name: 'Save' }).click();
  await shot(page, '10-editor-new-invalid');
  await page.keyboard.press('Escape');

  await taskItem(page, 'Prepare')
    .getByRole('button', { name: /^Delete / })
    .click();
  await shot(page, '11-delete-dialog');
  await page.keyboard.press('Escape');

  await taskItem(page, 'Prepare').getByRole('button', { name: 'Complete' }).click();
  await expect(toast(page)).toBeVisible();
  await expect(taskItem(page, 'Prepare').getByText('Done')).toBeVisible();
  await shot(page, '12-toast-success');

  await search(page, `${marker} nothing`);
  await expect(page.getByRole('heading', { name: 'No tasks found' })).toBeVisible();
  await shot(page, '13-no-match');
});

test('loading, empty and failed states', async ({ page, expectsHttpErrors }) => {
  expectsHttpErrors.value = true;
  const cors = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Authorization',
  };
  const answers = [
    {
      delay: 1500,
      status: 200,
      json: { data: [], pageIndex: 1, pageSize: 20, totalPages: 0, totalResults: 0 },
    },
    {
      delay: 0,
      status: 500,
      json: {
        success: false,
        message: 'An unexpected error occurred. Please try again.',
        errors: [],
      },
    },
  ];
  let current = 0;
  await page.route(/\/v1\/tasks\?/, async (route) => {
    if (route.request().method() === 'OPTIONS')
      return route.fulfill({ status: 204, headers: cors });
    const { delay, status, json } = answers[current];
    await new Promise((resolve) => setTimeout(resolve, delay));
    await route.fulfill({ status, json, headers: cors });
  });

  await signIn(page);
  await shot(page, '14-loading');
  await expect(page.getByRole('heading', { name: 'No tasks yet' })).toBeVisible();
  await shot(page, '15-empty');

  current = 1;
  await search(page, 'x');
  await expect(toast(page)).toBeVisible();
  await shot(page, '16-toast-error');
});

test('load failed', async ({ page, expectsHttpErrors }) => {
  expectsHttpErrors.value = true;
  await page.route(/\/v1\/tasks\?/, (route) => route.abort());

  await signIn(page);

  await expect(page.getByRole('heading', { name: 'Could not load tasks' })).toBeVisible();
  await shot(page, '17-load-failed');
});
