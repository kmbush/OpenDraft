/**
 * The drafts the screenshots show: made-up teams, played through the real engine
 * at a fixed time with a fixed RNG, so every run gives the same state.
 */
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import type * as Engine from '@opendraft/engine';
import type {
  DraftEvent,
  DraftState,
  LeagueMeta,
  PoolSnapshot,
  Position,
  RevealGame,
} from '@opendraft/shared';

export const LEAGUE: LeagueMeta = { leagueId: 'dev-league', name: 'Sample League', createdAt: 0 };

/** When the drafts start. Each scene says how long after its last event it is seen. */
export const START = Date.UTC(2026, 7, 29, 18);

const TEAMS = [
  ['Gridiron Geese', '#2563eb'],
  ['Blitz Bakers', '#dc2626'],
  ['Punt Pirates', '#16a34a'],
  ['Audible Otters', '#9333ea'],
  ['Red Zone Robots', '#ea580c'],
  ['Hail Mary Herons', '#0891b2'],
  ['Fumble Foxes', '#ca8a04'],
  ['Screen Pass Seals', '#db2777'],
] as const;

/** A position for each round, so every team ends with a legal roster. */
const ROUNDS: Position[] = ['RB', 'WR', 'QB', 'TE', 'WR', 'RB', 'K', 'DEF'];

export interface Scene {
  draft: DraftState;
  /** The server's clock when the page is captured. */
  now: number;
}

/** Every scene, built with the engine and player pool of the app being captured. */
export function scenes({ newDraft, reduce }: typeof Engine, appDir: string) {
  const pool = JSON.parse(
    readFileSync(join(appDir, 'services/pool/data/bundled-snapshot.json'), 'utf8'),
  ) as PoolSnapshot;

  const apply = (draft: DraftState, event: DraftEvent): DraftState => {
    const { state, outbox } = reduce(draft, event, { now: START, rng: () => 0.4 });
    for (const message of outbox) {
      if (message.type === 'REJECT') throw new Error(`${event.type}: ${message.payload.message}`);
    }
    return state;
  };

  const create = (draftId: string, name: string): DraftState => ({
    ...newDraft({
      leagueId: LEAGUE.leagueId,
      draftId,
      name,
      createdAt: START,
      teams: TEAMS.map(([team, color], i) => ({ slot: i + 1, name: team, color })),
      settings: {
        teams: TEAMS.length,
        rounds: ROUNDS.length,
        mode: 'snake',
        timerSec: 90,
        waitingSec: 10,
        goLiveCountdownSec: 30,
        showByeWeeks: true,
        rosterFormat: {
          starters: { QB: 1, RB: 2, WR: 2, TE: 1, K: 1, DEF: 1 },
          flex: [],
          bench: 0,
          positionMax: { QB: 2, RB: 4, WR: 4, TE: 2, K: 1, DEF: 1 },
        },
      },
    }),
    poolSnapshotId: pool.snapshotId,
  });

  const ordered = (draft: DraftState) =>
    apply(draft, { type: 'SET_ORDER', order: TEAMS.map((_, i) => ((i * 3) % TEAMS.length) + 1) });

  const pick = (draft: DraftState): DraftState => {
    const teams = draft.settings.teams;
    const round = Math.floor((draft.pointer - 1) / teams);
    const index = (draft.pointer - 1) % teams;
    const teamSlot = draft.order[round % 2 === 0 ? index : teams - 1 - index];
    const taken = new Set(draft.picks.map((p) => p.playerId));
    const player = pool.players.find((p) => p.position === ROUNDS[round] && !taken.has(p.id));
    if (!teamSlot || !player) throw new Error(`no pick to make at ${draft.pointer}`);
    return apply(draft, {
      type: 'SUBMIT_PICK',
      teamSlot,
      playerId: player.id,
      position: player.position,
    });
  };

  /** A started draft with `picks` made; the last one is still being announced. */
  const played = (draft: DraftState, picks: number): DraftState => {
    let state = apply(apply(ordered(draft), { type: 'START' }), { type: 'GO_LIVE' });
    for (let made = 0; made < picks; made++) {
      if (state.status === 'PICK_IN') state = apply(state, { type: 'ANNOUNCE_DONE' });
      state = pick(state);
    }
    return state;
  };

  const after = (draft: DraftState, seconds: number): Scene => ({
    draft,
    now: START + seconds * 1000,
  });
  const reveal = (game: RevealGame) =>
    after(apply(create('reveal', 'Sample Draft'), { type: 'START_REVEAL', game }), 40);

  const announcing = played(create('live', 'Sample Draft'), 20);
  return {
    pool,
    ordered: after(ordered(create('ordered', 'Rookie Draft')), 0),
    countdown: after(apply(ordered(create('countdown', 'Sample Draft')), { type: 'START' }), 12),
    live: after(apply(announcing, { type: 'ANNOUNCE_DONE' }), 25),
    announcing: after(announcing, 6),
    complete: after(played(create('complete', 'Last Draft'), TEAMS.length * ROUNDS.length), 600),
    'reveal-envelopes': reveal('envelopes'),
    'reveal-split-flap': reveal('split-flap'),
    'reveal-plinko': reveal('plinko'),
  };
}
