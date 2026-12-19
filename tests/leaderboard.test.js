import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  deductHeart,
  computeQuestXp,
  computeRoundBonus,
  recordRoundVictory,
  defaultState
} from '../agent/lib/storage.js';
import { buildProgressiveRound } from '../agent/lib/curriculum.js';
import { parseRoomScanQuests, parseHelpChatReply } from '../agent/lib/evaluator.js';
import { normalizeProfile, buildLeaderboardView } from '../agent/lib/leaderboard.js';

describe('Duolingo hearts, progressive difficulty, and leaderboard', () => {
  it('allows hearts to drop all the way to 0 for Game Over', () => {
    let h = 2;
    h = deductHeart(h);
    assert.equal(h, 1);
    h = deductHeart(h);
    assert.equal(h, 0);
    assert.equal(deductHeart(0), 0);
  });

  it('scales XP with difficulty multiplier and unlocks next level on victory', () => {
    const lv1Xp = computeQuestXp(20, 1, 1);
    const lv3Xp = computeQuestXp(20, 3, 3);
    assert.equal(lv1Xp, 20);
    assert.equal(lv3Xp, 45); // (20 + 10) * 1.5

    const bonus = computeRoundBonus({
      clearedCount: 5,
      remainingHelps: 3,
      remainingHearts: 5,
      difficulty: 2
    });
    assert.ok(bonus.totalBonus > 80);

    const s0 = defaultState();
    const s1 = recordRoundVictory(s0, bonus.totalBonus, 1);
    assert.equal(s1.highestDifficulty, 2);
    assert.equal(s1.hearts, 5);
  });

  it('builds a 5-quest progressive round that ramps up difficulty', () => {
    const round = buildProgressiveRound(1, defaultState(), [], 5);
    assert.equal(round.length, 5);
    assert.equal(round[0].level, 1);
    assert.equal(round[4].level, 2);
  });

  it('parses 4-photo room scan quests and help chat reply without location spoilers', () => {
    const quests = parseRoomScanQuests(
      '{"quests":[{"word":"ceramic mug","promptEn":"Find a ceramic mug.","zh":"陶瓷杯","chunks":["ceramic","mug"],"xp":25}]}',
      2
    );
    assert.equal(quests.length, 1);
    assert.equal(quests[0].word, 'ceramic mug');

    const help = parseHelpChatReply(
      '{"replyZh":"ceramic 指的是陶瓷材质哦！","focusWord":"ceramic"}',
      quests[0]
    );
    assert.match(help.replyZh, /陶瓷/);
    assert.equal(help.focusWord, 'ceramic');
  });

  it('normalizes Rokid account profile with avatar URL and builds ranked leaderboard', () => {
    const profile = normalizeProfile({
      accountId: 'rokid-u-88',
      userName: '悠一',
      headIcon: 'https://cdn.rokid.com/avatar/yui.png',
      mobile: '13800138000',
      notification: '账号合规提示'
    });
    assert.equal(profile.hasAvatar, true);
    assert.equal(profile.headIcon, 'https://cdn.rokid.com/avatar/yui.png');
    assert.equal('mobile' in profile, false);
    assert.equal(profile.notification, '账号合规提示');

    const board = buildLeaderboardView({
      profile,
      weeklyXp: 260,
      highestDifficulty: 2
    });
    assert.equal(board.myRank, 3);
    assert.equal(board.rows.length, 5);
    const meRow = board.rows.find((r) => r.isMe);
    assert.ok(meRow);
    assert.equal(meRow.hasAvatar, true);
  });
});
