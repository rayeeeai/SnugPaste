'use strict';

(() => {
  /* ========================================================================
     0. Internationalization Engine (5 Separated Regional Packs)
     ======================================================================== */
  const PACKS = window.SNUGPASTE_I18N || {};
  const SUPPORTED_LANGS = ['zh-Hans', 'zh-Hant', 'en', 'ja', 'ko'];
  const langSelectEl = document.getElementById('lang-select');
  const metaDescEl = document.getElementById('meta-desc');

  function normalizeLang(raw) {
    if (!raw) return null;
    const low = String(raw).toLowerCase();
    if (low === 'zh-hant' || low.startsWith('zh-tw') || low.startsWith('zh-hk') || low.startsWith('zh-mo') || low.includes('hant')) return 'zh-Hant';
    if (low.startsWith('zh')) return 'zh-Hans';
    if (low.startsWith('ja')) return 'ja';
    if (low.startsWith('ko')) return 'ko';
    if (low.startsWith('en')) return 'en';
    return null;
  }

  function detectInitialLang() {
    try {
      const urlParam = new URLSearchParams(window.location.search).get('lang');
      const fromUrl = normalizeLang(urlParam);
      if (fromUrl && PACKS[fromUrl]) return fromUrl;
    } catch {}
    try {
      const saved = normalizeLang(localStorage.getItem('snugpaste-lang'));
      if (saved && PACKS[saved]) return saved;
    } catch {}
    const browserList = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language];
    for (const candidate of browserList) {
      const norm = normalizeLang(candidate);
      if (norm && PACKS[norm]) return norm;
    }
    return 'zh-Hans';
  }

  let currentLang = detectInitialLang();

  function pack() {
    return PACKS[currentLang] || PACKS['zh-Hans'];
  }

  function lookup(path) {
    const parts = path.split('.');
    let node = pack();
    for (const p of parts) {
      if (node && Object.prototype.hasOwnProperty.call(node, p)) node = node[p];
      else return undefined;
    }
    return node;
  }

  function t(path, vars) {
    let val = lookup(path);
    if (typeof val !== 'string') return '';
    if (vars) {
      for (const [k, v] of Object.entries(vars)) {
        val = val.replaceAll(`{${k}}`, String(v));
      }
    }
    return val;
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  /* ========================================================================
     1. Theme Switcher (Apple Light / Dark Material Persistence)
     ======================================================================== */
  const htmlEl = document.documentElement;
  const themeBtn = document.getElementById('theme-toggle');
  const sunIcon = document.getElementById('theme-icon-sun');
  const moonIcon = document.getElementById('theme-icon-moon');

  function applyTheme(theme) {
    htmlEl.setAttribute('data-theme', theme);
    const isDark = theme === 'dark';
    sunIcon?.classList.toggle('hidden', !isDark);
    moonIcon?.classList.toggle('hidden', isDark);
  }

  const savedTheme = (() => {
    try { return localStorage.getItem('snugpaste-theme'); } catch { return null; }
  })();
  const initialTheme = savedTheme || (window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
  applyTheme(initialTheme);

  themeBtn?.addEventListener('click', () => {
    const next = htmlEl.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    applyTheme(next);
    try { localStorage.setItem('snugpaste-theme', next); } catch {}
  });

  /* ========================================================================
     2. Hero 3D Tilt, Scroll Reveal, Nav Scroll-Spy & Bento Specular Glow
     ======================================================================== */
  const heroIcon = document.getElementById('hero-icon');
  const heroWrap = heroIcon?.parentElement;
  if (heroWrap && heroIcon) {
    heroWrap.addEventListener('mousemove', (e) => {
      const rect = heroWrap.getBoundingClientRect();
      const nx = (e.clientX - rect.left) / rect.width - 0.5;
      const ny = (e.clientY - rect.top) / rect.height - 0.5;
      heroIcon.style.transform = `rotateY(${(nx * 18).toFixed(2)}deg) rotateX(${(-ny * 18).toFixed(2)}deg) scale(1.04)`;
    });
    heroWrap.addEventListener('mouseleave', () => {
      heroIcon.style.transform = '';
    });
  }

  const revealEls = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('in-view');
          io.unobserve(entry.target);
        }
      });
    }, { threshold: 0.12, rootMargin: '0px 0px -30px 0px' });
    revealEls.forEach((el) => io.observe(el));
  } else {
    revealEls.forEach((el) => el.classList.add('in-view'));
  }

  const navLinks = Array.from(document.querySelectorAll('.nav-links a'));
  const navSections = navLinks
    .map((a) => document.querySelector(a.getAttribute('href')))
    .filter(Boolean);

  if (navSections.length && 'IntersectionObserver' in window) {
    const spy = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        const id = `#${entry.target.id}`;
        navLinks.forEach((a) => a.classList.toggle('active', a.getAttribute('href') === id));
      });
    }, { rootMargin: '-35% 0px -55% 0px' });
    navSections.forEach((sec) => spy.observe(sec));
  }

  document.querySelectorAll('.bento-card').forEach((card) => {
    card.addEventListener('mousemove', (e) => {
      const r = card.getBoundingClientRect();
      card.style.setProperty('--mx', `${e.clientX - r.left}px`);
      card.style.setProperty('--my', `${e.clientY - r.top}px`);
    });
  });

  /* ========================================================================
     3. Smart Content Classifier (Multi-Region Phone + Chat Guard)
     ======================================================================== */
  function classifyContent(raw) {
    const text = raw.trim();
    if (!text) return { key: 'text', label: t('kinds.text'), cls: 'kind-text', mono: false };

    if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(text) || /^(rgb|hsl)a?\([^)]+\)$/i.test(text)) {
      return { key: 'color', label: t('kinds.color'), cls: 'kind-color', swatch: text, mono: true };
    }
    if (/^https?:\/\/\S+$/i.test(text)) {
      return { key: 'link', label: t('kinds.link'), cls: 'kind-link', mono: false };
    }
    if (/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(text)) {
      return { key: 'email', label: t('kinds.email'), cls: 'kind-email', mono: false };
    }

    // Multi-region mobile phone detection (CN, TW, US, JP, KR)
    const compactPhone = text.replace(/[\s\-()]/g, '');
    if (/^(\+?86)?1[3-9]\d{9}$/.test(compactPhone)) {
      const d = compactPhone.slice(-11);
      return { key: 'phone', label: t('kinds.phone'), cls: 'kind-phone', mono: true, masked: `${d.slice(0, 3)} •••• ${d.slice(7)}` };
    }
    if (/^09\d{8}$/.test(compactPhone)) {
      return { key: 'phone', label: t('kinds.phone'), cls: 'kind-phone', mono: true, masked: `${compactPhone.slice(0, 4)} ••• ${compactPhone.slice(7)}` };
    }
    if (/^(\+?1)?\d{10}$/.test(compactPhone) && /[()-]/.test(text)) {
      const d = compactPhone.slice(-10);
      return { key: 'phone', label: t('kinds.phone'), cls: 'kind-phone', mono: true, masked: `+1 (${d.slice(0, 3)}) •••-${d.slice(6)}` };
    }
    if (/^(0[789]0|010)\d{8}$/.test(compactPhone)) {
      return { key: 'phone', label: t('kinds.phone'), cls: 'kind-phone', mono: true, masked: `${compactPhone.slice(0, 3)}-••••-${compactPhone.slice(7)}` };
    }

    // Code detection with CJK / Japanese / Korean / English chat-sentence guard
    const cjkOrKanaOrHangul = text.match(/[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7af]/g) || [];
    const hasHardCodeSyntax = /[{}();=>]|&&|\|\||^\s*(func|const|let|var|class|struct|import|def|SELECT|curl)\s+\S/m.test(text);
    const hasCliPrefix = /^(git|swift|npm|pnpm|yarn|docker|kubectl|python3?|pip|brew|ssh|cd|ls|rm|cp|mv|mkdir|open|\.\/)\s+[\w./-]+/i.test(text);
    const isCasualChat = cjkOrKanaOrHangul.length >= 2 && !/[{}=;<>|&]/.test(text) && !text.includes('\n');
    const isEnglishChat = /^(please|could you|can you|let's|don't forget to|remember to)\s+/i.test(text) && !/[{}=;<>|&]/.test(text);

    if (!isCasualChat && !isEnglishChat && (hasHardCodeSyntax || (hasCliPrefix && cjkOrKanaOrHangul.length === 0))) {
      return { key: 'code', label: t('kinds.code'), cls: 'kind-code', mono: true };
    }

    return { key: 'text', label: t('kinds.text'), cls: 'kind-text', mono: false };
  }

  /* ========================================================================
     4. Demo 1: Live Interactive Stack Playground
     ======================================================================== */
  const sourceChipsEl = document.getElementById('source-chips');
  const stackListEl = document.getElementById('stack-list');
  const stackCountEl = document.getElementById('stack-count');
  const stackToastEl = document.getElementById('stack-toast');
  const pastedOutputEl = document.getElementById('pasted-output');
  const pasteBtn = document.getElementById('paste-btn');
  const orderLifoBtn = document.getElementById('order-lifo');
  const orderFifoBtn = document.getElementById('order-fifo');
  const dupPolicySelect = document.getElementById('dup-policy');
  const customCopyForm = document.getElementById('custom-copy-form');
  const customCopyInput = document.getElementById('custom-copy-input');
  const stackResetBtn = document.getElementById('stack-reset');

  let stackIdSeq = 1;
  let stackOrder = 'lifo';
  let stackItems = [];
  let pastedItems = [];
  let dragSourceId = null;

  function makeStackItem(text, uses = 1) {
    return {
      id: `s-${stackIdSeq++}`,
      text,
      uses,
      kind: classifyContent(text),
      fresh: true
    };
  }

  function renderSourceChips() {
    if (!sourceChipsEl) return;
    const samples = pack().stack.samples || [];
    sourceChipsEl.innerHTML = samples.map((sample) => `
      <button class="source-chip" type="button" data-copy="${escapeHtml(sample)}">
        <span class="source-chip-text">${escapeHtml(sample)}</span>
        <span class="source-chip-kbd">⌘C</span>
      </button>
    `).join('');
    sourceChipsEl.querySelectorAll('.source-chip').forEach((chip) => {
      chip.addEventListener('click', () => pushToStack(chip.dataset.copy || ''));
    });
  }

  function resetStackDemo() {
    const defaults = pack().stack.initialStack || [];
    stackItems = defaults.map((entry) => makeStackItem(entry.text, entry.uses));
    stackItems.forEach((item) => { item.fresh = false; });
    pastedItems = [];
    setStackToast(t('stack.toastInit'));
    renderSourceChips();
    renderStack();
    renderPasted();
  }

  function setStackToast(msg) {
    if (stackToastEl) stackToastEl.innerHTML = `<span>${escapeHtml(msg)}</span>`;
  }

  function pushToStack(rawText, silent = false) {
    const text = rawText.trim();
    if (!text) return;
    const policy = dupPolicySelect?.value || 'merge';
    const newestIdx = stackOrder === 'lifo' ? 0 : stackItems.length - 1;
    const newest = stackItems[newestIdx];

    if (newest && newest.text === text) {
      if (policy === 'merge') {
        newest.uses = Math.min(99, newest.uses + 1);
        newest.fresh = true;
        if (!silent) setStackToast(t('stack.toastMerged', { n: newest.uses }));
        renderStack();
        return;
      }
      if (policy === 'dedupe') {
        if (!silent) setStackToast(t('stack.toastDeduped'));
        return;
      }
    }

    const item = makeStackItem(text, 1);
    if (stackOrder === 'lifo') stackItems.unshift(item);
    else stackItems.push(item);
    const short = text.slice(0, 26) + (text.length > 26 ? '…' : '');
    if (!silent) setStackToast(t('stack.toastPushed', { text: short, kind: item.kind.label }));
    renderStack();
  }

  function renderStack() {
    if (!stackListEl) return;
    const totalUses = stackItems.reduce((sum, i) => sum + i.uses, 0);
    if (stackCountEl) {
      stackCountEl.textContent = t('stack.countFmt', { n: stackItems.length, uses: totalUses });
    }
    if (pasteBtn) pasteBtn.disabled = stackItems.length === 0;

    if (stackItems.length === 0) {
      stackListEl.innerHTML = `<div class="empty-hint">${t('stack.emptyStack')}</div>`;
      return;
    }

    stackListEl.innerHTML = stackItems.map((item, idx) => {
      item.kind = classifyContent(item.text);
      const isTop = idx === 0;
      const displayTitle = item.kind.masked || item.text;
      const swatchHtml = item.kind.swatch
        ? `<span class="kind-swatch" style="background:${escapeHtml(item.kind.swatch)}"></span>`
        : '';
      return `
        <div class="stack-card ${isTop ? 'is-top' : ''} ${item.fresh ? 'pop-enter' : ''}" draggable="true" data-id="${item.id}">
          <div class="order-dot">${idx + 1}</div>
          <div class="stack-card-body">
            <div class="stack-card-title ${item.kind.mono ? 'is-mono' : ''}" title="${escapeHtml(item.text)}">${escapeHtml(displayTitle)}</div>
            <div class="stack-card-meta">
              <span class="kind-badge ${item.kind.cls}">${swatchHtml}${escapeHtml(item.kind.label)}</span>
              ${isTop ? `<span class="top-tag">${escapeHtml(t('stack.nextTag'))}</span>` : ''}
            </div>
          </div>
          <div class="uses-stepper">
            <button type="button" class="js-step-dec" data-id="${item.id}" aria-label="-">−</button>
            <span class="uses-count">×${item.uses}</span>
            <button type="button" class="js-step-inc" data-id="${item.id}" aria-label="+">+</button>
          </div>
          <span class="drag-handle" aria-hidden="true">≡</span>
        </div>
      `;
    }).join('');

    stackItems.forEach((item) => { item.fresh = false; });

    stackListEl.querySelectorAll('.js-step-dec').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const item = stackItems.find((x) => x.id === btn.dataset.id);
        if (!item) return;
        if (item.uses > 1) {
          item.uses -= 1;
          setStackToast(t('stack.toastDec', { n: item.uses }));
        } else {
          stackItems = stackItems.filter((x) => x.id !== item.id);
          setStackToast(t('stack.toastRemoved'));
        }
        renderStack();
      });
    });

    stackListEl.querySelectorAll('.js-step-inc').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const item = stackItems.find((x) => x.id === btn.dataset.id);
        if (!item) return;
        item.uses = Math.min(99, item.uses + 1);
        setStackToast(t('stack.toastInc', { n: item.uses }));
        renderStack();
      });
    });

    stackListEl.querySelectorAll('.stack-card').forEach((card) => {
      card.addEventListener('dragstart', (e) => {
        dragSourceId = card.dataset.id;
        card.classList.add('dragging');
        if (e.dataTransfer) {
          e.dataTransfer.effectAllowed = 'move';
          e.dataTransfer.setData('text/plain', dragSourceId);
        }
      });
      card.addEventListener('dragend', () => {
        dragSourceId = null;
        card.classList.remove('dragging');
        stackListEl.querySelectorAll('.drag-over').forEach((el) => el.classList.remove('drag-over'));
      });
      card.addEventListener('dragover', (e) => {
        e.preventDefault();
        if (card.dataset.id !== dragSourceId) card.classList.add('drag-over');
      });
      card.addEventListener('dragleave', () => card.classList.remove('drag-over'));
      card.addEventListener('drop', (e) => {
        e.preventDefault();
        card.classList.remove('drag-over');
        const targetId = card.dataset.id;
        if (!dragSourceId || dragSourceId === targetId) return;
        const fromIdx = stackItems.findIndex((x) => x.id === dragSourceId);
        const toIdx = stackItems.findIndex((x) => x.id === targetId);
        if (fromIdx < 0 || toIdx < 0) return;
        const [moved] = stackItems.splice(fromIdx, 1);
        stackItems.splice(toIdx, 0, moved);
        setStackToast(t('stack.toastReordered', { text: moved.text.slice(0, 18), pos: toIdx + 1 }));
        renderStack();
      });
    });
  }

  function renderPasted() {
    if (!pastedOutputEl) return;
    if (pastedItems.length === 0) {
      pastedOutputEl.innerHTML = `<div class="empty-hint">${t('stack.emptyTarget')}</div>`;
      return;
    }
    pastedOutputEl.innerHTML = pastedItems.slice(0, 6).map((entry) => `
      <div class="pasted-item">
        <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(entry.display)}</span>
        <span class="pasted-badge">${escapeHtml(entry.remaining > 0 ? t('stack.pastedRemaining', { n: entry.remaining }) : t('stack.pastedPopped'))}</span>
      </div>
    `).join('');
  }

  function triggerPaste() {
    if (stackItems.length === 0) return;
    const head = stackItems[0];
    let remaining = 0;
    if (head.uses > 1) {
      head.uses -= 1;
      remaining = head.uses;
      setStackToast(t('stack.toastPastedKeep', { text: head.text.slice(0, 22), n: head.uses }));
    } else {
      stackItems.shift();
      setStackToast(t('stack.toastPastedPop', { text: head.text.slice(0, 22) }));
    }
    pastedItems.unshift({
      display: head.kind.masked || head.text,
      remaining
    });
    pasteBtn?.classList.add('pressed');
    setTimeout(() => pasteBtn?.classList.remove('pressed'), 120);
    renderStack();
    renderPasted();
  }

  customCopyForm?.addEventListener('submit', (e) => {
    e.preventDefault();
    if (!customCopyInput) return;
    pushToStack(customCopyInput.value);
    customCopyInput.value = '';
  });

  orderLifoBtn?.addEventListener('click', () => {
    if (stackOrder === 'lifo') return;
    stackOrder = 'lifo';
    stackItems.reverse();
    orderLifoBtn.classList.add('active');
    orderLifoBtn.setAttribute('aria-selected', 'true');
    orderFifoBtn?.classList.remove('active');
    orderFifoBtn?.setAttribute('aria-selected', 'false');
    setStackToast(t('stack.toastLifo'));
    renderStack();
  });

  orderFifoBtn?.addEventListener('click', () => {
    if (stackOrder === 'fifo') return;
    stackOrder = 'fifo';
    stackItems.reverse();
    orderFifoBtn.classList.add('active');
    orderFifoBtn.setAttribute('aria-selected', 'true');
    orderLifoBtn?.classList.remove('active');
    orderLifoBtn?.setAttribute('aria-selected', 'false');
    setStackToast(t('stack.toastFifo'));
    renderStack();
  });

  pasteBtn?.addEventListener('click', triggerPaste);
  stackResetBtn?.addEventListener('click', resetStackDemo);

  /* ========================================================================
     5. Demo 2: Smart Structural Split Lab
     ======================================================================== */
  const splitSourceEl = document.getElementById('split-source');
  const splitResultsEl = document.getElementById('split-results');
  const splitCountEl = document.getElementById('split-count');
  const customDelimBar = document.getElementById('custom-delim-bar');
  const delimTagsEl = document.getElementById('delim-tags');
  const delimPresetsEl = document.getElementById('delim-presets');
  const delimInputEl = document.getElementById('delim-input');
  const delimAddBtn = document.getElementById('delim-add-btn');
  const keepDelimCheckbox = document.getElementById('keep-delim-checkbox');
  const splitResetBtn = document.getElementById('split-reset-sample');
  const sendSplitBtn = document.getElementById('send-split-to-stack');

  let activeSplitRule = 'paragraph';
  let customDelimiters = [...(pack().split.defaultDelimiters || ['。', '！', '？'])];
  let lastSplitSegments = [];

  function isListLine(line) {
    return /^\s*(?:[-*+•◦▪︎]|(?:\d+|[一二三四五六七八九十]+)[.、)])\s+/.test(line);
  }

  function isHeadingLine(line) {
    const tStr = line.trim();
    if (!tStr) return false;
    if (/^#{1,6}\s+/.test(tStr)) return true;
    if (/^(?:第[一二三四五六七八九十0-9]+[章节部分条款]|[一二三四五六七八九十]+、|【[^】]+】)/.test(tStr) && tStr.length <= 36) {
      return true;
    }
    return false;
  }

  function splitByParagraphStructural(text) {
    const lines = text.replace(/\r\n/g, '\n').split('\n');
    const blocks = [];
    let i = 0;

    while (i < lines.length) {
      const line = lines[i];
      const trimmed = line.trim();
      if (!trimmed) { i += 1; continue; }

      if (/^```/.test(trimmed)) {
        const buf = [line];
        i += 1;
        while (i < lines.length) {
          buf.push(lines[i]);
          if (/^```/.test(lines[i].trim())) { i += 1; break; }
          i += 1;
        }
        blocks.push({ type: t('split.tagCode'), cls: 'kind-code', text: buf.join('\n').trim() });
        continue;
      }

      if (isHeadingLine(line)) {
        blocks.push({ type: t('split.tagHeading'), cls: 'kind-heading', text: trimmed });
        i += 1;
        continue;
      }

      if (isListLine(line)) {
        const buf = [line];
        i += 1;
        while (i < lines.length) {
          const cur = lines[i];
          if (!cur.trim()) break;
          if (isListLine(cur) || /^\s{2,}\S/.test(cur)) {
            buf.push(cur);
            i += 1;
          } else {
            break;
          }
        }
        blocks.push({ type: t('split.tagList'), cls: 'kind-list', text: buf.join('\n').trim() });
        continue;
      }

      const buf = [trimmed];
      i += 1;
      while (i < lines.length) {
        const cur = lines[i];
        const ct = cur.trim();
        if (!ct || /^```/.test(ct) || isHeadingLine(cur) || isListLine(cur)) break;
        buf.push(ct);
        i += 1;
      }
      blocks.push({ type: t('split.tagProse'), cls: 'kind-prose', text: buf.join('\n') });
    }
    return blocks;
  }

  function splitByCustomDelimiters(text, delimiters, keepDelim) {
    const valid = delimiters.filter(Boolean).sort((a, b) => b.length - a.length);
    if (!valid.length) return text.trim() ? [{ type: t('split.tagRaw'), cls: 'kind-prose', text: text.trim() }] : [];
    const escaped = valid.map((d) => d.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
    const re = new RegExp(`(${escaped.join('|')})`, 'g');
    const tokens = text.split(re);
    const out = [];
    let current = '';

    for (let idx = 0; idx < tokens.length; idx += 1) {
      const part = tokens[idx];
      if (!part) continue;
      if (idx % 2 === 1) {
        if (keepDelim) current += part;
        const cleaned = current.trim();
        if (cleaned) out.push({ type: t('split.tagCustomBy', { sym: part }), cls: 'kind-segment', text: cleaned });
        current = '';
      } else {
        current += part;
      }
    }
    if (current.trim()) {
      out.push({ type: t('split.tagTail'), cls: 'kind-prose', text: current.trim() });
    }
    return out;
  }

  function runSplitEngine() {
    if (!splitSourceEl || !splitResultsEl) return;
    const raw = splitSourceEl.value;
    let segments = [];

    if (activeSplitRule === 'paragraph') {
      segments = splitByParagraphStructural(raw);
    } else if (activeSplitRule === 'sentence') {
      segments = splitByCustomDelimiters(raw.replace(/\n+/g, ' '), ['。', '！', '？', '!', '?', '；', '. '], true)
        .map((s) => ({ ...s, type: t('split.tagSentence'), cls: 'kind-prose' }));
    } else if (activeSplitRule === 'line') {
      segments = raw.split(/\r?\n/).map((l) => l.trim()).filter(Boolean)
        .map((txt) => ({ type: t('split.tagLine'), cls: 'kind-segment', text: txt }));
    } else if (activeSplitRule === 'tab') {
      const cells = raw.includes('\t') ? raw.split(/\t|\r?\n/) : raw.split(/[|｜\r\n]+/);
      segments = cells.map((c) => c.trim()).filter(Boolean)
        .map((txt) => ({ type: t('split.tagColumn'), cls: 'kind-list', text: txt }));
    } else {
      segments = splitByCustomDelimiters(raw, customDelimiters, Boolean(keepDelimCheckbox?.checked));
    }

    lastSplitSegments = segments;
    if (splitCountEl) splitCountEl.textContent = t('split.countFmt', { n: segments.length });

    if (segments.length === 0) {
      splitResultsEl.innerHTML = `<div class="empty-hint" style="border-color:rgba(255,255,255,0.16);color:#a1a1a6;">${escapeHtml(t('split.emptyHint'))}</div>`;
      return;
    }

    splitResultsEl.innerHTML = segments.map((seg, i) => `
      <div class="split-card">
        <div class="split-card-top">
          <span class="split-tag ${seg.cls}">${escapeHtml(seg.type)}</span>
          <span style="font-family:var(--font-mono);color:#a1a1a6;">#${i + 1}</span>
        </div>
        <pre>${escapeHtml(seg.text)}</pre>
      </div>
    `).join('');
  }

  function renderDelimTags() {
    if (!delimTagsEl) return;
    delimTagsEl.innerHTML = customDelimiters.map((d, i) => `
      <span class="delim-tag">
        <span>${escapeHtml(d)}</span>
        <button type="button" data-idx="${i}" aria-label="Remove ${escapeHtml(d)}">&times;</button>
      </span>
    `).join('');
    delimTagsEl.querySelectorAll('button').forEach((btn) => {
      btn.addEventListener('click', () => {
        customDelimiters.splice(Number(btn.dataset.idx), 1);
        renderDelimTags();
        runSplitEngine();
      });
    });
  }

  function renderDelimPresets() {
    if (!delimPresetsEl) return;
    const presets = pack().split.presets || [];
    delimPresetsEl.innerHTML = presets.map((p) => `
      <button class="btn btn-ghost-dark btn-sm js-delim-preset" type="button" data-preset="${escapeHtml(p.value)}">${escapeHtml(p.label)}</button>
    `).join('');
    delimPresetsEl.querySelectorAll('.js-delim-preset').forEach((btn) => {
      btn.addEventListener('click', () => {
        customDelimiters = (btn.dataset.preset || '').split('|').filter(Boolean);
        renderDelimTags();
        runSplitEngine();
      });
    });
  }

  function resetSplitForLanguage() {
    customDelimiters = [...(pack().split.defaultDelimiters || ['。', '！', '？'])];
    if (splitSourceEl) {
      splitSourceEl.value = activeSplitRule === 'tab' ? pack().split.sampleTab : pack().split.sampleText;
    }
    renderDelimTags();
    renderDelimPresets();
    runSplitEngine();
  }

  document.querySelectorAll('.split-controls .rule-pill').forEach((pill) => {
    pill.addEventListener('click', () => {
      activeSplitRule = pill.dataset.rule || 'paragraph';
      document.querySelectorAll('.split-controls .rule-pill').forEach((p) => p.classList.toggle('active', p === pill));
      customDelimBar?.classList.toggle('hidden', activeSplitRule !== 'custom');
      if (splitSourceEl) {
        if (activeSplitRule === 'tab' && !splitSourceEl.value.includes('\t')) {
          splitSourceEl.value = pack().split.sampleTab;
        } else if (activeSplitRule !== 'tab' && splitSourceEl.value === pack().split.sampleTab) {
          splitSourceEl.value = pack().split.sampleText;
        }
      }
      runSplitEngine();
    });
  });

  delimAddBtn?.addEventListener('click', () => {
    const val = delimInputEl?.value.trim();
    if (!val) return;
    if (!customDelimiters.includes(val)) customDelimiters.push(val);
    if (delimInputEl) delimInputEl.value = '';
    renderDelimTags();
    runSplitEngine();
  });

  delimInputEl?.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      delimAddBtn?.click();
    }
  });

  keepDelimCheckbox?.addEventListener('change', runSplitEngine);
  splitSourceEl?.addEventListener('input', runSplitEngine);
  splitResetBtn?.addEventListener('click', () => {
    if (splitSourceEl) splitSourceEl.value = activeSplitRule === 'tab' ? pack().split.sampleTab : pack().split.sampleText;
    runSplitEngine();
  });

  sendSplitBtn?.addEventListener('click', () => {
    if (!lastSplitSegments.length) return;
    const ordered = stackOrder === 'lifo' ? [...lastSplitSegments].reverse() : [...lastSplitSegments];
    ordered.forEach((seg) => pushToStack(seg.text, true));
    setStackToast(t('stack.toastFromSplit', { n: lastSplitSegments.length }));
    document.getElementById('stack-demo')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  });

  /* ========================================================================
     6. Demo 3: Quick Look + Shift Multi-Select + Trash & Cmd+Z Undo
     ======================================================================== */
  const historyPanelEl = document.getElementById('history-panel');
  const historyListEl = document.getElementById('history-list');
  const historyToastEl = document.getElementById('history-toast');
  const tabHistoryBtn = document.getElementById('tab-history');
  const tabTrashBtn = document.getElementById('tab-trash');
  const trashPolicySelect = document.getElementById('trash-policy');
  const trashPolicyNote = document.getElementById('trash-policy-note');
  const undoBtn = document.getElementById('undo-btn');
  const multiBannerEl = document.getElementById('multiselect-banner');
  const multiLabelEl = document.getElementById('multiselect-label');
  const batchPrimaryBtn = document.getElementById('batch-primary-btn');
  const batchClearBtn = document.getElementById('batch-clear-btn');
  const qlBarTextEl = document.getElementById('ql-bar-text');
  const qlStageEl = document.getElementById('ql-stage');

  let historyItems = [];
  let trashItems = [];
  let activeTab = 'history';
  let selectedIds = new Set(['h-1']);
  let focusedId = 'h-1';
  let lastClickedIndex = 0;
  let undoStack = [];
  let revealPhoneInQL = false;

  function cloneQLItems() {
    return (pack().ql.items || []).map((x) => ({
      ...x,
      preview: x.preview ? { ...x.preview, cards: x.preview.cards.map((c) => ({ ...c })) } : undefined
    }));
  }

  function resetQLForLanguage() {
    const freshById = new Map(cloneQLItems().map((x) => [x.id, x]));
    if (historyItems.length === 0 && trashItems.length === 0) {
      historyItems = cloneQLItems();
      selectedIds = new Set(['h-1']);
      focusedId = 'h-1';
    } else {
      historyItems = historyItems.map((old) => freshById.get(old.id) || old);
      trashItems = trashItems.map((old) => freshById.get(old.id) || old);
    }
    updateTrashPolicyNote();
    updateUndoButton();
    setHistoryToast(t('ql.toastInit'));
    renderHistoryPanel();
  }

  function setHistoryToast(msg) {
    if (historyToastEl) historyToastEl.innerHTML = `<span>${escapeHtml(msg)}</span>`;
  }

  function currentList() {
    return activeTab === 'history' ? historyItems : trashItems;
  }

  function pushUndoSnapshot(label) {
    undoStack.push({
      label,
      historyItems: historyItems.map((x) => ({ ...x })),
      trashItems: trashItems.map((x) => ({ ...x })),
      selectedIds: new Set(selectedIds),
      focusedId
    });
    if (undoStack.length > 20) undoStack.shift();
    updateUndoButton();
  }

  function updateUndoButton() {
    if (!undoBtn) return;
    undoBtn.disabled = undoStack.length === 0;
    undoBtn.textContent = undoStack.length > 0
      ? t('ql.undoBtnCount', { n: undoStack.length })
      : t('ql.undoBtn');
  }

  function performUndo() {
    if (!undoStack.length) return;
    const snap = undoStack.pop();
    historyItems = snap.historyItems;
    trashItems = snap.trashItems;
    selectedIds = snap.selectedIds;
    focusedId = snap.focusedId;
    updateUndoButton();
    setHistoryToast(t('ql.toastUndone', { label: snap.label }));
    renderHistoryPanel();
  }

  function deleteSelectedToTrash() {
    const list = currentList();
    const targets = list.filter((x) => selectedIds.has(x.id));
    if (!targets.length) return;

    if (activeTab === 'history') {
      pushUndoSnapshot(t('ql.undoLabelDelete', { n: targets.length }));
      historyItems = historyItems.filter((x) => !selectedIds.has(x.id));
      trashItems = [...targets, ...trashItems];
      selectedIds.clear();
      focusedId = historyItems[0]?.id || null;
      if (focusedId) selectedIds.add(focusedId);
      setHistoryToast(t('ql.toastMovedTrash', { n: targets.length }));
    } else {
      pushUndoSnapshot(t('ql.undoLabelRestore', { n: targets.length }));
      trashItems = trashItems.filter((x) => !selectedIds.has(x.id));
      historyItems = [...targets, ...historyItems];
      selectedIds.clear();
      focusedId = trashItems[0]?.id || null;
      if (focusedId) selectedIds.add(focusedId);
      setHistoryToast(t('ql.toastRestored', { n: targets.length }));
    }
    renderHistoryPanel();
  }

  function renderQuickLook() {
    if (!qlStageEl || !qlBarTextEl) return;
    const all = [...historyItems, ...trashItems];
    const item = all.find((x) => x.id === focusedId) || currentList()[0];

    if (!item) {
      qlBarTextEl.textContent = t('ql.qlEmptyBar');
      qlStageEl.innerHTML = `<div class="empty-hint" style="border:none;">${escapeHtml(t('ql.qlEmptyHint'))}</div>`;
      return;
    }

    if (item.type === 'link' && item.preview) {
      qlBarTextEl.textContent = item.value.replace(/^https?:\/\//, '');
      qlStageEl.innerHTML = `
        <div class="ql-web-eyebrow">${escapeHtml(item.preview.eyebrow)}</div>
        <h3 class="ql-web-title">${escapeHtml(item.preview.heading)}</h3>
        <p class="ql-web-desc">${escapeHtml(item.preview.desc)}</p>
        <div class="ql-mini-cards">
          ${item.preview.cards.map((c) => `
            <div class="ql-mini-card">
              <strong>${escapeHtml(c.title)}</strong>
              <span style="color:var(--ink-secondary);">${escapeHtml(c.body)}</span>
            </div>
          `).join('')}
        </div>
      `;
      return;
    }

    if (item.type === 'color') {
      qlBarTextEl.textContent = t('ql.qlColorBar', { val: item.value });
      qlStageEl.innerHTML = `
        <div class="ql-color-swatch-hero" style="background:${escapeHtml(item.value)};">
          <span>${escapeHtml(t('ql.qlColorName'))}</span>
          <span>${escapeHtml(item.value)}</span>
        </div>
        <div class="ql-metrics-grid">
          <div class="ql-metric-box">
            <div class="ql-metric-label">RGB</div>
            <div class="ql-metric-val">${escapeHtml(item.rgb)}</div>
          </div>
          <div class="ql-metric-box">
            <div class="ql-metric-label">HSL</div>
            <div class="ql-metric-val">${escapeHtml(item.hsl)}</div>
          </div>
          <div class="ql-metric-box">
            <div class="ql-metric-label">${escapeHtml(t('ql.qlContrast'))}</div>
            <div class="ql-metric-val">${escapeHtml(item.contrast)}</div>
          </div>
        </div>
      `;
      return;
    }

    if (item.type === 'phone') {
      qlBarTextEl.textContent = t('ql.qlPhoneBar');
      qlStageEl.innerHTML = `
        <div class="ql-phone-hero">
          <span class="kind-badge kind-phone">${escapeHtml(t('ql.qlPhoneBadge'))}</span>
          <div class="ql-phone-digits">${escapeHtml(revealPhoneInQL ? item.value : item.title)}</div>
          <p class="ql-web-desc" style="max-width:340px;">${escapeHtml(t('ql.qlPhoneDesc'))}</p>
          <button id="toggle-phone-reveal" class="btn btn-secondary btn-sm" type="button">
            ${escapeHtml(revealPhoneInQL ? t('ql.qlPhoneHide') : t('ql.qlPhoneReveal'))}
          </button>
        </div>
      `;
      document.getElementById('toggle-phone-reveal')?.addEventListener('click', () => {
        revealPhoneInQL = !revealPhoneInQL;
        renderQuickLook();
      });
      return;
    }

    qlBarTextEl.textContent = t('ql.qlCodeBar');
    qlStageEl.innerHTML = `
      <div class="ql-web-eyebrow" style="color:var(--purple);">Shell / Swift Release Pipeline</div>
      <pre class="ql-code-pre">${escapeHtml(item.value)}</pre>
      <p class="ql-web-desc">${escapeHtml(t('ql.qlCodeDesc'))}</p>
    `;
  }

  function renderHistoryPanel() {
    if (!historyListEl) return;
    if (tabTrashBtn) tabTrashBtn.textContent = t('ql.tabTrashFmt', { n: trashItems.length });
    tabHistoryBtn?.classList.toggle('active', activeTab === 'history');
    tabTrashBtn?.classList.toggle('active', activeTab === 'trash');

    const list = currentList();
    const validIds = new Set(list.map((x) => x.id));
    selectedIds = new Set([...selectedIds].filter((id) => validIds.has(id)));

    if (multiBannerEl && multiLabelEl && batchPrimaryBtn) {
      const showBanner = selectedIds.size >= 1 && list.length > 0;
      multiBannerEl.classList.toggle('hidden', !showBanner);
      multiLabelEl.textContent = t('ql.selectedFmt', { n: selectedIds.size });
      batchPrimaryBtn.textContent = activeTab === 'history' ? t('ql.btnMoveTrash') : t('ql.btnRestore');
    }

    if (list.length === 0) {
      historyListEl.innerHTML = activeTab === 'history'
        ? `<div class="empty-hint">${t('ql.emptyHistory')}</div>`
        : `<div class="empty-hint">${t('ql.emptyTrash')}</div>`;
      renderQuickLook();
      return;
    }

    historyListEl.innerHTML = list.map((item, idx) => {
      const isSelected = selectedIds.has(item.id);
      return `
        <div class="history-row ${isSelected ? 'selected' : ''}" data-id="${item.id}" data-idx="${idx}">
          <span class="row-check">${isSelected ? '✓' : ''}</span>
          <span class="row-icon" style="background:${item.iconBg};">${item.icon}</span>
          <div class="row-main">
            <div class="row-title">${escapeHtml(item.title)}</div>
            <div class="row-sub">${escapeHtml(item.sub)}</div>
          </div>
        </div>
      `;
    }).join('');

    historyListEl.querySelectorAll('.history-row').forEach((row) => {
      row.addEventListener('click', (e) => {
        const id = row.dataset.id;
        const idx = Number(row.dataset.idx);
        const clickedCheck = e.target.closest('.row-check');

        if (e.shiftKey && list.length > 0) {
          const start = Math.min(lastClickedIndex, idx);
          const end = Math.max(lastClickedIndex, idx);
          for (let i = start; i <= end; i += 1) selectedIds.add(list[i].id);
          setHistoryToast(t('ql.toastShiftSelect', { n: selectedIds.size }));
        } else if (e.metaKey || e.ctrlKey || clickedCheck) {
          if (selectedIds.has(id)) selectedIds.delete(id);
          else selectedIds.add(id);
          lastClickedIndex = idx;
        } else {
          selectedIds = new Set([id]);
          lastClickedIndex = idx;
        }
        focusedId = id;
        revealPhoneInQL = false;
        renderHistoryPanel();
      });
    });

    renderQuickLook();
  }

  function updateTrashPolicyNote() {
    const val = trashPolicySelect?.value || 'never';
    const map = {
      never: t('ql.policyNoteNever'),
      '1d': t('ql.policyNote1d'),
      '7d': t('ql.policyNote7d'),
      '30d': t('ql.policyNote30d')
    };
    const note = map[val] || map.never;
    if (trashPolicyNote) trashPolicyNote.textContent = note;
    return note;
  }

  tabHistoryBtn?.addEventListener('click', () => {
    activeTab = 'history';
    selectedIds = new Set(historyItems[0] ? [historyItems[0].id] : []);
    focusedId = historyItems[0]?.id || null;
    lastClickedIndex = 0;
    renderHistoryPanel();
  });

  tabTrashBtn?.addEventListener('click', () => {
    activeTab = 'trash';
    selectedIds = new Set(trashItems[0] ? [trashItems[0].id] : []);
    focusedId = trashItems[0]?.id || null;
    lastClickedIndex = 0;
    renderHistoryPanel();
  });

  batchPrimaryBtn?.addEventListener('click', deleteSelectedToTrash);
  batchClearBtn?.addEventListener('click', () => {
    selectedIds.clear();
    renderHistoryPanel();
  });
  undoBtn?.addEventListener('click', performUndo);

  trashPolicySelect?.addEventListener('change', () => {
    const note = updateTrashPolicyNote();
    setHistoryToast(t('ql.toastPolicy', { note }));
  });

  historyPanelEl?.addEventListener('keydown', (e) => {
    if (['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement?.tagName)) return;
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z') {
      e.preventDefault();
      performUndo();
    } else if (e.key === 'Backspace' || e.key === 'Delete') {
      e.preventDefault();
      deleteSelectedToTrash();
    } else if (e.key === ' ') {
      e.preventDefault();
      setHistoryToast(t('ql.toastSpace'));
      renderQuickLook();
    }
  });

  /* ========================================================================
     7. Demo 4: Live Interactive Rive Desktop Pet (Real Sheep.riv!)
     ======================================================================== */
  const petCanvas = document.getElementById('rive-pet-canvas');
  const petFallbackImg = document.getElementById('pet-fallback-img');
  const petStageArea = document.getElementById('pet-stage-area');
  const petModeBadge = document.getElementById('pet-mode-badge');
  const petHintEl = document.getElementById('pet-hint');
  const petEngineBadge = document.getElementById('pet-engine-badge');
  const petModeStackBtn = document.getElementById('pet-mode-stack');
  const petModeClassicBtn = document.getElementById('pet-mode-classic');
  const petScaleSlider = document.getElementById('pet-scale-slider');
  const petScaleVal = document.getElementById('pet-scale-val');
  const petIntervalSlider = document.getElementById('pet-interval-slider');
  const petIntervalVal = document.getElementById('pet-interval-val');
  const petScheduleStatus = document.getElementById('pet-schedule-status');

  const PET_DURATIONS = {
    Write: 800, Discard: 850, Recover: 817, Wake: 700, Blink: 817,
    Tea: 2450, Music: 2767, Work: 2483, Read: 2783
  };
  const FALLBACK_IMAGES = {
    Work: './assets/pet-work.png',
    Tea: './assets/pet-tea.png',
    Music: './assets/pet-music.png',
    Read: './assets/pet-read.png',
    Write: './assets/pet-work.png',
    Blink: './assets/pet-work.png',
    Wake: './assets/pet-work.png'
  };

  let petRuntime = null;
  let petInputs = new Map();
  let petQueue = [];
  let petProcessing = false;
  let petUpright = true;
  let petFallbackMode = false;
  let petIdleTimer = null;
  let petIntervalSec = 20;
  let petLastIdle = null;
  let petLayerKey = 'floating';

  function applyPetSize(scalePct) {
    const clamped = Math.max(25, Math.min(250, Number(scalePct) || 100));
    const px = clamped <= 100
      ? Math.round(84 + ((clamped - 25) / 75) * (252 - 84))
      : Math.round(252 + ((clamped - 100) / 150) * (388 - 252));
    if (petCanvas) {
      petCanvas.style.width = `${px}px`;
      petCanvas.style.height = `${px}px`;
    }
    if (petFallbackImg) {
      petFallbackImg.style.width = `${px}px`;
      petFallbackImg.style.height = `${px}px`;
    }
    if (petScaleVal) petScaleVal.textContent = `${clamped}%`;
    if (petScaleSlider) petScaleSlider.value = String(clamped);
    document.querySelectorAll('#pet-scale-presets .preset-btn').forEach((b) => {
      b.classList.toggle('active', Number(b.dataset.scale) === clamped);
    });
    if (petRuntime) {
      requestAnimationFrame(() => petRuntime?.resizeDrawingSurfaceToCanvas());
    }
  }

  function refreshPetStrings() {
    if (petModeBadge) {
      petModeBadge.textContent = petUpright ? t('pet.badgeStack') : t('pet.badgeClassic');
      petModeBadge.classList.toggle('is-classic', !petUpright);
    }
    if (petHintEl) {
      petHintEl.textContent = petUpright ? t('pet.hintStack') : t('pet.hintClassic');
    }
    if (petEngineBadge) {
      petEngineBadge.textContent = petFallbackMode ? t('pet.engineFallback') : t('pet.engineLive');
    }
    if (petIntervalVal) {
      petIntervalVal.textContent = t('pet.intervalFmt', { n: petIntervalSec });
    }
    if (petScheduleStatus) {
      const layerLabel = petLayerKey === 'floating' ? t('pet.layerFloating') : t('pet.layerDesktop');
      petScheduleStatus.textContent = t('pet.scheduleLayerFmt', { layer: layerLabel });
    }
  }

  function setPetUpright(upright) {
    petUpright = Boolean(upright);
    const input = petInputs.get('Upright');
    if (input) {
      input.value = petUpright;
      try { petRuntime?.play('Sheep'); } catch {}
    } else if (petFallbackMode && petFallbackImg) {
      petFallbackImg.src = petUpright ? './assets/pet-work.png' : './assets/pet-read.png';
    }
    petModeStackBtn?.classList.toggle('active', petUpright);
    petModeClassicBtn?.classList.toggle('active', !petUpright);
    refreshPetStrings();
  }

  function highlightPetActionChip(action) {
    document.querySelectorAll('#pet-action-chips .action-chip').forEach((chip) => {
      chip.classList.toggle('active', chip.dataset.action === action);
    });
  }

  function drainPetQueue() {
    if (petProcessing || petQueue.length === 0) return;
    const action = petQueue.shift();
    highlightPetActionChip(action);
    const labels = pack().pet.actionLabels || {};
    if (petHintEl) {
      petHintEl.textContent = t('pet.hintActionFmt', { label: labels[action] || action });
    }

    if (petFallbackMode) {
      if (petFallbackImg && FALLBACK_IMAGES[action]) petFallbackImg.src = FALLBACK_IMAGES[action];
      petProcessing = true;
      setTimeout(() => {
        petProcessing = false;
        highlightPetActionChip(null);
        drainPetQueue();
      }, 1200);
      return;
    }

    const trigger = petInputs.get(action);
    if (!trigger) return;
    petProcessing = true;
    trigger.fire();
    setTimeout(() => {
      petProcessing = false;
      highlightPetActionChip(null);
      drainPetQueue();
    }, (PET_DURATIONS[action] || 1200) + 95);
  }

  function triggerPetAction(action, immediate = false) {
    if (!Object.prototype.hasOwnProperty.call(PET_DURATIONS, action)) return;
    if (immediate) petQueue = [];
    petQueue.push(action);
    drainPetQueue();
  }

  function schedulePetIdle() {
    clearInterval(petIdleTimer);
    const pool = ['Work', 'Tea', 'Music', 'Read', 'Blink'];
    petIdleTimer = setInterval(() => {
      if (document.hidden || petProcessing || petQueue.length > 0) return;
      const choices = pool.filter((a) => a !== petLastIdle);
      petLastIdle = choices[Math.floor(Math.random() * choices.length)];
      triggerPetAction(petLastIdle);
    }, petIntervalSec * 1000);
  }

  function enablePetFallback() {
    petFallbackMode = true;
    if (petCanvas) petCanvas.style.display = 'none';
    if (petFallbackImg) petFallbackImg.style.display = 'block';
    refreshPetStrings();
  }

  function base64ToArrayBuffer(b64) {
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i += 1) bytes[i] = bin.charCodeAt(i);
    return bytes.buffer;
  }

  function loadInlineRiveBundle() {
    return new Promise((resolve, reject) => {
      if (window.__SNUGPASTE_RIVE__) {
        resolve(window.__SNUGPASTE_RIVE__);
        return;
      }
      const script = document.createElement('script');
      script.src = './assets/rive/rive-inline.js';
      script.onload = () => {
        if (window.__SNUGPASTE_RIVE__) resolve(window.__SNUGPASTE_RIVE__);
        else reject(new Error('inline bundle empty'));
      };
      script.onerror = () => reject(new Error('inline bundle load failed'));
      document.head.appendChild(script);
    });
  }

  async function loadRiveBuffers() {
    if (window.location.protocol !== 'file:') {
      try {
        const [wasmRes, rivRes] = await Promise.all([
          fetch('./assets/rive/rive.wasm'),
          fetch('./assets/rive/Sheep.riv')
        ]);
        if (wasmRes.ok && rivRes.ok) {
          const [wasmBuf, rivBuf] = await Promise.all([
            wasmRes.arrayBuffer(),
            rivRes.arrayBuffer()
          ]);
          return { wasmBuf, rivBuf };
        }
      } catch {}
    }
    const bundle = await loadInlineRiveBundle();
    return {
      wasmBuf: base64ToArrayBuffer(bundle.wasm),
      rivBuf: base64ToArrayBuffer(bundle.riv)
    };
  }

  async function initRivePet() {
    applyPetSize(100);
    if (!petCanvas || typeof window.rive === 'undefined') {
      enablePetFallback();
      return;
    }
    try {
      const { wasmBuf, rivBuf } = await loadRiveBuffers();
      window.rive.RuntimeLoader.setWasmBinary(wasmBuf);
      window.rive.RuntimeLoader.setWasmFallbackUrl(null);

      petRuntime = new window.rive.Rive({
        buffer: rivBuf,
        canvas: petCanvas,
        autoplay: true,
        stateMachines: 'Sheep',
        layout: new window.rive.Layout({
          fit: window.rive.Fit.Contain,
          alignment: window.rive.Alignment.Center
        }),
        onLoad: () => {
          const list = petRuntime.stateMachineInputs('Sheep') || [];
          petInputs = new Map(list.map((inp) => [inp.name, inp]));
          petRuntime.resizeDrawingSurfaceToCanvas();
          setPetUpright(petUpright);
          schedulePetIdle();
          setTimeout(() => triggerPetAction('Tea'), 900);
        },
        onLoadError: () => enablePetFallback()
      });

      window.addEventListener('resize', () => petRuntime?.resizeDrawingSurfaceToCanvas());
      if (typeof ResizeObserver !== 'undefined') {
        new ResizeObserver(() => petRuntime?.resizeDrawingSurfaceToCanvas()).observe(petCanvas);
      }
    } catch {
      enablePetFallback();
    }
  }

  document.querySelectorAll('#pet-action-chips .action-chip').forEach((btn) => {
    btn.addEventListener('click', () => triggerPetAction(btn.dataset.action, true));
  });

  petModeStackBtn?.addEventListener('click', () => setPetUpright(true));
  petModeClassicBtn?.addEventListener('click', () => setPetUpright(false));

  let clickDelayTimer = null;
  petStageArea?.addEventListener('click', () => {
    clearTimeout(clickDelayTimer);
    clickDelayTimer = setTimeout(() => triggerPetAction('Wake', true), 210);
  });
  petStageArea?.addEventListener('dblclick', () => {
    clearTimeout(clickDelayTimer);
    setPetUpright(!petUpright);
    triggerPetAction('Wake', true);
  });

  petScaleSlider?.addEventListener('input', () => applyPetSize(petScaleSlider.value));
  document.querySelectorAll('#pet-scale-presets .preset-btn').forEach((btn) => {
    btn.addEventListener('click', () => applyPetSize(btn.dataset.scale));
  });

  petIntervalSlider?.addEventListener('input', () => {
    petIntervalSec = Number(petIntervalSlider.value) || 20;
    refreshPetStrings();
    schedulePetIdle();
  });

  document.querySelectorAll('.js-pet-layer').forEach((btn) => {
    btn.addEventListener('click', () => {
      petLayerKey = btn.dataset.layerKey || 'floating';
      document.querySelectorAll('.js-pet-layer').forEach((b) => b.classList.toggle('active', b === btn));
      refreshPetStrings();
    });
  });

  /* ========================================================================
     8. Section 5 Bento Micro-Interactions
     ======================================================================== */
  const classifyInput = document.getElementById('classify-test-input');
  const classifyBadge = document.getElementById('classify-test-badge');
  function updateClassifyLive() {
    if (!classifyInput || !classifyBadge) return;
    const res = classifyContent(classifyInput.value);
    classifyBadge.className = `classify-live-result ${res.cls}`;
    classifyBadge.innerHTML = `${res.swatch ? `<span class="kind-swatch" style="background:${escapeHtml(res.swatch)};margin-right:6px;"></span>` : ''}${escapeHtml(res.label)}`;
  }
  classifyInput?.addEventListener('input', updateClassifyLive);

  const isoStackBtn = document.getElementById('iso-stack-btn');
  const isoClassicBtn = document.getElementById('iso-classic-btn');
  const isoSlotStack = document.getElementById('iso-slot-stack');
  const isoSlotClassic = document.getElementById('iso-slot-classic');

  isoStackBtn?.addEventListener('click', () => {
    isoStackBtn.classList.add('active');
    isoClassicBtn?.classList.remove('active');
    isoSlotStack?.classList.add('active');
    isoSlotClassic?.classList.remove('active');
  });
  isoClassicBtn?.addEventListener('click', () => {
    isoClassicBtn.classList.add('active');
    isoStackBtn?.classList.remove('active');
    isoSlotClassic?.classList.add('active');
    isoSlotStack?.classList.remove('active');
  });

  const pdfDemoText = document.getElementById('pdf-demo-text');
  const pdfUnwrapBtn = document.getElementById('pdf-unwrap-btn');
  const comboFlowEl = document.getElementById('bento-combo-flow');
  let pdfCleaned = false;

  function renderBentoLocalizedWidgets() {
    if (pdfDemoText) pdfDemoText.textContent = pdfCleaned ? t('bento.c3PdfClean') : t('bento.c3PdfRaw');
    if (pdfUnwrapBtn) pdfUnwrapBtn.textContent = pdfCleaned ? t('bento.c3BtnRestore') : t('bento.c3BtnUnwrap');
    if (comboFlowEl) {
      const chips = pack().bento.c3ComboChips || [];
      comboFlowEl.innerHTML = chips.map((c) => `<span class="combo-chip">${escapeHtml(c)}</span>`).join('→');
    }
    updateMenubarStyleLabel();
    updateClassifyLive();
  }

  pdfUnwrapBtn?.addEventListener('click', () => {
    pdfCleaned = !pdfCleaned;
    renderBentoLocalizedWidgets();
  });

  const menubarStyleName = document.getElementById('menubar-style-name');
  let activeMenubarIdx = 0;

  function updateMenubarStyleLabel() {
    const names = pack().bento.iconStyles || [];
    if (menubarStyleName) menubarStyleName.textContent = names[activeMenubarIdx] || '';
    document.querySelectorAll('#menubar-style-list .mini-menubar-btn').forEach((btn) => {
      const idx = Number(btn.dataset.idx);
      btn.title = names[idx] || '';
      btn.classList.toggle('active', idx === activeMenubarIdx);
    });
  }

  document.querySelectorAll('#menubar-style-list .mini-menubar-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      activeMenubarIdx = Number(btn.dataset.idx) || 0;
      updateMenubarStyleLabel();
    });
  });

  /* ========================================================================
     9. Cinema Video Modal & Install Sheet Modal
     ======================================================================== */
  const videoModal = document.getElementById('video-modal');
  const videoClose = document.getElementById('video-modal-close');
  const promoVideo = document.getElementById('promo-video');

  function openVideoModal() {
    videoModal?.classList.add('open');
    videoModal?.setAttribute('aria-hidden', 'false');
    if (promoVideo) {
      promoVideo.currentTime = 0;
      promoVideo.play().catch(() => {});
    }
  }
  function closeVideoModal() {
    videoModal?.classList.remove('open');
    videoModal?.setAttribute('aria-hidden', 'true');
    promoVideo?.pause();
  }

  document.querySelectorAll('.js-open-video').forEach((btn) => btn.addEventListener('click', openVideoModal));
  videoClose?.addEventListener('click', closeVideoModal);
  videoModal?.addEventListener('click', (e) => { if (e.target === videoModal) closeVideoModal(); });

  const installModal = document.getElementById('install-modal');
  const installOpenBtn = document.getElementById('open-install-btn');
  const installCloseBtn = document.getElementById('install-modal-close');

  function openInstallModal() {
    installModal?.classList.add('open');
    installModal?.setAttribute('aria-hidden', 'false');
  }
  function closeInstallModal() {
    installModal?.classList.remove('open');
    installModal?.setAttribute('aria-hidden', 'true');
  }

  installOpenBtn?.addEventListener('click', openInstallModal);
  installCloseBtn?.addEventListener('click', closeInstallModal);
  installModal?.addEventListener('click', (e) => { if (e.target === installModal) closeInstallModal(); });

  document.querySelectorAll('.js-copy-cmd').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const target = document.getElementById(btn.dataset.target || '');
      const text = target?.textContent?.trim();
      if (!text) return;
      try {
        await navigator.clipboard.writeText(text);
        btn.textContent = t('modal.copiedBtn');
        setTimeout(() => { btn.textContent = t('modal.copyBtn'); }, 1400);
      } catch {}
    });
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      closeVideoModal();
      closeInstallModal();
    }
  });

  /* ========================================================================
     10. Apply Language Across Entire Page & Interactive Demos
     ======================================================================== */
  function applyLanguage(code, persist = false) {
    if (!SUPPORTED_LANGS.includes(code) || !PACKS[code]) return;
    currentLang = code;

    if (persist) {
      try { localStorage.setItem('snugpaste-lang', code); } catch {}
      if (window.location.protocol !== 'file:') {
        try {
          const url = new URL(window.location.href);
          url.searchParams.set('lang', code);
          window.history.replaceState({}, '', url.toString());
        } catch {}
      }
    }

    const p = pack();
    document.documentElement.lang = p.htmlLang;
    document.title = p.metaTitle;
    if (metaDescEl) metaDescEl.setAttribute('content', p.metaDesc);
    if (langSelectEl) langSelectEl.value = code;

    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const val = lookup(el.dataset.i18n);
      if (typeof val === 'string') el.textContent = val;
    });
    document.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
      const val = lookup(el.dataset.i18nPlaceholder);
      if (typeof val === 'string') el.setAttribute('placeholder', val);
    });
    document.querySelectorAll('[data-i18n-aria]').forEach((el) => {
      const val = lookup(el.dataset.i18nAria);
      if (typeof val === 'string') el.setAttribute('aria-label', val);
    });
    document.querySelectorAll('[data-i18n-title]').forEach((el) => {
      const val = lookup(el.dataset.i18nTitle);
      if (typeof val === 'string') el.setAttribute('title', val);
    });

    // Re-hydrate all 5 interactive demos cleanly in the chosen language
    resetStackDemo();
    resetSplitForLanguage();
    resetQLForLanguage();
    refreshPetStrings();
    renderBentoLocalizedWidgets();
  }

  langSelectEl?.addEventListener('change', () => {
    applyLanguage(langSelectEl.value, true);
  });

  applyLanguage(currentLang, false);
  initRivePet();
})();
