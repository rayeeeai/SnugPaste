window.SNUGPASTE_I18N = window.SNUGPASTE_I18N || {};
window.SNUGPASTE_I18N['ja'] = {
  htmlLang: 'ja',
  metaTitle: 'SnugPaste — macOS 向けペーストスタック・クリップボード',
  metaDesc: 'SnugPaste は macOS ネイティブのペーストスタック型クリップボード。順番ペースト、スマート分割、全形式クイックルック、ゴミ箱 ⌘Z 取り消し、Rive デスクトップひつじを搭載。',
  brandPrimary: 'SnugPaste',
  brandSub: '',
  nav: {
    stack: 'スタック',
    split: '分割',
    quicklook: 'プレビュー',
    pet: '小羊',
    features: '機能',
    download: 'ダウンロード',
    themeLabel: '外観を切り替え',
    githubLabel: 'GitHub リポジトリ',
    langLabel: '言語を選択'
  },
  hero: {
    titlePrefix: 'まとめてコピー、',
    titleAccent: '順番にペースト。',
    sub: 'macOS のために磨かれたペーストスタック・クリップボード。',
    ctaDownload: 'macOS 版をダウンロード',
    ctaTry: 'デモを試す',
    ctaVideo: '紹介動画'
  },
  stack: {
    title: '連続コピー、連続ペースト。順番は思いのまま。',
    sourceTitle: 'コピー元',
    sourcePill: 'クリックで追加',
    policyLabel: '重複コピー',
    policyMerge: '回数 +1',
    policySeparate: '別項目',
    policyDedupe: '無視',
    customPlaceholder: 'テキストを追加…',
    pushBtn: '追加',
    panelTitle: 'スタック',
    orderLifo: 'LIFO',
    orderFifo: 'FIFO',
    targetTitle: '貼り付け先',
    resetBtn: 'リセット',
    pasteBtnLabel: '次をペースト',
    emptyTarget: '上の ⌘V を押して順番ペーストを体験。',
    emptyStack: 'すべて完了 ✨ 左の項目かリセットでお試しください。',
    countFmt: '{n} 件 · ×{uses}',
    nextTag: '次',
    pastedPopped: '完了',
    pastedRemaining: '残 ×{n}',
    toastInit: '2 番目は ×2 設定済み。ドラッグ並び替えや ⌘V をお試しください。',
    toastMerged: '連続重複を ×{n} に加算しました。',
    toastDeduped: '連続重複を無視しました。',
    toastPushed: '追加「{text}」· {kind}',
    toastDec: '残回数を ×{n} に変更しました。',
    toastRemoved: 'スタックから削除しました。',
    toastInc: '連続 ×{n} 回ペーストに設定。',
    toastReordered: '「{text}」を {pos} 番目に移動。',
    toastPastedKeep: 'ペースト「{text}」· 残 ×{n}。',
    toastPastedPop: 'ペースト「{text}」· 次へ進みました。',
    toastLifo: 'LIFO（新しい順）に切り替え。',
    toastFifo: 'FIFO（古い順）に切り替え。',
    toastFromSplit: '分割した {n} 件をスタックに追加！',
    samples: [
      '佐藤 健太 · プロダクトデザイン',
      '090-1234-5678',
      'https://developer.apple.com/design',
      '#D4652A',
      'git status --short'
    ],
    initialStack: [
      { text: 'https://developer.apple.com/design', uses: 1 },
      { text: '090-1234-5678', uses: 2 },
      { text: '佐藤 健太 · プロダクトデザイン', uses: 1 }
    ]
  },
  kinds: {
    text: 'テキスト',
    link: 'Web',
    image: '画像',
    color: 'カラー',
    phone: '保護',
    code: 'コード',
    file: 'ファイル',
    email: 'メール'
  },
  split: {
    title: '見出し・リスト・記号も、一瞬でカード分割。',
    ruleParagraph: '段落ごと',
    ruleSentence: '文ごと',
    ruleLine: '行ごと',
    ruleTab: '表の列',
    ruleCustom: 'カスタム記号',
    delimLabel: '区切り記号：',
    delimPlaceholder: '例：；',
    delimAdd: '追加',
    keepDelim: '記号を残す',
    sourceTitle: '原文',
    resetSample: 'サンプル復元',
    previewTitle: '分割結果',
    sendToStack: 'スタックへ送る ↑',
    countFmt: '{n} 件',
    emptyHint: '左側に入力するとリアルタイム分割されます。',
    tagCode: 'コード',
    tagHeading: '見出し',
    tagList: 'リスト',
    tagProse: '段落',
    tagSentence: '文',
    tagLine: '行',
    tagColumn: '列',
    tagCustomBy: '「{sym}」',
    tagTail: '末尾',
    tagRaw: '原文',
    defaultDelimiters: ['。', '！', '？'],
    presets: [
      { label: '。！？', value: '。|！|？' },
      { label: '、,・', value: '、|,|・' },
      { label: '；;', value: '；|;' }
    ],
    sampleText: `# 2026 SnugPaste リリースノート
複数の項目をまとめてコピーすれば、ウィンドウ往復はもう不要！スタックが自動で並べ、⌘V で次々ペーストできます。繰り返し使いたい時は ×N 回数を設定するだけ。
- LIFO と FIFO をワンクリック切替
  - ドラッグで順番を自由に並び替え
  - 連続コピーでペースト回数を自動加算
- デスクトップの隅に Rive ベクター小羊
## リリース前チェック
1. プライバシー保護とローカル暗号化を確認
2. 記号分割とゴミ箱 ⌘Z 取り消しをテスト`,
    sampleTab: '製品名\t形式\t状態\nSnugPaste\t無料ネイティブ\t公開中\nRive 小羊\t内蔵\tリアルタイム'
  },
  ql: {
    title: '全形式クイックルック、誤削除も ⌘Z で復元。',
    tabHistory: '履歴',
    tabTrashFmt: 'ゴミ箱 ({n})',
    policyNever: '自動削除なし',
    policy1d: '1 日後に削除',
    policy7d: '7 日後に削除',
    policy30d: '30 日後に削除',
    policyNoteNever: '手動のみ',
    policyNote1d: '24 時間保持',
    policyNote7d: '7 日間保持',
    policyNote30d: '30 日間保持',
    undoBtn: '⌘Z 戻す',
    undoBtnCount: '⌘Z ({n})',
    hintBar: 'クリックで表示 · Shift 選択 · ⌫ 削除 · ⌘Z 戻す',
    selectedFmt: '{n} 件選択',
    btnMoveTrash: 'ゴミ箱へ',
    btnRestore: '戻す',
    btnCancel: 'キャンセル',
    spaceBadge: 'Space',
    emptyHistory: '履歴は空です。⌘Z ですぐに戻せます。',
    emptyTrash: 'ゴミ箱は空です ✨',
    qlEmptyBar: '未選択',
    qlEmptyHint: '左の項目を選んでプレビュー。',
    qlImageZoom: '1:1 拡大',
    qlImageFit: '全体表示',
    qlColorBar: 'カラー · {val}',
    qlColorName: 'アプリコット',
    qlPhoneBar: 'プライバシー保護',
    qlPhoneBadge: '電話番号 · マスク済',
    qlPhoneReveal: '番号を表示',
    qlPhoneHide: '隠す',
    qlCodeBar: 'コードプレビュー',
    qlFilePageFmt: '{n} ページ',
    toastInit: 'Web・画像・カラー・個人情報・コード・ファイルをプレビュー。',
    toastShiftSelect: '{n} 件を選択中。⌫ でゴミ箱へ移動。',
    toastMovedTrash: '{n} 件をゴミ箱へ移動。⌘Z で取り消せます。',
    toastRestored: '{n} 件を履歴に戻しました。',
    toastUndone: '「{label}」を取り消しました。',
    toastPolicy: 'ゴミ箱設定：{note}。',
    toastSpace: 'クイックルックを更新しました。',
    undoLabelDelete: '{n} 件削除',
    undoLabelRestore: '{n} 件復元',
    items: [
      {
        id: 'h-1', type: 'link', title: 'Apple Human Interface Guidelines',
        value: 'https://developer.apple.com/design/human-interface-guidelines',
        sub: 'Safari · たった今', icon: '🌐', iconBg: 'var(--blue-wash)',
        preview: {
          eyebrow: 'Apple Design',
          heading: 'Human Interface Guidelines',
          desc: 'ブラウザを開かずに Space キーだけでページ全体をその場でプレビュー。',
          cards: [
            { title: 'マテリアル', body: '透明感と自然な奥行き' },
            { title: 'ダイレクト操作', body: '滑らかなドラッグと物理感' },
            { title: 'キーボード中心', body: '即座のクイックルック' }
          ]
        }
      },
      {
        id: 'h-2', type: 'image', title: 'Sheep-Studio-Artwork.png',
        value: 'Sheep-Studio-Artwork.png',
        src: './assets/pet-work.png',
        dimensions: '1024 × 1024',
        meta: 'PNG · 1024 × 1024 · 透過背景',
        sub: 'Figma · 1 分前', icon: '🖼️', iconBg: 'var(--amber-wash)'
      },
      {
        id: 'h-3', type: 'color', title: '#D4652A', value: '#D4652A',
        sub: 'Figma · 2 分前', icon: '🎨', iconBg: 'var(--accent-wash)',
        rgb: 'rgb(212, 101, 42)', hsl: 'hsl(21°, 67%, 50%)', contrast: '4.6:1 AA'
      },
      {
        id: 'h-4', type: 'phone', title: '090-••••-5678', value: '090-1234-5678',
        sub: '連絡先 · 4 分前', icon: '🛡️', iconBg: 'var(--green-wash)'
      },
      {
        id: 'h-5', type: 'code', title: 'PasteTargetInspector.swift',
        lang: 'Swift',
        value: `// Guard stack pop when no editable cursor exists\nfunc preparePaste(source: String) -> PasteDecision {\n    guard let id = data.stack.last else { return .blocked }\n    if inspectTarget() == .notEditable { return .blocked }\n    return consumeAndStage(id)\n}`,
        sub: 'Xcode · 6 分前', icon: '⌘', iconBg: 'var(--purple-wash)'
      },
      {
        id: 'h-6', type: 'file', title: 'SnugPaste-Guide.pdf',
        fileMeta: 'PDF 書類 · 2 ページ · 2.4 MB',
        sub: 'Finder · 10 分前', icon: '📄', iconBg: 'var(--red-wash)',
        pages: [
          {
            kicker: 'SnugPaste v1.1 · 1 ページ',
            heading: 'ペーストスタック・ワークフロー',
            body: '⌘C で複数項目をまとめて集め、貼り付け先で ⌘V を押すだけで順番どおりにペーストできます。',
            bullets: [
              'LIFO / FIFO の順序をワンクリックで切り替え',
              'ドラッグ並び替えと項目ごとの ×N 回数指定に対応',
              '入力カーソルがない場所では先頭を保持し誤消費を防止'
            ]
          },
          {
            kicker: 'SnugPaste v1.1 · 2 ページ',
            heading: 'ネイティブ書類プレビュー & 暗号化',
            body: 'macOS 標準の Quick Look を内蔵し、PDF・画像・コード・機密情報を Space で即座に確認。',
            bullets: [
              'AES-256-GCM でローカル暗号化（キーチェーン管理）',
              'ゴミ箱は手動削除が既定、⌘Z でいつでも復元可能'
            ]
          }
        ]
      }
    ]
  },
  pet: {
    title: 'デスクの隅に、小さなひつじ。',
    badgeStack: '立ち耳 · スタック',
    badgeClassic: '垂れ耳 · クラシック',
    hintStack: 'ダブルクリックで切替 · クリックで反応',
    hintClassic: 'ダブルクリックで切替 · クリックで反応',
    cardActionsTitle: 'アクション',
    engineLive: 'Rive 稼働中',
    engineFallback: 'HD プレビュー',
    actWork: '仕事',
    actTea: 'お茶',
    actMusic: '音楽',
    actRead: '読書',
    actWrite: 'メモ',
    actBlink: 'まばたき',
    actionLabels: {
      Work: 'お仕事中', Tea: 'お茶タイム', Music: '音楽鑑賞中',
      Read: '読書中', Write: 'メモ中', Blink: 'ぱちくり', Wake: 'こんにちは'
    },
    modeRowLabel: '耳のポーズ',
    modeStackBtn: '立ち耳 · スタック',
    modeClassicBtn: '垂れ耳 · 通常',
    cardScaleTitle: 'サイズ拡大',
    cardIntervalTitle: '待機間隔 & レイヤー',
    intervalFmt: '{n} 秒',
    layerFloating: '前面表示',
    layerDesktop: 'デスクトップ',
    menubarLabel: 'メニューバーアイコン'
  },
  bento: {
    title: '見えない抑制、手に馴染む速さ。',
    c1Badge: '11 種自動分類',
    c1Title: 'コードも日常会話も、正確に判別。',
    c1ChatSample: 'あとで git clone しておいて',
    c1PhoneSample: '090-••••-5678',
    c1MaskedBadge: 'マスク済',
    c1InputPlaceholder: '入力してリアルタイム判定…',
    c2Badge: '完全分離',
    c2Title: 'クラシックに戻しても、元の内容そのまま。',
    c2Label: '現在のモード',
    c2StackBtn: 'スタック',
    c2ClassicBtn: 'クラシック',
    c2SlotStack: 'スタック先頭',
    c2SlotStackVal: '佐藤 健太 · デザイン部',
    c2SlotClassic: '元のボード',
    c2SlotClassicVal: 'Q4_見積書_最終版.xlsx',
    c3Badge: '時短アクション',
    c3Title: 'PDF 改行整形 & フォーム一括コンボ。',
    c3PdfRaw: '良いデザインは見た目だけでなく、\n日々の作業の流れの中で\nどれだけ心地よく動くかです。',
    c3PdfClean: '良いデザインは見た目だけでなく、日々の作業の流れの中でどれだけ心地よく動くかです。',
    c3BtnUnwrap: '改行を整形',
    c3BtnRestore: '元に戻す',
    c3ComboChips: ['氏名', '電話', '法人番号', 'メール'],
    c4Badge: 'ローカル暗号化',
    c4Title: 'AES-256-GCM 保護、キーボード完結。',
    c4Kbd1: 'ポップオーバー',
    c4Kbd2: 'モード切替',
    c4Kbd3: '取り消し',
    c4Kbd4: '直接貼付',
    c4Kbd5: 'プレビュー'
  },
  download: {
    title: 'コピー＆ペーストを、心地よく。',
    btnDmg: 'macOS 版をダウンロード',
    altZip: 'ZIP',
    altGuide: 'インストール手順'
  },
  footer: {
    copy: '© 2026 SnugPaste'
  },
  modal: {
    installTitle: '初回起動とソースビルド',
    installP1: 'アプリケーションへ移動後、未確認の開発元警告が出た場合は右クリック→「開く」、または以下を実行：',
    installP2: 'ソースからローカルビルド：',
    copyBtn: 'コピー',
    copiedBtn: 'コピー済'
  }
};
