<script def>
{
  "navigationBarTitleText": "拿捏英语",
  "description": "面向中国英语学习者的多邻国风实景英语闯关智能体。包含小精灵IP主页、递进三档难度、四图扫房出题、独立英文播报页、无准星趣味识别页、五心血量闯关与联网头像排行榜。",
  "schema": {
    "data": {
      "type": "object",
      "properties": {
        "mode": {
          "type": "string",
          "enum": ["fetch", "hunter", "roleplay", "action", "scan", "bench"],
          "default": "fetch",
          "description": "闯关模式：默认 fetch 进入多邻国风实景闯关主页；scan 进入万物收录。"
        },
        "scene": {
          "type": "string",
          "maxLength": 32,
          "description": "可选子场景，例如 living、kitchen、desk、convenience、street。"
        },
        "demo": {
          "type": "boolean",
          "default": false,
          "description": "演示或无相机环境测试时传 true。"
        }
      }
    }
  }
}
</script>

<script setup>
import wx from 'wx';
import { Sound } from 'audio';
import visionConfig from '../../config/vision.js';
import leaderboardConfig from '../../config/leaderboard.js';
import {
  createTempleInput,
  createActionGuard,
  TAP_GUARD_MS,
  SWIPE_GUARD_MS
} from '../../lib/temple.js';
import { callVision, visionConfigured, errorMessage } from '../../lib/vision.js';
import {
  MAX_HEARTS,
  MAX_HELP_QUOTA,
  ROUND_QUEST_COUNT,
  loadProgress,
  saveProgress,
  deductHeart,
  refillHearts,
  computeQuestXp,
  computeRoundBonus,
  recordQuestSuccess,
  recordRoundVictory,
  addReviewWord,
  saveWorldCard
} from '../../lib/storage.js';
import {
  DIFFICULTY_TIERS,
  ROOM_SCAN_ANGLES,
  getDifficultyMeta,
  normalizeQuery,
  buildProgressiveRound,
  pickNextQuest
} from '../../lib/curriculum.js';
import {
  buildRoomScanMessages,
  parseRoomScanQuests,
  buildHelpChatMessages,
  parseHelpChatReply,
  buildSinglePhotoMessages,
  buildScanMessages,
  parseQuestEvaluation,
  parseScanResult,
  simulateDemoOutcome
} from '../../lib/evaluator.js';
import {
  normalizeProfile,
  buildLeaderboardView,
  syncCloudLeaderboard
} from '../../lib/leaderboard.js';
import {
  DEFAULT_SPEECH_RATE,
  POST_SPEECH_CUSHION_MS,
  sanitizeBriskPrompt,
  estimateSpeechDurationMs,
  computeWatchdogMs,
  concatUint8Chunks,
  pcmBytesToFloat32Mono
} from '../../lib/tts_controller.js';

const BUILD = '2026-12-19.grablingo-v2.3-fast-lock';
const TURN_TIMEOUT_MS = 90000;
const HELP_ASR_MS = 4200;
const FADE_OUT_MS = 170;
const FADE_SETTLE_MS = 35;

function log(msg) {
  console.log('[grablingo] ' + msg);
}

function bytesToBase64(bytes, wxEncode) {
  if (typeof wxEncode === 'function') {
    const out = wxEncode(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
    if (typeof out === 'string' && out) return out;
  }
  if (typeof btoa !== 'function') throw new Error('当前环境缺少 Base64 编码能力');
  const chunk = 0x8000;
  let binary = '';
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

async function encodePhotoDataUrl(photo, wxEncode) {
  if (!photo) throw new Error('没有获取到照片');
  if (photo.data instanceof ArrayBuffer) {
    const mime = photo.mimeType || 'image/jpeg';
    return 'data:' + mime + ';base64,' + bytesToBase64(new Uint8Array(photo.data), wxEncode);
  }
  if (typeof photo.arrayBuffer === 'function') {
    const buf = await photo.arrayBuffer();
    const mime = photo.type || 'image/jpeg';
    return 'data:' + mime + ';base64,' + bytesToBase64(new Uint8Array(buf), wxEncode);
  }
  throw new Error('不支持的照片格式');
}

function buildHeartSlots(hearts) {
  const safe = Math.max(0, Math.min(MAX_HEARTS, Number(hearts) || 0));
  const out = [];
  for (let i = 0; i < MAX_HEARTS; i += 1) {
    const alive = i < safe;
    out.push({
      id: 'h' + i,
      src: alive ? '/assets/ico-heart-on.png' : '/assets/ico-heart-off.png',
      cls: alive ? 'heart-img-on' : 'heart-img-off'
    });
  }
  return out;
}

function buildProgressSlots(currentIndex, total = ROUND_QUEST_COUNT) {
  const out = [];
  for (let i = 0; i < total; i += 1) {
    out.push({
      id: 'p' + i,
      cls: i < currentIndex ? 'seg-done' : (i === currentIndex ? 'seg-active' : '')
    });
  }
  return out;
}

function buildRoomDots(capturedCount) {
  const shortNames = ['正前', '左侧', '右侧', '手边'];
  return ROOM_SCAN_ANGLES.map((item, idx) => {
    const name = shortNames[idx] || item.label;
    const done = idx < capturedCount;
    const active = idx === capturedCount;
    return {
      id: 'r' + item.step,
      text: (done ? '✓ ' : (active ? '● ' : '○ ')) + name,
      cls: done ? 'step-dot-done' : (active ? 'step-dot-active' : '')
    };
  });
}

function buildTierView(selectedLevel) {
  return DIFFICULTY_TIERS.map((item) => ({
    ...item,
    shortLabel: item.tag + ' ' + item.name.slice(0, 2),
    cls: item.level === selectedLevel ? 'tier-tab-active' : ''
  }));
}

function pad2(n) {
  return n < 10 ? ('0' + n) : String(n);
}

function screenFlags(sc) {
  const isProfile = sc === 'home' || sc === 'leaderboard';
  return {
    screen: sc,
    showProfileBar: isProfile,
    showGameBar: !isProfile,
    isHomeScreen: sc === 'home',
    isScanScreen: sc === 'scan',
    isListenScreen: sc === 'listen',
    isRecognizeScreen: sc === 'recognize',
    isVerdictScreen: sc === 'verdict',
    isSummaryScreen: sc === 'summary',
    isGameoverScreen: sc === 'gameover',
    isLeaderboardScreen: sc === 'leaderboard'
  };
}

export default {
  data: {
    ...screenFlags('home'),
    stageFadeClass: '',
    mascotMotionClass: 'mascot-idle',
    waveAlt: false,

    mode: 'fetch',
    demoMode: false,

    // Player identity (Rokid OpenAPI getProfile)
    playerName: '拿捏玩家',
    playerAvatar: '',
    playerHasAvatar: false,
    playerShowLetter: true,
    playerInitial: '拿',
    profileNotification: '',
    hasNotification: false,

    // Top telemetry
    xp: 0,
    weeklyXp: 0,
    streakDays: 0,
    hearts: MAX_HEARTS,
    heartSlots: buildHeartSlots(MAX_HEARTS),
    helpsLeft: MAX_HELP_QUOTA,
    combo: 0,

    // Home & Difficulty state
    selectedDifficulty: 1,
    highestDifficulty: 1,
    difficultyTag: 'Lv.1',
    difficultyName: '萌新起步',
    difficultyMetaLine: '1.0x 积分 · 慢速清晰单物件',
    difficultyTiers: buildTierView(1),
    homeStartFocusCls: 'btn-focused',
    homeRankFocusCls: '',

    // Room 4-photo scan state
    roomScanCount: 0,
    roomIndexLabel: '01 / 04',
    roomNextNum: 1,
    roomScanLabel: '看向正前方',
    roomScanTip: '转头采集 4 个视角，本轮 5 题都在这找',
    roomDots: buildRoomDots(0),
    roomGenerating: false,
    showRoomActions: true,
    roomMascotSrc: '/assets/mascot-home.png',

    // Round & Listen screen state
    roundIndex: 0,
    roundIndexLabel: '01 / 05',
    listenStatusLabel: '01 / 05 · 播题中…',
    isBroadcasting: false,
    listenActionsCls: '',
    recognizeBtnText: '识别',
    progressSlots: buildProgressSlots(0),
    blindMode: false,
    promptDisplay: '',
    helpListening: false,
    helpBubbleText: '',
    showHelpBubble: false,

    // Recognize screen state (Zero boxy viewfinder, Zero crosshair)
    recognizeHeadline: '芽芽正在凑近看…',
    recognizeSubline: '自然举在眼前即可',
    recognizeBarClass: 'rec-bar-mid',

    // Verdict screen state
    verdictKind: 'pass',
    verdictMascotSrc: '/assets/mascot-cheer.png',
    verdictStatusLine: '✓ 拿对了  +20 XP',
    verdictWord: '',
    verdictSubMeta: '',
    hasVerdictSubMeta: false,
    feedbackZh: '',
    chunks: [],
    hasChunks: false,
    verdictPrimaryText: '下一题',
    verdictPrimaryIcon: '/assets/ico-next-dark.png',
    showVerdictPronounceBtn: true,
    showVerdictSkipBtn: false,

    // Round Summary & Game Over state
    roundCleared: 0,
    roundEarnedXp: 0,
    roundHelpSavedXp: 0,
    nextDifficultyLevel: 2,
    nextDifficultyCta: '晋级 Lv.2',

    // Leaderboard screen state
    leagueName: '青铜新秀榜',
    myRank: 6,
    gapBanner: '闯关赢积分冲刺周榜前三',
    leaderboardRows: []
  },

  onLoad(query) {
    this._isVisible = false;
    this._turn = 0;
    this._turnTimer = null;
    this._fadeOutTimer = null;
    this._fadeInTimer = null;
    this._animTimer = null;
    this._recStepTimer = null;
    this._helpAsrTimer = null;
    this._helpStopTimer = null;
    this._lastHeardHelp = '';
    this._recognition = null;
    this._stream = null;
    this._sounds = {};
    this._audioCtx = null;
    this._ttsSeq = 0;
    this._ttsTask = null;
    this._ttsPlayer = null;
    this._ttsSource = null;
    this._broadcastLocked = false;
    this._broadcastUnlockTimer = null;
    this._broadcastWatchdog = null;
    this._floatToggle = false;
    this._homeFocus = 0;

    this._profile = normalizeProfile(null);
    this._remoteEntries = null;
    this._roomPhotos = [];
    this._roundQuests = [];
    this._currentQuest = null;
    this._roundEarnedXp = 0;
    this._roundCleared = 0;

    this._progress = loadProgress();
    const norm = normalizeQuery(query);
    this._demo = norm.demo;
    this._mode = norm.mode || 'fetch';

    const initDiff = norm.level || this._progress.selectedDifficulty || 1;
    const meta = getDifficultyMeta(initDiff);
    const initHearts = this._progress.hearts > 0 ? this._progress.hearts : MAX_HEARTS;

    this._tapGuard = createActionGuard(() => Date.now(), TAP_GUARD_MS);
    this._swipeGuard = createActionGuard(() => Date.now(), SWIPE_GUARD_MS);
    this._input = createTempleInput({
      now: () => Date.now(),
      schedule: (fn, ms) => setTimeout(fn, ms),
      cancel: (id) => clearTimeout(id),
      onLoneGlobalHook: () => this._onTap()
    });

    this._initSounds();
    this._syncLeaderboardState();

    this.setData({
      mode: this._mode,
      demoMode: this._demo,
      xp: this._progress.xp,
      weeklyXp: this._progress.weeklyXp || 0,
      streakDays: this._progress.streakDays,
      hearts: initHearts,
      heartSlots: buildHeartSlots(initHearts),
      selectedDifficulty: meta.level,
      highestDifficulty: Math.max(this._progress.highestDifficulty || 1, meta.level),
      difficultyTag: meta.tag,
      difficultyName: meta.name,
      difficultyMetaLine: meta.xpRate + ' 积分 · ' + meta.desc,
      difficultyTiers: buildTierView(meta.level)
    });

    this._loadRokidProfile();

    if (norm.screen === 'leaderboard') {
      this._openLeaderboard();
    } else if (this._mode === 'scan') {
      this._startDirectScanMode();
    }

    log('loaded ' + BUILD + ' mode=' + this._mode + ' demo=' + this._demo);
  },

  onShow() {
    this._isVisible = true;
    this._startMascotHeartbeat();
  },

  onHide() {
    this._isVisible = false;
    this._stopMascotHeartbeat();
    this._cleanupActiveIO();
  },

  onUnload() {
    this._isVisible = false;
    this._stopMascotHeartbeat();
    this._cleanupActiveIO();
    this._clearTransitionTimers();
    this._destroySounds();
    this._closeAudioContext();
  },

  // ---- Smooth Fade-Out / Fade-In Stage Transition & Mascot Motion -------

  _startMascotHeartbeat() {
    this._stopMascotHeartbeat();
    this._animTimer = setInterval(() => {
      if (!this._isVisible) return;
      const cur = this.data.mascotMotionClass;
      if (cur === 'mascot-jump' || cur === 'mascot-shake') return;
      this._floatToggle = !this._floatToggle;
      this.setData({
        mascotMotionClass: this._floatToggle ? 'mascot-float' : 'mascot-idle',
        waveAlt: this._floatToggle
      });
    }, 680);
  },

  _stopMascotHeartbeat() {
    if (this._animTimer !== null) {
      clearInterval(this._animTimer);
      this._animTimer = null;
    }
  },

  _pulseMascot(kind) {
    const cls = kind === 'cheer' ? 'mascot-jump' : 'mascot-shake';
    this.setData({ mascotMotionClass: cls });
    setTimeout(() => {
      if (this._isVisible) {
        this.setData({ mascotMotionClass: 'mascot-idle' });
      }
    }, 500);
  },

  _clearTransitionTimers() {
    if (this._fadeOutTimer !== null) {
      clearTimeout(this._fadeOutTimer);
      this._fadeOutTimer = null;
    }
    if (this._fadeInTimer !== null) {
      clearTimeout(this._fadeInTimer);
      this._fadeInTimer = null;
    }
  },

  _transitionTo(nextScreen, patch = {}, onSettled = null) {
    this._clearTransitionTimers();
    this.setData({ stageFadeClass: 'stage-out' });
    this._fadeOutTimer = setTimeout(() => {
      this._fadeOutTimer = null;
      this.setData({
        ...patch,
        ...screenFlags(nextScreen),
        stageFadeClass: 'stage-in'
      });
      this._fadeInTimer = setTimeout(() => {
        this._fadeInTimer = null;
        this.setData({ stageFadeClass: '' });
        if (typeof onSettled === 'function') onSettled();
      }, FADE_SETTLE_MS);
    }, FADE_OUT_MS);
  },

  // ---- Rokid Account Profile & Online Leaderboard ----------------------

  async _loadRokidProfile() {
    let rawProfile = null;
    try {
      const mod = await import('open');
      if (mod && typeof mod.createOpenAPI === 'function') {
        const api = await mod.createOpenAPI();
        if (api && api.account && typeof api.account.getProfile === 'function') {
          rawProfile = await api.account.getProfile();
        }
      }
    } catch (ignored) {
      rawProfile = null;
    }

    this._profile = normalizeProfile(rawProfile);
    this.setData({
      playerName: this._profile.userName,
      playerAvatar: this._profile.headIcon,
      playerHasAvatar: this._profile.hasAvatar,
      playerShowLetter: !this._profile.hasAvatar,
      playerInitial: this._profile.avatarLetter,
      profileNotification: this._profile.notification,
      hasNotification: Boolean(this._profile.notification)
    });
    this._syncLeaderboardState();

    if (leaderboardConfig && leaderboardConfig.endpointUrl) {
      const entries = await syncCloudLeaderboard({
        endpointUrl: leaderboardConfig.endpointUrl,
        timeoutMs: leaderboardConfig.timeoutMs,
        profile: this._profile,
        weeklyXp: this._progress.weeklyXp || 0,
        highestDifficulty: this._progress.highestDifficulty || 1
      });
      if (entries) {
        this._remoteEntries = entries;
        this._syncLeaderboardState();
      }
    }
  },

  _syncLeaderboardState() {
    const view = buildLeaderboardView({
      profile: this._profile,
      weeklyXp: this._progress.weeklyXp || 0,
      highestDifficulty: this._progress.highestDifficulty || 1,
      remoteEntries: this._remoteEntries
    });
    const rows = view.rows.map((r) => ({
      ...r,
      rowCls: r.isMe ? 'rank-row-me' : '',
      medalCls: r.rank <= 3 ? 'rank-num-top' : '',
      nameCls: r.isMe ? 'rank-user-me' : '',
      displayName: r.isMe ? (r.userName + ' · 我') : r.userName
    }));
    this.setData({
      leagueName: view.leagueName,
      myRank: view.myRank,
      gapBanner: view.gapBanner,
      leaderboardRows: rows
    });
  },

  // ---- Hardware Key & Temple Gesture Dispatch --------------------------

  onKeyDown(event) {
    if (!event || !this._isVisible) return;
    if (
      event.code === 'Enter' ||
      event.code === 'ArrowUp' ||
      event.code === 'ArrowDown' ||
      event.code === 'Backspace'
    ) {
      this._input.gestureKeyDown();
    }
  },

  onKeyUp(event) {
    if (!event || !this._isVisible) return;
    if (event.code === 'GlobalHook') {
      this._input.globalHookUp();
      return;
    }
    let handled = false;
    log('keyup ' + event.code + ' screen=' + this.data.screen);
    if (event.code === 'Enter') {
      this._input.gestureKeyUp();
      if (this._tapGuard()) this._onTap();
      handled = true;
    } else if (event.code === 'ArrowDown') {
      this._input.gestureKeyUp();
      if (this._swipeGuard()) this._onForwardSwipe();
      handled = true;
    } else if (event.code === 'ArrowUp') {
      this._input.gestureKeyUp();
      if (this._swipeGuard()) this._onBackwardSwipe();
      handled = true;
    } else if (event.code === 'Backspace') {
      this._input.gestureKeyUp();
      if (this.data.screen !== 'home') {
        this._goHome();
        handled = true;
      }
    }
    if (handled && typeof event.preventDefault === 'function') event.preventDefault();
  },

  // ---- Direct Touch / Simulator Click Handlers -------------------------

  selectDifficultyTap(event) {
    const lv = event && event.currentTarget && event.currentTarget.dataset
      ? Number(event.currentTarget.dataset.level)
      : 1;
    this._selectDifficulty(lv);
  },

  startRoundTap() {
    this._beginRoomScan();
  },

  openLeaderboardTap() {
    this._openLeaderboard();
  },

  goHomeTap() {
    this._goHome();
  },

  skipRoomScanTap() {
    this._finishRoomScanAndStart(true);
  },

  captureRoomTap() {
    if (this.data.screen === 'scan' && !this.data.roomGenerating) {
      this._captureRoomCorner();
    }
  },

  startRecognizeTap() {
    if (this._broadcastLocked || this.data.isBroadcasting) return;
    if (this.data.screen === 'listen' && !this.data.helpListening) {
      this._enterRecognizeAndJudge();
    }
  },

  replayPromptTap() {
    if (this._broadcastLocked || this.data.isBroadcasting) return;
    if (this.data.screen === 'listen') {
      this._replayCurrentPrompt();
    } else if (this.data.screen === 'verdict' && this._currentQuest) {
      this._speakEn(this._currentQuest.promptEn);
    }
  },

  askHelpTap() {
    if (this._broadcastLocked || this.data.isBroadcasting) return;
    if (this.data.screen === 'listen') {
      this._triggerHelpLoop();
    }
  },

  verdictPrimaryTap() {
    if (this.data.screen !== 'verdict') return;
    if (this.data.hearts <= 0) {
      this._enterGameOver();
      return;
    }
    if (this.data.verdictKind === 'pass') {
      this._advanceNextQuestion();
    } else {
      this._retryCurrentQuestion();
    }
  },

  verdictSkipTap() {
    if (this.data.screen !== 'verdict') return;
    if (this.data.hearts <= 0) {
      this._enterGameOver();
      return;
    }
    this._advanceNextQuestion();
  },

  nextLevelRoundTap() {
    const targetLv = this.data.nextDifficultyLevel || this.data.selectedDifficulty;
    this._selectDifficulty(targetLv);
    this._beginRoomScan();
  },

  retryFullHeartsTap() {
    this._beginRoomScan();
  },

  // ---- Gesture Routing per Standalone Screen ---------------------------

  _onTap() {
    if (this._broadcastLocked || this.data.isBroadcasting) {
      log('tap blocked while broadcasting');
      return;
    }
    const sc = this.data.screen;
    if (sc === 'home') {
      if (this._homeFocus === 1) this._openLeaderboard();
      else this._beginRoomScan();
      return;
    }
    if (sc === 'scan') {
      if (!this.data.roomGenerating) this._captureRoomCorner();
      return;
    }
    if (sc === 'listen') {
      if (this.data.helpListening) {
        this._finishHelpSpeechEarly();
      } else {
        this._enterRecognizeAndJudge();
      }
      return;
    }
    if (sc === 'recognize') return;
    if (sc === 'verdict') {
      this.verdictPrimaryTap();
      return;
    }
    if (sc === 'summary') {
      this.nextLevelRoundTap();
      return;
    }
    if (sc === 'gameover') {
      this.retryFullHeartsTap();
      return;
    }
    if (sc === 'leaderboard') {
      this._beginRoomScan();
    }
  },

  _onForwardSwipe() {
    if (this._broadcastLocked || this.data.isBroadcasting) {
      log('forward swipe blocked while broadcasting');
      return;
    }
    const sc = this.data.screen;
    if (sc === 'home') {
      const nextLv = (this.data.selectedDifficulty % 3) + 1;
      this._selectDifficulty(nextLv);
      return;
    }
    if (sc === 'scan') {
      if (!this.data.roomGenerating) this._finishRoomScanAndStart(true);
      return;
    }
    if (sc === 'listen') {
      this._replayCurrentPrompt();
      return;
    }
    if (sc === 'verdict') {
      if (this.data.verdictKind === 'pass') {
        if (this._currentQuest) this._speakEn(this._currentQuest.promptEn);
      } else {
        this.verdictSkipTap();
      }
      return;
    }
    if (sc === 'summary' || sc === 'gameover') {
      this._openLeaderboard();
      return;
    }
    if (sc === 'leaderboard') {
      this._goHome();
    }
  },

  _onBackwardSwipe() {
    if (this._broadcastLocked || this.data.isBroadcasting) {
      log('backward swipe blocked while broadcasting');
      return;
    }
    const sc = this.data.screen;
    if (sc === 'home') {
      this._homeFocus = this._homeFocus === 0 ? 1 : 0;
      this.setData({
        homeStartFocusCls: this._homeFocus === 0 ? 'btn-focused' : '',
        homeRankFocusCls: this._homeFocus === 1 ? 'btn-focused' : ''
      });
      return;
    }
    if (sc === 'scan') {
      if (!this.data.roomGenerating) this._goHome();
      return;
    }
    if (sc === 'listen') {
      this._triggerHelpLoop();
      return;
    }
    if (sc === 'verdict') {
      if (this._currentQuest) this._speakEn(this._currentQuest.promptEn);
      return;
    }
    if (sc === 'summary' || sc === 'gameover' || sc === 'leaderboard') {
      this._goHome();
    }
  },

  // ---- Screen Flows ----------------------------------------------------

  _selectDifficulty(level) {
    const meta = getDifficultyMeta(level);
    this._progress = {
      ...this._progress,
      selectedDifficulty: meta.level,
      highestDifficulty: Math.max(this._progress.highestDifficulty || 1, meta.level)
    };
    saveProgress(this._progress);
    this.setData({
      selectedDifficulty: meta.level,
      highestDifficulty: this._progress.highestDifficulty,
      difficultyTag: meta.tag,
      difficultyName: meta.name,
      difficultyMetaLine: meta.xpRate + ' 积分 · ' + meta.desc,
      difficultyTiers: buildTierView(meta.level)
    });
  },

  _goHome() {
    this._cleanupActiveIO();
    this._syncLeaderboardState();
    this._homeFocus = 0;
    this._transitionTo('home', {
      homeStartFocusCls: 'btn-focused',
      homeRankFocusCls: '',
      xp: this._progress.xp,
      weeklyXp: this._progress.weeklyXp || 0,
      streakDays: this._progress.streakDays
    });
  },

  _openLeaderboard() {
    this._cleanupActiveIO();
    this._syncLeaderboardState();
    this._transitionTo('leaderboard', {});
  },

  _startDirectScanMode() {
    this._progress = refillHearts(this._progress);
    saveProgress(this._progress);
    this._roundQuests = [];
    this._currentQuest = {
      id: 'scan-any',
      word: 'My World Item',
      promptEn: 'Hold any object in front of me to learn its English name.',
      slowEn: 'Hold ... any object ... to learn its English name.',
      zh: '身边任意物件',
      chunks: ['object'],
      criteria: 'Any clear object.',
      xp: 20
    };
    this._broadcastLocked = true;
    this._transitionTo('listen', {
      hearts: MAX_HEARTS,
      heartSlots: buildHeartSlots(MAX_HEARTS),
      helpsLeft: MAX_HELP_QUOTA,
      roundIndex: 0,
      roundIndexLabel: 'SCAN',
      listenStatusLabel: 'SCAN · 播题中…',
      isBroadcasting: true,
      listenActionsCls: 'actions-locked',
      recognizeBtnText: '听题中…',
      progressSlots: buildProgressSlots(0, 1),
      blindMode: false,
      promptDisplay: '拍身边任意物件，芽芽教你地道英文',
      helpBubbleText: '',
      showHelpBubble: false,
      helpListening: false
    }, () => {
      this._speakPromptLocked(this._currentQuest.promptEn, DEFAULT_SPEECH_RATE, 'SCAN');
    });
  },

  _beginRoomScan() {
    this._cleanupActiveIO();
    this._progress = refillHearts(this._progress);
    saveProgress(this._progress);
    this._roomPhotos = [];
    this._roundQuests = [];
    this._roundEarnedXp = 0;
    this._roundCleared = 0;

    const firstAngle = ROOM_SCAN_ANGLES[0];
    this._transitionTo('scan', {
      hearts: MAX_HEARTS,
      heartSlots: buildHeartSlots(MAX_HEARTS),
      helpsLeft: MAX_HELP_QUOTA,
      combo: 0,
      roomScanCount: 0,
      roomIndexLabel: '01 / 04',
      roomNextNum: 1,
      roomScanLabel: '看向' + firstAngle.label,
      roomScanTip: firstAngle.tip,
      roomDots: buildRoomDots(0),
      roomGenerating: false,
      showRoomActions: true,
      roomMascotSrc: '/assets/mascot-home.png'
    });
  },

  async _captureRoomCorner() {
    const idx = this._roomPhotos.length;
    if (idx >= 4 || this.data.roomGenerating) return;

    this._playSound('snap');
    let dataUrl = 'demo://room-' + (idx + 1);
    if (!this._demo) {
      try {
        const photo = await this._takePhoto();
        const encode = wx && typeof wx.arrayBufferToBase64 === 'function' ? wx.arrayBufferToBase64 : null;
        dataUrl = await encodePhotoDataUrl(photo, encode);
      } catch (ignored) {
        dataUrl = '';
      }
    }
    this._roomPhotos.push(dataUrl);
    const count = this._roomPhotos.length;

    if (count < 4) {
      const nextAngle = ROOM_SCAN_ANGLES[count];
      this.setData({
        roomScanCount: count,
        roomIndexLabel: pad2(count + 1) + ' / 04',
        roomNextNum: count + 1,
        roomScanLabel: '看向' + nextAngle.label,
        roomScanTip: nextAngle.tip,
        roomDots: buildRoomDots(count)
      });
      this._pulseMascot('cheer');
      return;
    }

    this.setData({
      roomScanCount: 4,
      roomIndexLabel: '04 / 04',
      roomScanLabel: '环境采集完成',
      roomScanTip: '芽芽正在为你定制本轮 5 道题…',
      roomDots: buildRoomDots(4),
      roomGenerating: true,
      showRoomActions: false,
      roomMascotSrc: '/assets/mascot-peek.png'
    });
    await this._finishRoomScanAndStart(false);
  },

  async _finishRoomScanAndStart(skippedScan) {
    const turn = ++this._turn;
    const lv = this.data.selectedDifficulty;
    let roomQuests = [];

    const validPhotos = this._roomPhotos.filter((u) => u && u.indexOf('data:image') === 0);
    if (!skippedScan && !this._demo && validPhotos.length > 0) {
      try {
        const msgs = buildRoomScanMessages(validPhotos, lv);
        const raw = await this._askModel(msgs);
        if (turn !== this._turn) return;
        roomQuests = parseRoomScanQuests(raw, lv);
      } catch (ignored) {
        roomQuests = [];
      }
    }

    this._roundQuests = buildProgressiveRound(lv, this._progress, roomQuests, ROUND_QUEST_COUNT);
    this._enterQuestion(0);
  },

  _enterQuestion(qIndex) {
    this._cleanupActiveIO();
    // Lock immediately even before fade-in completes so rapid double-taps can never skip TTS!
    this._broadcastLocked = true;
    const lvMeta = getDifficultyMeta(this.data.selectedDifficulty);
    const quest = this._roundQuests[qIndex] || pickNextQuest('fetch', this._progress, []);
    this._currentQuest = quest;
    const blind = lvMeta.blindListen;
    const idxText = pad2(qIndex + 1) + ' / ' + pad2(ROUND_QUEST_COUNT);
    const rate = lvMeta.speechRate || DEFAULT_SPEECH_RATE;

    this._transitionTo('listen', {
      roundIndex: qIndex,
      roundIndexLabel: idxText,
      listenStatusLabel: idxText + ' · 播报中，听完再点…',
      isBroadcasting: true,
      listenActionsCls: 'actions-locked',
      recognizeBtnText: '听题中…',
      progressSlots: buildProgressSlots(qIndex, ROUND_QUEST_COUNT),
      blindMode: blind,
      promptDisplay: blind ? 'Listen carefully…' : (quest ? quest.promptEn : ''),
      helpListening: false,
      helpBubbleText: '',
      showHelpBubble: false
    }, () => {
      if (quest) {
        this._speakPromptLocked(quest.promptEn, rate, idxText);
      } else {
        this._unlockBroadcast(idxText);
      }
    });
  },

  _replayCurrentPrompt() {
    if (this._broadcastLocked || this.data.isBroadcasting) return;
    const q = this._currentQuest;
    if (!q) return;
    const lvMeta = getDifficultyMeta(this.data.selectedDifficulty);
    const idxText = this.data.roundIndexLabel || '01 / 05';
    this._pulseMascot('cheer');
    this._speakPromptLocked(q.promptEn, lvMeta.speechRate || DEFAULT_SPEECH_RATE, idxText);
  },

  // ---- 3/3 Help & Conversational Voice Sub-Loop (Zero Location Hints) ---

  _triggerHelpLoop() {
    if (this.data.helpListening) {
      this._finishHelpSpeechEarly();
      return;
    }
    if (this.data.helpsLeft <= 0) {
      this._playSound('partial');
      this._pulseMascot('ouch');
      this.setData({
        helpBubbleText: '✦ 本轮 3 次求助已用完，前滑可无限重听',
        showHelpBubble: true
      });
      return;
    }

    const nextHelps = this.data.helpsLeft - 1;
    this.setData({
      helpsLeft: nextHelps,
      helpListening: true,
      helpBubbleText: '✦ 请直接开口提问，或再点一下直接看提示…',
      showHelpBubble: true
    });

    if (this._demo || typeof SpeechRecognition === 'undefined') {
      this._resolveHelpCoach('', nextHelps);
      return;
    }

    const turn = ++this._turn;
    this._disposeRecognition();
    this._lastHeardHelp = '';
    let heard = '';
    try {
      const rec = new SpeechRecognition();
      rec.lang = 'zh-CN';
      rec.continuous = false;
      rec.interimResults = true;
      rec.onresult = (ev) => {
        if (turn !== this._turn) return;
        if (ev && ev.results && ev.results[0] && ev.results[0][0]) {
          heard = String(ev.results[0][0].transcript || '');
          this._lastHeardHelp = heard;
          if (heard) {
            this.setData({
              helpBubbleText: '✦ 「' + heard + '」',
              showHelpBubble: true
            });
          }
        }
      };
      rec.onend = () => {
        if (turn !== this._turn) return;
        this._clearHelpAsrTimer();
        this._recognition = null;
        this._resolveHelpCoach(heard, nextHelps);
      };
      rec.onerror = () => {
        if (turn !== this._turn) return;
        this._clearHelpAsrTimer();
        this._recognition = null;
        this._resolveHelpCoach(heard, nextHelps);
      };
      this._recognition = rec;
      rec.start();
      this._helpAsrTimer = setTimeout(() => {
        if (turn === this._turn && this.data.helpListening) {
          this._finishHelpSpeechEarly();
        }
      }, HELP_ASR_MS);
    } catch (ignored) {
      this._resolveHelpCoach('', nextHelps);
    }
  },

  _finishHelpSpeechEarly() {
    this._clearHelpAsrTimer();
    const rec = this._recognition;
    const savedHeard = this._lastHeardHelp || '';
    const remaining = this.data.helpsLeft;
    if (!rec) {
      this._resolveHelpCoach(savedHeard, remaining);
      return;
    }
    const turn = this._turn;
    this._helpStopTimer = setTimeout(() => {
      this._helpStopTimer = null;
      if (turn === this._turn && this.data.helpListening) {
        this._disposeRecognition();
        this._resolveHelpCoach(this._lastHeardHelp || savedHeard, remaining);
      }
    }, 650);
    try {
      rec.stop();
    } catch (ignored) {
      this._clearHelpAsrTimer();
      this._disposeRecognition();
      this._resolveHelpCoach(savedHeard, remaining);
    }
  },

  async _resolveHelpCoach(spokenQuestion, remainingAfter) {
    const turn = ++this._turn;
    const quest = this._currentQuest;
    this.setData({
      helpListening: false,
      helpBubbleText: '✦ 芽芽思考中…',
      showHelpBubble: true
    });

    if (this._demo) {
      const demoHelp = parseHelpChatReply('', quest);
      this.setData({
        helpBubbleText: '✦ ' + demoHelp.replyZh,
        showHelpBubble: true,
        promptDisplay: quest ? quest.promptEn : this.data.promptDisplay
      });
      return;
    }

    try {
      const msgs = buildHelpChatMessages(quest, spokenQuestion, remainingAfter, this.data.selectedDifficulty);
      const raw = await this._askModel(msgs);
      if (turn !== this._turn) return;
      const reply = parseHelpChatReply(raw, quest);
      this.setData({
        helpBubbleText: '✦ ' + reply.replyZh,
        showHelpBubble: true,
        promptDisplay: this.data.blindMode && reply.focusWord
          ? reply.focusWord
          : this.data.promptDisplay
      });
    } catch (ignored) {
      if (turn !== this._turn) return;
      const fallback = parseHelpChatReply('', quest);
      this.setData({
        helpBubbleText: '✦ ' + fallback.replyZh,
        showHelpBubble: true
      });
    }
  },

  // ---- Standalone Crosshair-Free Recognition Screen --------------------

  _enterRecognizeAndJudge() {
    this._cleanupActiveIO();
    const turn = ++this._turn;
    const quest = this._currentQuest;

    this._transitionTo('recognize', {
      recognizeHeadline: '芽芽正在凑近看…',
      recognizeSubline: '自然举在眼前即可',
      recognizeBarClass: 'rec-bar-mid'
    }, () => {
      this._recStepTimer = setTimeout(() => {
        if (turn !== this._turn) return;
        this._runCaptureAndEvaluate(turn, quest);
      }, 280);
    });
  },

  async _runCaptureAndEvaluate(turn, quest) {
    this._playSound('snap');

    if (this._demo) {
      this._recStepTimer = setTimeout(() => {
        if (turn !== this._turn) return;
        this.setData({
          recognizeHeadline: '正在核对英文特征…',
          recognizeBarClass: 'rec-bar-full'
        });
        this._recStepTimer = setTimeout(() => {
          if (turn !== this._turn) return;
          if (this._mode === 'scan') {
            this._showScanVerdict(simulateDemoOutcome('scan', 0, quest));
          } else {
            this._showQuestVerdict(simulateDemoOutcome('fetch', this.data.roundIndex + 1, quest), quest);
          }
        }, 420);
      }, 450);
      return;
    }

    let dataUrl = '';
    try {
      const photo = await this._takePhoto();
      if (turn !== this._turn) return;
      const encode = wx && typeof wx.arrayBufferToBase64 === 'function' ? wx.arrayBufferToBase64 : null;
      dataUrl = await encodePhotoDataUrl(photo, encode);
    } catch (err) {
      if (turn !== this._turn) return;
      this._playSound('partial');
      this._showQuestVerdict({
        verdict: 'no_image',
        detectedObject: '',
        chunks: [],
        feedbackZh: '没拍到画面（' + errorMessage(err) + '），不扣红心',
        retryWord: ''
      }, quest);
      return;
    }

    this.setData({
      recognizeHeadline: '拍到啦，正在辨认…',
      recognizeSubline: '比对英文词块中',
      recognizeBarClass: 'rec-bar-full'
    });
    this._armTurnTimer(turn, quest);

    try {
      if (this._mode === 'scan') {
        const rawScan = await this._askModel(buildScanMessages(dataUrl));
        if (turn !== this._turn) return;
        this._clearTurnTimer();
        this._showScanVerdict(parseScanResult(rawScan));
        return;
      }

      const raw = await this._askModel(buildSinglePhotoMessages(quest, dataUrl));
      if (turn !== this._turn) return;
      this._clearTurnTimer();
      const evalOut = parseQuestEvaluation(raw, quest ? quest.chunks : []);
      this._showQuestVerdict(evalOut, quest);
    } catch (err) {
      if (turn !== this._turn) return;
      this._clearTurnTimer();
      this._playSound('partial');
      this._showQuestVerdict({
        verdict: 'no_image',
        detectedObject: '',
        chunks: [],
        feedbackZh: '网络波动（' + errorMessage(err) + '），本次不扣红心',
        retryWord: ''
      }, quest);
    }
  },

  _decorateChunks(rawChunks) {
    if (!Array.isArray(rawChunks)) return [];
    return rawChunks.map((c, idx) => ({
      id: 'ck' + idx,
      label: (c.ok ? '✓ ' : '✗ ') + c.word,
      cls: c.ok ? 'chunk-txt-ok' : 'chunk-txt-miss'
    }));
  },

  _showScanVerdict(res) {
    if (!res || !res.ok) {
      this._playSound('partial');
      this._transitionTo('verdict', {
        verdictKind: 'occluded',
        verdictMascotSrc: '/assets/mascot-peek.png',
        verdictStatusLine: '没看清楚 · 不扣心',
        verdictWord: 'Try closer',
        verdictSubMeta: '靠近一点再拍一次',
        hasVerdictSubMeta: true,
        feedbackZh: '单击再拍一张试试',
        chunks: [],
        hasChunks: false,
        verdictPrimaryText: '重拍',
        verdictPrimaryIcon: '/assets/ico-retry-dark.png',
        showVerdictPronounceBtn: false,
        showVerdictSkipBtn: false
      });
      return;
    }
    this._progress = saveWorldCard(this._progress, res);
    this._progress = recordQuestSuccess(this._progress, 20, this.data.combo + 1);
    saveProgress(this._progress);
    this._syncLeaderboardState();
    this._playSound('ding');

    const subMeta = [res.phonetic || '', res.zh || ''].filter(Boolean).join('  ·  ');
    const chunks = this._decorateChunks([{ word: res.word, ok: true }]);

    this._transitionTo('verdict', {
      xp: this._progress.xp,
      weeklyXp: this._progress.weeklyXp,
      streakDays: this._progress.streakDays,
      verdictKind: 'pass',
      verdictMascotSrc: '/assets/mascot-cheer.png',
      verdictStatusLine: '✓ 已收录  +20 XP',
      verdictWord: res.word,
      verdictSubMeta: subMeta,
      hasVerdictSubMeta: Boolean(subMeta),
      feedbackZh: res.feedbackZh || res.example || '',
      chunks,
      hasChunks: chunks.length > 0,
      verdictPrimaryText: '继续收词',
      verdictPrimaryIcon: '/assets/ico-next-dark.png',
      showVerdictPronounceBtn: true,
      showVerdictSkipBtn: false
    }, () => {
      this._pulseMascot('cheer');
      this._speakEn(res.word, false);
    });
  },

  _showQuestVerdict(res, quest) {
    const kind = res.verdict;
    const wordLabel = (quest && (quest.word || quest.promptEn)) || '';
    const subMeta = [quest && quest.phonetic ? quest.phonetic : '', quest && quest.zh ? quest.zh : '']
      .filter(Boolean)
      .join('  ·  ');
    const chunks = this._decorateChunks(res.chunks || []);

    if (kind === 'pass') {
      const nextCombo = this.data.combo + 1;
      const earned = computeQuestXp(quest && quest.xp, nextCombo, this.data.selectedDifficulty);
      this._roundEarnedXp += earned;
      this._roundCleared += 1;
      this._progress = recordQuestSuccess(this._progress, earned, nextCombo);
      saveProgress(this._progress);
      this._syncLeaderboardState();
      this._playSound(nextCombo >= 2 ? 'combo' : 'ding');

      const tag = nextCombo >= 2 ? ('✓ ' + nextCombo + ' 连击') : '✓ 拿对了';
      this._transitionTo('verdict', {
        xp: this._progress.xp,
        weeklyXp: this._progress.weeklyXp,
        streakDays: this._progress.streakDays,
        combo: nextCombo,
        verdictKind: 'pass',
        verdictMascotSrc: '/assets/mascot-cheer.png',
        verdictStatusLine: tag + '  +' + earned + ' XP',
        verdictWord: wordLabel,
        verdictSubMeta: subMeta,
        hasVerdictSubMeta: Boolean(subMeta),
        feedbackZh: res.feedbackZh,
        chunks,
        hasChunks: chunks.length > 0,
        verdictPrimaryText: '下一题',
        verdictPrimaryIcon: '/assets/ico-next-dark.png',
        showVerdictPronounceBtn: true,
        showVerdictSkipBtn: false
      }, () => {
        this._pulseMascot('cheer');
      });
      return;
    }

    if (kind === 'partial') {
      const partialXp = 10;
      this._roundEarnedXp += partialXp;
      this._progress = recordQuestSuccess(this._progress, partialXp, this.data.combo);
      if (res.retryWord) {
        this._progress = addReviewWord(this._progress, res.retryWord, (quest && quest.zh) || '');
      }
      saveProgress(this._progress);
      this._syncLeaderboardState();
      this._playSound('partial');

      this._transitionTo('verdict', {
        xp: this._progress.xp,
        weeklyXp: this._progress.weeklyXp,
        verdictKind: 'partial',
        verdictMascotSrc: '/assets/mascot-peek.png',
        verdictStatusLine: '△ 对了一半  +10 XP',
        verdictWord: res.retryWord || wordLabel,
        verdictSubMeta: subMeta,
        hasVerdictSubMeta: Boolean(subMeta),
        feedbackZh: res.feedbackZh,
        chunks,
        hasChunks: chunks.length > 0,
        verdictPrimaryText: '再试',
        verdictPrimaryIcon: '/assets/ico-retry-dark.png',
        showVerdictPronounceBtn: false,
        showVerdictSkipBtn: true
      });
      return;
    }

    if (kind === 'occluded' || kind === 'no_image') {
      this._playSound('partial');
      this._transitionTo('verdict', {
        verdictKind: 'occluded',
        verdictMascotSrc: '/assets/mascot-peek.png',
        verdictStatusLine: '没看清楚 · 不扣心',
        verdictWord: wordLabel,
        verdictSubMeta: '',
        hasVerdictSubMeta: false,
        feedbackZh: res.feedbackZh,
        chunks: [],
        hasChunks: false,
        verdictPrimaryText: '再拍',
        verdictPrimaryIcon: '/assets/ico-retry-dark.png',
        showVerdictPronounceBtn: false,
        showVerdictSkipBtn: true
      });
      return;
    }

    // Duolingo Heart Deduction: miss costs 1 heart; 0 hearts ends the round!
    const nextHearts = deductHeart(this.data.hearts);
    this._progress = { ...this._progress, hearts: nextHearts };
    if (res.retryWord) {
      this._progress = addReviewWord(this._progress, res.retryWord, (quest && quest.zh) || '');
    }
    saveProgress(this._progress);
    this._playSound('wrong');

    const depleted = nextHearts <= 0;
    this._transitionTo('verdict', {
      hearts: nextHearts,
      heartSlots: buildHeartSlots(nextHearts),
      combo: 0,
      verdictKind: 'miss',
      verdictMascotSrc: '/assets/mascot-ouch.png',
      verdictStatusLine: depleted ? '红心归零 · 本局结束' : '红心 -1 · 拿错啦',
      verdictWord: wordLabel,
      verdictSubMeta: subMeta,
      hasVerdictSubMeta: Boolean(subMeta),
      feedbackZh: res.feedbackZh,
      chunks,
      hasChunks: chunks.length > 0,
      verdictPrimaryText: depleted ? '结算' : '再试',
      verdictPrimaryIcon: depleted ? '/assets/ico-next-dark.png' : '/assets/ico-retry-dark.png',
      showVerdictPronounceBtn: false,
      showVerdictSkipBtn: !depleted
    }, () => {
      this._pulseMascot('ouch');
    });
  },

  _retryCurrentQuestion() {
    this._enterQuestion(this.data.roundIndex);
  },

  _advanceNextQuestion() {
    if (this._mode === 'scan') {
      this._startDirectScanMode();
      return;
    }
    const nextIdx = this.data.roundIndex + 1;
    if (nextIdx < ROUND_QUEST_COUNT) {
      this._enterQuestion(nextIdx);
    } else {
      this._enterRoundSummary();
    }
  },

  _enterGameOver() {
    this._cleanupActiveIO();
    this._playSound('wrong');
    this._syncLeaderboardState();
    this._transitionTo('gameover', {
      roundCleared: this._roundCleared,
      roundEarnedXp: this._roundEarnedXp
    }, () => {
      this._pulseMascot('ouch');
    });
  },

  _enterRoundSummary() {
    this._cleanupActiveIO();
    const lv = this.data.selectedDifficulty;
    const bonusInfo = computeRoundBonus({
      clearedCount: this._roundCleared,
      remainingHelps: this.data.helpsLeft,
      remainingHearts: this.data.hearts,
      difficulty: lv
    });

    this._progress = recordRoundVictory(this._progress, bonusInfo.totalBonus, lv);
    saveProgress(this._progress);
    this._syncLeaderboardState();

    if (leaderboardConfig && leaderboardConfig.endpointUrl) {
      syncCloudLeaderboard({
        endpointUrl: leaderboardConfig.endpointUrl,
        timeoutMs: leaderboardConfig.timeoutMs,
        profile: this._profile,
        weeklyXp: this._progress.weeklyXp,
        highestDifficulty: this._progress.highestDifficulty
      }).then((entries) => {
        if (entries) {
          this._remoteEntries = entries;
          this._syncLeaderboardState();
        }
      });
    }

    const nextLv = Math.min(3, lv + 1);
    const nextMeta = getDifficultyMeta(nextLv);
    const ctaText = nextLv > lv ? ('晋级 ' + nextMeta.tag) : ('再战 ' + nextMeta.tag);

    this._playSound('combo');
    this._transitionTo('summary', {
      xp: this._progress.xp,
      weeklyXp: this._progress.weeklyXp,
      highestDifficulty: this._progress.highestDifficulty,
      hearts: MAX_HEARTS,
      heartSlots: buildHeartSlots(MAX_HEARTS),
      roundCleared: this._roundCleared,
      roundEarnedXp: this._roundEarnedXp + bonusInfo.totalBonus,
      roundHelpSavedXp: bonusInfo.helpSavedXp + bonusInfo.blindMasterXp,
      nextDifficultyLevel: nextLv,
      nextDifficultyCta: ctaText
    }, () => {
      this._pulseMascot('cheer');
    });
  },

  // ---- Audio, Camera & Multimodal Model Helpers ------------------------

  _initSounds() {
    const names = ['ding', 'combo', 'partial', 'wrong', 'snap'];
    for (let i = 0; i < names.length; i += 1) {
      const name = names[i];
      try {
        if (typeof Sound === 'function') {
          const s = new Sound('/assets/' + name + '.wav');
          s.volume = 0.85;
          this._sounds[name] = s;
        }
      } catch (ignored) {}
    }
  },

  _playSound(name) {
    const s = this._sounds[name];
    if (s && typeof s.play === 'function') {
      try { s.play(); } catch (ignored) {}
    }
  },

  _destroySounds() {
    const keys = Object.keys(this._sounds);
    for (let i = 0; i < keys.length; i += 1) {
      const s = this._sounds[keys[i]];
      if (s && typeof s.destroy === 'function') {
        try { s.destroy(); } catch (ignored) {}
      }
    }
    this._sounds = {};
  },

  _speakEn(text) {
    const clean = sanitizeBriskPrompt(text);
    if (!clean) return;
    this._playAcceleratedTts(clean, DEFAULT_SPEECH_RATE, null);
  },

  _unlockBroadcast(baseLabel) {
    this._clearBroadcastTimers();
    this._broadcastLocked = false;
    const label = baseLabel || this.data.roundIndexLabel || '01 / 05';
    if (this.data.screen === 'listen') {
      this.setData({
        isBroadcasting: false,
        listenStatusLabel: label,
        listenActionsCls: '',
        recognizeBtnText: '识别'
      });
    } else {
      this.setData({
        isBroadcasting: false,
        listenActionsCls: '',
        recognizeBtnText: '识别'
      });
    }
  },

  _speakPromptLocked(text, rate = DEFAULT_SPEECH_RATE, baseLabel = '') {
    const clean = sanitizeBriskPrompt(text);
    const label = baseLabel || this.data.roundIndexLabel || '01 / 05';
    if (!clean) {
      this._unlockBroadcast(label);
      return;
    }

    this._stopActiveTts(false);
    this._broadcastLocked = true;
    const seq = ++this._ttsSeq;

    this.setData({
      isBroadcasting: true,
      listenStatusLabel: label + ' · 播报中，听完再点…',
      listenActionsCls: 'actions-locked',
      recognizeBtnText: '听题中…'
    });

    const scheduleFinish = (delayMs = POST_SPEECH_CUSHION_MS) => {
      if (seq !== this._ttsSeq) return;
      if (this._broadcastUnlockTimer !== null) clearTimeout(this._broadcastUnlockTimer);
      this._broadcastUnlockTimer = setTimeout(() => {
        this._broadcastUnlockTimer = null;
        if (seq === this._ttsSeq) {
          this._unlockBroadcast(label);
        }
      }, Math.max(40, delayMs));
    };

    // Safety ceiling so a dropped hardware audio callback can never deadlock the screen
    this._broadcastWatchdog = setTimeout(() => {
      this._broadcastWatchdog = null;
      if (seq === this._ttsSeq && this._broadcastLocked) {
        log('broadcast watchdog unlocked');
        this._unlockBroadcast(label);
      }
    }, computeWatchdogMs(clean, rate));

    this._playAcceleratedTts(clean, rate, () => scheduleFinish(POST_SPEECH_CUSHION_MS));
  },

  async _playAcceleratedTts(cleanText, rate, onDone) {
    const seq = this._ttsSeq;
    const done = () => {
      if (typeof onDone === 'function') onDone();
    };

    if (typeof speechSynthesis === 'undefined' || typeof SpeechSynthesisUtterance === 'undefined') {
      setTimeout(done, this._demo ? 550 : 1200);
      return;
    }

    // Path 1: Try synthesize() -> PCM + Web Audio playbackRate (true 1.24x-1.35x speed boost & exact onended!)
    if (typeof speechSynthesis.synthesize === 'function') {
      try {
        const u = new SpeechSynthesisUtterance(cleanText);
        u.voice = 'English_radiant_girl';
        u.volume = 6;

        const pcmChunks = [];
        const task = await speechSynthesis.synthesize(u, {
          audio: { preferredFormat: 'pcm', sampleRate: 24000, channels: 1 }
        });
        if (seq !== this._ttsSeq) {
          try { task.abort(); } catch (ignored) {}
          return;
        }
        this._ttsTask = task;
        const cfg = task && task.audioConfig ? task.audioConfig : null;

        if (cfg && cfg.format === 'pcm' && typeof AudioContext === 'function') {
          task.onchunk = (ev) => {
            if (ev && ev.audio && ev.audio.byteLength > 0) {
              pcmChunks.push(new Uint8Array(ev.audio));
            }
          };
          await task.finished;
          if (seq !== this._ttsSeq) return;
          this._ttsTask = null;

          const merged = concatUint8Chunks(pcmChunks);
          const samples = pcmBytesToFloat32Mono(
            merged,
            cfg.sampleFormat || 's16',
            cfg.channels || 1
          );
          if (samples.length > 0) {
            const sr = Number(cfg.sampleRate) || 24000;
            if (!this._audioCtx) {
              this._audioCtx = new AudioContext({ sampleRate: sr });
            }
            if (this._audioCtx.state === 'suspended' && typeof this._audioCtx.resume === 'function') {
              await this._audioCtx.resume();
            }
            const audioBuf = this._audioCtx.createBuffer(1, samples.length, sr);
            audioBuf.copyToChannel(samples, 0);
            const src = this._audioCtx.createBufferSource();
            src.buffer = audioBuf;
            if (src.playbackRate) {
              src.playbackRate.value = rate;
            }
            src.onended = () => {
              if (this._ttsSource === src) this._ttsSource = null;
              try { src.disconnect(); } catch (ignored) {}
              done();
            };
            src.connect(this._audioCtx.destination);
            this._ttsSource = src;
            src.start();
            return;
          }
        } else if (typeof SpeechAudioPlayer === 'function') {
          const player = new SpeechAudioPlayer(task);
          this._ttsPlayer = player;
          if (player.audioPlayer && typeof player.audioPlayer.onEnded === 'function') {
            player.audioPlayer.onEnded(() => {
              if (this._ttsPlayer === player) {
                try { player.destroy(); } catch (ignored) {}
                this._ttsPlayer = null;
              }
              done();
            });
            if (typeof player.audioPlayer.onError === 'function') {
              player.audioPlayer.onError(() => {
                if (this._ttsPlayer === player) {
                  try { player.destroy(); } catch (ignored) {}
                  this._ttsPlayer = null;
                }
                done();
              });
            }
            player.play();
            return;
          }
          player.play();
          setTimeout(done, estimateSpeechDurationMs(cleanText, 1.05));
          return;
        }
      } catch (err) {
        log('synthesize fallback to speak: ' + errorMessage(err));
      }
    }

    // Path 2: Fallback direct speak() with brisk radiant voice & deterministic word-count lock
    try {
      const u = new SpeechSynthesisUtterance(cleanText);
      u.voice = 'English_radiant_girl';
      u.volume = 6;
      speechSynthesis.speak(u, 'immediate');
    } catch (ignored) {}
    setTimeout(done, estimateSpeechDurationMs(cleanText, 1.1));
  },

  _clearBroadcastTimers() {
    if (this._broadcastUnlockTimer !== null) {
      clearTimeout(this._broadcastUnlockTimer);
      this._broadcastUnlockTimer = null;
    }
    if (this._broadcastWatchdog !== null) {
      clearTimeout(this._broadcastWatchdog);
      this._broadcastWatchdog = null;
    }
  },

  _stopActiveTts(resetLock = true) {
    this._ttsSeq += 1;
    this._clearBroadcastTimers();
    if (resetLock) {
      this._broadcastLocked = false;
    }
    if (this._ttsSource) {
      const s = this._ttsSource;
      this._ttsSource = null;
      try { s.onended = null; s.stop(); s.disconnect(); } catch (ignored) {}
    }
    if (this._ttsPlayer) {
      const p = this._ttsPlayer;
      this._ttsPlayer = null;
      try { p.stop(); p.destroy(); } catch (ignored) {}
    }
    if (this._ttsTask) {
      const t = this._ttsTask;
      this._ttsTask = null;
      try { t.abort(); } catch (ignored) {}
    }
  },

  _closeAudioContext() {
    if (this._audioCtx) {
      const ctx = this._audioCtx;
      this._audioCtx = null;
      if (typeof ctx.close === 'function') {
        try { ctx.close(); } catch (ignored) {}
      }
    }
  },

  async _takePhoto() {
    if (wx && wx.media && typeof wx.media.createCameraContext === 'function') {
      const cam = wx.media.createCameraContext();
      if (cam && typeof cam.takePhoto === 'function') {
        return cam.takePhoto({ quality: 'high', mode: 'default' });
      }
    }
    const media = typeof navigator !== 'undefined' && navigator ? navigator.mediaDevices : null;
    if (media && typeof media.getUserMedia === 'function' && typeof ImageCapture !== 'undefined') {
      const stream = await navigator.mediaDevices.getUserMedia({ video: true });
      this._stream = stream;
      try {
        const tracks = stream.getVideoTracks();
        if (!tracks || !tracks.length) throw new Error('无可用视频轨道');
        const capture = new ImageCapture(tracks[0]);
        return await capture.takePhoto({ quality: 'high', mode: 'default' });
      } finally {
        this._stopStream();
      }
    }
    throw new Error('当前环境相机不可用');
  },

  _stopStream() {
    const s = this._stream;
    this._stream = null;
    if (!s || typeof s.getTracks !== 'function') return;
    try { s.getTracks().forEach((t) => t.stop()); } catch (ignored) {}
  },

  async _askModel(messages) {
    let relayErr = null;
    if (visionConfigured(visionConfig)) {
      try {
        return await callVision(fetch, visionConfig, messages);
      } catch (err) {
        relayErr = err;
        log('relay fallback: ' + errorMessage(err));
      }
    }
    if (typeof LanguageModel === 'undefined') {
      throw relayErr || new Error('未配置视觉接口且宿主缺少 LanguageModel');
    }
    const avail = await LanguageModel.availability();
    if (avail !== 'available') {
      throw relayErr || new Error('宿主 LanguageModel 不可用');
    }
    const initialPrompts = [];
    const userMessages = [];
    for (let i = 0; i < messages.length; i += 1) {
      const m = messages[i];
      if (m && m.role === 'system' && typeof m.content === 'string') {
        initialPrompts.push({ role: 'system', content: m.content });
      } else if (m) {
        userMessages.push(m);
      }
    }
    const session = await LanguageModel.create(initialPrompts.length ? { initialPrompts } : undefined);
    try {
      return await session.prompt(userMessages.length ? userMessages : messages);
    } finally {
      if (session && typeof session.destroy === 'function') {
        try { session.destroy(); } catch (ignored) {}
      }
    }
  },

  _armTurnTimer(turn, quest) {
    this._clearTurnTimer();
    this._turnTimer = setTimeout(() => {
      if (turn !== this._turn) return;
      this._turn += 1;
      this._showQuestVerdict({
        verdict: 'no_image',
        detectedObject: '',
        chunks: [],
        feedbackZh: '等待识别超时，本次不扣红心',
        retryWord: ''
      }, quest);
    }, TURN_TIMEOUT_MS);
  },

  _clearTurnTimer() {
    if (this._turnTimer !== null) {
      clearTimeout(this._turnTimer);
      this._turnTimer = null;
    }
  },

  _clearHelpAsrTimer() {
    if (this._helpAsrTimer !== null) {
      clearTimeout(this._helpAsrTimer);
      this._helpAsrTimer = null;
    }
    if (this._helpStopTimer !== null) {
      clearTimeout(this._helpStopTimer);
      this._helpStopTimer = null;
    }
  },

  _disposeRecognition() {
    const rec = this._recognition;
    this._recognition = null;
    if (!rec) return;
    try {
      rec.onresult = null;
      rec.onend = null;
      rec.onerror = null;
      rec.abort();
    } catch (ignored) {}
  },

  _cleanupActiveIO() {
    this._turn += 1;
    this._clearTurnTimer();
    this._clearHelpAsrTimer();
    if (this._recStepTimer !== null) {
      clearTimeout(this._recStepTimer);
      this._recStepTimer = null;
    }
    this._disposeRecognition();
    this._stopStream();
    this._stopActiveTts(true);
  }
};
</script>

<page>
  <view class="app-shell">
    <!-- ==================== UNBOXED WHISPER TOP HUD ==================== -->
    <view ink:if="{{showProfileBar}}" class="topbar">
      <view class="user-anchor" bindtap="openLeaderboardTap">
        <image
          ink:if="{{playerHasAvatar}}"
          class="avatar-dot"
          src="{{playerAvatar}}"
          mode="aspectFill"
        ></image>
        <view ink:if="{{playerShowLetter}}" class="avatar-dot avatar-emerald">
          <text class="avatar-dot-txt">{{playerInitial}}</text>
        </view>
        <text class="user-name-txt">{{playerName}}</text>
      </view>

      <view class="hud-stats">
        <view class="stat-inline">
          <image class="hud-ico" src="/assets/ico-flame.png" mode="aspectFit"></image>
          <text class="stat-amber-txt">{{streakDays}}</text>
        </view>
        <view class="stat-inline">
          <image class="hud-ico" src="/assets/ico-star.png" mode="aspectFit"></image>
          <text class="stat-gold-txt">{{xp}}</text>
        </view>
      </view>
    </view>

    <view ink:if="{{showGameBar}}" class="topbar">
      <view class="progress-inline">
        <text class="lv-txt">{{difficultyTag}}</text>
        <view class="seg-track">
          <view
            ink:for="{{progressSlots}}"
            ink:key="id"
            class="seg-line {{item.cls}}"
          ></view>
        </view>
      </view>

      <view class="hearts-inline">
        <image
          ink:for="{{heartSlots}}"
          ink:key="id"
          class="heart-ico {{item.cls}}"
          src="{{item.src}}"
          mode="aspectFit"
        ></image>
      </view>

      <view class="hud-stats">
        <view class="stat-inline">
          <image class="hud-ico" src="/assets/ico-chat.png" mode="aspectFit"></image>
          <text class="stat-amber-txt">{{helpsLeft}}/3</text>
        </view>
        <view class="stat-inline">
          <image class="hud-ico" src="/assets/ico-star.png" mode="aspectFit"></image>
          <text class="stat-gold-txt">{{xp}}</text>
        </view>
      </view>
    </view>

    <!-- ==================== SPATIAL FADE STAGE ==================== -->
    <view class="stage {{stageFadeClass}}">

      <!-- 1. HOME: Center-Left Mascot + Center Unboxed Typography & Compact Controls -->
      <view ink:if="{{isHomeScreen}}" class="island-stage">
        <view class="island-row">
          <image
            class="mascot-hero {{mascotMotionClass}}"
            src="/assets/mascot-home.png"
            mode="aspectFit"
          ></image>

          <view class="island-col">
            <text class="title-xl">拿捏英语</text>
            <text class="sub-muted">听英文 · 在真实世界抓实物</text>

            <view class="tier-tabs">
              <view
                ink:for="{{difficultyTiers}}"
                ink:key="level"
                data-level="{{item.level}}"
                bindtap="selectDifficultyTap"
                class="tier-tab {{item.cls}}"
              >
                <text class="tier-tab-txt">{{item.shortLabel}}</text>
              </view>
            </view>

            <text class="meta-whisper">{{difficultyMetaLine}}</text>

            <view class="mini-actions">
              <view bindtap="startRoundTap" class="btn-mini btn-solid {{homeStartFocusCls}}">
                <image class="btn-ico" src="/assets/ico-play-dark.png" mode="aspectFit"></image>
                <text class="btn-solid-txt">开始</text>
              </view>
              <view bindtap="openLeaderboardTap" class="btn-mini btn-line {{homeRankFocusCls}}">
                <image class="btn-ico" src="/assets/ico-trophy.png" mode="aspectFit"></image>
                <text class="btn-gold-txt">榜 #{{myRank}}</text>
              </view>
            </view>
          </view>
        </view>
      </view>

      <!-- 2. ROOM SCAN: Pure Floating Center Text + Bottom-Left Mascot + Bottom-Right Mini Buttons -->
      <view ink:if="{{isScanScreen}}" class="spatial-stage">
        <view class="center-air">
          <text class="kicker-mono">{{roomIndexLabel}}</text>
          <text class="title-xl">{{roomScanLabel}}</text>
          <text class="sub-muted">{{roomScanTip}}</text>

          <view class="step-dots-inline">
            <text
              ink:for="{{roomDots}}"
              ink:key="id"
              class="step-dot-txt {{item.cls}}"
            >{{item.text}}</text>
          </view>
        </view>

        <view class="corner-dock">
          <image
            class="mascot-corner {{mascotMotionClass}}"
            src="{{roomMascotSrc}}"
            mode="aspectFit"
          ></image>

          <view ink:if="{{showRoomActions}}" class="mini-actions">
            <view bindtap="skipRoomScanTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-next.png" mode="aspectFit"></image>
              <text class="btn-line-txt">直接抽题</text>
            </view>
            <view bindtap="captureRoomTap" class="btn-mini btn-solid btn-focused">
              <image class="btn-ico" src="/assets/ico-cam-dark.png" mode="aspectFit"></image>
              <text class="btn-solid-txt">拍第 {{roomNextNum}} 张</text>
            </view>
          </view>
        </view>
      </view>

      <!-- 3. STANDALONE ENGLISH BROADCAST: Unboxed Center Sentence + Bottom-Left Speaking Mascot -->
      <view ink:if="{{isListenScreen}}" class="spatial-stage">
        <view class="center-air">
          <view class="wave-cluster">
            <text class="kicker-mono">{{listenStatusLabel}}</text>
            <view class="soundwave-mini">
              <view class="w-bar w-cyan {{waveAlt ? 'wh-3' : 'wh-1'}}"></view>
              <view class="w-bar w-green {{waveAlt ? 'wh-1' : 'wh-4'}}"></view>
              <view class="w-bar w-gold {{waveAlt ? 'wh-4' : 'wh-2'}}"></view>
              <view class="w-bar w-green {{waveAlt ? 'wh-2' : 'wh-3'}}"></view>
              <view class="w-bar w-cyan {{waveAlt ? 'wh-1' : 'wh-2'}}"></view>
            </view>
          </view>

          <text class="floating-prompt">{{promptDisplay}}</text>

          <text ink:if="{{showHelpBubble}}" class="floating-hint">{{helpBubbleText}}</text>
        </view>

        <view class="corner-dock">
          <image
            class="mascot-corner {{mascotMotionClass}}"
            src="/assets/mascot-speak.png"
            mode="aspectFit"
          ></image>

          <view class="mini-actions {{listenActionsCls}}">
            <view bindtap="replayPromptTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-volume.png" mode="aspectFit"></image>
              <text class="btn-cyan-txt">重听</text>
            </view>
            <view bindtap="askHelpTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-chat.png" mode="aspectFit"></image>
              <text class="btn-amber-txt">求助 {{helpsLeft}}</text>
            </view>
            <view bindtap="startRecognizeTap" class="btn-mini btn-solid btn-focused">
              <image class="btn-ico" src="/assets/ico-cam-dark.png" mode="aspectFit"></image>
              <text class="btn-solid-txt">{{recognizeBtnText}}</text>
            </view>
          </view>
        </view>
      </view>

      <!-- 4. STANDALONE RECOGNITION: Center-Left Peeking Mascot + Center Floating Text (Zero Boxes!) -->
      <view ink:if="{{isRecognizeScreen}}" class="island-stage">
        <view class="island-row">
          <image
            class="mascot-hero {{mascotMotionClass}}"
            src="/assets/mascot-peek.png"
            mode="aspectFit"
          ></image>

          <view class="island-col">
            <view class="spark-inline">
              <text class="spark-cyan {{waveAlt ? 'orb-up' : 'orb-down'}}">✦</text>
              <text class="spark-gold {{waveAlt ? 'orb-down' : 'orb-up'}}">★</text>
              <text class="spark-cyan {{waveAlt ? 'orb-up' : 'orb-down'}}">✦</text>
            </view>
            <text class="title-lg">{{recognizeHeadline}}</text>
            <text class="sub-muted">{{recognizeSubline}}</text>
            <view class="beam-track">
              <view class="beam-fill {{recognizeBarClass}}"></view>
            </view>
          </view>
        </view>
      </view>

      <!-- 5. STANDALONE VERDICT: Pure Unboxed Center Word + Bottom-Left Mascot + Mini Controls -->
      <view ink:if="{{isVerdictScreen}}" class="spatial-stage">
        <view class="center-air">
          <text class="verdict-kicker tone-{{verdictKind}}">{{verdictStatusLine}}</text>
          <text class="vocab-display">{{verdictWord}}</text>
          <text ink:if="{{hasVerdictSubMeta}}" class="vocab-phonetic">{{verdictSubMeta}}</text>

          <view ink:if="{{hasChunks}}" class="chunks-inline">
            <text
              ink:for="{{chunks}}"
              ink:key="id"
              class="chunk-word {{item.cls}}"
            >{{item.label}}</text>
          </view>

          <text class="sub-muted">{{feedbackZh}}</text>
        </view>

        <view class="corner-dock">
          <image
            class="mascot-corner {{mascotMotionClass}}"
            src="{{verdictMascotSrc}}"
            mode="aspectFit"
          ></image>

          <view class="mini-actions">
            <view ink:if="{{showVerdictPronounceBtn}}" bindtap="replayPromptTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-volume.png" mode="aspectFit"></image>
              <text class="btn-cyan-txt">发音</text>
            </view>
            <view ink:if="{{showVerdictSkipBtn}}" bindtap="verdictSkipTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-next.png" mode="aspectFit"></image>
              <text class="btn-line-txt">跳过</text>
            </view>
            <view bindtap="verdictPrimaryTap" class="btn-mini btn-solid btn-focused">
              <image class="btn-ico" src="{{verdictPrimaryIcon}}" mode="aspectFit"></image>
              <text class="btn-solid-txt">{{verdictPrimaryText}}</text>
            </view>
          </view>
        </view>
      </view>

      <!-- 6A. ROUND VICTORY SUMMARY: Center-Left Cheering Mascot + Unboxed Stats -->
      <view ink:if="{{isSummaryScreen}}" class="island-stage">
        <view class="island-row">
          <image
            class="mascot-hero {{mascotMotionClass}}"
            src="/assets/mascot-cheer.png"
            mode="aspectFit"
          ></image>

          <view class="island-col">
            <text class="kicker-mono">{{difficultyTag}} CLEAR</text>
            <text class="title-xl">+{{roundEarnedXp}} XP</text>
            <text class="sub-muted">答对 {{roundCleared}}/5  ·  省求助 +{{roundHelpSavedXp}}  ·  周榜 #{{myRank}}</text>

            <view class="mini-actions">
              <view bindtap="nextLevelRoundTap" class="btn-mini btn-solid btn-focused">
                <image class="btn-ico" src="/assets/ico-play-dark.png" mode="aspectFit"></image>
                <text class="btn-solid-txt">{{nextDifficultyCta}}</text>
              </view>
              <view bindtap="openLeaderboardTap" class="btn-mini btn-line">
                <image class="btn-ico" src="/assets/ico-trophy.png" mode="aspectFit"></image>
                <text class="btn-gold-txt">排行</text>
              </view>
              <view bindtap="goHomeTap" class="btn-mini btn-line">
                <image class="btn-ico" src="/assets/ico-home.png" mode="aspectFit"></image>
                <text class="btn-line-txt">主页</text>
              </view>
            </view>
          </view>
        </view>
      </view>

      <!-- 6B. HEARTS DEPLETED GAME OVER: Center-Left Heartbroken Mascot + Clean Retry -->
      <view ink:if="{{isGameoverScreen}}" class="island-stage">
        <view class="island-row">
          <image
            class="mascot-hero {{mascotMotionClass}}"
            src="/assets/mascot-ouch.png"
            mode="aspectFit"
          ></image>

          <view class="island-col">
            <text class="verdict-kicker tone-miss">0 / 5 HEARTS</text>
            <text class="title-xl">红心耗尽</text>
            <text class="sub-muted">本局拿捏 {{roundCleared}} 题  ·  保留 +{{roundEarnedXp}} XP</text>

            <view class="mini-actions">
              <view bindtap="retryFullHeartsTap" class="btn-mini btn-solid btn-focused">
                <image class="btn-ico" src="/assets/ico-retry-dark.png" mode="aspectFit"></image>
                <text class="btn-solid-txt">满血再来</text>
              </view>
              <view bindtap="openLeaderboardTap" class="btn-mini btn-line">
                <image class="btn-ico" src="/assets/ico-trophy.png" mode="aspectFit"></image>
                <text class="btn-gold-txt">排行</text>
              </view>
              <view bindtap="goHomeTap" class="btn-mini btn-line">
                <image class="btn-ico" src="/assets/ico-home.png" mode="aspectFit"></image>
                <text class="btn-line-txt">主页</text>
              </view>
            </view>
          </view>
        </view>
      </view>

      <!-- 7. LEADERBOARD: Open Hairline List (Zero Card Boxes) + Bottom-Left Champion Mascot -->
      <view ink:if="{{isLeaderboardScreen}}" class="spatial-stage">
        <view class="rank-open-wrap">
          <view class="rank-title-row">
            <text class="rank-heading">{{leagueName}}</text>
            <text class="meta-whisper">{{gapBanner}}</text>
          </view>

          <text ink:if="{{hasNotification}}" class="meta-whisper">{{profileNotification}}</text>

          <view class="rank-open-list">
            <view
              ink:for="{{leaderboardRows}}"
              ink:key="accountId"
              class="rank-open-row {{item.rowCls}}"
            >
              <text class="rank-num {{item.medalCls}}">{{item.medal}}</text>

              <image
                ink:if="{{item.hasAvatar}}"
                class="avatar-dot"
                src="{{item.headIcon}}"
                mode="aspectFill"
              ></image>
              <view ink:if="{{item.showLetter}}" class="avatar-dot avatar-{{item.tone}}">
                <text class="avatar-dot-txt">{{item.avatarLetter}}</text>
              </view>

              <text class="rank-user {{item.nameCls}}">{{item.displayName}}</text>
              <text class="rank-lv-txt">{{item.levelTag}}</text>
              <view class="rank-score-inline">
                <image class="rank-star-ico" src="/assets/ico-star.png" mode="aspectFit"></image>
                <text class="rank-xp-txt">{{item.weeklyXp}}</text>
              </view>
            </view>
          </view>
        </view>

        <view class="corner-dock">
          <image
            class="mascot-trophy-corner {{mascotMotionClass}}"
            src="/assets/mascot-trophy.png"
            mode="aspectFit"
          ></image>

          <view class="mini-actions">
            <view bindtap="goHomeTap" class="btn-mini btn-line">
              <image class="btn-ico" src="/assets/ico-home.png" mode="aspectFit"></image>
              <text class="btn-line-txt">主页</text>
            </view>
            <view bindtap="startRoundTap" class="btn-mini btn-solid btn-focused">
              <image class="btn-ico" src="/assets/ico-play-dark.png" mode="aspectFit"></image>
              <text class="btn-solid-txt">去冲榜</text>
            </view>
          </view>
        </view>
      </view>

    </view>
  </view>
</page>

<style>
.app-shell {
  --bg-floor: #000000;
  --emerald: #58cc02;
  --emerald-bright: #6ee814;
  --cyan: #47c8ff;
  --gold: #ffcc00;
  --amber: #ff9a00;
  --coral: #ff5252;
  --ink-pure: #f6fff8;
  --ink-body: #b8d8c0;
  --ink-muted: #6c9175;
  --line-hair: #1a2e20;
  --line-btn: #284430;
  --tint-focus: #102115;

  width: 100%;
  height: 100%;
  box-sizing: border-box;
  padding: 14px 22px 16px 22px;
  background-color: var(--bg-floor);
  color: var(--ink-pure);
  display: flex;
  flex-direction: column;
  justify-content: space-between;
}

/* ---- Unboxed Whisper Top HUD ---- */
.topbar {
  width: 100%;
  height: 24px;
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: space-between;
}

.user-anchor {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 8px;
}

.avatar-dot {
  width: 20px;
  height: 20px;
  border-radius: 999px;
  flex-shrink: 0;
  display: flex;
  align-items: center;
  justify-content: center;
}

.avatar-emerald {
  background-color: var(--emerald);
}

.avatar-gold {
  background-color: var(--gold);
}

.avatar-cyan {
  background-color: var(--cyan);
}

.avatar-amber {
  background-color: var(--amber);
}

.avatar-mint {
  background-color: #36d399;
}

.avatar-dot-txt {
  font-size: 11px;
  font-weight: bold;
  color: #041407;
}

.user-name-txt {
  font-size: 13px;
  font-weight: bold;
  color: var(--ink-pure);
}

.progress-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 8px;
}

.lv-txt {
  font-size: 12px;
  font-weight: bold;
  color: var(--gold);
}

.seg-track {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 4px;
}

.seg-line {
  width: 14px;
  height: 3px;
  border-radius: 99px;
  background-color: #1c2f22;
  transition-property: background-color, width;
  transition-duration: 220ms;
}

.seg-active {
  width: 20px;
  background-color: var(--cyan);
}

.seg-done {
  background-color: var(--emerald);
}

.hearts-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 4px;
}

.heart-ico {
  width: 14px;
  height: 14px;
  transition-property: transform, opacity;
  transition-duration: 240ms;
}

.heart-img-on {
  opacity: 1;
  transform: scale(1);
}

.heart-img-off {
  opacity: 0.45;
  transform: scale(0.86);
}

.hud-stats {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 12px;
}

.stat-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 4px;
}

.hud-ico {
  width: 13px;
  height: 13px;
}

.stat-gold-txt {
  font-size: 13px;
  font-weight: bold;
  color: var(--gold);
}

.stat-amber-txt {
  font-size: 12px;
  font-weight: bold;
  color: var(--amber);
}

/* ---- Smooth Fade-Out / Fade-In Stage ---- */
.stage {
  flex-grow: 1;
  width: 100%;
  display: flex;
  flex-direction: column;
  opacity: 1;
  transform: translateY(0px) scale(1);
  transition-property: opacity, transform;
  transition-duration: 185ms;
  transition-timing-function: ease-out;
}

.stage-out {
  opacity: 0;
  transform: translateY(8px) scale(0.98);
}

.stage-in {
  opacity: 0;
  transform: translateY(-8px) scale(0.98);
}

/* ---- Layout Mode A: Center-Left Mascot + Center Content Island ---- */
.island-stage {
  flex-grow: 1;
  width: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
}

.island-row {
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: center;
  gap: 24px;
}

.island-col {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 8px;
}

/* ---- Layout Mode B: Open Floating Center + Bottom-Left Mascot Dock ---- */
.spatial-stage {
  flex-grow: 1;
  width: 100%;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
}

.center-air {
  flex-grow: 1;
  width: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 10px;
  padding: 0 12px;
  box-sizing: border-box;
}

.corner-dock {
  width: 100%;
  display: flex;
  flex-direction: row;
  align-items: flex-end;
  justify-content: space-between;
}

/* ---- Mascot Sizes & Motion ---- */
.mascot-hero {
  width: 92px;
  height: 92px;
  flex-shrink: 0;
  transition-property: transform;
  transition-duration: 660ms;
  transition-timing-function: ease-in-out;
}

.mascot-corner {
  width: 68px;
  height: 68px;
  flex-shrink: 0;
  transition-property: transform;
  transition-duration: 660ms;
  transition-timing-function: ease-in-out;
}

.mascot-trophy-corner {
  width: 54px;
  height: 54px;
  flex-shrink: 0;
  transition-property: transform;
  transition-duration: 660ms;
  transition-timing-function: ease-in-out;
}

.mascot-idle {
  transform: translateY(0px) scale(1);
}

.mascot-float {
  transform: translateY(-5px) scale(1.03);
}

.mascot-jump {
  transform: translateY(-12px) scale(1.1);
}

.mascot-shake {
  transform: translateX(-6px) scale(0.95);
}

/* ---- Pure Unboxed Floating Typography ---- */
.title-xl {
  font-size: 22px;
  line-height: 28px;
  font-weight: bold;
  color: var(--ink-pure);
}

.title-lg {
  font-size: 19px;
  line-height: 25px;
  font-weight: bold;
  color: var(--ink-pure);
}

.floating-prompt {
  font-size: 21px;
  line-height: 30px;
  font-weight: bold;
  color: var(--ink-pure);
  text-align: center;
}

.floating-hint {
  font-size: 13px;
  line-height: 19px;
  color: var(--cyan);
  text-align: center;
}

.sub-muted {
  font-size: 13px;
  line-height: 18px;
  color: var(--ink-body);
}

.meta-whisper {
  font-size: 11px;
  line-height: 15px;
  color: var(--ink-muted);
}

.kicker-mono {
  font-size: 11px;
  font-weight: bold;
  color: var(--cyan);
}

/* ---- Hairline Difficulty Tabs (Zero Boxy Cards) ---- */
.tier-tabs {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 14px;
  margin-top: 2px;
}

.tier-tab {
  padding: 3px 0;
  border-width: 0 0 2px 0;
  border-style: solid;
  border-color: #000000;
  transition-property: border-color;
  transition-duration: 180ms;
}

.tier-tab-active {
  border-color: var(--emerald);
}

.tier-tab-txt {
  font-size: 13px;
  font-weight: bold;
  color: var(--ink-body);
}

.tier-tab-active .tier-tab-txt {
  color: var(--emerald-bright);
}

/* ---- Unboxed Room Scan Dots ---- */
.step-dots-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 16px;
  margin-top: 6px;
}

.step-dot-txt {
  font-size: 12px;
  color: var(--ink-muted);
}

.step-dot-active {
  color: var(--cyan);
  font-weight: bold;
}

.step-dot-done {
  color: var(--emerald);
  font-weight: bold;
}

/* ---- Delicate Soundwaves & Sparkles ---- */
.wave-cluster {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 10px;
}

.soundwave-mini {
  height: 18px;
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 4px;
}

.w-bar {
  width: 3px;
  border-radius: 99px;
  transition-property: height, opacity;
  transition-duration: 620ms;
  transition-timing-function: ease-in-out;
}

.w-cyan {
  background-color: var(--cyan);
}

.w-green {
  background-color: var(--emerald);
}

.w-gold {
  background-color: var(--gold);
}

.wh-1 {
  height: 5px;
  opacity: 0.65;
}

.wh-2 {
  height: 10px;
  opacity: 0.85;
}

.wh-3 {
  height: 14px;
  opacity: 1;
}

.wh-4 {
  height: 18px;
  opacity: 1;
}

.spark-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 10px;
}

.spark-cyan {
  font-size: 13px;
  color: var(--cyan);
  transition-property: transform, opacity;
  transition-duration: 640ms;
}

.spark-gold {
  font-size: 15px;
  color: var(--gold);
  transition-property: transform, opacity;
  transition-duration: 640ms;
}

.orb-up {
  transform: translateY(-3px) scale(1.18);
  opacity: 1;
}

.orb-down {
  transform: translateY(2px) scale(0.85);
  opacity: 0.5;
}

.beam-track {
  width: 148px;
  height: 3px;
  border-radius: 99px;
  background-color: #182b1e;
  margin-top: 4px;
  display: flex;
  flex-direction: row;
}

.beam-fill {
  height: 3px;
  border-radius: 99px;
  background-color: var(--emerald);
  transition-property: width;
  transition-duration: 380ms;
}

.rec-bar-start {
  width: 32px;
}

.rec-bar-mid {
  width: 92px;
}

.rec-bar-full {
  width: 148px;
}

/* ---- Unboxed Verdict Typography ---- */
.verdict-kicker {
  font-size: 13px;
  font-weight: bold;
}

.tone-pass {
  color: var(--emerald-bright);
}

.tone-partial {
  color: var(--gold);
}

.tone-occluded {
  color: var(--cyan);
}

.tone-miss {
  color: var(--coral);
}

.vocab-display {
  font-size: 24px;
  line-height: 30px;
  font-weight: bold;
  color: var(--ink-pure);
  text-align: center;
}

.vocab-phonetic {
  font-size: 13px;
  color: var(--ink-body);
  text-align: center;
}

.chunks-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: center;
  gap: 14px;
}

.chunk-word {
  font-size: 12px;
  font-weight: bold;
}

.chunk-txt-ok {
  color: var(--emerald-bright);
}

.chunk-txt-miss {
  color: var(--coral);
}

/* ---- Open Hairline Leaderboard (Zero Boxed Cards) ---- */
.rank-open-wrap {
  flex-grow: 1;
  width: 100%;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 6px;
}

.rank-title-row {
  width: 100%;
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: space-between;
}

.rank-heading {
  font-size: 16px;
  font-weight: bold;
  color: var(--gold);
}

.rank-open-list {
  width: 100%;
  display: flex;
  flex-direction: column;
}

.rank-open-row {
  width: 100%;
  height: 31px;
  box-sizing: border-box;
  padding: 0 6px;
  border-width: 0 0 1px 0;
  border-style: solid;
  border-color: var(--line-hair);
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 10px;
}

.rank-row-me {
  background-color: var(--tint-focus);
  border-width: 0 0 1px 2px;
  border-color: var(--emerald);
}

.rank-num {
  width: 38px;
  font-size: 11px;
  font-weight: bold;
  color: var(--ink-muted);
}

.rank-num-top {
  color: var(--gold);
}

.rank-user {
  flex-grow: 1;
  font-size: 13px;
  color: var(--ink-pure);
}

.rank-user-me {
  color: var(--emerald-bright);
  font-weight: bold;
}

.rank-lv-txt {
  font-size: 11px;
  color: var(--ink-muted);
}

.rank-score-inline {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 4px;
}

.rank-star-ico {
  width: 11px;
  height: 11px;
}

.rank-xp-txt {
  font-size: 13px;
  font-weight: bold;
  color: var(--gold);
}

/* ---- Compact Icon Micro-Buttons (Never Full-Width Sausages!) ---- */
.mini-actions {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
  opacity: 1;
  transition-property: opacity;
  transition-duration: 200ms;
}

.actions-locked {
  opacity: 0.26;
}

.btn-mini {
  height: 28px;
  padding: 0 12px;
  border-radius: 999px;
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: center;
  gap: 5px;
  transition-property: transform, opacity, border-color;
  transition-duration: 150ms;
}

.btn-focused {
  transform: translateY(-1px) scale(1.03);
}

.btn-solid {
  background-color: var(--emerald);
}

.btn-line {
  background-color: #000000;
  border-width: 1px;
  border-style: solid;
  border-color: var(--line-btn);
}

.btn-ico {
  width: 12px;
  height: 12px;
  flex-shrink: 0;
}

.btn-solid-txt {
  font-size: 12px;
  font-weight: bold;
  color: #041607;
}

.btn-line-txt {
  font-size: 12px;
  color: var(--ink-body);
}

.btn-cyan-txt {
  font-size: 12px;
  color: var(--cyan);
}

.btn-amber-txt {
  font-size: 12px;
  color: var(--amber);
}

.btn-gold-txt {
  font-size: 12px;
  color: var(--gold);
}
</style>
