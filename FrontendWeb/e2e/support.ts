import { APIRequestContext, Locator, Page, expect, test as base } from '@playwright/test';

const API = process.env['E2E_API_URL'] ?? 'http://localhost:9000/TaskManagerAPI/v1';

/** The development users of the database script (see README.md of the repository). */
export const USER = {
  name: process.env['E2E_USER'] ?? 'admin',
  password: process.env['E2E_PASSWORD'] ?? 'Admin@123',
};

export interface TaskRecord {
  readonly id: number;
  readonly description: string;
}

/** Talks to the API beside the browser, to prepare data and to act as another user. */
export class Api {
  constructor(
    private readonly request: APIRequestContext,
    private readonly token: string,
  ) {}

  static async signIn(request: APIRequestContext): Promise<Api> {
    const response = await request.post(`${API}/auth/login`, {
      data: { userName: USER.name, password: USER.password },
    });
    expect(response.ok(), 'the API is running with the development users').toBe(true);
    return new Api(request, (await response.json()).token);
  }

  async create(description: string, priority = 0, status = 0): Promise<TaskRecord> {
    const task: TaskRecord = await this.send('post', '/tasks', { description, priority });
    for (let next = 1; next <= status; next++) await this.setStatus(task.id, next);
    return task;
  }

  setStatus(id: number, status: number) {
    return this.send('patch', `/tasks/${id}/status`, { status });
  }

  delete(id: number) {
    return this.send('delete', `/tasks/${id}`);
  }

  async deleteAll(marker: string): Promise<void> {
    const query = `/tasks?search=${encodeURIComponent(marker)}&pageSize=100`;
    for (const task of (await this.send('get', query)).data) await this.delete(task.id);
    expect((await this.send('get', query)).totalResults).toBe(0);
  }

  private async send(method: 'get' | 'post' | 'patch' | 'delete', path: string, data?: unknown) {
    const headers = { Authorization: `Bearer ${this.token}` };
    const response = await this.request[method](API + path, { headers, data });
    expect(response.ok(), `${method} ${path}: ${response.status()}`).toBe(true);
    return response.status() === 204 ? null : response.json();
  }
}

interface Fixtures {
  api: Api;
  /** Unique text of this test: the tasks that carry it are deleted when the test ends. */
  marker: string;
  /** Set by tests that provoke HTTP errors, which the browser reports on its console. */
  expectsHttpErrors: { value: boolean };
  consoleGuard: void;
}

export const test = base.extend<Fixtures>({
  api: async ({ request }, use) => use(await Api.signIn(request)),

  marker: async ({ api }, use) => {
    const marker = `e2e-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;
    await use(marker);
    await api.deleteAll(marker);
  },

  // Playwright requires the destructuring pattern, even when it is empty.
  // eslint-disable-next-line no-empty-pattern
  expectsHttpErrors: async ({}, use) => use({ value: false }),

  consoleGuard: [
    async ({ page, expectsHttpErrors }, use) => {
      const problems: string[] = [];
      page.on('pageerror', (error) => problems.push(String(error)));
      page.on('console', (message) => {
        if (['error', 'warning'].includes(message.type())) problems.push(message.text());
      });
      await use();
      const unexpected = problems.filter(
        (text) => !(expectsHttpErrors.value && text.startsWith('Failed to load resource')),
      );
      expect(unexpected, 'browser console').toEqual([]);
    },
    { auto: true },
  ],
});

export { expect };

export const isPhone = (page: Page) => page.viewportSize()!.width < 1024;

export async function signIn(page: Page): Promise<void> {
  await page.goto('/login');
  await page.getByLabel('Username').fill(USER.name);
  await page.getByLabel('Password').fill(USER.password);
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByRole('searchbox', { name: 'Search' })).toBeVisible();
}

export async function search(page: Page, text: string): Promise<void> {
  const box = page.getByRole('searchbox', { name: 'Search' });
  await box.fill(text);
  await box.press('Enter');
}

/** The table row or the card of a task, whichever the layout shows. */
export const taskItem = (page: Page, description: string): Locator =>
  page.locator('tbody tr, li.card').filter({ hasText: description, visible: true });

export const visibleTasks = (page: Page): Locator =>
  page.locator('tbody tr, li.card').filter({ visible: true });

/** The toast of the page; an open dialog shows a copy of it, the only one that can be reached then. */
export const toast = (page: Page): Locator => page.locator('app-root > app-toast-outlet .toast');

/** On the phone the selects are behind the Filters button. */
export async function openFilters(page: Page): Promise<void> {
  const toggle = page.getByRole('button', { name: /^Filters/ });
  if (isPhone(page) && (await toggle.getAttribute('aria-expanded')) === 'false')
    await toggle.click();
}
