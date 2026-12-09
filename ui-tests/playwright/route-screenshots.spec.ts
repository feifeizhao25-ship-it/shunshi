import { execSync } from 'child_process';
import fs from 'fs';
import path from 'path';

import { expect, test, type Page } from '@playwright/test';

type Row = { app: string; route: string };

const rows = JSON.parse(
  execSync('python3 ../../scripts/capture_route_screenshots.py --json', { encoding: 'utf8' }),
) as Row[];

const outDir = process.env.SCREENSHOT_OUT || path.join('test-results', 'route-screenshots');

function baseFor(app: string): string {
  if (app === 'android-cn') return process.env.SCREENSHOT_CN || '';
  if (app === 'android-global') return process.env.SCREENSHOT_GLOBAL || '';
  throw new Error(`unknown app ${app}`);
}

function fileFor(app: string, route: string): string {
  const slug = route === '/' ? 'root' : route.replace(/^\/+/, '').replace(/[^\w.-]+/g, '_');
  return path.join(outDir, app, `${slug}.png`);
}

async function openRoute(page: Page, origin: string, route: string) {
  const response = await page.goto(`${origin.replace(/\/$/, '')}/#${route}`, {
    waitUntil: 'domcontentloaded',
    timeout: 90_000,
  });
  if (!response) throw new Error(`${origin} ${route} did not respond`);
  await page.waitForFunction(
    () => {
      const el = document.querySelector('#app-readable-copy');
      return !!el && (el.textContent || '').trim().length > 8;
    },
    null,
    { timeout: 90_000 },
  );
}

for (const item of rows) {
  test(`${item.app} ${item.route} renders before a screenshot is kept`, async ({ page }) => {
    const base = baseFor(item.app);
    expect(base, `${item.app} base URL is not set`).toBeTruthy();
    await openRoute(page, base, item.route);
    const file = fileFor(item.app, item.route);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    await page.screenshot({ path: file, fullPage: true });
    expect(fs.statSync(file).size, file).toBeGreaterThan(1000);
  });
}
