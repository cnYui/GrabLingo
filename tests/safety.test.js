import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createStationaryGuard } from '../agent/lib/safety.js';
import {
  loadProgress,
  saveProgress,
  recordQuestSuccess,
  saveWorldCard,
  markItemMissing,
  addReviewWord
} from '../agent/lib/storage.js';

function memoryStorage() {
  const map = new Map();
  return {
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem: (k, v) => map.set(k, String(v))
  };
}

describe('safety & storage', () => {
  it('hides snap reticle during walking jitter and restores after steady samples', () => {
    const guard = createStationaryGuard({ steadyRequired: 3 });
    assert.equal(guard.state().readyToSnap, true);
    guard.pushReading(0, 14.5, 0);
    assert.equal(guard.state().moving, true);
    assert.equal(guard.state().readyToSnap, false);

    for (let i = 0; i < 14; i += 1) {
      guard.pushReading(0, 9.81, 0);
    }
    assert.equal(guard.state().moving, false);
    assert.equal(guard.state().readyToSnap, true);
  });

  it('persists XP, streak days, My World deck, and missing items', () => {
    const store = memoryStorage();
    let st = loadProgress(store);
    const day1 = Date.UTC(2026, 11, 16, 10, 0, 0);
    const day2 = Date.UTC(2026, 11, 17, 10, 0, 0);

    st = recordQuestSuccess(st, 25, 2, day1);
    assert.equal(st.streakDays, 1);
    st = recordQuestSuccess(st, 30, 3, day2);
    assert.equal(st.streakDays, 2);
    assert.equal(st.xp, 55);

    st = saveWorldCard(st, { word: 'coaster', phonetic: '/ˈkoʊstər/', zh: '杯垫', example: 'Use a coaster.' });
    st = markItemMissing(st, 'fetch-steel-spoon');
    st = addReviewWord(st, 'ceramic', '陶瓷');
    assert.equal(saveProgress(st, store), true);

    const reloaded = loadProgress(store);
    assert.equal(reloaded.xp, 55);
    assert.equal(reloaded.myWorldDeck[0].word, 'coaster');
    assert.equal(reloaded.missingQuestIds[0], 'fetch-steel-spoon');
    assert.equal(reloaded.reviewWords[0].word, 'ceramic');
  });
});
