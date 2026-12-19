/**
 * Captures every screen for the PR screenshot comment. Not a test of behavior: CI
 * compares the images with the base branch and posts what changed.
 *
 * The page's clock is frozen and its API and WebSocket are answered from
 * drafts.ts, so a screen only changes when the app does.
 */
import { mkdir } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { summarizeDraft } from '@opendraft/shared';
import { type Page, expect, test } from '@playwright/test';
import { LEAGUE, START, type Scene, scenes } from './drafts.js';

const OUT = process.env.SCREENSHOTS_DIR ?? 'test-results/screens';
const APP_DIR = process.env.APP_DIR ?? resolve('../..');

type Scenes = ReturnType<typeof scenes>;
type SceneName = Exclude<keyof Scenes, 'pool'>;

const SIZES = {
  desktop: { width: 1280, height: 900 },
  phone: { width: 390, height: 844 },
  tv: { width: 1920, height: 1080 },
};

interface Shot {
  path: string;
  size: keyof typeof SIZES;
  scene?: SceneName;
  signIn?: boolean;
}

const SHOTS: Record<string, Shot> = {
  'admin-sign-in': { path: '/admin', size: 'desktop' },
  'admin-drafts': { path: '/admin', size: 'desktop', signIn: true },
  'admin-new-draft': { path: '/admin/new', size: 'desktop', signIn: true },
  'admin-before-start': { path: '/admin', size: 'desktop', scene: 'ordered', signIn: true },
  'admin-live': { path: '/admin', size: 'desktop', scene: 'live', signIn: true },
  station: { path: '/station', size: 'desktop', scene: 'live' },
  'station-small': { path: '/station', size: 'phone', scene: 'live' },
  'board-before-start': { path: '/board', size: 'tv', scene: 'ordered' },
  'board-countdown': { path: '/board', size: 'tv', scene: 'countdown' },
  'board-live': { path: '/board', size: 'tv', scene: 'live' },
  'board-announcing': { path: '/board', size: 'tv', scene: 'announcing' },
  'board-complete': { path: '/board', size: 'tv', scene: 'complete' },
  'board-reveal-envelopes': { path: '/board', size: 'tv', scene: 'reveal-envelopes' },
  'board-reveal-split-flap': { path: '/board', size: 'tv', scene: 'reveal-split-flap' },
  'board-reveal-plinko': { path: '/board', size: 'tv', scene: 'reveal-plinko' },
  export: { path: '/export', size: 'desktop', scene: 'complete' },
};

let all: Scenes;
test.beforeAll(async () => {
  await mkdir(OUT, { recursive: true });
  // The captured app's own engine, so "before" shows the base branch's rules.
  const engine = await import(pathToFileURL(join(APP_DIR, 'services/engine/src/index.ts')).href);
  all = scenes(engine, APP_DIR);
});

/** Answer everything the page asks for. Returns the requests nothing here answers. */
async function serve(page: Page, scene: Scene | undefined): Promise<string[]> {
  const unanswered: string[] = [];
  const replies: Record<string, unknown> = {
    'POST /api/admin/session': { token: 'screenshots', expiresAt: Number.MAX_SAFE_INTEGER },
    [`GET /api/leagues/${LEAGUE.leagueId}`]: LEAGUE,
    [`GET /api/leagues/${LEAGUE.leagueId}/drafts`]: {
      drafts: [all.live, all.ordered, all.complete].map((s) => summarizeDraft(s.draft)),
    },
  };
  await page.route(/\/(api|pool)\//, (route) => {
    const request = `${route.request().method()} ${new URL(route.request().url()).pathname}`;
    const json = request.startsWith('GET /pool/') ? all.pool : replies[request];
    if (json) return route.fulfill({ json });
    unanswered.push(request);
    return route.fulfill({ status: 404, json: {} });
  });
  await page.routeWebSocket(/\/ws/, (socket) => {
    socket.onMessage((data) => {
      const { type } = JSON.parse(String(data)) as { type: string };
      if (type !== 'SYNC' || !scene) {
        unanswered.push(`WS ${type}`);
        return;
      }
      const { draft, now } = scene;
      const payload = { state: draft, serverNow: now };
      socket.send(
        JSON.stringify({ type, draftId: draft.draftId, payload, version: draft.version }),
      );
    });
  });
  return unanswered;
}

for (const [name, shot] of Object.entries(SHOTS)) {
  test(name, async ({ page }) => {
    const scene = shot.scene && all[shot.scene];
    const unanswered = await serve(page, scene);
    await page.clock.setFixedTime(scene?.now ?? START);
    await page.setViewportSize(SIZES[shot.size]);
    await page.goto(scene ? `${shot.path}?draft=${scene.draft.draftId}` : shot.path);
    // A blank page, or another app already on the port, must not pass as a capture.
    await expect(page).toHaveTitle(/OpenDraft/);
    await expect(page.locator('#root > *').first()).toBeVisible();
    if (shot.signIn) {
      await page.getByPlaceholder('••••••••').fill('screenshots');
      await page.getByRole('button', { name: 'Sign in' }).click();
    }
    await page.waitForLoadState('networkidle');
    // Wait until two shots half a second apart are the same.
    const shoot = () =>
      page.screenshot({
        path: join(OUT, `${name}.${shot.size}.png`),
        fullPage: shot.size !== 'tv',
        animations: 'disabled',
        caret: 'hide',
      });
    let last = await shoot();
    await expect
      .poll(
        async () => {
          await page.waitForTimeout(500);
          const next = await shoot();
          const still = next.equals(last);
          last = next;
          return still;
        },
        { timeout: 10_000 },
      )
      .toBe(true);
    expect(unanswered, 'requests screens.capture.ts does not answer').toEqual([]);
  });
}
