import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  normalizeQuery,
  buildMyWorldFetchQuests,
  pickNextQuest,
  getHunterBoard,
  ROLEPLAY_SCENARIOS
} from '../agent/lib/curriculum.js';

describe('curriculum', () => {
  it('normalizes spoken Chinese mode hints into English quest modes', () => {
    assert.equal(normalizeQuery({ mode: '街头便利店' }).mode, 'hunter');
    assert.equal(normalizeQuery({ mode: '生活剧场' }).mode, 'roleplay');
    assert.equal(normalizeQuery({ mode: '动作对比' }).mode, 'action');
    assert.equal(normalizeQuery({ mode: '这是什么英文' }).mode, 'scan');
    assert.equal(normalizeQuery({ mode: '桌面验收', demo: 'true' }).mode, 'bench');
    assert.equal(normalizeQuery({ mode: '桌面验收', demo: 'true' }).demo, true);
    assert.equal(normalizeQuery(null).mode, 'fetch');
  });

  it('builds dynamic fetch quests from My World deck and skips missing items', () => {
    const state = {
      myWorldDeck: [{ key: 'power strip', word: 'power strip', zh: '插线板' }],
      missingQuestIds: ['world-power strip'],
      reviewWords: []
    };
    const worldQuests = buildMyWorldFetchQuests(state.myWorldDeck);
    assert.equal(worldQuests.length, 1);
    assert.match(worldQuests[0].promptEn, /power strip/);

    const next = pickNextQuest('fetch', state, []);
    assert.ok(next);
    assert.notEqual(next.id, 'world-power strip');
  });

  it('prioritizes review words when picking the next quest', () => {
    const state = {
      myWorldDeck: [],
      missingQuestIds: [],
      reviewWords: [{ word: 'stainless steel', zh: '不锈钢' }]
    };
    const next = pickNextQuest('fetch', state, []);
    assert.equal(next.id, 'fetch-steel-spoon');
  });

  it('exposes 9-cell hunter boards and 3-step roleplay flow', () => {
    assert.equal(getHunterBoard('convenience').cells.length, 9);
    assert.equal(getHunterBoard('street').cells.length, 9);
    assert.equal(ROLEPLAY_SCENARIOS[0].steps.length, 3);
  });
});
