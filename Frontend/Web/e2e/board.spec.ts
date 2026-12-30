import { Locator, Page } from '@playwright/test';
import { expect, isPhone, openFilters, search, signIn, test, toast, visibleTasks } from './support';

const TODO = 0;
const DOING = 1;
const DONE = 2;

const button = (page: Page, name: string) => page.getByRole('button', { name, exact: true });
const column = (page: Page, status: number) =>
  page.locator(`app-board-column[data-column="${status}"]`);
const cards = (page: Page, status: number) => column(page, status).locator('li.card');
const card = (page: Page, status: number, text: string) =>
  cards(page, status).filter({ hasText: text });
const total = (page: Page, status: number) => column(page, status).locator('.column__total');
/** Where content 1200 wide starts when centred beside the gutter of the scrollbar. */
const centred = (page: Page) =>
  page.locator('main').evaluate((main) => (main.clientWidth - 1200) / 2);
const newTask = (page: Page) => page.locator('[data-new-task]').filter({ visible: true });
const tab = (page: Page, name: string) =>
  page.getByRole('button', { name: new RegExp(`^${name}( \\(\\d+\\))?$`) });
const preview = (page: Page) => page.locator('.cdk-drag-preview');

/** Returns once the three columns have answered the search, so that nothing arrives later. */
async function openBoard(page: Page, text: string): Promise<void> {
  await signIn(page);
  await button(page, 'Board').click();
  const searched = [TODO, DOING, DONE].map((status) =>
    page.waitForResponse(
      (response) =>
        response.request().method() === 'GET' &&
        response.url().includes('search=') &&
        response.url().includes(`status=${status}`),
    ),
  );
  await search(page, text);
  await Promise.all(searched);
}

/** Picks a card up by its description and holds it over another column. */
async function dragOver(page: Page, source: Locator, status: number): Promise<void> {
  const from = (await source.locator('.card__description').boundingBox())!;
  await page.mouse.move(from.x + 20, from.y + 10);
  await page.mouse.down();
  const to = (await column(page, status).boundingBox())!;
  await page.mouse.move(to.x + to.width / 2, to.y + to.height / 2, { steps: 8 });
  await expect(preview(page)).toHaveCount(1);
}

/** Counts the status changes the browser sends from now on. */
function watchChanges(page: Page): { count: number } {
  const changes = { count: 0 };
  page.on('request', (request) => (changes.count += request.method() === 'PATCH' ? 1 : 0));
  return changes;
}

test.describe('view switch', () => {
  test('changes the view, remembers it and keeps the focus on the segment', async ({
    page,
    api,
    marker,
  }) => {
    await api.create(`${marker} switch`);
    await signIn(page);
    expect(await page.evaluate(() => localStorage.length)).toBe(0);
    await expect(button(page, 'List')).toHaveAttribute('aria-pressed', 'true');

    await button(page, 'Board').press('Enter');

    await expect(button(page, 'Board')).toHaveAttribute('aria-pressed', 'true');
    await expect(button(page, 'Board')).toBeFocused();
    await expect(cards(page, TODO).first()).toBeVisible();
    expect(await page.evaluate(() => localStorage.getItem('taskmanager.view'))).toBe('board');

    await page.reload();
    await signIn(page);
    await expect(button(page, 'Board')).toHaveAttribute('aria-pressed', 'true');
    await expect(page.locator('app-board-column')).toHaveCount(3);

    await button(page, 'List').click();
    await expect(page.locator('app-board-column')).toHaveCount(0);
    expect(await page.evaluate(() => localStorage.getItem('taskmanager.view'))).toBe('list');
  });

  for (const width of [1366, 1920]) {
    test(`keeps the toolbar in place at ${width}, with a content 1200 wide`, async ({ page }) => {
      test.skip(isPhone(page), 'a desktop width');
      await page.setViewportSize({ width, height: 800 });
      await signIn(page);
      const box = () => page.locator('app-task-toolbar').boundingBox();
      const list = (await box())!;

      await button(page, 'Board').click();
      await expect(page.locator('app-board-column')).toHaveCount(3);
      const board = (await box())!;

      expect([list.x, list.width]).toEqual([await centred(page), 1200]);
      expect([board.x, board.width]).toEqual([list.x, list.width]);
    });
  }

  test('scrolls a low board with the wheel over its side margins', async ({
    page,
    api,
    marker,
  }) => {
    test.skip(isPhone(page), 'a desktop window');
    await api.create(`${marker} low`);
    await page.setViewportSize({ width: 1366, height: 400 });
    await openBoard(page, marker);
    await expect(cards(page, TODO)).toHaveCount(1);
    const scroller = page.locator('main');
    expect((await scroller.boundingBox())!.width).toBe(1366);

    await page.mouse.move(20, 300);
    await page.mouse.wheel(0, 200);

    await expect.poll(() => scroller.evaluate((main) => main.scrollTop)).toBeGreaterThan(0);
    expect((await page.locator('app-task-toolbar').boundingBox())!.x).toBe(await centred(page));
  });

  test('fits a 360 wide screen', async ({ page }) => {
    await signIn(page);
    await page.setViewportSize({ width: 360, height: 700 });

    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);

    expect(overflow).toBe(0);
    await expect(button(page, 'Board')).toBeInViewport({ ratio: 1 });
    await expect(button(page, 'Sign out')).toBeInViewport({ ratio: 1 });
  });

  test('reloads the view on screen when a change sent from the other one ends', async ({
    page,
    api,
    marker,
  }) => {
    await api.create(`${marker} slow`);
    await openBoard(page, marker);
    let release!: () => void;
    const held = new Promise<void>((resolve) => (release = resolve));
    await page.route(/\/v1\/tasks\/\d+\/status/, async (route) => {
      if (route.request().method() !== 'OPTIONS') await held;
      await route.fallback();
    });
    await card(page, TODO, marker).getByRole('button', { name: 'Start' }).click();
    await button(page, 'List').click();
    await expect(visibleTasks(page).filter({ hasText: 'To do' })).toHaveCount(1);

    release();

    await expect(toast(page)).toHaveText('Task moved to Doing.');
    await expect(visibleTasks(page).filter({ hasText: 'Doing' })).toHaveCount(1);
  });

  test('keeps search and priority, and drops the status filter', async ({ page, api, marker }) => {
    await api.create(`${marker} kept high`, 2);
    await api.create(`${marker} kept low`, 0, 1);
    await signIn(page);
    await search(page, marker);
    await openFilters(page);
    await page.getByLabel('Status').selectOption({ label: 'Doing' });
    await page.getByLabel('Priority').selectOption({ label: 'High' });

    await button(page, 'Board').click();

    await expect(page.getByRole('combobox', { name: 'Status' })).toHaveCount(0);
    await expect(page.getByRole('searchbox', { name: 'Search' })).toHaveValue(marker);
    await expect(cards(page, TODO)).toHaveCount(1);
    await expect(cards(page, DOING)).toHaveCount(0);
    await expect(page.getByText('1 task', { exact: true })).toBeVisible();

    await button(page, 'List').click();
    await openFilters(page);
    await expect(page.getByLabel('Status').locator('option:checked')).toHaveText('All');
    await expect(page.getByLabel('Priority').locator('option:checked')).toHaveText('High');
  });
});

test.describe('drag', () => {
  test.skip(({ viewport }) => viewport!.width < 1024, 'there is no drag below 1024');

  test('moves a card one step, forward and back', async ({ page, api, marker }) => {
    await api.create(`${marker} dragged`);
    await api.create(`${marker} waiting`, 0, 1);
    await openBoard(page, marker);
    await expect(total(page, DOING)).toHaveText('1');

    await dragOver(page, card(page, TODO, 'dragged'), DOING);
    await expect(column(page, DOING)).toHaveClass(/column--over/);
    await expect(column(page, DOING)).toHaveCSS('outline-style', 'dashed');
    await expect(column(page, TODO).locator('.cdk-drag-placeholder')).toHaveCount(1);
    await expect(column(page, DOING).locator('.cdk-drag-placeholder')).toHaveCount(0);
    await page.mouse.up();

    await expect(toast(page)).toHaveText('Task moved to Doing.');
    await expect(card(page, DOING, 'dragged')).toBeVisible();
    await expect(total(page, TODO)).toHaveText('0');
    await expect(total(page, DOING)).toHaveText('2');
    await expect(preview(page)).toHaveCount(0);
    await expect(column(page, TODO).getByText('No tasks found')).toBeVisible();

    await expect(
      card(page, DOING, 'dragged').getByRole('button', { name: 'Complete' }),
    ).toHaveAttribute('aria-disabled', 'false');
    await dragOver(page, card(page, DOING, 'dragged'), TODO);
    await page.mouse.up();
    await expect(toast(page)).toHaveText('Task moved to To do.');
    await expect(card(page, TODO, 'dragged')).toBeVisible();
  });

  test('refuses a column two steps away', async ({ page, api, marker }) => {
    await api.create(`${marker} refused`);
    await openBoard(page, marker);
    const changes = watchChanges(page);

    await dragOver(page, card(page, TODO, marker), DONE);

    await expect(total(page, DONE)).toHaveText('Move to Doing first.');
    await expect(column(page, DONE)).not.toHaveClass(/column--(allowed|over)/);
    await expect(column(page, DONE)).toHaveCSS('cursor', 'not-allowed');
    await page.mouse.up();

    await expect(total(page, DONE)).toHaveText('0');
    await expect(card(page, TODO, marker)).toBeVisible();
    expect(changes.count).toBe(0);
  });

  for (const [cause, cancel] of [
    ['Escape', (page: Page) => page.keyboard.press('Escape')],
    ['window blur', (page: Page) => page.evaluate(() => window.dispatchEvent(new Event('blur')))],
    ['narrowing below 1024', (page: Page) => page.setViewportSize({ width: 900, height: 800 })],
  ] as const) {
    test(`is cancelled by ${cause}, sending nothing`, async ({ page, api, marker }) => {
      await api.create(`${marker} cancelled`);
      await openBoard(page, marker);
      const changes = watchChanges(page);
      await dragOver(page, card(page, TODO, marker), DOING);

      await cancel(page);

      await expect(preview(page)).toHaveCount(0);
      await expect(page.locator('.cdk-drag-placeholder')).toHaveCount(0);
      await page.mouse.up();
      await expect(card(page, TODO, marker)).toHaveCount(1);
      await expect(total(page, TODO)).toHaveText('1');
      expect(changes.count).toBe(0);
    });
  }

  test('takes the card back after a 409, and shows where another user put it', async ({
    page,
    api,
    marker,
    expectsHttpErrors,
  }) => {
    expectsHttpErrors.value = true;
    const task = await api.create(`${marker} shared`);
    await openBoard(page, marker);
    await expect(card(page, TODO, marker)).toBeVisible();
    await api.setStatus(task.id, DOING);

    await dragOver(page, card(page, TODO, marker), DOING);
    await page.mouse.up();

    await expect(toast(page)).toContainText('Task is already "Doing".');
    await expect(card(page, DOING, marker)).toBeVisible();
    await expect(total(page, TODO)).toHaveText('0');
    await expect(total(page, DOING)).toHaveText('1');
  });

  test('takes the card back after a network error, without reloading', async ({
    page,
    api,
    marker,
    expectsHttpErrors,
  }) => {
    expectsHttpErrors.value = true;
    await api.create(`${marker} offline`);
    await openBoard(page, marker);
    await expect(total(page, DONE)).toHaveText('0');
    let reloads = 0;
    page.on('request', (request) => (reloads += request.url().includes('/tasks?') ? 1 : 0));
    await page.route(/\/v1\/tasks\/\d+\/status/, (route) =>
      route.request().method() === 'OPTIONS' ? route.fallback() : route.abort(),
    );

    await dragOver(page, card(page, TODO, marker), DOING);
    await page.mouse.up();

    await expect(toast(page)).toContainText('Cannot reach the server.');
    await expect(card(page, TODO, marker)).toBeVisible();
    await expect(total(page, TODO)).toHaveText('1');
    await expect(total(page, DOING)).toHaveText('0');
    expect(reloads).toBe(0);
  });

  const control = (page: Page, status: number, marker: string, name: RegExp) =>
    card(page, status, marker).getByRole('button', { name });

  test('keeps the focus with the task of a focused card that is dropped', async ({
    page,
    api,
    marker,
  }) => {
    await api.create(`${marker} held`);
    await openBoard(page, marker);
    await control(page, TODO, marker, /^Start$/).focus();

    await dragOver(page, card(page, TODO, marker), DOING);
    await page.mouse.up();

    await expect(toast(page)).toHaveText('Task moved to Doing.');
    await expect(control(page, DOING, marker, /^Complete$/)).toHaveAttribute(
      'aria-disabled',
      'false',
    );
    await expect(control(page, DOING, marker, /^Complete$/)).toBeFocused();
  });

  test('puts the focus back where it was on cancel and on rollback', async ({
    page,
    api,
    marker,
    expectsHttpErrors,
  }) => {
    expectsHttpErrors.value = true;
    await api.create(`${marker} back`);
    await openBoard(page, marker);
    const remove = control(page, TODO, marker, /^Delete/);
    await remove.focus();
    await dragOver(page, card(page, TODO, marker), DOING);
    await page.keyboard.press('Escape');
    await page.mouse.up();
    await expect(remove).toBeFocused();

    await dragOver(page, card(page, TODO, marker), DONE);
    await page.mouse.up();
    await expect(remove).toBeFocused();

    await page.route(/\/v1\/tasks\/\d+\/status/, (route) =>
      route.request().method() === 'OPTIONS' ? route.fallback() : route.abort(),
    );
    await dragOver(page, card(page, TODO, marker), DOING);
    await page.mouse.up();

    await expect(toast(page)).toContainText('Cannot reach the server.');
    await expect(remove).toBeFocused();
  });

  test('does not start on a button, and does not move the focus', async ({ page, api, marker }) => {
    await api.create(`${marker} focus`);
    await openBoard(page, marker);
    const box = page.getByRole('searchbox', { name: 'Search' });
    const start = (await card(page, TODO, marker)
      .getByRole('button', { name: 'Start' })
      .boundingBox())!;
    await page.mouse.move(start.x + 10, start.y + 10);
    await page.mouse.down();
    const target = (await column(page, DOING).boundingBox())!;
    await page.mouse.move(target.x + target.width / 2, start.y + 10, { steps: 5 });
    await expect(preview(page)).toHaveCount(0);
    await page.mouse.up();

    await box.focus();
    await dragOver(page, card(page, TODO, marker), DOING);
    await page.mouse.up();

    await expect(toast(page)).toHaveText('Task moved to Doing.');
    await expect(
      card(page, DOING, marker).getByRole('button', { name: 'Complete' }),
    ).toHaveAttribute('aria-disabled', 'false');
    await expect(box).toBeFocused();
  });
});

test.describe('board', () => {
  test('walks a task through the columns with its buttons, keyboard only', async ({
    page,
    api,
    marker,
  }) => {
    await api.create(`${marker} keys`);
    await openBoard(page, marker);
    const phone = isPhone(page);
    const step = async (from: number, name: string, to: number, next: string, message: string) => {
      await card(page, from, marker).getByRole('button', { name, exact: true }).press('Enter');
      await expect(toast(page)).toHaveText(message);
      await expect(card(page, to, marker)).toHaveCount(1);
      if (phone) {
        // The card left the tab on screen.
        await expect(card(page, to, marker)).toBeHidden();
        await expect(newTask(page)).toBeFocused();
        await tab(page, ['To do', 'Doing', 'Done'][to]).press('Enter');
      } else {
        await expect(card(page, to, marker).getByRole('button', { name: next })).toBeFocused();
      }
    };

    await step(TODO, 'Start', DOING, 'Complete', 'Task moved to Doing.');
    await step(DOING, 'Complete', DONE, 'Reopen', 'Task moved to Done.');
    await expect(card(page, DONE, marker)).toContainText('Finished');
    await step(DONE, 'Reopen', DOING, 'Complete', 'Task moved to Doing.');
    await step(DOING, 'Move back', TODO, 'Start', 'Task moved to To do.');
  });

  test('edits, creates and deletes, with the focus where the design puts it', async ({
    page,
    api,
    marker,
  }) => {
    await api.create(`${marker} old`, 0, 1);
    await openBoard(page, marker);
    if (isPhone(page)) await tab(page, 'Doing').click();
    const edit = () => card(page, DOING, marker).getByRole('button', { name: /^Edit/ });
    const dialog = page.getByRole('dialog');

    await edit().press('Enter');
    await dialog.getByLabel('Description').fill(`${marker} renamed`);
    await dialog.getByLabel('Description').press('Enter');
    await expect(card(page, DOING, `${marker} renamed`)).toBeVisible();
    await expect(edit()).toBeFocused();

    await button(page, 'New task').first().press('Enter');
    await dialog.getByLabel('Description').fill(`${marker} added`);
    await dialog.getByLabel('Description').press('Enter');
    await expect(card(page, TODO, `${marker} added`)).toBeVisible();
    await expect(button(page, 'New task').first()).toBeFocused();

    await card(page, TODO, `${marker} added`)
      .getByRole('button', { name: /^Delete/ })
      .press('Enter');
    await dialog.getByRole('button', { name: 'Delete' }).press('Enter');
    await expect(toast(page)).toHaveText('Task deleted.');
    await expect(card(page, TODO, `${marker} added`)).toHaveCount(0);
    await expect(newTask(page)).toBeFocused();
  });

  test('shows the load failure in each column, and tries the three again', async ({
    page,
    api,
    marker,
    expectsHttpErrors,
  }) => {
    expectsHttpErrors.value = true;
    await api.create(`${marker} offline`);
    await signIn(page);
    await search(page, marker);
    await page.route(/\/v1\/tasks\?/, (route) => route.abort());
    await button(page, 'Board').click();
    const failed = page
      .getByRole('heading', { name: 'Could not load tasks' })
      .filter({ visible: true });
    await expect(failed).toHaveCount(isPhone(page) ? 1 : 3);
    await expect(page.getByText('1 task', { exact: true })).toHaveCount(0);

    await page.unroute(/\/v1\/tasks\?/);
    await button(page, 'Try again').first().press('Enter');

    await expect(card(page, TODO, marker)).toBeVisible();
    await expect(failed).toHaveCount(0);
    await expect(newTask(page)).toBeFocused();
  });

  test('loads more, and keeps what was loaded after a change', async ({ page, api, marker }) => {
    for (let index = 1; index <= 21; index++) await api.create(`${marker} item ${index}`);
    await openBoard(page, marker);
    await expect(cards(page, TODO)).toHaveCount(20);
    await expect(page.getByText('21 tasks')).toBeVisible();

    await button(page, 'Load more').press('Enter');

    await expect(cards(page, TODO)).toHaveCount(21);
    await expect(button(page, 'Load more')).toHaveCount(0);
    await expect(newTask(page)).toBeFocused();
    const sent = page.waitForRequest((request) => request.url().includes('pageSize=40'));
    await cards(page, TODO).last().getByRole('button', { name: 'Start' }).click();
    await sent;
    // The task left To do: the 20 that are left fill the two pages that were loaded.
    await expect(cards(page, TODO)).toHaveCount(20);
  });

  test('searches and filters by priority over the three columns', async ({ page, api, marker }) => {
    await api.create(`${marker} alpha`, 2);
    await api.create(`${marker} bravo`, 0, 1);
    await api.create(`${marker} charlie`, 2, 2);
    await openBoard(page, marker);
    await expect(page.getByText('3 tasks')).toBeVisible();

    await openFilters(page);
    await page.getByLabel('Priority').selectOption({ label: 'High' });

    await expect(page.getByText('2 tasks')).toBeVisible();
    await expect(cards(page, DOING)).toHaveCount(0);
    await expect(column(page, DOING).locator('.column__empty')).toHaveText('No tasks found');
    if (isPhone(page)) await expect(button(page, 'Filters (1)')).toBeVisible();

    await button(page, 'Clear filters').click();
    await expect(cards(page, DOING).filter({ hasText: `${marker} bravo` })).toHaveCount(1);
    await expect(page.getByRole('searchbox', { name: 'Search' })).toHaveValue('');
    await expect(newTask(page)).toBeFocused();
  });

  test('shows one column at a time on the phone, chosen with the tabs', async ({
    page,
    api,
    marker,
  }) => {
    test.skip(!isPhone(page), 'the tabs are for below 1024');
    await api.create(`${marker} first`);
    await api.create(`${marker} second`, 0, 1);
    await openBoard(page, marker);

    await expect(tab(page, 'To do')).toHaveText('To do (1)');
    await expect(tab(page, 'To do')).toHaveAttribute('aria-pressed', 'true');
    await expect(card(page, TODO, 'first')).toBeVisible();
    await expect(card(page, DOING, 'second')).toBeHidden();

    await tab(page, 'Doing').click();
    await expect(card(page, DOING, 'second')).toBeVisible();
    await expect(card(page, TODO, 'first')).toBeHidden();
    await expect(visibleTasks(page)).toHaveCount(1);
    await expect(card(page, DOING, 'second')).toHaveClass(/cdk-drag-disabled/);

    let requests = 0;
    page.on('request', (request) => (requests += request.url().includes('/tasks?') ? 1 : 0));
    await page.setViewportSize({ width: 1280, height: 800 });
    await expect(card(page, TODO, 'first')).toBeVisible();
    await expect(card(page, DOING, 'second')).toBeVisible();
    expect(requests).toBe(0);
  });

  test('fits the screen, and only the column bodies scroll', async ({ page, api, marker }) => {
    for (let index = 1; index <= 5; index++)
      await api.create(`${marker} ${index} ${'W'.repeat(95 - marker.length)}`);
    await openBoard(page, marker);
    await expect(cards(page, TODO)).toHaveCount(5);

    const overflow = await page.evaluate(() => {
      const main = document.querySelector('main')!;
      return {
        width: main.scrollWidth - main.clientWidth,
        height: main.scrollHeight - main.clientHeight,
        document: document.documentElement.scrollWidth - innerWidth,
      };
    });

    expect(overflow.width).toBe(0);
    expect(overflow.document).toBe(0);
    if (!isPhone(page)) {
      expect(overflow.height).toBe(0);
      expect((await cards(page, TODO).first().boundingBox())!.height).toBe(180);
    }
  });
});

interface Point {
  x: number;
  y: number;
}

test.describe('drag on a wide touch screen', () => {
  test.skip(({ viewport }) => viewport!.width < 1024, 'there is no drag below 1024');
  test.use({ hasTouch: true });

  test('scrolls with a swipe, and drags after a press of 300 ms', async ({ page, api, marker }) => {
    for (let index = 1; index <= 6; index++) await api.create(`${marker} touch ${index}`);
    await openBoard(page, marker);
    await expect(cards(page, TODO)).toHaveCount(6);
    const session = await page.context().newCDPSession(page);
    const body = column(page, TODO).locator('.column__body');
    const touch = (type: 'touchStart' | 'touchMove' | 'touchEnd', x = 0, y = 0) =>
      session.send('Input.dispatchTouchEvent', {
        type,
        touchPoints: type === 'touchEnd' ? [] : [{ x, y }],
      });
    const center = async (locator: Locator) => {
      const box = (await locator.boundingBox())!;
      return { x: box.x + box.width / 2, y: box.y + box.height / 2 };
    };
    /** A finger pressed for a time, moved from one point to another and lifted. */
    const swipe = async (from: Point, to: Point, pressFor: number) => {
      await touch('touchStart', from.x, from.y);
      await page.waitForTimeout(pressFor);
      for (let step = 1; step <= 6; step++) {
        await touch(
          'touchMove',
          from.x + ((to.x - from.x) * step) / 6,
          from.y + ((to.y - from.y) * step) / 6,
        );
      }
      await touch('touchEnd');
    };
    const scrolled = () => body.evaluate((element) => element.scrollTop);
    const swipeUp = async () => {
      await body.evaluate((element) => (element.scrollTop = 0));
      const from = await center(cards(page, TODO).nth(1).locator('.card__description'));
      await swipe(from, { x: from.x, y: from.y - 150 }, 0);
      await expect.poll(scrolled).toBeGreaterThan(0);
    };
    const changes = watchChanges(page);

    await swipeUp();
    expect(changes.count).toBe(0);

    await body.evaluate((element) => (element.scrollTop = 0));
    const card = cards(page, TODO).first().locator('.card__description');
    await swipe(await center(card), await center(column(page, DOING)), 400);
    await expect(toast(page)).toHaveText('Task moved to Doing.');
    await expect(cards(page, DOING)).toHaveCount(1);
    await expect(cards(page, TODO)).toHaveCount(5);

    // After a drag CDK has written its own styles on the cards.
    await swipeUp();
    expect(changes.count).toBe(1);
  });

  test('cancels the drag when the system takes the touch over', async ({ page, api, marker }) => {
    await api.create(`${marker} taken`);
    await openBoard(page, marker);
    const changes = watchChanges(page);
    const session = await page.context().newCDPSession(page);
    const from = (await card(page, TODO, marker).locator('.card__description').boundingBox())!;
    const to = (await column(page, DOING).boundingBox())!;
    const touch = (type: 'touchStart' | 'touchMove' | 'touchCancel', point?: Point) =>
      session.send('Input.dispatchTouchEvent', { type, touchPoints: point ? [point] : [] });

    await touch('touchStart', { x: from.x + 20, y: from.y + 10 });
    await page.waitForTimeout(400);
    await touch('touchMove', { x: from.x + 60, y: from.y + 10 });
    await touch('touchMove', { x: to.x + to.width / 2, y: to.y + 100 });
    await expect(preview(page)).toHaveCount(1);
    await touch('touchCancel');

    await expect(preview(page)).toHaveCount(0);
    await expect(card(page, TODO, marker)).toBeVisible();
    await expect(total(page, DOING)).toHaveText('0');
    expect(changes.count).toBe(0);
  });
});
