/** Runs screens.capture.ts against the production build. No server, no AWS. */
import { join, resolve } from 'node:path';
import { defineConfig } from '@playwright/test';

// CI points APP_DIR at the base branch's checkout to capture the "before".
const APP_DIR = process.env.APP_DIR ?? resolve('../..');

export default defineConfig({
  testDir: '.',
  testMatch: 'screens.capture.ts',
  outputDir: '../test-results',
  fullyParallel: true,
  workers: 4,
  timeout: 20_000,
  use: {
    baseURL: 'http://localhost:4173',
    locale: 'en-US',
    timezoneId: 'UTC',
    // Chromium turns subpixel text smoothing on and off between runs, which shows
    // unchanged screens as changed.
    launchOptions: { args: ['--disable-lcd-text'] },
  },
  webServer: {
    command: 'pnpm build && pnpm exec vite preview --port 4173 --strictPort',
    cwd: join(APP_DIR, 'apps/web'),
    url: 'http://localhost:4173',
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
  },
});
