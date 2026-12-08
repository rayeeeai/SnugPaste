window.SNUGPASTE_I18N = window.SNUGPASTE_I18N || {};
window.SNUGPASTE_I18N['en'] = {
  htmlLang: 'en',
  metaTitle: 'SnugPaste — Native Paste Stack Clipboard for macOS',
  metaDesc: 'SnugPaste is a native macOS paste stack clipboard: sequential pasting, structural splitting, all-format Quick Look, Trash ⌘Z undo, and a live Rive desktop sheep.',
  brandPrimary: 'SnugPaste',
  brandSub: '',
  nav: {
    stack: 'Stack',
    split: 'Split',
    quicklook: 'Quick Look',
    pet: 'Sheep',
    features: 'Features',
    download: 'Download',
    themeLabel: 'Toggle appearance',
    githubLabel: 'GitHub Repository',
    langLabel: 'Select language'
  },
  hero: {
    titlePrefix: 'Copy in batches. ',
    titleAccent: 'Paste in sequence.',
    sub: 'A native paste-stack clipboard crafted for macOS.',
    ctaDownload: 'Download for macOS',
    ctaTry: 'Live Demo',
    ctaVideo: 'Watch Film'
  },
  stack: {
    title: 'Batch copy. Sequential paste. Full control.',
    sourceTitle: 'Sources',
    sourcePill: 'Click to Copy',
    policyLabel: 'Duplicates',
    policyMerge: 'Count ×N',
    policySeparate: 'Add New',
    policyDedupe: 'Ignore',
    customPlaceholder: 'Type to queue…',
    pushBtn: 'Add',
    panelTitle: 'Stack',
    orderLifo: 'LIFO',
    orderFifo: 'FIFO',
    targetTitle: 'Target',
    resetBtn: 'Reset',
    pasteBtnLabel: 'Paste Next',
    emptyTarget: 'Press ⌘V above to paste in order.',
    emptyStack: 'All pasted ✨ Click a sample or Reset.',
    countFmt: '{n} · ×{uses}',
    nextTag: 'Next',
    pastedPopped: 'Popped',
    pastedRemaining: '×{n} left',
    toastInit: 'Item #2 has ×2 uses—drag to reorder or press ⌘V.',
    toastMerged: 'Consecutive copy incremented to ×{n}.',
    toastDeduped: 'Consecutive duplicate ignored.',
    toastPushed: 'Queued “{text}” · {kind}',
    toastDec: 'Remaining pastes set to ×{n}.',
    toastRemoved: 'Removed from stack.',
    toastInc: 'Set to ×{n} consecutive pastes.',
    toastReordered: 'Moved “{text}” to #{pos}.',
    toastPastedKeep: 'Pasted “{text}” · ×{n} left.',
    toastPastedPop: 'Pasted “{text}” and advanced.',
    toastLifo: 'Switched to Stack (LIFO).',
    toastFifo: 'Switched to Queue (FIFO).',
    toastFromSplit: 'Queued {n} split cards!',
    samples: [
      'Alex Lin · Product Design',
      '+1 (408) 555-0194',
      'https://developer.apple.com/design',
      '#D4652A',
      'git status --short'
    ],
    initialStack: [
      { text: 'https://developer.apple.com/design', uses: 1 },
      { text: '+1 (408) 555-0194', uses: 2 },
      { text: 'Alex Lin · Product Design', uses: 1 }
    ]
  },
  kinds: {
    text: 'Text',
    link: 'Web',
    image: 'Image',
    color: 'Color',
    phone: 'Private',
    code: 'Code',
    file: 'File',
    email: 'Email'
  },
  split: {
    title: 'Headings, lists, symbols—split into clean cards.',
    ruleParagraph: 'Paragraphs',
    ruleSentence: 'Sentences',
    ruleLine: 'Lines',
    ruleTab: 'Columns',
    ruleCustom: 'Custom',
    delimLabel: 'Symbols:',
    delimPlaceholder: 'e.g. ;',
    delimAdd: 'Add',
    keepDelim: 'Keep symbol',
    sourceTitle: 'Source',
    resetSample: 'Reset',
    previewTitle: 'Split Output',
    sendToStack: 'Send to Stack ↑',
    countFmt: '{n} cards',
    emptyHint: 'Edit the text on the left to preview.',
    tagCode: 'Code',
    tagHeading: 'Heading',
    tagList: 'List',
    tagProse: 'Paragraph',
    tagSentence: 'Sentence',
    tagLine: 'Line',
    tagColumn: 'Column',
    tagCustomBy: 'On “{sym}”',
    tagTail: 'Tail',
    tagRaw: 'Raw',
    defaultDelimiters: ['.', '!', '?'],
    presets: [
      { label: '. ! ?', value: '.|!|?' },
      { label: ', ;', value: ',|;' },
      { label: '。！？', value: '。|！|？' }
    ],
    sampleText: `# 2026 SnugPaste Release Notes
Copy multiple details once and skip bouncing between windows! Your Paste Stack queues everything—press ⌘V to paste next. Need repeats? Set ×N effortlessly.
- Switch between LIFO Stack and FIFO Queue
  - Drag cards to customize paste order
  - Auto-increment on repeated copies
- Quiet Rive vector sheep at your desk
## Pre-Launch Checklist
1. Verify privacy masking and local encryption
2. Test multi-delimiter split and ⌘Z Trash undo`,
    sampleTab: 'Product\tLicense\tStatus\nSnugPaste\tFree Native\tShipped\nRive Sheep\tBuilt-in\tLive Vector'
  },
  ql: {
    title: 'All-format Quick Look. Instant ⌘Z Undo.',
    tabHistory: 'History',
    tabTrashFmt: 'Trash ({n})',
    policyNever: 'Never Empty',
    policy1d: 'After 1 Day',
    policy7d: 'After 7 Days',
    policy30d: 'After 30 Days',
    policyNoteNever: 'Manual only',
    policyNote1d: 'Kept 24h',
    policyNote7d: 'Kept 7d',
    policyNote30d: 'Kept 30d',
    undoBtn: '⌘Z Undo',
    undoBtnCount: '⌘Z ({n})',
    hintBar: 'Click preview · Shift select · ⌫ Trash · ⌘Z Undo',
    selectedFmt: '{n} selected',
    btnMoveTrash: 'Move to Trash',
    btnRestore: 'Restore',
    btnCancel: 'Cancel',
    spaceBadge: 'Space',
    emptyHistory: 'History empty—press ⌘Z to restore.',
    emptyTrash: 'Trash is empty ✨',
    qlEmptyBar: 'No Selection',
    qlEmptyHint: 'Select any item on the left to preview.',
    qlImageZoom: 'Zoom 1:1',
    qlImageFit: 'Fit View',
    qlColorBar: 'Color · {val}',
    qlColorName: 'Warm Apricot',
    qlPhoneBar: 'Privacy Shield',
    qlPhoneBadge: 'Phone · Masked',
    qlPhoneReveal: 'Reveal Full',
    qlPhoneHide: 'Mask Again',
    qlCodeBar: 'Code Preview',
    qlFilePageFmt: 'Page {n}',
    toastInit: 'Click rows to preview web, image, color, private data, code & files.',
    toastShiftSelect: 'Selected {n} items—press ⌫ to move to Trash.',
    toastMovedTrash: 'Moved {n} item(s) to Trash. Press ⌘Z to undo.',
    toastRestored: 'Restored {n} item(s) to History.',
    toastUndone: 'Undid “{label}”.',
    toastPolicy: 'Trash policy: {note}.',
    toastSpace: 'Refreshed Quick Look preview.',
    undoLabelDelete: 'Trash {n}',
    undoLabelRestore: 'Restore {n}',
    items: [
      {
        id: 'h-1', type: 'link', title: 'Apple Human Interface Guidelines',
        value: 'https://developer.apple.com/design/human-interface-guidelines',
        sub: 'Safari · Just now', icon: '🌐', iconBg: 'var(--blue-wash)',
        preview: {
          eyebrow: 'Apple Design',
          heading: 'Human Interface Guidelines',
          desc: 'Press Space to preview live web pages inline without leaving your workflow.',
          cards: [
            { title: 'Materials', body: 'Native translucency & depth' },
            { title: 'Direct Touch', body: 'Fluid drag & spring physics' },
            { title: 'Keyboard Flow', body: 'Shortcuts & instant Quick Look' }
          ]
        }
      },
      {
        id: 'h-2', type: 'image', title: 'Sheep-Studio-Artwork.png',
        value: 'Sheep-Studio-Artwork.png',
        src: './assets/pet-work.png',
        dimensions: '1024 × 1024',
        meta: 'PNG · 1024 × 1024 · Alpha',
        sub: 'Figma · 1m ago', icon: '🖼️', iconBg: 'var(--amber-wash)'
      },
      {
        id: 'h-3', type: 'color', title: '#D4652A', value: '#D4652A',
        sub: 'Figma · 2m ago', icon: '🎨', iconBg: 'var(--accent-wash)',
        rgb: 'rgb(212, 101, 42)', hsl: 'hsl(21°, 67%, 50%)', contrast: '4.6:1 AA'
      },
      {
        id: 'h-4', type: 'phone', title: '+1 (408) •••-0194', value: '+1 (408) 555-0194',
        sub: 'Contacts · 4m ago', icon: '🛡️', iconBg: 'var(--green-wash)'
      },
      {
        id: 'h-5', type: 'code', title: 'PasteTargetInspector.swift',
        lang: 'Swift',
        value: `// Guard stack pop when no editable cursor exists\nfunc preparePaste(source: String) -> PasteDecision {\n    guard let id = data.stack.last else { return .blocked }\n    if inspectTarget() == .notEditable { return .blocked }\n    return consumeAndStage(id)\n}`,
        sub: 'Xcode · 6m ago', icon: '⌘', iconBg: 'var(--purple-wash)'
      },
      {
        id: 'h-6', type: 'file', title: 'SnugPaste-Guide.pdf',
        fileMeta: 'PDF Document · 2 pages · 2.4 MB',
        sub: 'Finder · 10m ago', icon: '📄', iconBg: 'var(--red-wash)',
        pages: [
          {
            kicker: 'SnugPaste v1.1 · Page 1',
            heading: 'Sequential Paste Stack Workflow',
            body: 'Press ⌘C across sources to gather everything once, then press ⌘V repeatedly in your destination to paste in exact order.',
            bullets: [
              'Switch instantly between LIFO Stack and FIFO Queue',
              'Drag cards to reorder and configure ×N repeat paste counts',
              'Cursor guard prevents accidental stack pops without a text field'
            ]
          },
          {
            kicker: 'SnugPaste v1.1 · Page 2',
            heading: 'Native File Quick Look & Privacy',
            body: 'Built on native macOS Quick Look—press Space to inspect PDFs, images, code snippets, and masked data right inline.',
            bullets: [
              'AES-256-GCM local encryption backed by macOS Keychain',
              'Trash never auto-empties by default; restore anytime with ⌘Z'
            ]
          }
        ]
      }
    ]
  },
  pet: {
    title: 'A quiet little sheep at your desk.',
    badgeStack: 'Upright · Stack',
    badgeClassic: 'Droopy · Classic',
    hintStack: 'Double-click to switch · Click to wave',
    hintClassic: 'Double-click to switch · Click to wave',
    cardActionsTitle: 'Actions',
    engineLive: 'Live Rive',
    engineFallback: 'HD Preview',
    actWork: 'Work',
    actTea: 'Tea',
    actMusic: 'Music',
    actRead: 'Read',
    actWrite: 'Note',
    actBlink: 'Blink',
    actionLabels: {
      Work: 'Working', Tea: 'Sipping tea', Music: 'Listening',
      Read: 'Reading', Write: 'Taking a note', Blink: 'Blinking', Wake: 'Saying hi'
    },
    modeRowLabel: 'Ear Posture',
    modeStackBtn: 'Upright · Stack',
    modeClassicBtn: 'Droopy · Classic',
    cardScaleTitle: 'Vector Scale',
    cardIntervalTitle: 'Idle Interval & Layer',
    intervalFmt: '{n}s',
    layerFloating: 'Floating',
    layerDesktop: 'Desktop Only',
    menubarLabel: 'Menu Bar Icon'
  },
  bento: {
    title: 'Quiet restraint. Effortless speed.',
    c1Badge: '11-Kind Classifier',
    c1Title: 'Knows code—and casual chat.',
    c1ChatSample: 'please git clone this repo',
    c1PhoneSample: '+1 (408) •••-0194',
    c1MaskedBadge: 'Masked',
    c1InputPlaceholder: 'Type to test live…',
    c2Badge: 'Mode Isolation',
    c2Title: 'Classic clipboard stays untouched.',
    c2Label: 'Active Mode',
    c2StackBtn: 'Stack',
    c2ClassicBtn: 'Classic',
    c2SlotStack: 'Stack Top',
    c2SlotStackVal: 'Alex Lin · Product Design',
    c2SlotClassic: 'System Board',
    c2SlotClassicVal: 'Q4_Pricing_Final.xlsx',
    c3Badge: 'Power Actions',
    c3Title: 'Fix PDF breaks. Fire form combos.',
    c3PdfRaw: 'Good design is not just how it\nlooks, but how calmly it works\nin your daily flow.',
    c3PdfClean: 'Good design is not just how it looks, but how calmly it works in your daily flow.',
    c3BtnUnwrap: 'Fix Breaks',
    c3BtnRestore: 'Restore',
    c3ComboChips: ['Name', 'Phone', 'Tax ID', 'Email'],
    c4Badge: 'Local Vault',
    c4Title: 'AES-256-GCM encrypted. Keyboard-first.',
    c4Kbd1: 'Popover',
    c4Kbd2: 'Mode',
    c4Kbd3: 'Undo',
    c4Kbd4: 'Paste',
    c4Kbd5: 'Quick Look'
  },
  download: {
    title: 'Copy and paste, in sync.',
    btnDmg: 'Download for macOS',
    altZip: 'ZIP',
    altGuide: 'Install Guide'
  },
  footer: {
    copy: '© 2026 SnugPaste'
  },
  modal: {
    installTitle: 'First Launch & Source Build',
    installP1: 'After dragging into Applications, if macOS warns about an unidentified developer, right-click → Open or run:',
    installP2: 'Or build from source locally:',
    copyBtn: 'Copy',
    copiedBtn: 'Copied'
  }
};
