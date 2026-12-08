window.SNUGPASTE_I18N = window.SNUGPASTE_I18N || {};
window.SNUGPASTE_I18N['ko'] = {
  htmlLang: 'ko',
  metaTitle: 'SnugPaste — macOS용 붙여넣기 스택 클립보드',
  metaDesc: 'SnugPaste는 macOS 네이티브 붙여넣기 스택 클립보드입니다. 순서대로 붙여넣기, 스마트 분할, 전체 형식 훑어보기, 휴지통 ⌘Z 실행 취소, Rive 데스크톱 양을 제공합니다.',
  brandPrimary: 'SnugPaste',
  brandSub: '',
  nav: {
    stack: '스택',
    split: '분할',
    quicklook: '훑어보기',
    pet: '데스크 양',
    features: '기능',
    download: '다운로드',
    themeLabel: '화면 모드 전환',
    githubLabel: 'GitHub 저장소',
    langLabel: '언어 선택'
  },
  hero: {
    titlePrefix: '한 번에 복사, ',
    titleAccent: '순서대로 붙여넣기.',
    sub: 'macOS를 위해 다듬은 붙여넣기 스택 클립보드.',
    ctaDownload: 'macOS용 다운로드',
    ctaTry: '체험하기',
    ctaVideo: '소개 영상'
  },
  stack: {
    title: '연속 복사, 연속 붙여넣기. 순서는 내 마음대로.',
    sourceTitle: '복사 항목',
    sourcePill: '클릭해 추가',
    policyLabel: '중복 처리',
    policyMerge: '횟수 +1',
    policySeparate: '별도 추가',
    policyDedupe: '무시',
    customPlaceholder: '항목 입력…',
    pushBtn: '추가',
    panelTitle: '스택',
    orderLifo: 'LIFO',
    orderFifo: 'FIFO',
    targetTitle: '대상 문서',
    resetBtn: '초기화',
    pasteBtnLabel: '다음 붙여넣기',
    emptyTarget: '위의 ⌘V를 눌러 순서대로 붙여넣어 보세요.',
    emptyStack: '모두 완료 ✨ 왼쪽 항목이나 초기화로 다시 체험하세요.',
    countFmt: '{n}개 · ×{uses}',
    nextTag: '다음',
    pastedPopped: '완료',
    pastedRemaining: '남음 ×{n}',
    toastInit: '2번 항목은 ×2 설정됨. 드래그 정렬이나 ⌘V를 눌러보세요.',
    toastMerged: '연속 복사로 ×{n}회로 누적됨.',
    toastDeduped: '연속 중복이 무시되었습니다.',
    toastPushed: '추가됨 「{text}」· {kind}',
    toastDec: '붙여넣기 횟수 ×{n}로 조정.',
    toastRemoved: '스택에서 제거되었습니다.',
    toastInc: '연속 ×{n}회 붙여넣기 설정.',
    toastReordered: '「{text}」 항목이 {pos}번으로 이동.',
    toastPastedKeep: '붙여넣음 「{text}」· ×{n} 남음.',
    toastPastedPop: '붙여넣음 「{text}」· 다음으로 이동.',
    toastLifo: 'LIFO(최신순)로 전환됨.',
    toastFifo: 'FIFO(복사순)로 전환됨.',
    toastFromSplit: '분할된 {n}개 카드를 스택에 담았습니다!',
    samples: [
      '김서연 · 프로덕트 디자인',
      '010-1234-5678',
      'https://developer.apple.com/design',
      '#D4652A',
      'git status --short'
    ],
    initialStack: [
      { text: 'https://developer.apple.com/design', uses: 1 },
      { text: '010-1234-5678', uses: 2 },
      { text: '김서연 · 프로덕트 디자인', uses: 1 }
    ]
  },
  kinds: {
    text: '텍스트',
    link: '웹',
    image: '이미지',
    color: '색상',
    phone: '보호',
    code: '코드',
    file: '파일',
    email: '이메일'
  },
  split: {
    title: '제목·목록·기호도 한 번에 깔끔하게 분할.',
    ruleParagraph: '문단별',
    ruleSentence: '문장별',
    ruleLine: '줄별',
    ruleTab: '표 열별',
    ruleCustom: '사용자 기호',
    delimLabel: '분할 기호:',
    delimPlaceholder: '예: ;',
    delimAdd: '추가',
    keepDelim: '기호 유지',
    sourceTitle: '원문',
    resetSample: '예시 복원',
    previewTitle: '분할 결과',
    sendToStack: '스택으로 보내기 ↑',
    countFmt: '{n}개',
    emptyHint: '왼쪽에 입력하면 실시간으로 분할됩니다.',
    tagCode: '코드',
    tagHeading: '제목',
    tagList: '목록',
    tagProse: '문단',
    tagSentence: '문장',
    tagLine: '줄',
    tagColumn: '열',
    tagCustomBy: '「{sym}」',
    tagTail: '끝부분',
    tagRaw: '원문',
    defaultDelimiters: ['.', '!', '?'],
    presets: [
      { label: '. ! ?', value: '.|!|?' },
      { label: ', ;', value: ',|;' },
      { label: '。！？', value: '。|！|？' }
    ],
    sampleText: `# 2026 SnugPaste 릴리스 노트
여러 항목을 한 번에 복사하면 창을 오갈 필요가 없습니다! 스택이 순서대로 대기하고 ⌘V를 누를 때마다 다음 항목이 붙습니다. 반복이 필요하면 ×N 횟수를 지정하세요.
- LIFO와 FIFO 모드 즉시 전환
  - 드래그로 붙여넣기 순서 자유 변경
  - 연속 복사 시 붙여넣기 횟수 자동 누적
- 화면 구석에서 함께하는 Rive 벡터 양
## 출시 전 확인
1. 개인정보 마스킹 및 로컬 암호화 점검
2. 다중 기호 분할과 휴지통 ⌘Z 실행 취소 확인`,
    sampleTab: '제품명\t방식\t상태\nSnugPaste\t무료 네이티브\t출시됨\nRive 양\t내장\t실시간 벡터'
  },
  ql: {
    title: '전체 형식 훑어보기, 실수도 ⌘Z로 즉시 복원.',
    tabHistory: '기록',
    tabTrashFmt: '휴지통 ({n})',
    policyNever: '자동 비우기 끔',
    policy1d: '1일 후 비우기',
    policy7d: '7일 후 비우기',
    policy30d: '30일 후 비우기',
    policyNoteNever: '수동만',
    policyNote1d: '24시간 보관',
    policyNote7d: '7일 보관',
    policyNote30d: '30일 보관',
    undoBtn: '⌘Z 취소',
    undoBtnCount: '⌘Z ({n})',
    hintBar: '클릭 미리보기 · Shift 다중선택 · ⌫ 삭제 · ⌘Z 취소',
    selectedFmt: '{n}개 선택',
    btnMoveTrash: '휴지통으로',
    btnRestore: '복원',
    btnCancel: '취소',
    spaceBadge: 'Space',
    emptyHistory: '기록이 비었습니다. ⌘Z로 복원하세요.',
    emptyTrash: '휴지통이 비었습니다 ✨',
    qlEmptyBar: '선택 없음',
    qlEmptyHint: '왼쪽 항목을 선택해 미리보세요.',
    qlImageZoom: '1:1 확대',
    qlImageFit: '화면 맞춤',
    qlColorBar: '색상 · {val}',
    qlColorName: '웜 애프리콧',
    qlPhoneBar: '개인정보 보호',
    qlPhoneBadge: '전화번호 · 마스킹됨',
    qlPhoneReveal: '원본 보기',
    qlPhoneHide: '다시 가리기',
    qlCodeBar: '코드 미리보기',
    qlFilePageFmt: '{n}페이지',
    toastInit: '웹·이미지·색상·개인정보·코드·파일 미리보기를 클릭해 보세요.',
    toastShiftSelect: '{n}개 선택됨. ⌫로 휴지통 이동.',
    toastMovedTrash: '{n}개를 휴지통으로 이동. ⌘Z로 되돌릴 수 있습니다.',
    toastRestored: '{n}개를 기록으로 복원했습니다.',
    toastUndone: '「{label}」 실행 취소됨.',
    toastPolicy: '휴지통 정책: {note}.',
    toastSpace: '훑어보기를 새로 고쳤습니다.',
    undoLabelDelete: '{n}개 삭제',
    undoLabelRestore: '{n}개 복원',
    items: [
      {
        id: 'h-1', type: 'link', title: 'Apple Human Interface Guidelines',
        value: 'https://developer.apple.com/design/human-interface-guidelines',
        sub: 'Safari · 방금 전', icon: '🌐', iconBg: 'var(--blue-wash)',
        preview: {
          eyebrow: 'Apple Design',
          heading: 'Human Interface Guidelines',
          desc: '브라우저를 열지 않고도 Space 키로 웹페이지를 즉시 미리 볼 수 있습니다.',
          cards: [
            { title: '네이티브 질감', body: '섬세한 반투명과 깊이감' },
            { title: '직관적 조작', body: '부드러운 드래그와 탄성 반응' },
            { title: '키보드 중심', body: '단축키와 즉시 훑어보기' }
          ]
        }
      },
      {
        id: 'h-2', type: 'image', title: 'Sheep-Studio-Artwork.png',
        value: 'Sheep-Studio-Artwork.png',
        src: './assets/pet-work.png',
        dimensions: '1024 × 1024',
        meta: 'PNG · 1024 × 1024 · 투명 배경',
        sub: 'Figma · 1분 전', icon: '🖼️', iconBg: 'var(--amber-wash)'
      },
      {
        id: 'h-3', type: 'color', title: '#D4652A', value: '#D4652A',
        sub: 'Figma · 2분 전', icon: '🎨', iconBg: 'var(--accent-wash)',
        rgb: 'rgb(212, 101, 42)', hsl: 'hsl(21°, 67%, 50%)', contrast: '4.6:1 AA'
      },
      {
        id: 'h-4', type: 'phone', title: '010-••••-5678', value: '010-1234-5678',
        sub: '연락처 · 4분 전', icon: '🛡️', iconBg: 'var(--green-wash)'
      },
      {
        id: 'h-5', type: 'code', title: 'PasteTargetInspector.swift',
        lang: 'Swift',
        value: `// Guard stack pop when no editable cursor exists\nfunc preparePaste(source: String) -> PasteDecision {\n    guard let id = data.stack.last else { return .blocked }\n    if inspectTarget() == .notEditable { return .blocked }\n    return consumeAndStage(id)\n}`,
        sub: 'Xcode · 6분 전', icon: '⌘', iconBg: 'var(--purple-wash)'
      },
      {
        id: 'h-6', type: 'file', title: 'SnugPaste-Guide.pdf',
        fileMeta: 'PDF 문서 · 2페이지 · 2.4 MB',
        sub: 'Finder · 10분 전', icon: '📄', iconBg: 'var(--red-wash)',
        pages: [
          {
            kicker: 'SnugPaste v1.1 · 1페이지',
            heading: '붙여넣기 스택 워크플로우',
            body: '⌘C로 여러 항목을 한 번에 모으고, 입력할 곳에서 ⌘V만 눌러 순서대로 붙여넣으세요.',
            bullets: [
              'LIFO / FIFO 순서를 원클릭으로 전환',
              '드래그 정렬 및 항목별 ×N 반복 횟수 지정 지원',
              '입력 커서가 없으면 스택 맨 위 항목을 안전하게 유지'
            ]
          },
          {
            kicker: 'SnugPaste v1.1 · 2페이지',
            heading: '네이티브 파일 훑어보기 및 보안',
            body: 'macOS 기본 Quick Look을 내장해 PDF·이미지·코드·민감 정보를 Space로 바로 확인합니다.',
            bullets: [
              'macOS 키체인 기반 AES-256-GCM 로컬 암호화',
              '휴지통 기본 수동 보관, ⌘Z로 언제든 즉시 복원'
            ]
          }
        ]
      }
    ]
  },
  pet: {
    title: '화면 구석, 조용한 데스크 양.',
    badgeStack: '쫑긋 귀 · 스택',
    badgeClassic: '처진 귀 · 클래식',
    hintStack: '더블클릭으로 전환 · 클릭해 인사',
    hintClassic: '더블클릭으로 전환 · 클릭해 인사',
    cardActionsTitle: '동작',
    engineLive: 'Rive 실시간',
    engineFallback: 'HD 미리보기',
    actWork: '업무',
    actTea: '차 마시기',
    actMusic: '음악',
    actRead: '독서',
    actWrite: '메모',
    actBlink: '깜빡임',
    actionLabels: {
      Work: '업무 중', Tea: '차 마시는 중', Music: '음악 감상 중',
      Read: '독서 중', Write: '메모 작성 중', Blink: '깜빡깜빡', Wake: '반갑게 인사'
    },
    modeRowLabel: '귀 자세',
    modeStackBtn: '쫑긋 · 스택',
    modeClassicBtn: '처진 · 클래식',
    cardScaleTitle: '벡터 크기',
    cardIntervalTitle: '대기 간격 & 레이어',
    intervalFmt: '{n}초',
    layerFloating: '항상 위',
    layerDesktop: '데스크톱만',
    menubarLabel: '메뉴 막대 아이콘'
  },
  bento: {
    title: '보이지 않는 절제, 손끝의 쾌적함.',
    c1Badge: '11종 자동 분류',
    c1Title: '코드도 일상 대화도 정확하게 구분.',
    c1ChatSample: '이 저장소 git clone 해줘',
    c1PhoneSample: '010-••••-5678',
    c1MaskedBadge: '마스킹됨',
    c1InputPlaceholder: '입력해 실시간 분류 테스트…',
    c2Badge: '완벽한 격리',
    c2Title: '클래식으로 돌아가도 원래 클립보드 그대로.',
    c2Label: '현재 모드',
    c2StackBtn: '스택',
    c2ClassicBtn: '클래식',
    c2SlotStack: '스택 맨 위',
    c2SlotStackVal: '김서연 · 디자인팀',
    c2SlotClassic: '원래 보드',
    c2SlotClassicVal: 'Q4_최종견적서.xlsx',
    c3Badge: '생산성 동작',
    c3Title: 'PDF 줄바꿈 정리 & 양식 콤보 입력.',
    c3PdfRaw: '좋은 디자인은 외형뿐 아니라\n매일의 작업 흐름 속에서\n얼마나 자연스럽게 작동하는가입니다.',
    c3PdfClean: '좋은 디자인은 외형뿐 아니라 매일의 작업 흐름 속에서 얼마나 자연스럽게 작동하는가입니다.',
    c3BtnUnwrap: '줄바꿈 정리',
    c3BtnRestore: '원래대로',
    c3ComboChips: ['이름', '전화', '사업자번호', '이메일'],
    c4Badge: '로컬 암호화',
    c4Title: 'AES-256-GCM 보호, 키보드 중심 조작.',
    c4Kbd1: '팝오버',
    c4Kbd2: '모드 전환',
    c4Kbd3: '실행 취소',
    c4Kbd4: '바로 붙이기',
    c4Kbd5: '훑어보기'
  },
  download: {
    title: '복사와 붙여넣기, 완벽한 호흡.',
    btnDmg: 'macOS용 다운로드',
    altZip: 'ZIP',
    altGuide: '설치 안내'
  },
  footer: {
    copy: '© 2026 SnugPaste'
  },
  modal: {
    installTitle: '최초 실행 및 소스 빌드',
    installP1: '응용 프로그램으로 옮긴 후 확인되지 않은 개발자 경고가 뜨면 우클릭 → 열기 또는 다음을 실행하세요:',
    installP2: '또는 소스에서 직접 빌드:',
    copyBtn: '복사',
    copiedBtn: '복사됨'
  }
};
