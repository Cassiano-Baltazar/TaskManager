import { defineConfig, devices } from '@playwright/test';

/** The API must already be running; see README.md. */
export default defineConfig({
  testDir: './e2e',
  // One database for every test: run them one at a time.
  workers: 1,
  forbidOnly: true,
  reporter: 'list',
  use: {
    baseURL: 'http://localhost:4200',
    // The installed Edge, so that no browser has to be downloaded.
    channel: 'msedge',
    trace: 'retain-on-failure',
  },
  projects: [
    { name: 'desktop', use: { viewport: { width: 1280, height: 800 } } },
    {
      name: 'phone',
      use: { ...devices['Pixel 7'], channel: 'msedge', viewport: { width: 390, height: 844 } },
    },
  ],
  webServer: {
    command: 'npm start',
    url: 'http://localhost:4200',
    reuseExistingServer: true,
    timeout: 120_000,
  },
});
