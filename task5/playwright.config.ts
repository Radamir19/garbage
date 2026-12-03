import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './tests',
  workers: 1,
  retries: 0,
  timeout: 60_000,
  expect: { timeout: 8_000 },
  reporter: 'list',
  use: {
    baseURL: process.env.BASE_URL || 'https://ruswizard.ddns.net:8091',
    browserName: 'chromium',
    locale: 'ru-RU',
    trace: 'retain-on-failure',
  },
});
