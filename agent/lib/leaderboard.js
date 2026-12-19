// Rokid account profile normalizer (headIcon avatar + userName + notification compliance)
// and Weekly League Leaderboard builder with optional HTTPS cloud sync.

export const LEAGUE_SEED_RIVALS = [
  { accountId: 'rival-1', userName: 'Mia_杭州', weeklyXp: 420, level: 3, tone: 'gold', headIcon: '' },
  { accountId: 'rival-2', userName: '阿泽Archie', weeklyXp: 310, level: 3, tone: 'cyan', headIcon: '' },
  { accountId: 'rival-3', userName: 'Cici学口语', weeklyXp: 215, level: 2, tone: 'emerald', headIcon: '' },
  { accountId: 'rival-4', userName: 'Leo眼镜党', weeklyXp: 135, level: 2, tone: 'amber', headIcon: '' },
  { accountId: 'rival-5', userName: '小番茄', weeklyXp: 65, level: 1, tone: 'mint', headIcon: '' }
];

export function isValidAvatarUrl(url) {
  if (typeof url !== 'string') return false;
  const trimmed = url.trim();
  return /^https?:\/\/[^\s"'<>]+$/i.test(trimmed);
}

export function extractAvatarLetter(name) {
  const clean = typeof name === 'string' ? name.trim() : '';
  if (!clean) return '我';
  const first = Array.from(clean)[0];
  return first ? first.toUpperCase() : '我';
}

export function normalizeProfile(raw) {
  const dto = raw && typeof raw === 'object' && raw.data && typeof raw.data === 'object'
    ? raw.data
    : raw;
  if (!dto || typeof dto !== 'object') {
    return {
      accountId: 'local-player',
      userName: '拿捏玩家',
      headIcon: '',
      hasAvatar: false,
      avatarLetter: '拿',
      notification: ''
    };
  }
  const userName = typeof dto.userName === 'string' && dto.userName.trim()
    ? dto.userName.trim().slice(0, 14)
    : '拿捏玩家';
  const headIcon = isValidAvatarUrl(dto.headIcon) ? dto.headIcon.trim() : '';
  const accountId = typeof dto.accountId === 'string' && dto.accountId.trim()
    ? dto.accountId.trim()
    : 'local-player';
  // Official rule: if notification is non-empty, preserve verbatim for visible display; never persist mobile.
  const notification = typeof dto.notification === 'string' && dto.notification.trim()
    ? dto.notification
    : '';

  return {
    accountId,
    userName,
    headIcon,
    hasAvatar: Boolean(headIcon),
    avatarLetter: extractAvatarLetter(userName),
    notification
  };
}

export function getLeagueName(weeklyXp = 0) {
  if (weeklyXp >= 380) return '钻石拿捏榜';
  if (weeklyXp >= 200) return '黄金实景榜';
  if (weeklyXp >= 90) return '白银进阶榜';
  return '青铜新秀榜';
}

export function buildLeaderboardView({
  profile = null,
  weeklyXp = 0,
  highestDifficulty = 1,
  remoteEntries = null
} = {}) {
  const me = normalizeProfile(profile);
  const myScore = Math.max(0, Math.round(Number(weeklyXp) || 0));
  const myLevel = Math.max(1, Math.min(3, Number(highestDifficulty) || 1));

  const sourcePool = Array.isArray(remoteEntries) && remoteEntries.length > 0
    ? remoteEntries
    : LEAGUE_SEED_RIVALS;

  const merged = [];
  let includedMe = false;

  for (let i = 0; i < sourcePool.length; i += 1) {
    const item = sourcePool[i];
    if (!item || typeof item !== 'object') continue;
    const id = String(item.accountId || ('entry-' + i));
    if (id === me.accountId) {
      includedMe = true;
      const hasAvatar = Boolean(isValidAvatarUrl(item.headIcon) ? item.headIcon.trim() : me.headIcon);
      merged.push({
        accountId: me.accountId,
        userName: me.userName,
        headIcon: isValidAvatarUrl(item.headIcon) ? item.headIcon.trim() : me.headIcon,
        hasAvatar,
        showLetter: !hasAvatar,
        avatarLetter: me.avatarLetter,
        weeklyXp: Math.max(myScore, Math.round(Number(item.weeklyXp) || 0)),
        levelTag: 'Lv.' + Math.max(myLevel, Number(item.level) || 1),
        tone: 'emerald',
        isMe: true
      });
    } else {
      const name = typeof item.userName === 'string' && item.userName.trim() ? item.userName.trim() : '玩家';
      const icon = isValidAvatarUrl(item.headIcon) ? item.headIcon.trim() : '';
      const hasAvatar = Boolean(icon);
      merged.push({
        accountId: id,
        userName: name,
        headIcon: icon,
        hasAvatar,
        showLetter: !hasAvatar,
        avatarLetter: extractAvatarLetter(name),
        weeklyXp: Math.max(0, Math.round(Number(item.weeklyXp) || 0)),
        levelTag: 'Lv.' + Math.max(1, Math.min(3, Number(item.level) || 1)),
        tone: item.tone || 'cyan',
        isMe: false
      });
    }
  }

  if (!includedMe) {
    merged.push({
      accountId: me.accountId,
      userName: me.userName,
      headIcon: me.headIcon,
      hasAvatar: me.hasAvatar,
      showLetter: !me.hasAvatar,
      avatarLetter: me.avatarLetter,
      weeklyXp: myScore,
      levelTag: 'Lv.' + myLevel,
      tone: 'emerald',
      isMe: true
    });
  }

  merged.sort((a, b) => {
    if (b.weeklyXp !== a.weeklyXp) return b.weeklyXp - a.weeklyXp;
    return a.isMe ? -1 : b.isMe ? 1 : 0;
  });

  const ranked = merged.map((entry, idx) => ({
    ...entry,
    rank: idx + 1,
    medal: idx === 0 ? 'TOP1' : idx === 1 ? 'TOP2' : idx === 2 ? 'TOP3' : '#' + (idx + 1)
  }));

  const myIdx = ranked.findIndex((r) => r.isMe);
  const myRow = myIdx >= 0 ? ranked[myIdx] : ranked[ranked.length - 1];

  let gapBanner = '已登顶本周第 1 名！继续闯关拉开差距';
  if (myIdx > 0) {
    const above = ranked[myIdx - 1];
    const diff = Math.max(5, above.weeklyXp - myRow.weeklyXp + 5);
    gapBanner = '距超越 #' + above.rank + ' ' + above.userName + ' 还差 ' + diff + ' XP';
  }

  // Keep max 5 visible rows on AR display: Top 4 + Me (if Me is below #4)
  let displayRows = ranked.slice(0, 5);
  if (myIdx >= 5) {
    displayRows = ranked.slice(0, 4).concat([myRow]);
  }

  return {
    leagueName: getLeagueName(myRow.weeklyXp),
    myRank: myRow.rank,
    myWeeklyXp: myRow.weeklyXp,
    gapBanner,
    notification: me.notification,
    isOnlineSynced: Array.isArray(remoteEntries) && remoteEntries.length > 0,
    rows: displayRows
  };
}

export async function syncCloudLeaderboard({
  endpointUrl = '',
  timeoutMs = 4500,
  profile = null,
  weeklyXp = 0,
  highestDifficulty = 1,
  fetchImpl = typeof fetch === 'function' ? fetch : null
} = {}) {
  const cleanUrl = typeof endpointUrl === 'string' ? endpointUrl.trim().replace(/\/+$/, '') : '';
  if (!cleanUrl || !/^https:\/\//i.test(cleanUrl) || !fetchImpl) {
    return null;
  }
  const me = normalizeProfile(profile);
  let timer = null;
  try {
    const reqPromise = fetchImpl(cleanUrl + '/leaderboard', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        accountId: me.accountId,
        userName: me.userName,
        headIcon: me.headIcon,
        weeklyXp: Math.max(0, Math.round(Number(weeklyXp) || 0)),
        level: Math.max(1, Math.min(3, Number(highestDifficulty) || 1))
      })
    });
    const timeoutPromise = new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error('timeout')), timeoutMs);
    });
    const resp = await Promise.race([reqPromise, timeoutPromise]);
    if (timer) clearTimeout(timer);
    if (!resp || !resp.ok) return null;
    const data = await resp.json();
    if (data && Array.isArray(data.entries)) {
      return data.entries;
    }
    return null;
  } catch (ignored) {
    if (timer) clearTimeout(timer);
    return null;
  }
}
