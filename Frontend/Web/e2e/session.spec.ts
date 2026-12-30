import { Page } from '@playwright/test';
import { USER, expect, isPhone, search, signIn, taskItem, test } from './support';

const EXPIRED = 'Your session has expired. Please sign in again.';
const signOut = (page: Page) => page.getByRole('button', { name: 'Sign out' }).click();

/** The next list request reaches the API with a token it refuses, as an expired one would be. */
async function spoilNextToken(page: Page): Promise<void> {
  await page.route(
    /\/v1\/tasks\?/,
    async (route) => {
      if (route.request().method() === 'OPTIONS') return route.fallback();
      const headers = { ...route.request().headers(), authorization: 'Bearer spoiled' };
      await route.continue({ headers });
    },
    { times: 1 },
  );
}

test('validates the login, refuses a wrong password and signs in', async ({
  page,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  await page.goto('/tasks');
  await expect(page).toHaveURL('/login');
  await expect(page.getByLabel('Username')).toBeFocused();
  await expect(page.getByRole('alert')).toHaveCount(0);

  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByText('Enter your username.')).toBeVisible();
  await expect(page.getByText('Enter your password.')).toBeVisible();

  await page.getByLabel('Username').fill(USER.name);
  await page.getByLabel('Username').press('Enter');
  await expect(page.getByLabel('Password')).toBeFocused();
  await page.getByLabel('Password').fill('wrong-password');
  await page.getByLabel('Password').press('Enter');

  await expect(page.getByRole('alert')).toHaveText('Invalid username or password.');
  await expect(page.getByLabel('Password')).toHaveValue('');
  await expect(page.getByLabel('Password')).toBeFocused();
  await expect(page.getByText('Enter your password.')).toHaveCount(0);

  await page.getByLabel('Password').fill(USER.password);
  await page.getByLabel('Password').press('Enter');
  await expect(page).toHaveURL('/tasks');
  if (!isPhone(page)) await expect(page.getByText(USER.name, { exact: true })).toBeVisible();
});

test('signs out to an empty login and keeps nothing in the browser', async ({ page, context }) => {
  await signIn(page);
  const logout = page.waitForResponse(
    (response) => response.url().endsWith('/auth/logout') && response.request().method() === 'POST',
  );

  await signOut(page);

  await expect(page).toHaveURL('/login');
  await expect(page.getByLabel('Username')).toHaveValue('');
  await expect(page.getByRole('alert')).toHaveCount(0);
  expect((await logout).status()).toBe(204);
  expect(await page.evaluate(() => localStorage.length + sessionStorage.length)).toBe(0);
  expect(await context.cookies()).toEqual([]);
  await page.goBack();
  await expect(page).toHaveURL('/login');
});

test('asks for a new login after a page reload, without a banner', async ({ page }) => {
  await signIn(page);

  await page.reload();

  await expect(page).toHaveURL('/login');
  await expect(page.getByRole('alert')).toHaveCount(0);
});

test('renews a refused access token without the user noticing', async ({
  page,
  api,
  marker,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  await api.create(`${marker} renewal`);
  await signIn(page);
  await spoilNextToken(page);
  const refresh = page.waitForResponse(
    (response) =>
      response.url().endsWith('/auth/refresh') && response.request().method() === 'POST',
  );

  await search(page, marker);

  expect((await refresh).status()).toBe(200);
  await expect(taskItem(page, `${marker} renewal`)).toBeVisible();
  await expect(page).toHaveURL('/tasks');
  // The task screen keeps an empty alert region for the errors of the period.
  await expect(page.getByRole('alert').filter({ hasText: /\S/ })).toHaveCount(0);
});

test('goes to login with a warning when the session cannot be renewed', async ({
  page,
  request,
  expectsHttpErrors,
}) => {
  expectsHttpErrors.value = true;
  const login = page.waitForResponse(
    (response) => response.url().endsWith('/auth/login') && response.request().method() === 'POST',
  );
  await signIn(page);
  const { refreshToken } = await (await login).json();
  // Ends the session on the server, as the 8 hour limit would.
  const loginUrl = (await login).url();
  await request.post(loginUrl.replace(/login$/, 'logout'), { data: { refreshToken } });
  await spoilNextToken(page);

  await search(page, 'anything');

  await expect(page).toHaveURL('/login');
  await expect(page.getByRole('alert')).toHaveText(EXPIRED);
  await expect(page.locator('.toast')).toHaveCount(0);
});
