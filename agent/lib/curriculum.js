// Curriculum, progressive 3-tier difficulty system, 4-photo room scan angles,
// and rich real-world vocabulary + hands-on action/gesture missions for Chinese learners.

export const MODES = [
  { id: 'fetch', label: '实景闯关', short: '闯关', badge: 'GO' },
  { id: 'hunter', label: '街头BINGO', short: '街头', badge: '3x3' },
  { id: 'roleplay', label: '生活剧场', short: '剧场', badge: 'ACT' },
  { id: 'action', label: '动作挑战', short: '动作', badge: 'DO' },
  { id: 'scan', label: '万物收录', short: '收录', badge: 'NEW' },
  { id: 'bench', label: '桌面验收', short: '验收', badge: 'LAB' }
];

export const MODE_IDS = MODES.map((m) => m.id);

export const DIFFICULTY_TIERS = [
  {
    level: 1,
    tag: 'Lv.1',
    name: '地道日常',
    desc: '地道高频搭配 · 随手微动作',
    xpRate: '1.0x',
    blindListen: false,
    speechRate: 1.32
  },
  {
    level: 2,
    tag: 'Lv.2',
    name: '进阶动手',
    desc: '材质纹理细节 · 动手改变状态',
    xpRate: '1.25x',
    blindListen: false,
    speechRate: 1.38
  },
  {
    level: 3,
    tag: 'Lv.3',
    name: '大师盲听',
    desc: '纯盲听无字幕 · 复合动作与习语',
    xpRate: '1.5x',
    blindListen: true,
    speechRate: 1.44
  }
];

export const ROOM_SCAN_ANGLES = [
  { step: 1, label: '正前方', tip: '看向面前的桌面或房间中央，单击拍第 1 张' },
  { step: 2, label: '左侧视角', tip: '自然向左转头，把左边的物件拍进来' },
  { step: 3, label: '右侧视角', tip: '自然向右转头，把右边的角落拍进来' },
  { step: 4, label: '手边区域', tip: '看一眼手边常放东西的位置，拍最后 1 张' }
];

export const FETCH_QUESTS = [
  // ---- Level 1: Authentic Idiomatic Everyday Collocations & Quick Hand Gestures ----
  {
    id: 'fetch-cross-fingers',
    scene: 'living',
    level: 1,
    word: 'cross your fingers',
    phonetic: '/krɒs jɔːr ˈfɪŋɡərz/',
    promptEn: 'Cross your index and middle fingers\nfor good luck!',
    slowEn: 'Cross your index and middle fingers for good luck!',
    zh: '食指与中指交叉（祈求好运手势）',
    chunks: ['cross', 'fingers'],
    criteria: 'The photo clearly shows the user\'s hand with index and middle fingers crossed over each other.',
    xp: 25
  },
  {
    id: 'fetch-power-adapter',
    scene: 'desk',
    level: 1,
    word: 'power adapter',
    phonetic: '/ˈpaʊər əˈdæptər/',
    promptEn: 'Show me a power adapter\nor fast-charging brick.',
    slowEn: 'Show me a power adapter or fast-charging brick.',
    zh: '电源适配器 / 充电头',
    chunks: ['power adapter'],
    criteria: 'The photo shows a wall charger plug, power brick, or AC/USB power adapter (not just a bare wire).',
    xp: 25
  },
  {
    id: 'fetch-insulated-tumbler',
    scene: 'kitchen',
    level: 1,
    word: 'insulated tumbler',
    phonetic: '/ˈɪnsəleɪtɪd ˈtʌmblər/',
    promptEn: 'Grab an insulated tumbler\nor stainless thermos.',
    slowEn: 'Grab an insulated tumbler or stainless thermos.',
    zh: '保温杯 / 随行隔热杯',
    chunks: ['insulated', 'tumbler'],
    criteria: 'The photo shows a thermal flask, insulated tumbler, travel thermos, or metal insulated water bottle.',
    xp: 25
  },
  {
    id: 'fetch-barcode-label',
    scene: 'living',
    level: 1,
    word: 'printed barcode',
    phonetic: '/ˈprɪntɪd ˈbɑːrkoʊd/',
    promptEn: 'Flip any item around and show\nits printed barcode.',
    slowEn: 'Flip any item around and show its printed barcode.',
    zh: '翻出商品背面的条形码',
    chunks: ['printed', 'barcode'],
    criteria: 'The photo clearly shows a black-and-white striped barcode or QR/product code printed on a box, bottle, book, or wrapper.',
    xp: 25
  },
  {
    id: 'fetch-pinch-tiny',
    scene: 'desk',
    level: 1,
    word: 'pinch something tiny',
    phonetic: '/pɪntʃ ˈsʌmθɪŋ ˈtaɪni/',
    promptEn: 'Pinch a tiny object between\nyour thumb and forefinger.',
    slowEn: 'Pinch a tiny object between your thumb and forefinger.',
    zh: '用拇指和食指捏住一件小物件',
    chunks: ['pinch', 'tiny object'],
    criteria: 'The photo shows the user\'s thumb and index finger pinching a small item (coin, cap, clip, key, earbud, candy, etc.).',
    xp: 25
  },
  {
    id: 'fetch-zippered-pouch',
    scene: 'living',
    level: 1,
    word: 'zippered pouch',
    phonetic: '/ˈzɪpərd paʊtʃ/',
    promptEn: 'Show me a zippered pouch\nor a metal zipper pull-tab.',
    slowEn: 'Show me a zippered pouch or a metal zipper pull-tab.',
    zh: '拉链收纳袋或衣物包袋上的拉链头',
    chunks: ['zippered', 'zipper'],
    criteria: 'The photo clearly shows a zipper track or zipper pull-tab on a pouch, bag, case, or garment.',
    xp: 25
  },

  // ---- Level 2: Hands-On Object Manipulation, Textures & Mechanisms ----
  {
    id: 'fetch-crumple-paper',
    scene: 'desk',
    level: 2,
    word: 'crumple into a ball',
    phonetic: '/ˈkrʌmpl ˈɪntuː ə bɔːl/',
    promptEn: 'Crumple a scrap of paper\ninto a tight ball!',
    slowEn: 'Crumple a scrap of paper into a tight ball!',
    zh: '动手把一张废纸或纸巾揉成紧实的球',
    chunks: ['crumple', 'tight ball'],
    criteria: 'The photo clearly shows a piece of paper, receipt, or tissue crumpled/wadded up into a ball shape.',
    xp: 30
  },
  {
    id: 'fetch-coil-cable',
    scene: 'desk',
    level: 2,
    word: 'coil up a cord',
    phonetic: '/kɔɪl ʌp ə kɔːrd/',
    promptEn: 'Coil up a charging cord\ninto neat loops in your palm.',
    slowEn: 'Coil up a charging cord into neat loops in your palm.',
    zh: '把线材绕成整齐的线圈托在掌心',
    chunks: ['coil up', 'neat loops'],
    criteria: 'The photo shows a cable, wire, or cord wound/coiled into circular loops held in the hand or on a desk.',
    xp: 30
  },
  {
    id: 'fetch-fold-diagonally',
    scene: 'living',
    level: 2,
    word: 'fold diagonally',
    phonetic: '/foʊld daɪˈæɡənəli/',
    promptEn: 'Fold a napkin or sheet diagonally\ninto a triangle.',
    slowEn: 'Fold a napkin or sheet diagonally into a triangle.',
    zh: '把纸巾或便签沿对角线折成三角形',
    chunks: ['fold diagonally', 'triangle'],
    criteria: 'The photo clearly shows a square/rectangular paper, napkin, or cloth folded diagonally so it forms a triangle.',
    xp: 30
  },
  {
    id: 'fetch-steel-spoon',
    scene: 'kitchen',
    level: 2,
    word: 'stainless steel utensil',
    phonetic: '/ˈsteɪnləs stiːl juːˈtensl/',
    promptEn: 'Hold up a reflective\nstainless steel utensil.',
    slowEn: 'Hold up a reflective stainless steel utensil.',
    zh: '反光的不锈钢勺或金属餐具/工具',
    chunks: ['stainless steel', 'reflective'],
    criteria: 'The photo clearly shows a shiny metallic/stainless-steel spoon, fork, scissors, or metal tool.',
    xp: 30
  },
  {
    id: 'fetch-corrugated-box',
    scene: 'living',
    level: 2,
    word: 'corrugated cardboard',
    phonetic: '/ˈkɒrəɡeɪtɪd ˈkɑːrdbɔːrd/',
    promptEn: 'Show me a corrugated cardboard\nparcel or carton.',
    slowEn: 'Show me a corrugated cardboard parcel or carton.',
    zh: '瓦楞纸快递箱或硬纸包装盒',
    chunks: ['corrugated', 'cardboard'],
    criteria: 'The photo shows a brown corrugated shipping parcel, delivery carton, or stiff cardboard packaging box.',
    xp: 30
  },
  {
    id: 'fetch-ceramic-mug',
    scene: 'kitchen',
    level: 2,
    word: 'glazed ceramic',
    phonetic: '/ɡleɪzd səˈræmɪk/',
    promptEn: 'Tilt a glazed ceramic mug\nto show inside the rim.',
    slowEn: 'Tilt a glazed ceramic mug to show inside the rim.',
    zh: '倾斜一个亮面陶瓷杯，露出杯口内壁',
    chunks: ['ceramic', 'tilt rim'],
    criteria: 'The photo shows a ceramic mug or bowl tilted at an angle so its opening/rim and interior are visible.',
    xp: 30
  },

  // ---- Level 3: Master Blind-Listening — Multi-Step Actions, Physics & Nuanced Details ----
  {
    id: 'fetch-balance-upside-down',
    scene: 'desk',
    level: 3,
    word: 'inverted & balanced',
    phonetic: '/ɪnˈvɜːrtɪd ænd ˈbælənst/',
    promptEn: 'Flip a cup or box upside down and balance a small item on top!',
    slowEn: 'Flip a cup or box upside down and balance a small item on top!',
    zh: '把杯子或盒子倒扣，并在顶上稳稳放个小物件',
    chunks: ['upside down', 'balance on top'],
    criteria: 'The photo shows an inverted cup/mug/box with another smaller object resting balanced on its flat bottom.',
    xp: 40
  },
  {
    id: 'fetch-slanted-waterline',
    scene: 'living',
    level: 3,
    word: 'translucent slanted liquid',
    phonetic: '/trænzˈluːsnt ˈslɑːntɪd/',
    promptEn: 'Tilt a translucent bottle so the liquid surface forms a diagonal line.',
    slowEn: 'Tilt a translucent bottle so the liquid surface forms a diagonal line.',
    zh: '倾斜透明或半透明瓶子，让里面的液面呈斜线',
    chunks: ['translucent bottle', 'tilted liquid'],
    criteria: 'The photo shows a clear or translucent bottle/cup held at a tilt with liquid visibly inside.',
    xp: 40
  },
  {
    id: 'fetch-contrasting-textures',
    scene: 'living',
    level: 3,
    word: 'contrasting textures',
    phonetic: '/kənˈtræstɪŋ ˈtekstʃərz/',
    promptEn: 'Hold two items with contrasting textures together: one plush or soft, one rigid!',
    slowEn: 'Hold two items with contrasting textures together: one plush or soft, one rigid!',
    zh: '同时拿起一软一硬两种截然不同材质的东西',
    chunks: ['soft texture', 'rigid item'],
    criteria: 'The photo shows two distinct objects together: one visibly soft/fabric/tissue/plush and one hard/rigid (metal, plastic, ceramic, wood).',
    xp: 40
  },
  {
    id: 'fetch-nutrition-facts',
    scene: 'kitchen',
    level: 3,
    word: 'ingredient or spec label',
    phonetic: '/ɪnˈɡriːdiənt ˈleɪbl/',
    promptEn: 'Zoom in on fine-print ingredients, nutrition facts, or technical specs.',
    slowEn: 'Zoom in on fine-print ingredients, nutrition facts, or technical specs.',
    zh: '凑近拍食品配料营养表，或电子产品底部的参数铭牌',
    chunks: ['fine-print', 'specs or ingredients'],
    criteria: 'The photo shows a dense printed nutrition table, ingredient list, or fine-print technical specification label on an object.',
    xp: 40
  },
  {
    id: 'fetch-book-spine',
    scene: 'desk',
    level: 3,
    word: 'splay pages / spine',
    phonetic: '/spleɪ ˈpeɪdʒɪz/',
    promptEn: 'Fan out the pages of a book or notebook with your thumb!',
    slowEn: 'Fan out the pages of a book or notebook with your thumb!',
    zh: '用手指把书页或本子扇形拨开展示侧面页边',
    chunks: ['fan out', 'pages'],
    criteria: 'The photo shows a book, magazine, or notebook held open or with its paper pages fanned/splayed out.',
    xp: 40
  }
];

export const HUNTER_BOARDS = {
  convenience: {
    id: 'convenience',
    title: '便利店/超市局',
    cells: [
      { id: 'h-iced-coffee', word: 'iced coffee', phonetic: '/aɪst ˈkɒfi/', zh: '冰咖啡', promptEn: 'Spot some iced coffee or cold brew.' },
      { id: 'h-paper-bag', word: 'paper bag', phonetic: '/ˈpeɪpər bæɡ/', zh: '纸袋', promptEn: 'Aim at a paper bag.' },
      { id: 'h-price-tag', word: 'price tag', phonetic: '/praɪs tæɡ/', zh: '价格标签', promptEn: 'Capture a shelf price tag.' },
      { id: 'h-checkout', word: 'checkout counter', phonetic: '/ˈtʃekaʊt/', zh: '收银台', promptEn: 'Find the checkout counter.' },
      { id: 'h-milk-carton', word: 'milk carton', phonetic: '/mɪlk ˈkɑːrtn/', zh: '盒装牛奶', promptEn: 'Spot a milk carton.' },
      { id: 'h-umbrella', word: 'umbrella', phonetic: '/ʌmˈbrelə/', zh: '雨伞', promptEn: 'Find an umbrella.' },
      { id: 'h-receipt', word: 'receipt', phonetic: '/rɪˈsiːt/', zh: '购物小票', promptEn: 'Show a printed receipt.' },
      { id: 'h-bread', word: 'fresh bread', phonetic: '/freʃ bred/', zh: '面包', promptEn: 'Capture fresh bread or pastry.' },
      { id: 'h-exit-sign', word: 'exit sign', phonetic: '/ˈeksɪt saɪn/', zh: '安全出口牌', promptEn: 'Spot an exit sign.' }
    ]
  },
  street: {
    id: 'street',
    title: '街头通勤局',
    cells: [
      { id: 's-crosswalk', word: 'crosswalk', phonetic: '/ˈkrɒswɔːk/', zh: '斑马线', promptEn: 'Pause safely and capture a crosswalk.' },
      { id: 's-traffic-light', word: 'traffic light', phonetic: '/ˈtræfɪk laɪt/', zh: '红绿灯', promptEn: 'Spot a traffic light.' },
      { id: 's-yellow-sign', word: 'yellow signboard', phonetic: '/ˈjeloʊ ˈsaɪnbɔːrd/', zh: '黄色招牌', promptEn: 'Find a yellow signboard.' },
      { id: 's-scooter', word: 'delivery scooter', phonetic: '/dɪˈlɪvəri ˈskuːtər/', zh: '电动车', promptEn: 'Spot a parked scooter or e-bike.' },
      { id: 's-bicycle', word: 'shared bicycle', phonetic: '/ʃerd ˈbaɪsɪkl/', zh: '共享单车', promptEn: 'Capture a bicycle.' },
      { id: 's-tree', word: 'green tree', phonetic: '/ɡriːn triː/', zh: '行道树', promptEn: 'Aim at a green tree.' },
      { id: 's-trash-bin', word: 'trash bin', phonetic: '/træʃ bɪn/', zh: '垃圾桶', promptEn: 'Spot a recycling or trash bin.' },
      { id: 's-bus-stop', word: 'bus stop', phonetic: '/bʌs stɒp/', zh: '公交站牌', promptEn: 'Capture a bus stop sign.' },
      { id: 's-staircase', word: 'staircase', phonetic: '/ˈsterkeɪs/', zh: '楼梯/台阶', promptEn: 'Spot a staircase or steps.' }
    ]
  }
};

export const ACTION_QUESTS = [
  {
    id: 'act-upside-down',
    promptEn: 'Turn the cup or bottle upside down!',
    slowEn: 'Turn the cup or bottle upside down!',
    zh: '把桌上的杯子或瓶子倒扣过来！',
    chunks: ['turn', 'upside down'],
    criteria: 'Compare Photo 1 (before) and Photo 2 (after). The cup or bottle on the table was upright or normal in Photo 1 and is clearly turned upside down in Photo 2.',
    xp: 35
  },
  {
    id: 'act-fold-half',
    promptEn: 'Fold a piece of paper or tissue diagonally!',
    slowEn: 'Fold a piece of paper or tissue diagonally!',
    zh: '把一张纸或纸巾对角折起来！',
    chunks: ['fold', 'diagonally'],
    criteria: 'Compare Photo 1 and Photo 2. A flat sheet of paper, sticky note, or tissue in Photo 1 is folded in Photo 2.',
    xp: 35
  },
  {
    id: 'act-stack-two',
    promptEn: 'Stack one object on top of another!',
    slowEn: 'Stack one object on top of another!',
    zh: '把两个桌面物件上下叠放在一起！',
    chunks: ['stack', 'on top of'],
    criteria: 'Compare Photo 1 and Photo 2. Two items that were separate on the surface in Photo 1 are now stacked one on top of the other in Photo 2.',
    xp: 35
  },
  {
    id: 'act-left-of',
    promptEn: 'Put the pen to the left of your notebook or phone!',
    slowEn: 'Put the pen to the left of your notebook or phone!',
    zh: '把笔放到笔记本或手机的左边！',
    chunks: ['pen', 'to the left of', 'notebook'],
    criteria: 'Compare Photo 1 and Photo 2 from wearer perspective. In Photo 2, a pen/pencil is clearly positioned to the LEFT side of the notebook/book/phone.',
    xp: 30
  }
];

export const BENCH_QUESTS = [
  {
    id: 'bench-eraser-right',
    promptEn: 'Put the eraser to the right of the notebook.',
    slowEn: 'Put the eraser to the right of the notebook.',
    zh: '把橡皮放到笔记本右边。（经典三文具验收）',
    chunks: ['eraser', 'to the right of', 'notebook'],
    criteria: 'Wearer perspective comparison between Photo 1 and Photo 2: the eraser (rubber) is placed clearly on the RIGHT side of the notebook.',
    xp: 30
  },
  {
    id: 'bench-pen-left',
    promptEn: 'Put the pencil to the left of the notebook.',
    slowEn: 'Put the pencil to the left of the notebook.',
    zh: '把铅笔放到笔记本左边。（经典迁移防蒙题）',
    chunks: ['pencil', 'to the left of', 'notebook'],
    criteria: 'Wearer perspective comparison between Photo 1 and Photo 2: the pen or pencil is placed clearly on the LEFT side of the notebook.',
    xp: 30
  }
];

export const ROLEPLAY_SCENARIOS = [
  {
    id: 'rp-guest',
    title: '招待外国朋友来家里坐',
    steps: [
      {
        kind: 'photo',
        promptEn: 'Hey! Do you have some tissues or a coaster for my hot drink?',
        slowEn: 'Do you have tissues or a coaster for my hot drink?',
        zh: '外国朋友刚坐下：问你有没有纸巾或杯垫，拿过来放桌上！',
        chunks: ['tissues', 'coaster'],
        criteria: 'The photo shows tissues/napkins or a coaster/mat on the table or in hand.'
      },
      {
        kind: 'photo_after',
        promptEn: 'Awesome! Could you move it right next to the cup or phone?',
        slowEn: 'Could you move it right next to the cup or phone?',
        zh: '请把它移到杯子或手机紧挨着的旁边。',
        chunks: ['next to'],
        criteria: 'Compare Photo 1 and Photo 2: the tissues or coaster is now positioned close beside the cup, bottle, or phone.'
      },
      {
        kind: 'speech',
        promptEn: 'Great! Now answer me out loud: say "Here you go" or "No problem!"',
        slowEn: 'Say Here you go or No problem!',
        zh: '开口接招：轻点镜腿用英文说一句 "Here you go" 或 "You are welcome"！',
        chunks: ['Here you go', 'No problem'],
        expectedPhrases: ['here you go', 'here you are', 'no problem', 'you are welcome', "you're welcome", 'sure', 'of course'],
        xp: 40
      }
    ]
  }
];

export function getDifficultyMeta(level) {
  const num = Number(level);
  const found = DIFFICULTY_TIERS.find((t) => t.level === num);
  return found || DIFFICULTY_TIERS[0];
}

export function normalizeMode(raw) {
  const value = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
  if (MODE_IDS.indexOf(value) >= 0) return value;
  if (/街头|出门|便利店|街|bing|street|outside/.test(value)) return 'hunter';
  if (/剧场|对话|角色|role/.test(value)) return 'roleplay';
  if (/动作|动词|方位|摆|左右|action|verb/.test(value)) return 'action';
  if (/收录|这是什么|扫描|词典|scan|deck/.test(value)) return 'scan';
  if (/验收|文具|bench|demo/.test(value)) return 'bench';
  return 'fetch';
}

export function normalizeQuery(query) {
  const input = query && typeof query === 'object' && !Array.isArray(query) ? query : {};
  const mode = normalizeMode(input.mode);
  const scene = typeof input.scene === 'string' && input.scene.trim() ? input.scene.trim() : '';
  const demo = input.demo === true || input.demo === 'true';
  const screen = typeof input.screen === 'string' && input.screen.trim() ? input.screen.trim() : '';
  const level = input.level ? Math.max(1, Math.min(3, Number(input.level) || 1)) : 0;
  return { mode, scene, demo, screen, level };
}

export function buildMyWorldFetchQuests(myWorldDeck = []) {
  const quests = [];
  for (let i = 0; i < myWorldDeck.length; i += 1) {
    const item = myWorldDeck[i];
    if (!item || !item.word) continue;
    const word = String(item.word).trim();
    quests.push({
      id: 'world-' + (item.key || word.toLowerCase()),
      scene: 'my-world',
      level: 2,
      fromMyWorld: true,
      word,
      phonetic: item.phonetic || '',
      promptEn: 'Find your "' + word + '" and tilt or hold it up for me!',
      slowEn: 'Find your ' + word + ' and hold it up for me!',
      zh: item.zh || word,
      chunks: [word],
      criteria: 'The photo clearly shows the user holding or framing a ' + word + ' (' + (item.zh || word) + ').',
      xp: 35
    });
  }
  return quests;
}

export function pickNextQuest(mode, state, excludeIds = [], scene = '') {
  const missing = new Set(state.missingQuestIds || []);
  const skip = new Set(excludeIds || []);
  let pool = [];

  if (mode === 'fetch') {
    const worldPool = buildMyWorldFetchQuests(state.myWorldDeck || []);
    pool = worldPool.concat(FETCH_QUESTS);
    if (scene && scene !== 'all') {
      const filtered = pool.filter((q) => q.scene === scene || q.fromMyWorld);
      if (filtered.length > 0) pool = filtered;
    }
  } else if (mode === 'action') {
    pool = ACTION_QUESTS.slice();
  } else if (mode === 'bench') {
    pool = BENCH_QUESTS.slice();
  }

  if (pool.length === 0) return null;
  let candidates = pool.filter((q) => !missing.has(q.id) && !skip.has(q.id));
  if (candidates.length === 0) {
    candidates = pool.filter((q) => !missing.has(q.id));
  }
  if (candidates.length === 0) candidates = pool;

  const reviewSet = new Set((state.reviewWords || []).map((r) => r.word));
  const reviewMatch = candidates.find((q) =>
    (q.chunks || []).some((c) => reviewSet.has(String(c).toLowerCase()))
  );
  return reviewMatch || candidates[0];
}

export function buildProgressiveRound(difficulty = 1, state = {}, roomGeneratedQuests = [], roundSize = 5) {
  const lv = Math.max(1, Math.min(3, Number(difficulty) || 1));
  const missing = new Set((state && state.missingQuestIds) || []);
  const usedIds = new Set();
  const result = [];

  if (Array.isArray(roomGeneratedQuests)) {
    for (let i = 0; i < roomGeneratedQuests.length && result.length < roundSize; i += 1) {
      const rq = roomGeneratedQuests[i];
      if (rq && rq.promptEn && !usedIds.has(rq.id)) {
        usedIds.add(rq.id);
        result.push(rq);
      }
    }
  }

  if (result.length >= roundSize) {
    return result.slice(0, roundSize);
  }

  const worldQuests = buildMyWorldFetchQuests((state && state.myWorldDeck) || []);
  const allPool = worldQuests.concat(FETCH_QUESTS).filter((q) => !missing.has(q.id));
  const reviewSet = new Set(((state && state.reviewWords) || []).map((r) => r.word));

  while (result.length < roundSize) {
    const slotIdx = result.length;
    const targetLevel = slotIdx >= 3 ? Math.min(3, lv + 1) : lv;
    let tierPool = allPool.filter((q) => q.level === targetLevel && !usedIds.has(q.id));
    if (tierPool.length === 0) {
      tierPool = allPool.filter((q) => !usedIds.has(q.id));
    }
    if (tierPool.length === 0) break;

    const reviewHit = tierPool.find((q) =>
      (q.chunks || []).some((c) => reviewSet.has(String(c).toLowerCase()))
    );
    const chosen = reviewHit || tierPool[0];
    usedIds.add(chosen.id);
    result.push(chosen);
  }

  return result;
}

export function getHunterBoard(scene) {
  if (scene === 'street') return HUNTER_BOARDS.street;
  return HUNTER_BOARDS.convenience;
}
