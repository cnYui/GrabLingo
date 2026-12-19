// Multimodal evaluation prompt builders, 4-photo room scan quest generator,
// 3-turn conversational help/chat coach (zero location spoilers), and strict JSON parsers.

export const NO_IMAGE_TOKEN = 'NO_IMAGE';

export const SYSTEM_PROMPT = [
  'You are GrabLingo (拿捏英语), a lively Duolingo-style visual English coach on Rokid AI glasses for Chinese learners.',
  'CRITICAL ANTI-HALLUCINATION RULE:',
  '- If the user attaches photo(s) and you CANNOT see an image or it is completely black/unreadable, reply with ONLY the exact token: ' + NO_IMAGE_TOKEN,
  '- Never guess or fabricate unseen objects.',
  '- Return ONLY a valid JSON object (no markdown fences) matching the schema requested by the user turn.',
  '- All explanations ("feedbackZh") must be warm, concise Chinese (< 42 characters), pointing out which English chunk was understood and which one needs retry.'
].join('\n');

export function buildRoomScanMessages(photoDataUrls = [], difficulty = 1) {
  const validUrls = photoDataUrls.filter((u) => typeof u === 'string' && u.length > 20);
  const lvDesc =
    difficulty >= 3
      ? 'Level 3 (Master Blind-Listening): advanced B2/C1 vocabulary + physical manipulation or multi-object tasks (e.g., "Flip a container upside down and balance something small on top", "Tilt a translucent bottle so the waterline is diagonal", "Zoom in on fine-print nutrition facts or technical specs").'
      : difficulty === 2
        ? 'Level 2 (Intermediate Hands-On): practical collocations + hands-on state changes (e.g., "Coil up a charging cord into neat loops", "Crumple a scrap of paper into a tight ball", "Fold a napkin diagonally into a triangle", "Show corrugated cardboard").'
        : 'Level 1 (Idiomatic Everyday & Gestures): authentic adult everyday collocations & fun finger/hand gestures (e.g., "Cross your index and middle fingers for good luck", "Grab an insulated tumbler", "Show a power adapter brick", "Flip an item to show its printed barcode").';

  const text = [
    'The learner rotated around their room and snapped ' + validUrls.length + ' environment photos.',
    'Design 5 engaging, varied real-world English missions inspired by items visible here PLUS interactive hand gestures or physical actions they can do right now.',
    'Difficulty target: ' + lvDesc,
    'STRICT PEDAGOGICAL RULES:',
    '1. AVOID overly elementary baby nouns ("a pen", "a book", "a cup", "a phone"). Teach richer, authentic vocabulary (collocations, textures, parts like "printed barcode / nutrition label / zippered pouch / insulated tumbler / corrugated cardboard") AND mix in at least 2 hands-on actions/gestures ("coil up", "crumple", "fold diagonally", "fan out pages", "cross your fingers", "pinch", "balance upside down")!',
    '2. NEVER mention room location or direction (do NOT say "on your desk" or "on the left").',
    '3. Order the 5 missions from easier to harder, and do NOT put "..." pauses in promptEn.',
    '4. Return ONLY JSON: {"quests":[{"word":"rich English collocation or action verb phrase","phonetic":"/IPA/","promptEn":"Crisp natural spoken mission (<13 words, no ...)","slowEn":"Same natural sentence without ...","zh":"地道中文释义或动作说明(<=12字)","chunks":["chunk1","chunk2"],"criteria":"Clear visual acceptance rule for single photo","xp":30}]}'
  ].join('\n');

  const content = [{ type: 'text', text }];
  for (let i = 0; i < validUrls.length; i += 1) {
    content.push({ type: 'image_url', image_url: { url: validUrls[i] } });
  }
  return [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content }
  ];
}

export function parseRoomScanQuests(raw, difficulty = 1) {
  if (isNoImageReply(raw)) return [];
  const jsonText = stripJsonFences(raw);
  try {
    const parsed = JSON.parse(jsonText);
    const list = Array.isArray(parsed && parsed.quests) ? parsed.quests : [];
    const out = [];
    for (let i = 0; i < list.length && out.length < 5; i += 1) {
      const q = list[i];
      if (!q || typeof q.promptEn !== 'string' || !q.promptEn.trim()) continue;
      const word = typeof q.word === 'string' && q.word.trim() ? q.word.trim() : q.promptEn.trim();
      const chunks = Array.isArray(q.chunks)
        ? q.chunks.filter((c) => typeof c === 'string' && c.trim()).map((c) => c.trim())
        : [word];
      out.push({
        id: 'room-q-' + (i + 1) + '-' + Date.now(),
        scene: 'room',
        level: Math.min(3, difficulty + (i >= 3 ? 1 : 0)),
        fromRoomScan: true,
        word,
        phonetic: typeof q.phonetic === 'string' ? q.phonetic.trim() : '',
        promptEn: q.promptEn.trim(),
        slowEn: typeof q.slowEn === 'string' && q.slowEn.trim() ? q.slowEn.trim() : q.promptEn.trim(),
        zh: typeof q.zh === 'string' && q.zh.trim() ? q.zh.trim() : word,
        chunks: chunks.length > 0 ? chunks : [word],
        criteria:
          typeof q.criteria === 'string' && q.criteria.trim()
            ? q.criteria.trim()
            : 'The photo clearly shows the user holding or presenting ' + word + '.',
        xp: Number.isFinite(q.xp) ? Math.max(20, Math.min(45, Math.round(q.xp))) : 25
      });
    }
    return out;
  } catch (ignored) {
    return [];
  }
}

export function buildHelpChatMessages(quest, userQuestion = '', remainingAfter = 2, difficulty = 1) {
  const asked = typeof userQuestion === 'string' && userQuestion.trim()
    ? userQuestion.trim()
    : '我没太听懂这道题，能给我一点词汇提示吗？';
  const text = [
    'Current English Quest: "' + (quest ? quest.promptEn : '') + '"',
    'Target keywords: ' + JSON.stringify((quest && quest.chunks) || []),
    'Chinese meaning (for your reference): ' + ((quest && quest.zh) || ''),
    'Difficulty level: Lv.' + difficulty,
    'Learner asked: "' + asked + '"',
    'Remaining help tokens after this turn: ' + remainingAfter + '/3.',
    'COACHING RULES:',
    '- Reply like a cute, witty Duolingo mascot buddy ("芽芽") chatting directly with the learner.',
    '- Explain the key English word/clue or answer their question clearly without giving ANY room location or direction spoilers (never say left/right/desk/table).',
    '- If Lv.3 and they asked for a gentle hint, explain the English words with a fun clue before giving full translation; if they directly asked what a word means, tell them warmly!',
    '- Keep replyZh <= 44 Chinese characters, natural for TTS speech.',
    'Return ONLY JSON: {"replyZh":"温暖有趣的中文解答或提示","focusWord":"key English word to highlight"}'
  ].join('\n');

  return [
    {
      role: 'system',
      content: 'You are Nanie (芽芽), GrabLingo\'s cute AR mascot coach. Return ONLY valid JSON without markdown fences.'
    },
    { role: 'user', content: text }
  ];
}

export function parseHelpChatReply(raw, quest) {
  const fallbackWord = (quest && quest.chunks && quest.chunks[0]) || (quest && quest.word) || '';
  const fallbackZh = quest && quest.zh
    ? '关键词是 "' + fallbackWord + '"，想想和「' + quest.zh.slice(0, 4) + '」有关的东西！'
    : '抓核心词 "' + fallbackWord + '"，拿任何符合它的实物都可以哦！';
  const jsonText = stripJsonFences(raw);
  try {
    const parsed = JSON.parse(jsonText);
    const replyZh = typeof parsed.replyZh === 'string' && parsed.replyZh.trim()
      ? parsed.replyZh.trim()
      : fallbackZh;
    const focusWord = typeof parsed.focusWord === 'string' && parsed.focusWord.trim()
      ? parsed.focusWord.trim()
      : fallbackWord;
    return { replyZh, focusWord };
  } catch (ignored) {
    if (typeof raw === 'string' && raw.trim() && !isNoImageReply(raw) && raw.trim().length <= 60) {
      return { replyZh: raw.trim(), focusWord: fallbackWord };
    }
    return { replyZh: fallbackZh, focusWord: fallbackWord };
  }
}

export function buildSinglePhotoMessages(quest, imageDataUrl) {
  const chunksText = JSON.stringify(quest.chunks || []);
  const text = [
    'Task: "' + quest.promptEn + '"',
    'Visual acceptance rule: ' + quest.criteria,
    'Target English chunks to evaluate individually: ' + chunksText,
    'Check the photo from the wearer perspective:',
    '1. If a hand/finger blocks the item or the shot is way too blurry to judge, set verdict="occluded".',
    '2. If ALL target chunks match (any matching item brought by the user counts, even from outside the room!), set verdict="pass".',
    '3. If PART of the target matches (e.g., it IS a cup/mug, but plastic instead of ceramic; or right shape, wrong color), set verdict="partial" and mark each chunk true/false in "chunks".',
    '4. Otherwise set verdict="miss".',
    'Return ONLY JSON: {"verdict":"pass|partial|miss|occluded","detectedObject":"short English noun phrase","chunks":[{"word":"chunk","ok":true}],"feedbackZh":"简短中文反馈","retryWord":"most important missed English word or empty string"}'
  ].join('\n');

  return [
    { role: 'system', content: SYSTEM_PROMPT },
    {
      role: 'user',
      content: [
        { type: 'text', text },
        { type: 'image_url', image_url: { url: imageDataUrl } }
      ]
    }
  ];
}

export function buildBeforeAfterMessages(quest, beforeDataUrl, afterDataUrl) {
  const chunksText = JSON.stringify(quest.chunks || []);
  const text = [
    'Action / Spatial Task: "' + quest.promptEn + '"',
    'Acceptance rule: ' + quest.criteria,
    'Target chunks: ' + chunksText,
    'Photo 1 is BEFORE the user acted. Photo 2 is AFTER the user acted (wearer perspective left/right).',
    'If a hand covers the target or viewpoint shifted wildly so comparison fails, return verdict="occluded".',
    'If the item matches but position/action is wrong (or vice versa), return verdict="partial" with per-chunk booleans.',
    'Return ONLY JSON: {"verdict":"pass|partial|miss|occluded","detectedObject":"short English summary","chunks":[{"word":"chunk","ok":true}],"feedbackZh":"简短中文反馈","retryWord":"missed English chunk or empty"}'
  ].join('\n');

  return [
    { role: 'system', content: SYSTEM_PROMPT },
    {
      role: 'user',
      content: [
        { type: 'text', text },
        { type: 'image_url', image_url: { url: beforeDataUrl } },
        { type: 'image_url', image_url: { url: afterDataUrl } }
      ]
    }
  ];
}

export function buildScanMessages(imageDataUrl) {
  const text = [
    'The user pointed their glasses at an everyday item to add it to their personal English "My World" deck.',
    'Identify the single clearest central object in the photo.',
    'Return ONLY JSON: {"word":"natural English noun or phrase (1-3 words)","phonetic":"IPA like /mʌɡ/","zh":"地道中文释义(2-6字)","example":"Short spoken sentence using the word (<10 words)","feedbackZh":"一句话夸奖或记忆小贴士"}'
  ].join('\n');

  return [
    { role: 'system', content: SYSTEM_PROMPT },
    {
      role: 'user',
      content: [
        { type: 'text', text },
        { type: 'image_url', image_url: { url: imageDataUrl } }
      ]
    }
  ];
}

function stripJsonFences(raw) {
  if (typeof raw !== 'string') return '';
  let text = raw.trim();
  const fenced = text.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fenced && fenced[1]) text = fenced[1].trim();
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start >= 0 && end > start) return text.slice(start, end + 1);
  return text;
}

export function isNoImageReply(raw) {
  if (typeof raw !== 'string') return false;
  const cleaned = raw.trim().replace(/[。.！!\s]+$/, '');
  return cleaned === NO_IMAGE_TOKEN || cleaned.indexOf(NO_IMAGE_TOKEN) === 0;
}

export function parseQuestEvaluation(raw, questChunks = []) {
  if (isNoImageReply(raw)) {
    return {
      verdict: 'no_image',
      detectedObject: '',
      chunks: questChunks.map((w) => ({ word: w, ok: false })),
      feedbackZh: '芽芽没看清画面，把宝贝拿稳一点再试一次吧！',
      retryWord: ''
    };
  }
  const jsonText = stripJsonFences(raw);
  let parsed = null;
  try {
    parsed = JSON.parse(jsonText);
  } catch (ignored) {
    return {
      verdict: 'miss',
      detectedObject: '',
      chunks: questChunks.map((w) => ({ word: w, ok: false })),
      feedbackZh: '没完全对上题干，再听一遍试试看！',
      retryWord: questChunks[0] || ''
    };
  }

  const allowed = ['pass', 'partial', 'miss', 'occluded'];
  let verdict = typeof parsed.verdict === 'string' ? parsed.verdict.toLowerCase().trim() : 'miss';
  if (allowed.indexOf(verdict) < 0) verdict = 'miss';

  let chunks = Array.isArray(parsed.chunks)
    ? parsed.chunks
        .filter((c) => c && typeof c.word === 'string' && c.word.trim())
        .map((c) => ({ word: c.word.trim(), ok: Boolean(c.ok) }))
    : [];

  if (chunks.length === 0 && questChunks.length > 0) {
    chunks = questChunks.map((w) => ({ word: w, ok: verdict === 'pass' }));
  }

  if (verdict === 'miss' && chunks.some((c) => c.ok) && chunks.some((c) => !c.ok)) {
    verdict = 'partial';
  }

  const firstMissed = chunks.find((c) => !c.ok);
  const retryWord = typeof parsed.retryWord === 'string' && parsed.retryWord.trim()
    ? parsed.retryWord.trim()
    : (firstMissed ? firstMissed.word : '');

  return {
    verdict,
    detectedObject: typeof parsed.detectedObject === 'string' ? parsed.detectedObject.trim() : '',
    chunks,
    feedbackZh: typeof parsed.feedbackZh === 'string' && parsed.feedbackZh.trim()
      ? parsed.feedbackZh.trim()
      : (verdict === 'pass' ? '完美！听懂也拿对啦！' : '差一点点，再试一次！'),
    retryWord
  };
}

export function parseScanResult(raw) {
  if (isNoImageReply(raw)) return { ok: false, reason: 'no_image' };
  const jsonText = stripJsonFences(raw);
  try {
    const parsed = JSON.parse(jsonText);
    const word = typeof parsed.word === 'string' ? parsed.word.trim() : '';
    if (!word) return { ok: false, reason: 'empty' };
    return {
      ok: true,
      word,
      phonetic: typeof parsed.phonetic === 'string' ? parsed.phonetic.trim() : '',
      zh: typeof parsed.zh === 'string' ? parsed.zh.trim() : '',
      example: typeof parsed.example === 'string' ? parsed.example.trim() : '',
      feedbackZh: typeof parsed.feedbackZh === 'string' ? parsed.feedbackZh.trim() : '已收录到我的世界词典！'
    };
  } catch (ignored) {
    return { ok: false, reason: 'parse' };
  }
}

export function scoreSpokenReply(transcript, step) {
  const clean = typeof transcript === 'string'
    ? transcript.toLowerCase().replace(/[^a-z0-9'\s]/g, ' ').replace(/\s+/g, ' ').trim()
    : '';
  if (!clean) {
    return {
      verdict: 'miss',
      chunks: (step.chunks || []).map((w) => ({ word: w, ok: false })),
      feedbackZh: '没听到英文回答，轻点镜腿说一句 "Here you go!"',
      retryWord: (step.chunks && step.chunks[0]) || 'Here you go'
    };
  }
  const phrases = step.expectedPhrases || ['here you go', 'no problem', 'you are welcome'];
  const matched = phrases.some((p) => clean.indexOf(p) >= 0);
  if (matched) {
    return {
      verdict: 'pass',
      chunks: [{ word: clean, ok: true }],
      feedbackZh: '太地道了！整段小剧场通关！',
      retryWord: ''
    };
  }
  const anyWord = clean.split(' ').length >= 2;
  return {
    verdict: anyWord ? 'partial' : 'miss',
    chunks: [{ word: clean, ok: anyWord }, { word: phrases[0], ok: false }],
    feedbackZh: anyWord ? '听懂意思了，试试用更自然的 "Here you go!"' : '再大声试一次 "Here you go"',
    retryWord: phrases[0]
  };
}

export function simulateDemoOutcome(mode, stepIndex, quest) {
  if (mode === 'scan') {
    return {
      ok: true,
      word: 'power strip',
      phonetic: '/ˈpaʊər strɪp/',
      zh: '插线板',
      example: 'Plug the charger into the power strip.',
      feedbackZh: '【演示收录】已加入个人词典，下次寻宝会考你！'
    };
  }
  const chunks = (quest && quest.chunks) ? quest.chunks : ['item'];
  if (mode === 'bench' && stepIndex === 1) {
    return {
      verdict: 'occluded',
      detectedObject: 'hand covering notebook',
      chunks: chunks.map((w) => ({ word: w, ok: false })),
      feedbackZh: '手还遮在物品上，请移开手不计错题！',
      retryWord: ''
    };
  }
  if (stepIndex === 0 && chunks.length >= 2) {
    return {
      verdict: 'partial',
      detectedObject: 'plastic ' + chunks[chunks.length - 1],
      chunks: chunks.map((w, idx) => ({ word: w, ok: idx === chunks.length - 1 })),
      feedbackZh: '抓到「' + chunks[chunks.length - 1] + '」了！但特征「' + chunks[0] + '」再听一遍',
      retryWord: chunks[0]
    };
  }
  return {
    verdict: 'pass',
    detectedObject: chunks.join(' '),
    chunks: chunks.map((w) => ({ word: w, ok: true })),
    feedbackZh: '【演示通关】精准拿捏！+' + ((quest && quest.xp) || 25) + ' XP',
    retryWord: ''
  };
}
