window.SNUGPASTE_I18N = window.SNUGPASTE_I18N || {};
window.SNUGPASTE_I18N['zh-Hant'] = {
  htmlLang: 'zh-Hant',
  metaTitle: '貼貼 · SnugPaste — macOS 貼上堆疊效率剪貼簿',
  metaDesc: '貼貼（SnugPaste）是一款原生 macOS 貼上堆疊剪貼簿：依序貼完、智慧拆分、全格式快速查看、垃圾桶 ⌘Z 還原與 Rive 桌面小羊。',
  brandPrimary: '貼貼',
  brandSub: 'SnugPaste',
  nav: {
    stack: '貼上堆疊',
    split: '智慧拆分',
    quicklook: '快速查看',
    pet: '桌面小羊',
    features: '核心特色',
    download: '下載',
    themeLabel: '切換淺色或深色外觀',
    githubLabel: 'GitHub 儲存庫',
    langLabel: '選擇介面語言'
  },
  hero: {
    titlePrefix: '連續拷貝，',
    titleAccent: '依序貼完。',
    sub: '專為 macOS 打造的貼上堆疊剪貼簿。',
    ctaDownload: '下載 macOS 版',
    ctaTry: '線上體驗',
    ctaVideo: '觀看影片'
  },
  stack: {
    title: '連拷貝，連貼上，順序盡在掌控。',
    sourceTitle: '拷貝來源',
    sourcePill: '點選入堆疊',
    policyLabel: '重複策略',
    policyMerge: '累加 ×N',
    policySeparate: '獨立項目',
    policyDedupe: '忽略重複',
    customPlaceholder: '輸入內容入堆疊…',
    pushBtn: '加入',
    panelTitle: '貼上堆疊',
    orderLifo: '後進先出',
    orderFifo: '先進先出',
    targetTitle: '目標文件',
    resetBtn: '重置',
    pasteBtnLabel: '貼上下一項',
    emptyTarget: '點選上方 ⌘V，觀察依序貼出。',
    emptyStack: '堆疊已空 ✨ 點選左側或「重置」繼續。',
    countFmt: '{n} 項 · {uses} 次',
    nextTag: '下一則',
    pastedPopped: '已貼出',
    pastedRemaining: '剩 ×{n}',
    toastInit: '第 2 則預設 ×2，試試拖曳排序或按 ⌘V。',
    toastMerged: '連續重複已累加為 ×{n}。',
    toastDeduped: '連續重複已自動忽略。',
    toastPushed: '已加入「{text}」· {kind}',
    toastDec: '可貼次數調整為 ×{n}。',
    toastRemoved: '已從堆疊移除。',
    toastInc: '可連續貼上 ×{n} 次。',
    toastReordered: '「{text}」已移至第 {pos} 位。',
    toastPastedKeep: '已貼上「{text}」· 剩餘 ×{n}。',
    toastPastedPop: '已貼上「{text}」並推進下一則。',
    toastLifo: '已切換為後進先出（LIFO）。',
    toastFifo: '已切換為先進先出（FIFO）。',
    toastFromSplit: '已載入拆分後的 {n} 張卡片！',
    samples: [
      '林一 · 產品設計部',
      '0912 345 678',
      'https://developer.apple.com/design',
      '#D4652A',
      'git status --short'
    ],
    initialStack: [
      { text: 'https://developer.apple.com/design', uses: 1 },
      { text: '0912 345 678', uses: 2 },
      { text: '林一 · 產品設計部', uses: 1 }
    ]
  },
  kinds: {
    text: '文字',
    link: '網頁',
    image: '圖片',
    color: '色碼',
    phone: '隱私',
    code: '程式碼',
    file: '檔案',
    email: '郵件'
  },
  split: {
    title: '標題、清單、多符號，一秒拆成卡片。',
    ruleParagraph: '按段落',
    ruleSentence: '按句子',
    ruleLine: '按行',
    ruleTab: '按表格欄',
    ruleCustom: '自訂符號',
    delimLabel: '拆分符號：',
    delimPlaceholder: '如 ；',
    delimAdd: '新增',
    keepDelim: '保留符號',
    sourceTitle: '原文',
    resetSample: '恢復範例',
    previewTitle: '拆分結果',
    sendToStack: '送入堆疊 ↑',
    countFmt: '{n} 則',
    emptyHint: '於左側輸入內容即時預覽拆分。',
    tagCode: '程式碼',
    tagHeading: '標題',
    tagList: '清單',
    tagProse: '段落',
    tagSentence: '句子',
    tagLine: '單行',
    tagColumn: '表格欄',
    tagCustomBy: '按「{sym}」',
    tagTail: '結尾',
    tagRaw: '原文',
    defaultDelimiters: ['。', '！', '？'],
    presets: [
      { label: '。！？', value: '。|！|？' },
      { label: '，,、', value: '，|,|、' },
      { label: '；;', value: '；|;' }
    ],
    sampleText: `# 2026 貼貼發佈說明
連續拷貝多則資訊後，不用再反覆切換視窗！貼上堆疊會自動排隊，按一下 ⌘V 貼出下一則。遇到重複內容怎麼辦？設好 ×N 次數即可保留。
- 支援後進先出與先進先出切換
  - 拖曳卡片自由排序
  - 連續重複自動累加次數
- 桌角 Rive 小羊安靜陪伴
## 發佈前檢查
1. 核對隱私遮罩與本機加密
2. 驗證多符號拆分與 ⌘Z 還原`,
    sampleTab: '產品名稱\t方式\t狀態\n貼貼 SnugPaste\t免費原生\t已發佈\nRive 小羊\t內建\t向量即時'
  },
  ql: {
    title: '全格式快速查看，誤刪隨時 ⌘Z 還原。',
    tabHistory: '紀錄',
    tabTrashFmt: '垃圾桶 ({n})',
    policyNever: '永不清空',
    policy1d: '1 天後清空',
    policy7d: '7 天後清空',
    policy30d: '30 天後清空',
    policyNoteNever: '手動清空',
    policyNote1d: '保留 24 小時',
    policyNote7d: '保留 7 天',
    policyNote30d: '保留 30 天',
    undoBtn: '⌘Z 還原',
    undoBtnCount: '⌘Z 還原 ({n})',
    hintBar: '點選預覽 · Shift 多選 · ⌫ 刪除 · ⌘Z 還原',
    selectedFmt: '已選 {n} 項',
    btnMoveTrash: '移至垃圾桶',
    btnRestore: '放回紀錄',
    btnCancel: '取消',
    spaceBadge: 'Space',
    emptyHistory: '紀錄為空，按 ⌘Z 立即還原。',
    emptyTrash: '垃圾桶為空 ✨',
    qlEmptyBar: '未選取項目',
    qlEmptyHint: '點選左側項目查看預覽。',
    qlImageZoom: '放大 1:1',
    qlImageFit: '符合視窗',
    qlColorBar: '色碼 · {val}',
    qlColorName: '暖杏橙',
    qlPhoneBar: '隱私保護',
    qlPhoneBadge: '手機 · 已遮罩',
    qlPhoneReveal: '顯示原文',
    qlPhoneHide: '重新遮罩',
    qlCodeBar: '程式碼預覽',
    qlFilePageFmt: '第 {n} 頁',
    toastInit: '點選任意項目預覽網頁、圖片、色碼、隱私、程式碼與檔案。',
    toastShiftSelect: '已多選 {n} 項，按 ⌫ 移至垃圾桶。',
    toastMovedTrash: '已移至垃圾桶 {n} 項，可按 ⌘Z 還原。',
    toastRestored: '已放回 {n} 項至紀錄。',
    toastUndone: '已還原「{label}」。',
    toastPolicy: '垃圾桶規則：{note}。',
    toastSpace: 'Space 快速查看已更新。',
    undoLabelDelete: '刪除 {n} 項',
    undoLabelRestore: '還原 {n} 項',
    items: [
      {
        id: 'h-1', type: 'link', title: 'Apple Human Interface Guidelines',
        value: 'https://developer.apple.com/design/human-interface-guidelines',
        sub: 'Safari · 剛剛', icon: '🌐', iconBg: 'var(--blue-wash)',
        preview: {
          eyebrow: 'Apple Design',
          heading: 'Human Interface Guidelines',
          desc: '無需離開目前視窗，按 Space 即可內嵌瀏覽完整網頁與重點資訊。',
          cards: [
            { title: '原生材質', body: '細膩毛玻璃與光影層次' },
            { title: '直接操作', body: '流暢拖曳與物理回饋' },
            { title: '鍵盤優先', body: '全快速鍵無縫銜接' }
          ]
        }
      },
      {
        id: 'h-2', type: 'image', title: 'Sheep-Studio-Artwork.png',
        value: 'Sheep-Studio-Artwork.png',
        src: './assets/pet-work.png',
        dimensions: '1024 × 1024',
        meta: 'PNG · 1024 × 1024 · 透明背景',
        sub: 'Figma · 1 分鐘前', icon: '🖼️', iconBg: 'var(--amber-wash)'
      },
      {
        id: 'h-3', type: 'color', title: '#D4652A', value: '#D4652A',
        sub: 'Figma · 2 分鐘前', icon: '🎨', iconBg: 'var(--accent-wash)',
        rgb: 'rgb(212, 101, 42)', hsl: 'hsl(21°, 67%, 50%)', contrast: '4.6:1 AA'
      },
      {
        id: 'h-4', type: 'phone', title: '0912 ••• 678', value: '0912 345 678',
        sub: '聯絡人 · 4 分鐘前', icon: '🛡️', iconBg: 'var(--green-wash)'
      },
      {
        id: 'h-5', type: 'code', title: 'PasteTargetInspector.swift',
        lang: 'Swift',
        value: `// Guard stack pop when no editable cursor exists\nfunc preparePaste(source: String) -> PasteDecision {\n    guard let id = data.stack.last else { return .blocked }\n    if inspectTarget() == .notEditable { return .blocked }\n    return consumeAndStage(id)\n}`,
        sub: 'Xcode · 6 分鐘前', icon: '⌘', iconBg: 'var(--purple-wash)'
      },
      {
        id: 'h-6', type: 'file', title: 'SnugPaste-Guide.pdf',
        fileMeta: 'PDF 文件 · 2 頁 · 2.4 MB',
        sub: 'Finder · 10 分鐘前', icon: '📄', iconBg: 'var(--red-wash)',
        pages: [
          {
            kicker: 'SnugPaste v1.1 · 第 1 頁',
            heading: '貼上堆疊工作流速查',
            body: '在任意 App 按 ⌘C 連續收集多筆內容，切到表單連續按 ⌘V 依序貼完，省去反覆切換視窗。',
            bullets: [
              '支援後進先出（LIFO）與先進先出（FIFO）即時切換',
              '卡片自由拖曳排序，每則獨立設定 ×N 重複貼上次數',
              '未偵測到輸入游標時自動保留堆疊頂端，避免誤貼'
            ]
          },
          {
            kicker: 'SnugPaste v1.1 · 第 2 頁',
            heading: '原生快速查看與本機隱私',
            body: '內建 macOS 原生檔案預覽引擎，按空白鍵即可直接檢視 PDF、圖片、程式碼與遮罩資料。',
            bullets: [
              'AES-256-GCM 本機加密，金鑰由 macOS 鑰匙圈託管',
              '垃圾桶預設永不自動清空，誤刪隨時 ⌘Z 完整還原'
            ]
          }
        ]
      }
    ]
  },
  pet: {
    title: '桌角一隻小羊，陪你安靜工作。',
    badgeStack: '豎耳 · 堆疊',
    badgeClassic: '垂耳 · 傳統',
    hintStack: '點兩下切換模式 · 點一下喚醒',
    hintClassic: '點兩下切換模式 · 點一下喚醒',
    cardActionsTitle: '桌寵動作',
    engineLive: 'Rive 即時',
    engineFallback: '高清預覽',
    actWork: '辦公',
    actTea: '喝茶',
    actMusic: '聽音樂',
    actRead: '看書',
    actWrite: '寫便籤',
    actBlink: '眨眼',
    actionLabels: {
      Work: '正在辦公', Tea: '正在喝茶', Music: '正在聽音樂',
      Read: '正在看書', Write: '記了一則便籤', Blink: '眨了眨眼', Wake: '抬頭打招呼'
    },
    modeRowLabel: '耳朵姿態',
    modeStackBtn: '豎耳 · 堆疊',
    modeClassicBtn: '垂耳 · 傳統',
    cardScaleTitle: '向量縮放',
    cardIntervalTitle: '空閒間隔 & 層級',
    intervalFmt: '{n} 秒',
    layerFloating: '視窗懸浮',
    layerDesktop: '僅在桌面',
    menubarLabel: '選單列圖示'
  },
  bento: {
    title: '看不見的克制，看得見的順手。',
    c1Badge: '11 類辨識',
    c1Title: '懂程式碼，也懂日常對話。',
    c1ChatSample: 'git clone一下這些內容',
    c1PhoneSample: '0912 ••• 678',
    c1MaskedBadge: '隱私遮罩',
    c1InputPlaceholder: '輸入文字即時測試…',
    c2Badge: '雙模式隔離',
    c2Title: '切回傳統模式，原剪貼簿完好如初。',
    c2Label: '目前模式',
    c2StackBtn: '堆疊模式',
    c2ClassicBtn: '傳統模式',
    c2SlotStack: '頂端待貼',
    c2SlotStackVal: '林一 · 產品設計部',
    c2SlotClassic: '原剪貼簿',
    c2SlotClassicVal: 'Q4_產品報價終版.xlsx',
    c3Badge: '效率動作',
    c3Title: '一鍵去 PDF 斷行，連貼填表組合。',
    c3PdfRaw: '設計不只關乎外觀與手感，\n更關乎它在實際工作流中\n如何順暢運作。',
    c3PdfClean: '設計不只關乎外觀與手感，更關乎它在實際工作流中如何順暢運作。',
    c3BtnUnwrap: '移除斷行',
    c3BtnRestore: '還原斷行',
    c3ComboChips: ['姓名', '手機', '統編', '郵件'],
    c4Badge: '本機加密',
    c4Title: 'AES-256-GCM 本機加密，鍵盤流操控。',
    c4Kbd1: '浮窗',
    c4Kbd2: '切換模式',
    c4Kbd3: '全域還原',
    c4Kbd4: '直貼',
    c4Kbd5: '快速查看'
  },
  download: {
    title: '讓每一次拷貝貼上，恰到好處。',
    btnDmg: '下載 macOS 版',
    altZip: 'ZIP',
    altGuide: '安裝說明'
  },
  footer: {
    copy: '© 2026 SnugPaste'
  },
  modal: {
    installTitle: '首次開啟與原始碼建置',
    installP1: '拖進「應用程式」後，若 macOS 提示未驗證開發者，按右鍵選「打開」或執行：',
    installP2: '或從原始碼本機建置：',
    copyBtn: '拷貝',
    copiedBtn: '已拷貝'
  }
};
