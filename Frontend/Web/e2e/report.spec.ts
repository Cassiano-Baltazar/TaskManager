import { expect, openFilters, search, signIn, test, toast } from './support';

test('makes a PDF of what the list shows, and leaves the list as it was', async ({
  page,
  api,
  marker,
}) => {
  await api.create(`${marker} report`, 2);
  await signIn(page);
  await search(page, marker);
  await openFilters(page);
  await page.getByLabel('Priority').selectOption({ label: 'High' });
  const report = page.getByRole('button', { name: 'Report', exact: true });
  // The task page stays under the report, with fields of the same name.
  const screen = page.locator('app-report-page');

  await report.click();

  await expect(page.getByRole('heading', { name: 'Task report' })).toBeVisible();
  await expect(screen.getByLabel('Search')).toHaveValue(marker);
  await expect(screen.getByLabel('Priority').locator('option:checked')).toHaveText('High');
  await expect(screen.getByLabel('Time zone')).toBeEnabled();

  await screen.getByLabel('Priority').selectOption({ label: 'All' });
  const answer = page.waitForResponse((response) => response.url().includes('/tasks/report?'));
  const tab = page.context().waitForEvent('page');
  await page.getByRole('button', { name: 'Generate PDF' }).click();

  const response = await answer;
  expect(response.status()).toBe(200);
  expect(response.headers()['content-type']).toContain('application/pdf');
  await (await tab).close();
  await expect(toast(page)).toHaveText('Report generated.');

  await page.getByRole('button', { name: 'Back' }).click();

  await expect(report).toBeFocused();
  await openFilters(page);
  await expect(page.getByLabel('Priority').locator('option:checked')).toHaveText('High');
});
