import { Locator, Page } from '@playwright/test';
import {
  expect,
  isPhone,
  openFilters,
  search,
  signIn,
  taskItem,
  test,
  visibleTasks,
} from './support';

const dayFromToday = (offset: number) => {
  const day = new Date();
  day.setDate(day.getDate() + offset);
  // The one common locale that writes YYYY-MM-DD.
  return new Intl.DateTimeFormat('en-CA').format(day);
};

/** Types a date key by key, over whatever the field holds. */
async function typeDay(field: Locator, iso: string): Promise<void> {
  const keys = field.page().keyboard;
  const [year, month, day] = iso.split('-');
  // The filters of the phone open on the next frame, and a hidden field takes no focus.
  await expect(field).toBeVisible();
  await field.focus();
  // The order of the parts is the browser's: typed once to find it out.
  // Delete empties the field and leaves the caret on its first part.
  await field.press('Delete');
  await keys.type('10112000');
  const monthFirst = (await field.inputValue()) === '2000-10-11';
  await field.press('Delete');
  await keys.type((monthFirst ? month + day : day + month) + year);
  await expect(field).toHaveValue(iso);
}

/** The period of the task screen; the report has fields of the same names. */
const periodOf = (page: Page, screen = 'app-task-toolbar') => {
  const fields = page.locator(screen).getByRole('group', { name: 'Period' });
  return {
    date: fields.getByLabel('Date', { exact: true }),
    from: fields.getByLabel('From', { exact: true }),
    to: fields.getByLabel('To', { exact: true }),
  };
};

test('filters by the creation date, typed again after it is emptied', async ({
  page,
  api,
  marker,
}) => {
  await api.create(`${marker} today`);
  await signIn(page);
  await search(page, marker);
  await openFilters(page);
  const { from } = periodOf(page);

  await typeDay(from, dayFromToday(1));
  await expect(page.getByText('No tasks found')).toBeVisible();

  await from.press('Delete');
  await expect(from).toHaveValue('');
  await expect(taskItem(page, `${marker} today`)).toBeVisible();

  await from.press('Delete');
  await page.keyboard.press('Tab');
  await typeDay(from, dayFromToday(-1));
  await expect(taskItem(page, `${marker} today`)).toBeVisible();

  await page.getByRole('button', { name: 'Clear From date' }).click();
  await expect(from).toBeFocused();
  await expect(from).toHaveValue('');
});

test('filters by the finish date, where only Done tasks count', async ({ page, api, marker }) => {
  await api.create(`${marker} finished`, 0, 2);
  await api.create(`${marker} open`);
  await signIn(page);
  await search(page, marker);
  await openFilters(page);
  const { date, from, to } = periodOf(page);

  await date.selectOption({ label: 'Finished' });
  await typeDay(from, dayFromToday(-1));
  await typeDay(to, dayFromToday(1));

  await expect(visibleTasks(page)).toHaveCount(1);
  await expect(taskItem(page, `${marker} finished`)).toBeVisible();

  await page.getByLabel('Status').selectOption({ label: 'To do' });
  await expect(page.getByText('Only Done tasks have a finish date.')).toBeVisible();
});

test('refuses From after To, and keeps the last period', async ({ page, api, marker }) => {
  await api.create(`${marker} today`);
  await signIn(page);
  await search(page, marker);
  await openFilters(page);
  const { from, to } = periodOf(page);
  await typeDay(to, dayFromToday(1));

  await typeDay(from, dayFromToday(2));

  await expect(page.getByRole('alert')).toContainText(
    'End date must not be before the start date.',
  );
  await expect(from).toHaveAttribute('aria-invalid', 'true');
  await expect(to).toHaveAttribute('aria-invalid', 'true');
  await expect(taskItem(page, `${marker} today`)).toBeVisible();

  await typeDay(from, dayFromToday(-1));
  await expect(from).toHaveAttribute('aria-invalid', 'false');
});

test('reaches the period by Tab, after Sort by and New task', async ({ page }) => {
  await signIn(page);
  await openFilters(page);
  const { date, from, to } = periodOf(page);
  /** A date field takes one Tab for each of its parts. */
  const tabTo = async (target: Locator) => {
    for (let press = 0; press < 5; press++) {
      await page.keyboard.press('Tab');
      if (await target.evaluate((element) => element === document.activeElement)) break;
    }
    await expect(target).toBeFocused();
  };

  await page.getByLabel('Sort by').focus();
  if (!isPhone(page)) {
    await tabTo(page.locator('app-task-toolbar').getByRole('button', { name: 'New task' }));
  }
  await tabTo(date);
  await tabTo(from);
  await tabTo(to);
});

test('gives the period on screen to the report', async ({ page, marker }) => {
  await signIn(page);
  await search(page, marker);
  await openFilters(page);
  const screen = periodOf(page);
  await screen.date.selectOption({ label: 'Finished' });
  await typeDay(screen.from, dayFromToday(-7));
  await typeDay(screen.to, dayFromToday(0));

  await page.getByRole('button', { name: 'Report', exact: true }).click();
  const report = periodOf(page, 'app-report-page');

  await expect(report.date.locator('option:checked')).toHaveText('Finished');
  await expect(report.from).toHaveValue(dayFromToday(-7));
  await expect(report.to).toHaveValue(dayFromToday(0));

  const answer = page.waitForResponse((response) => response.url().includes('/tasks/report?'));
  const tab = page.context().waitForEvent('page');
  await report.to.press('Enter');

  const query = new URL((await answer).url()).searchParams;
  expect([query.get('dateField'), query.get('dateFrom'), query.get('dateTo')]).toEqual([
    'finished',
    dayFromToday(-7),
    dayFromToday(0),
  ]);
  await (await tab).close();
});
