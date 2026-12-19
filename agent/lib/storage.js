// Local persistence for XP, weekly league XP, daily streak, Duolingo-style hearts (0 = Game Over),
// progressive difficulty unlocks, personal My World deck, and review words.

export const STORAGE_KEY = 'grablingo.state.v1';
export const MAX_HEARTS = 5;
export const MAX_HELP_QUOTA = 3;
export const ROUND_QUEST_COUNT = 5;
export const MAX_DIFFICULTY = 3;
export const MAX_DECK_SIZE = 80;
export const MAX_REVIEW_SIZE = 40;

export function todayKey(nowMs = Date.now()) {
  const d = new Date(nowMs);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return y + '-' + m + '-' + day;
}

export function currentWeekKey(nowMs = Date.now()) {
  const d = new Date(nowMs);
  const utc = Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
  const dayNum = (new Date(utc).getUTCDay() + 6) % 7; // Monday = 0
  const mondayUtc = utc - dayNum * 86400000;
  const m = new Date(mondayUtc);
  return (
    m.getUTCFullYear() +
    '-W' +
    String(m.getUTCMonth() + 1).padStart(2, '0') +
    String(m.getUTCDate()).padStart(2, '0')
  );
}

export function daysBetweenKeys(prevKey, currKey) {
  if (!prevKey || !currKey) return 999;
  const a = Date.parse(prevKey + 'T00:00:00Z');
  const b = Date.parse(currKey + 'T00:00:00Z');
  if (!Number.isFinite(a) || !Number.isFinite(b)) return 999;
  return Math.round((b - a) / 86400000);
}

export function defaultState(nowMs = Date.now()) {
  return {
    xp: 0,
    weeklyXp: 0,
    weekKey: currentWeekKey(nowMs),
    streakDays: 0,
    lastPlayDay: '',
    bestCombo: 0,
    totalCleared: 0,
    roundsWon: 0,
    hearts: MAX_HEARTS,
    selectedDifficulty: 1,
    highestDifficulty: 1,
    myWorldDeck: [],
    missingQuestIds: [],
    reviewWords: []
  };
}

function defaultStorageAdapter() {
  if (typeof localStorage !== 'undefined' && localStorage) {
    return {
      getItem: (k) => localStorage.getItem(k),
      setItem: (k, v) => localStorage.setItem(k, v)
    };
  }
  return null;
}

export function clampDifficulty(level) {
  const num = Number(level);
  if (!Number.isFinite(num)) return 1;
  return Math.max(1, Math.min(MAX_DIFFICULTY, Math.round(num)));
}

export function loadProgress(adapter = defaultStorageAdapter(), nowMs = Date.now()) {
  const base = defaultState(nowMs);
  if (!adapter) return base;
  try {
    const raw = adapter.getItem(STORAGE_KEY);
    if (!raw) return base;
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== 'object') return base;
    const wk = currentWeekKey(nowMs);
    const sameWeek = parsed.weekKey === wk;
    const highestDifficulty = clampDifficulty(parsed.highestDifficulty || 1);
    const selectedDifficulty = Math.min(
      highestDifficulty,
      clampDifficulty(parsed.selectedDifficulty || 1)
    );
    return {
      xp: Number.isFinite(parsed.xp) ? Math.max(0, Math.round(parsed.xp)) : 0,
      weeklyXp: sameWeek && Number.isFinite(parsed.weeklyXp) ? Math.max(0, Math.round(parsed.weeklyXp)) : 0,
      weekKey: wk,
      streakDays: Number.isFinite(parsed.streakDays) ? Math.max(0, parsed.streakDays) : 0,
      lastPlayDay: typeof parsed.lastPlayDay === 'string' ? parsed.lastPlayDay : '',
      bestCombo: Number.isFinite(parsed.bestCombo) ? Math.max(0, parsed.bestCombo) : 0,
      totalCleared: Number.isFinite(parsed.totalCleared) ? Math.max(0, parsed.totalCleared) : 0,
      roundsWon: Number.isFinite(parsed.roundsWon) ? Math.max(0, parsed.roundsWon) : 0,
      hearts: Number.isFinite(parsed.hearts)
        ? Math.max(0, Math.min(MAX_HEARTS, Math.round(parsed.hearts)))
        : MAX_HEARTS,
      selectedDifficulty,
      highestDifficulty,
      myWorldDeck: Array.isArray(parsed.myWorldDeck) ? parsed.myWorldDeck.slice(0, MAX_DECK_SIZE) : [],
      missingQuestIds: Array.isArray(parsed.missingQuestIds) ? parsed.missingQuestIds.slice(0, 120) : [],
      reviewWords: Array.isArray(parsed.reviewWords) ? parsed.reviewWords.slice(0, MAX_REVIEW_SIZE) : []
    };
  } catch (ignored) {
    return base;
  }
}

export function saveProgress(state, adapter = defaultStorageAdapter()) {
  if (!adapter) return false;
  try {
    adapter.setItem(STORAGE_KEY, JSON.stringify(state));
    return true;
  } catch (ignored) {
    return false;
  }
}

export function deductHeart(currentHearts) {
  const safe = Number.isFinite(currentHearts) ? Math.round(currentHearts) : MAX_HEARTS;
  return Math.max(0, safe - 1);
}

export function refillHearts(state) {
  return {
    ...state,
    hearts: MAX_HEARTS
  };
}

export function difficultyMultiplier(difficulty) {
  const lv = clampDifficulty(difficulty);
  if (lv === 2) return 1.25;
  if (lv === 3) return 1.5;
  return 1.0;
}

export function computeQuestXp(baseXp, combo, difficulty) {
  const rawBase = Number.isFinite(baseXp) && baseXp > 0 ? baseXp : 25;
  const comboBonus = combo >= 4 ? 15 : combo === 3 ? 10 : combo === 2 ? 5 : 0;
  return Math.round((rawBase + comboBonus) * difficultyMultiplier(difficulty));
}

export function computeRoundBonus({ clearedCount = 0, remainingHelps = 0, remainingHearts = 0, difficulty = 1 }) {
  const clearBase = clearedCount > 0 ? 20 : 0;
  const safeHelps = Math.max(0, Math.min(MAX_HELP_QUOTA, remainingHelps));
  const helpSavedXp = safeHelps * 10;
  const blindMasterXp = safeHelps === MAX_HELP_QUOTA && clearedCount >= 4 ? 20 : 0;
  const fullHeartsXp = remainingHearts >= MAX_HEARTS && clearedCount >= ROUND_QUEST_COUNT ? 25 : 0;
  const subtotal = clearBase + helpSavedXp + blindMasterXp + fullHeartsXp;
  const totalBonus = Math.round(subtotal * difficultyMultiplier(difficulty));
  return {
    clearBase,
    helpSavedXp,
    blindMasterXp,
    fullHeartsXp,
    totalBonus
  };
}

export function recordQuestSuccess(state, earnedXp, combo, nowMs = Date.now()) {
  const today = todayKey(nowMs);
  const wk = currentWeekKey(nowMs);
  const baseWeekly = state.weekKey === wk ? (state.weeklyXp || 0) : 0;
  const delta = Math.max(0, Math.round(earnedXp));
  let nextStreak = state.streakDays;
  if (!state.lastPlayDay) {
    nextStreak = 1;
  } else {
    const gap = daysBetweenKeys(state.lastPlayDay, today);
    if (gap === 1) nextStreak = state.streakDays + 1;
    else if (gap > 1) nextStreak = 1;
  }
  return {
    ...state,
    xp: state.xp + delta,
    weeklyXp: baseWeekly + delta,
    weekKey: wk,
    streakDays: Math.max(1, nextStreak),
    lastPlayDay: today,
    bestCombo: Math.max(state.bestCombo, combo),
    totalCleared: state.totalCleared + 1
  };
}

export function recordRoundVictory(state, bonusXp, playedDifficulty, nowMs = Date.now()) {
  const wk = currentWeekKey(nowMs);
  const baseWeekly = state.weekKey === wk ? (state.weeklyXp || 0) : 0;
  const delta = Math.max(0, Math.round(bonusXp));
  const lv = clampDifficulty(playedDifficulty);
  const unlocked = Math.min(MAX_DIFFICULTY, Math.max(state.highestDifficulty || 1, lv + 1));
  return {
    ...state,
    xp: state.xp + delta,
    weeklyXp: baseWeekly + delta,
    weekKey: wk,
    roundsWon: (state.roundsWon || 0) + 1,
    highestDifficulty: unlocked,
    hearts: MAX_HEARTS
  };
}

export function addReviewWord(state, word, zh = '') {
  const clean = typeof word === 'string' ? word.trim().toLowerCase() : '';
  if (!clean) return state;
  const filtered = state.reviewWords.filter((item) => item.word !== clean);
  filtered.unshift({ word: clean, zh, misses: 1, updatedAt: Date.now() });
  return {
    ...state,
    reviewWords: filtered.slice(0, MAX_REVIEW_SIZE)
  };
}

export function saveWorldCard(state, card) {
  if (!card || !card.word) return state;
  const key = String(card.word).trim().toLowerCase();
  if (!key) return state;
  const existing = state.myWorldDeck.filter((item) => item.key !== key);
  const entry = {
    key,
    word: String(card.word).trim(),
    phonetic: String(card.phonetic || '').trim(),
    zh: String(card.zh || '').trim(),
    example: String(card.example || '').trim(),
    savedAt: Date.now()
  };
  return {
    ...state,
    myWorldDeck: [entry].concat(existing).slice(0, MAX_DECK_SIZE)
  };
}

export function markItemMissing(state, questId) {
  if (!questId) return state;
  if (state.missingQuestIds.indexOf(questId) >= 0) return state;
  return {
    ...state,
    missingQuestIds: [questId].concat(state.missingQuestIds).slice(0, 120)
  };
}
