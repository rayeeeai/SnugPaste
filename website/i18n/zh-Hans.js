window.SNUGPASTE_I18N = window.SNUGPASTE_I18N || {};
window.SNUGPASTE_I18N['zh-Hans'] = {
  htmlLang: 'zh-CN',
  metaTitle: '贴贴 · SnugPaste — macOS 粘贴栈效率剪贴板',
  metaDesc: '贴贴（SnugPaste）是一款原生 macOS 粘贴栈效率剪贴板：顺序贴完、智能拆分、全格式空格预览、回收站 ⌘Z 撤回与 Rive 桌面小羊。',
  brandPrimary: '贴贴',
  brandSub: 'SnugPaste',
  nav: {
    stack: '粘贴栈',
    split: '智能拆分',
    quicklook: '空格预览',
    pet: '桌面小羊',
    features: '核心特性',
    download: '下载',
    themeLabel: '切换浅色或深色外观',
    githubLabel: 'GitHub 仓库',
    langLabel: '选择界面语言'
  },
  hero: {
    titlePrefix: '连续复制，',
    titleAccent: '顺序贴完。',
    sub: '专为 macOS 打造的粘贴栈效率剪贴板。',
    ctaDownload: '下载 macOS 版',
    ctaTry: '在线体验',
    ctaVideo: '观看宣传片'
  },
  stack: {
    title: '连复制，连粘贴，顺序尽在掌控。',
    sourceTitle: '复制源',
    sourcePill: '点击入栈',
    policyLabel: '重复策略',
    policyMerge: '累加 ×N',
    policySeparate: '独立入栈',
    policyDedupe: '忽略重复',
    customPlaceholder: '输入内容入栈…',
    pushBtn: '入栈',
    panelTitle: '粘贴栈',
    orderLifo: '倒序栈',
    orderFifo: '顺序队列',
    targetTitle: '目标文档',
    resetBtn: '重置',
    pasteBtnLabel: '粘贴下一项',
    emptyTarget: '点击上方 ⌘V，观察按序贴出。',
    emptyStack: '粘贴栈已空 ✨ 点击左侧或「重置」继续。',
    countFmt: '{n} 项 · {uses} 次',
    nextTag: '下一条',
    pastedPopped: '已出栈',
    pastedRemaining: '剩 ×{n}',
    toastInit: '第 2 条预设 ×2，试试拖拽重排或点 ⌘V。',
    toastMerged: '连续重复已累加为 ×{n}。',
    toastDeduped: '连续重复已自动忽略。',
    toastPushed: '已入栈「{text}」· {kind}',
    toastDec: '可贴次数调整为 ×{n}。',
    toastRemoved: '已从粘贴栈移除。',
    toastInc: '可连续贴出 ×{n} 次。',
    toastReordered: '「{text}」已移至第 {pos} 位。',
    toastPastedKeep: '已贴出「{text}」· 剩余 ×{n}。',
    toastPastedPop: '已贴出「{text}」并推进下一条。',
    toastLifo: '已切换为倒序栈（LIFO）。',
    toastFifo: '已切换为顺序队列（FIFO）。',
    toastFromSplit: '已装入拆分后的 {n} 张卡片！',
    samples: [
      '林一 · 产品设计部',
      '138 0000 1234',
      'https://developer.apple.com/design',
      '#D4652A',
      'git status --short'
    ],
    initialStack: [
      { text: 'https://developer.apple.com/design', uses: 1 },
      { text: '138 0000 1234', uses: 2 },
      { text: '林一 · 产品设计部', uses: 1 }
    ]
  },
  kinds: {
    text: '文本',
    link: '网页',
    image: '图片',
    color: '色值',
    phone: '隐私',
    code: '代码',
    file: '文件',
    email: '邮箱'
  },
  split: {
    title: '标题、列表、多符号，一秒拆成卡片。',
    ruleParagraph: '按段落',
    ruleSentence: '按句子',
    ruleLine: '按行',
    ruleTab: '按表格列',
    ruleCustom: '自定义符号',
    delimLabel: '拆分符号：',
    delimPlaceholder: '如 ；',
    delimAdd: '添加',
    keepDelim: '保留符号',
    sourceTitle: '原文',
    resetSample: '恢复范文',
    previewTitle: '拆分结果',
    sendToStack: '送入粘贴栈 ↑',
    countFmt: '{n} 条',
    emptyHint: '在左侧输入内容实时预览拆分。',
    tagCode: '代码块',
    tagHeading: '标题',
    tagList: '列表块',
    tagProse: '段落',
    tagSentence: '句子',
    tagLine: '单行',
    tagColumn: '表列',
    tagCustomBy: '按「{sym}」',
    tagTail: '末尾',
    tagRaw: '原文',
    defaultDelimiters: ['。', '！', '？'],
    presets: [
      { label: '。！？', value: '。|！|？' },
      { label: '，,、', value: '，|,|、' },
      { label: '；;', value: '；|;' }
    ],
    sampleText: `# 2026 贴贴发布说明
连续复制多条信息后，不用再反复切换窗口！粘贴栈会自动排队，按一下 ⌘V 贴出下一条。遇到重复内容怎么办？设好 ×N 次数即可留存。
- 支持倒序栈与顺序队列切换
  - 拖拽卡片自由排序
  - 连续重复自动累加次数
- 桌角 Rive 小羊安静陪伴
## 发布前检查项
1. 核对隐私脱敏与本地加密
2. 验证多符号拆分与 ⌘Z 撤销`,
    sampleTab: '产品名称\t方式\t状态\n贴贴 SnugPaste\t免费原生\t已发布\nRive 小羊\t内置\t矢量实时'
  },
  ql: {
    title: '全格式空格预览，误删随时 ⌘Z 撤回。',
    tabHistory: '历史',
    tabTrashFmt: '回收站 ({n})',
    policyNever: '永不倾倒',
    policy1d: '1 天后倾倒',
    policy7d: '7 天后倾倒',
    policy30d: '30 天后倾倒',
    policyNoteNever: '手动清空',
    policyNote1d: '保留 24 小时',
    policyNote7d: '保留 7 天',
    policyNote30d: '保留 30 天',
    undoBtn: '⌘Z 撤销',
    undoBtnCount: '⌘Z 撤销 ({n})',
    hintBar: '点击预览 · Shift 多选 · ⌫ 删除 · ⌘Z 撤销',
    selectedFmt: '已选 {n} 项',
    btnMoveTrash: '移入回收站',
    btnRestore: '恢复',
    btnCancel: '取消',
    spaceBadge: 'Space',
    emptyHistory: '历史为空，点 ⌘Z 立即找回。',
    emptyTrash: '回收站为空 ✨',
    qlEmptyBar: '无选中项',
    qlEmptyHint: '点选左侧任意项查看预览。',
    qlImageZoom: '放大 1:1',
    qlImageFit: '适应窗口',
    qlColorBar: '色值 · {val}',
    qlColorName: '暖杏橙',
    qlPhoneBar: '隐私保护',
    qlPhoneBadge: '手机号 · 已脱敏',
    qlPhoneReveal: '显示原文',
    qlPhoneHide: '隐藏中间位',
    qlCodeBar: '代码预览',
    qlFilePageFmt: '第 {n} 页',
    toastInit: '点击任意项预览网页、图片、色值、隐私、代码与文件。',
    toastShiftSelect: '已多选 {n} 项，按 ⌫ 移入回收站。',
    toastMovedTrash: '已移入回收站 {n} 项，可 ⌘Z 撤回。',
    toastRestored: '已恢复 {n} 项至历史。',
    toastUndone: '已撤销「{label}」。',
    toastPolicy: '回收站策略：{note}。',
    toastSpace: 'Space 快速预览已刷新。',
    undoLabelDelete: '删除 {n} 项',
    undoLabelRestore: '恢复 {n} 项',
    items: [
      {
        id: 'h-1', type: 'link', title: 'Apple Human Interface Guidelines',
        value: 'https://developer.apple.com/design/human-interface-guidelines',
        sub: 'Safari · 刚刚', icon: '🌐', iconBg: 'var(--blue-wash)',
        preview: {
          eyebrow: 'Apple Design',
          heading: 'Human Interface Guidelines',
          desc: '无需离开当前窗口，按 Space 即可内嵌直览完整网页与关键信息。',
          cards: [
            { title: '原生材质', body: '细腻毛玻璃与光影层次' },
            { title: '直接操纵', body: '丝滑拖拽与物理反馈' },
            { title: '键盘优先', body: '全快捷键无缝流转' }
          ]
        }
      },
      {
        id: 'h-2', type: 'image', title: 'Sheep-Studio-Artwork.png',
        value: 'Sheep-Studio-Artwork.png',
        src: './assets/pet-work.png',
        dimensions: '1024 × 1024',
        meta: 'PNG · 1024 × 1024 · 透明通道',
        sub: 'Figma · 1 分钟前', icon: '🖼️', iconBg: 'var(--amber-wash)'
      },
      {
        id: 'h-3', type: 'color', title: '#D4652A', value: '#D4652A',
        sub: 'Figma · 2 分钟前', icon: '🎨', iconBg: 'var(--accent-wash)',
        rgb: 'rgb(212, 101, 42)', hsl: 'hsl(21°, 67%, 50%)', contrast: '4.6:1 AA'
      },
      {
        id: 'h-4', type: 'phone', title: '138 •••• 1234', value: '138 0000 1234',
        sub: '通讯录 · 4 分钟前', icon: '🛡️', iconBg: 'var(--green-wash)'
      },
      {
        id: 'h-5', type: 'code', title: 'PasteTargetInspector.swift',
        lang: 'Swift',
        value: `// Guard stack pop when no editable cursor exists\nfunc preparePaste(source: String) -> PasteDecision {\n    guard let id = data.stack.last else { return .blocked }\n    if inspectTarget() == .notEditable { return .blocked }\n    return consumeAndStage(id)\n}`,
        sub: 'Xcode · 6 分钟前', icon: '⌘', iconBg: 'var(--purple-wash)'
      },
      {
        id: 'h-6', type: 'file', title: 'SnugPaste-Guide.pdf',
        fileMeta: 'PDF 文档 · 2 页 · 2.4 MB',
        sub: '访达 · 10 分钟前', icon: '📄', iconBg: 'var(--red-wash)',
        pages: [
          {
            kicker: 'SnugPaste v1.1 · 第 1 页',
            heading: '粘贴栈工作流速查',
            body: '在任意应用中按 ⌘C 连续收集多条内容，切到目标表单连续按 ⌘V 自动按序贴完，无需来回切窗。',
            bullets: [
              '支持倒序栈（LIFO）与顺序队列（FIFO）实时切换',
              '卡片自由拖拽排序，每条独立设定 ×N 重复粘贴次数',
              '未检测到输入光标时自动保留栈顶，杜绝误弹'
            ]
          },
          {
            kicker: 'SnugPaste v1.1 · 第 2 页',
            heading: '原生 Quick Look 与端侧隐私',
            body: '内置 macOS 原生文件预览引擎，按空格即可直览 PDF、图片、代码与脱敏数据。',
            bullets: [
              'AES-256-GCM 本地加密，密钥由 macOS Keychain 托管',
              '回收站默认永不自动倾倒，误删随时 ⌘Z 完整复原'
            ]
          }
        ]
      }
    ]
  },
  pet: {
    title: '桌角一只小羊，陪你安静办公。',
    badgeStack: '竖耳 · 粘贴栈',
    badgeClassic: '垂耳 · 传统',
    hintStack: '双击切换模式 · 单击唤醒',
    hintClassic: '双击切换模式 · 单击唤醒',
    cardActionsTitle: '桌宠动作',
    engineLive: 'Rive 实时',
    engineFallback: '高清预览',
    actWork: '办公',
    actTea: '喝茶',
    actMusic: '听音乐',
    actRead: '看书',
    actWrite: '写便签',
    actBlink: '眨眼',
    actionLabels: {
      Work: '正在办公', Tea: '正在喝茶', Music: '正在听音乐',
      Read: '正在看书', Write: '记了一条便签', Blink: '眨了眨眼', Wake: '抬头打招呼'
    },
    modeRowLabel: '耳朵姿态',
    modeStackBtn: '竖耳 · 栈',
    modeClassicBtn: '垂耳 · 传统',
    cardScaleTitle: '矢量缩放',
    cardIntervalTitle: '空闲间隔 & 层级',
    intervalFmt: '{n} 秒',
    layerFloating: '窗口悬浮',
    layerDesktop: '仅在桌面',
    menubarLabel: '菜单栏图标'
  },
  bento: {
    title: '看不见的克制，看得见的顺手。',
    c1Badge: '11 类识别',
    c1Title: '懂代码，也懂日常对话。',
    c1ChatSample: 'git clone一下这些内容',
    c1PhoneSample: '138 •••• 1234',
    c1MaskedBadge: '隐私脱敏',
    c1InputPlaceholder: '输入文本实时测试…',
    c2Badge: '双模式隔离',
    c2Title: '切回传统模式，原剪贴板完好如初。',
    c2Label: '当前模式',
    c2StackBtn: '栈模式',
    c2ClassicBtn: '传统模式',
    c2SlotStack: '栈顶待贴',
    c2SlotStackVal: '林一 · 产品设计部',
    c2SlotClassic: '原剪贴板',
    c2SlotClassicVal: 'Q4_产品报价终版.xlsx',
    c3Badge: '效率动作',
    c3Title: '一键去 PDF 断行，连贴填表组合。',
    c3PdfRaw: '设计不仅关乎外观与手感，\n更关乎它在实际工作流中\n如何顺畅运转。',
    c3PdfClean: '设计不仅关乎外观与手感，更关乎它在实际工作流中如何顺畅运转。',
    c3BtnUnwrap: '去除断行',
    c3BtnRestore: '还原断行',
    c3ComboChips: ['姓名', '手机', '税号', '邮箱'],
    c4Badge: '端侧加密',
    c4Title: 'AES-256-GCM 本地加密，键盘流操控。',
    c4Kbd1: '浮窗',
    c4Kbd2: '切换模式',
    c4Kbd3: '全局撤销',
    c4Kbd4: '直贴',
    c4Kbd5: '预览'
  },
  download: {
    title: '让每一次复制粘贴，恰到好处。',
    btnDmg: '下载 macOS 版',
    altZip: 'ZIP',
    altGuide: '安装说明'
  },
  footer: {
    copy: '© 2026 SnugPaste'
  },
  modal: {
    installTitle: '首次打开与源码构建',
    installP1: '拖入「应用程序」后，若 macOS 提示未验证开发者，右键选「打开」或运行：',
    installP2: '或从源码本地构建：',
    copyBtn: '复制',
    copiedBtn: '已复制'
  }
};
