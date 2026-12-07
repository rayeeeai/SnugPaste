'use strict';

(() => {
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
    try { return localStorage.getItem('woolclip-theme'); } catch { return null; }
  })();
  const initialTheme = savedTheme || (window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
  applyTheme(initialTheme);

  themeBtn?.addEventListener('click', () => {
    const next = htmlEl.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    applyTheme(next);
    try { localStorage.setItem('woolclip-theme', next); } catch {}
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
     3. Smart Content Classifier (Faithful to ClipboardData.swift)
     ======================================================================== */
  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function classifyContent(raw) {
    const text = raw.trim();
    if (!text) return { key: 'text', label: '文本', cls: 'kind-text', mono: false };

    if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(text) || /^(rgb|hsl)a?\([^)]+\)$/i.test(text)) {
      return { key: 'color', label: '色值', cls: 'kind-color', swatch: text, mono: true };
    }
    if (/^https?:\/\/\S+$/i.test(text)) {
      return { key: 'link', label: '网页链接', cls: 'kind-link', mono: false };
    }
    if (/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(text)) {
      return { key: 'email', label: '邮箱', cls: 'kind-email', mono: false };
    }
    const compactPhone = text.replace(/[\s-]/g, '');
    if (/^(\+?86)?1[3-9]\d{9}$/.test(compactPhone)) {
      const digits = compactPhone.slice(-11);
      return {
        key: 'phone',
        label: '手机号',
        cls: 'kind-phone',
        mono: true,
        masked: `${digits.slice(0, 3)} •••• ${digits.slice(7)}`
      };
    }

    // Code detection with CJK conversational guard (never misclassify "git clone一下这些内容")
    const cjkMatches = text.match(/[\u4e00-\u9fff]/g) || [];
    const hasHardCodeSyntax = /[{}();=>]|&&|\|\||^\s*(func|const|let|var|class|struct|import|def|SELECT|curl)\s+\S/m.test(text);
    const hasCliPrefix = /^(git|swift|npm|pnpm|yarn|docker|kubectl|python3?|pip|brew|ssh|cd|ls|rm|cp|mv|mkdir|open|\.\/)\s+[\w./-]+/i.test(text);
    const endsWithCjkChat = /[\u4e00-\u9fff]/.test(text) && cjkMatches.length >= 2 && !/[{}=;<>|&]/.test(text) && !text.includes('\n');

    if (!endsWithCjkChat && (hasHardCodeSyntax || (hasCliPrefix && cjkMatches.length === 0))) {
      return { key: 'code', label: '代码', cls: 'kind-code', mono: true };
    }

    return { key: 'text', label: '文本', cls: 'kind-text', mono: false };
  }

  /* ========================================================================
     4. Demo 1: Live Interactive Stack Playground
     ======================================================================== */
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
  let stackOrder = 'lifo'; // 'lifo' (top = index 0) or 'fifo' (oldest = index 0 when shown in paste order)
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

  function resetStackDemo() {
    stackItems = [
      makeStackItem('https://developer.apple.com/design', 1),
      makeStackItem('138 0000 1234', 2),
      makeStackItem('林一 · 产品设计部', 1)
    ];
    stackItems.forEach((item) => { item.fresh = false; });
    pastedItems = [];
    setStackToast('已载入示例栈：第 2 条预设了 ×2 可连续粘贴两次，试试拖拽重排或点 ⌘V。');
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
    // Where the most recently copied item lives depends on current paste order
    const newestIdx = stackOrder === 'lifo' ? 0 : stackItems.length - 1;
    const newest = stackItems[newestIdx];

    if (newest && newest.text === text) {
      if (policy === 'merge') {
        newest.uses = Math.min(99, newest.uses + 1);
        newest.fresh = true;
        if (!silent) setStackToast(`连续复制相同内容，已自动累加为 ×${newest.uses}（保持顺序不变）。`);
        renderStack();
        return;
      }
      if (policy === 'dedupe') {
        if (!silent) setStackToast('已开启防误触去重：连续重复内容被自动忽略。');
        return;
      }
    }

    const item = makeStackItem(text, 1);
    if (stackOrder === 'lifo') {
      stackItems.unshift(item);
    } else {
      stackItems.push(item);
    }
    if (!silent) setStackToast(`已入栈：「${text.slice(0, 26)}${text.length > 26 ? '…' : ''}」· 识别为${item.kind.label}`);
    renderStack();
  }

  function renderStack() {
    if (!stackListEl) return;
    const totalUses = stackItems.reduce((sum, i) => sum + i.uses, 0);
    if (stackCountEl) {
      stackCountEl.textContent = `${stackItems.length} 项 · 共 ${totalUses} 次`;
    }
    if (pasteBtn) {
      pasteBtn.disabled = stackItems.length === 0;
    }

    if (stackItems.length === 0) {
      stackListEl.innerHTML = `<div class="empty-hint">粘贴栈已全部贴完 ✨<br/>点击左侧样本或「重置示例」继续体验。</div>`;
      return;
    }

    stackListEl.innerHTML = stackItems.map((item, idx) => {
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
              <span class="kind-badge ${item.kind.cls}">${swatchHtml}${item.kind.label}</span>
              ${isTop ? '<span class="top-tag">下一条贴出</span>' : ''}
            </div>
          </div>
          <div class="uses-stepper" aria-label="重复粘贴次数">
            <button type="button" class="js-step-dec" data-id="${item.id}" aria-label="减少次数">−</button>
            <span class="uses-count">×${item.uses}</span>
            <button type="button" class="js-step-inc" data-id="${item.id}" aria-label="增加次数">+</button>
          </div>
          <span class="drag-handle" title="拖动调整出栈顺序" aria-hidden="true">≡</span>
        </div>
      `;
    }).join('');

    stackItems.forEach((item) => { item.fresh = false; });

    // Bind stepper buttons and drag-and-drop
    stackListEl.querySelectorAll('.js-step-dec').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const item = stackItems.find((x) => x.id === btn.dataset.id);
        if (!item) return;
        if (item.uses > 1) {
          item.uses -= 1;
          setStackToast(`已调整可贴次数为 ×${item.uses}。`);
        } else {
          stackItems = stackItems.filter((x) => x.id !== item.id);
          setStackToast('已从粘贴栈移除该项。');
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
        setStackToast(`该卡片将在连续粘贴 ${item.uses} 次后才出栈。`);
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
        if (card.dataset.id !== dragSourceId) {
          card.classList.add('drag-over');
        }
      });

      card.addEventListener('dragleave', () => {
        card.classList.remove('drag-over');
      });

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
        setStackToast(`已调整顺序：「${moved.text.slice(0, 18)}」现在排在第 ${toIdx + 1} 位。`);
        renderStack();
      });
    });
  }

  function renderPasted() {
    if (!pastedOutputEl) return;
    if (pastedItems.length === 0) {
      pastedOutputEl.innerHTML = `<div class="empty-hint">点击上方 ⌘V 按钮，<br/>观察粘贴栈如何按序吐出与扣减次数。</div>`;
      return;
    }
    pastedOutputEl.innerHTML = pastedItems.slice(0, 6).map((entry) => `
      <div class="pasted-item">
        <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(entry.display)}</span>
        <span class="pasted-badge">${escapeHtml(entry.note)}</span>
      </div>
    `).join('');
  }

  function triggerPaste() {
    if (stackItems.length === 0) return;
    const head = stackItems[0];
    let note = '已出栈';
    if (head.uses > 1) {
      head.uses -= 1;
      note = `剩余 ×${head.uses}`;
      setStackToast(`已贴出「${head.text.slice(0, 22)}」· 保留栈顶（还剩 ×${head.uses} 次）。`);
    } else {
      stackItems.shift();
      setStackToast(`已贴出「${head.text.slice(0, 22)}」并自动推进至下一条。`);
    }
    pastedItems.unshift({
      display: head.kind.masked || head.text,
      note
    });
    pasteBtn?.classList.add('pressed');
    setTimeout(() => pasteBtn?.classList.remove('pressed'), 120);
    renderStack();
    renderPasted();
  }

  document.querySelectorAll('#source-chips .source-chip').forEach((chip) => {
    chip.addEventListener('click', () => pushToStack(chip.dataset.copy || ''));
  });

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
    setStackToast('已切换为「倒序栈 LIFO」：后复制的内容优先贴出。');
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
    setStackToast('已切换为「顺序队列 FIFO」：先复制的内容按原序依次贴出。');
    renderStack();
  });

  pasteBtn?.addEventListener('click', triggerPaste);
  stackResetBtn?.addEventListener('click', resetStackDemo);
  resetStackDemo();

  /* ========================================================================
     5. Demo 2: Smart Structural Split Lab
     ======================================================================== */
  const splitSourceEl = document.getElementById('split-source');
  const splitResultsEl = document.getElementById('split-results');
  const splitCountEl = document.getElementById('split-count');
  const customDelimBar = document.getElementById('custom-delim-bar');
  const delimTagsEl = document.getElementById('delim-tags');
  const delimInputEl = document.getElementById('delim-input');
  const delimAddBtn = document.getElementById('delim-add-btn');
  const keepDelimCheckbox = document.getElementById('keep-delim-checkbox');
  const splitResetBtn = document.getElementById('split-reset-sample');
  const sendSplitBtn = document.getElementById('send-split-to-stack');

  const SAMPLE_SPLIT_TEXT = `# 2026 贴贴发布说明
连续复制多条信息后，不用再反复切换窗口！粘贴栈会自动为你排队，按一下 ⌘V 就贴出下一条。遇到重复内容怎么办？设置好 ×N 次数即可自动留存。
- 支持倒序栈与顺序队列自由切换
  - 拖拽卡片即可自定义顺序
  - 连续重复自动累加次数
- Rive 矢量桌面小羊安静陪伴
## 发布前检查项
1. 核对隐私脱敏与本地 AES-256 加密
2. 验证多符号拆分与回收站 ⌘Z 撤销`;

  let activeSplitRule = 'paragraph';
  let customDelimiters = ['。', '！', '？'];
  let lastSplitSegments = [];

  function isListLine(line) {
    return /^\s*(?:[-*+•◦▪︎]|(?:\d+|[一二三四五六七八九十]+)[.、)])\s+/.test(line);
  }

  function isHeadingLine(line, nextLine) {
    const t = line.trim();
    if (!t) return false;
    if (/^#{1,6}\s+/.test(t)) return true;
    if (/^(?:第[一二三四五六七八九十0-9]+[章节部分条款]|[一二三四五六七八九十]+、|【[^】]+】)/.test(t) && t.length <= 36) {
      return true;
    }
    const endsWithSentencePunc = /[。！？.!?;；，,：:]$/.test(t);
    if (!endsWithSentencePunc && !isListLine(line) && t.length <= 24 && nextLine && nextLine.trim().length > 0 && !isHeadingLineBasic(nextLine)) {
      return false;
    }
    return false;
  }

  function isHeadingLineBasic(line) {
    return /^#{1,6}\s+/.test(line.trim());
  }

  function splitByParagraphStructural(text) {
    const lines = text.replace(/\r\n/g, '\n').split('\n');
    const blocks = [];
    let i = 0;

    while (i < lines.length) {
      const line = lines[i];
      const trimmed = line.trim();
      if (!trimmed) { i += 1; continue; }

      // Fenced code block
      if (/^```/.test(trimmed)) {
        const buf = [line];
        i += 1;
        while (i < lines.length) {
          buf.push(lines[i]);
          if (/^```/.test(lines[i].trim())) { i += 1; break; }
          i += 1;
        }
        blocks.push({ type: '代码块', cls: 'kind-code', text: buf.join('\n').trim() });
        continue;
      }

      // Heading
      if (isHeadingLine(line, lines[i + 1])) {
        blocks.push({ type: '标题', cls: 'kind-heading', text: trimmed });
        i += 1;
        continue;
      }

      // Contiguous List Block (including indented nested items!)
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
        blocks.push({ type: '列表块', cls: 'kind-list', text: buf.join('\n').trim() });
        continue;
      }

      // Prose Paragraph (stops cleanly before blank line, heading, fence, or list!)
      const buf = [trimmed];
      i += 1;
      while (i < lines.length) {
        const cur = lines[i];
        const ct = cur.trim();
        if (!ct || /^```/.test(ct) || isHeadingLine(cur, lines[i + 1]) || isListLine(cur)) break;
        buf.push(ct);
        i += 1;
      }
      blocks.push({ type: '正文段落', cls: 'kind-prose', text: buf.join('\n') });
    }
    return blocks;
  }

  function splitByCustomDelimiters(text, delimiters, keepDelim) {
    const valid = delimiters.filter(Boolean).sort((a, b) => b.length - a.length);
    if (!valid.length) return text.trim() ? [{ type: '原文', cls: 'kind-prose', text: text.trim() }] : [];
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
        if (cleaned) out.push({ type: `按「${part}」拆分`, cls: 'kind-segment', text: cleaned });
        current = '';
      } else {
        current += part;
      }
    }
    if (current.trim()) {
      out.push({ type: '末尾片段', cls: 'kind-prose', text: current.trim() });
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
      segments = splitByCustomDelimiters(raw.replace(/\n+/g, ' '), ['。', '！', '？', '!', '?', '；'], true)
        .map((s) => ({ ...s, type: '完整句子', cls: 'kind-prose' }));
    } else if (activeSplitRule === 'line') {
      segments = raw.split(/\r?\n/).map((l) => l.trim()).filter(Boolean)
        .map((t) => ({ type: '单行卡片', cls: 'kind-segment', text: t }));
    } else if (activeSplitRule === 'tab') {
      const cells = raw.includes('\t')
        ? raw.split(/\t|\r?\n/)
        : raw.split(/[|｜\r\n]+/);
      segments = cells.map((c) => c.trim()).filter(Boolean)
        .map((t) => ({ type: '表列字段', cls: 'kind-list', text: t }));
    } else {
      segments = splitByCustomDelimiters(raw, customDelimiters, Boolean(keepDelimCheckbox?.checked));
    }

    lastSplitSegments = segments;
    if (splitCountEl) splitCountEl.textContent = `${segments.length} 条`;

    if (segments.length === 0) {
      splitResultsEl.innerHTML = `<div class="empty-hint" style="border-color:rgba(255,255,255,0.16);color:#a1a1a6;">在左侧输入内容即可实时预览拆分效果。</div>`;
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
        <button type="button" data-idx="${i}" aria-label="移除符号 ${escapeHtml(d)}">&times;</button>
      </span>
    `).join('');

    delimTagsEl.querySelectorAll('button').forEach((btn) => {
      btn.addEventListener('click', () => {
        const idx = Number(btn.dataset.idx);
        customDelimiters.splice(idx, 1);
        renderDelimTags();
        runSplitEngine();
      });
    });
  }

  document.querySelectorAll('.split-controls .rule-pill').forEach((pill) => {
    pill.addEventListener('click', () => {
      activeSplitRule = pill.dataset.rule || 'paragraph';
      document.querySelectorAll('.split-controls .rule-pill').forEach((p) => p.classList.toggle('active', p === pill));
      customDelimBar?.classList.toggle('hidden', activeSplitRule !== 'custom');
      if (activeSplitRule === 'tab' && splitSourceEl && !splitSourceEl.value.includes('\t')) {
        splitSourceEl.value = '产品名称\t价格\t状态\n贴贴 WoolClip\t免费原生\t已发布\nRive 桌面小羊\t内置\t矢量实时';
      } else if (activeSplitRule !== 'tab' && splitSourceEl && splitSourceEl.value.startsWith('产品名称\t价格')) {
        splitSourceEl.value = SAMPLE_SPLIT_TEXT;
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

  document.querySelectorAll('.js-delim-preset').forEach((btn) => {
    btn.addEventListener('click', () => {
      customDelimiters = (btn.dataset.preset || '').split('|').filter(Boolean);
      renderDelimTags();
      runSplitEngine();
    });
  });

  keepDelimCheckbox?.addEventListener('change', runSplitEngine);
  splitSourceEl?.addEventListener('input', runSplitEngine);

  splitResetBtn?.addEventListener('click', () => {
    if (splitSourceEl) splitSourceEl.value = SAMPLE_SPLIT_TEXT;
    runSplitEngine();
  });

  sendSplitBtn?.addEventListener('click', () => {
    if (!lastSplitSegments.length) return;
    // Push in reverse for LIFO so #1 ends up on top, or forward for FIFO
    const ordered = stackOrder === 'lifo' ? [...lastSplitSegments].reverse() : [...lastSplitSegments];
    ordered.forEach((seg) => pushToStack(seg.text, true));
    setStackToast(`已将拆分得到的 ${lastSplitSegments.length} 张卡片全部装入粘贴栈！`);
    document.getElementById('stack-demo')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  });

  if (splitSourceEl) splitSourceEl.value = SAMPLE_SPLIT_TEXT;
  renderDelimTags();
  runSplitEngine();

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

  let historyItems = [
    {
      id: 'h-1',
      type: 'link',
      title: 'Apple Human Interface Guidelines',
      value: 'https://developer.apple.com/design/human-interface-guidelines',
      sub: 'Safari · 刚刚',
      icon: '🌐',
      iconBg: 'var(--blue-wash)',
      preview: {
        eyebrow: 'Apple Design Resources',
        heading: 'Human Interface Guidelines',
        desc: '设计兼具清晰度、层次感与克制美学的 macOS 原生体验。按 Space 无需打开浏览器即可完整预览页面内容。',
        cards: [
          { title: 'Liquid & Vibrancy', body: '细腻的毛玻璃材质与光影深度' },
          { title: 'Direct Manipulation', body: '拖拽、缩放与即时物理反馈' },
          { title: 'Keyboard First', body: '全局快捷键与无缝无障碍操作' }
        ]
      }
    },
    {
      id: 'h-2',
      type: 'color',
      title: '#D4652A',
      value: '#D4652A',
      sub: 'Figma · 2 分钟前 · 暖杏橙主色',
      icon: '🎨',
      iconBg: 'var(--accent-wash)',
      rgb: 'rgb(212, 101, 42)',
      hsl: 'hsl(21°, 67%, 50%)',
      contrast: '4.6:1 AA'
    },
    {
      id: 'h-3',
      type: 'phone',
      title: '138 •••• 1234',
      value: '138 0000 1234',
      sub: '通讯录 · 5 分钟前 · 默认隐私脱敏',
      icon: '📱',
      iconBg: 'var(--green-wash)'
    },
    {
      id: 'h-4',
      type: 'code',
      title: 'swift build -c release && ./build-app.sh dist',
      value: 'swift build -c release && ./build-app.sh dist\n./dist/贴贴.app/Contents/MacOS/StackPaste --self-check\n# 16/16 suites passed (574 assertions)',
      sub: 'Terminal · 8 分钟前 · Shell / Swift',
      icon: '⌘',
      iconBg: 'var(--purple-wash)'
    },
    {
      id: 'h-5',
      type: 'link',
      title: 'Rive State Machine · Sheep.riv',
      value: 'https://rive.app/community/files/sheep-desk',
      sub: 'Rive · 14 分钟前',
      icon: '🐑',
      iconBg: 'var(--accent-wash)',
      preview: {
        eyebrow: 'Interactive Vector State Machine',
        heading: 'Sheep.riv · 桌面小羊状态机',
        desc: '单文件 79KB 矢量状态机，内置 Upright 竖耳/垂耳状态及 Work、Tea、Music、Read、Blink 等 9 组丝滑微动作。',
        cards: [
          { title: '79 KB 极轻体积', body: '无位图锯齿，任意倍率清晰' },
          { title: '9 组实时触发器', body: '喝茶、听音乐、看书随心切换' },
          { title: '低功耗休眠', body: '窗口隐藏自动暂停渲染循环' }
        ]
      }
    }
  ];

  let trashItems = [];
  let activeTab = 'history'; // 'history' | 'trash'
  let selectedIds = new Set(['h-1']);
  let focusedId = 'h-1';
  let lastClickedIndex = 0;
  let undoStack = [];
  let revealPhoneInQL = false;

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
    undoBtn.textContent = undoStack.length > 0 ? `⌘Z 撤销 (${undoStack.length})` : '⌘Z 撤销';
  }

  function performUndo() {
    if (!undoStack.length) return;
    const snap = undoStack.pop();
    historyItems = snap.historyItems;
    trashItems = snap.trashItems;
    selectedIds = snap.selectedIds;
    focusedId = snap.focusedId;
    updateUndoButton();
    setHistoryToast(`已撤销「${snap.label}」，历史条目与顺序已完整复原。`);
    renderHistoryPanel();
  }

  function deleteSelectedToTrash() {
    const list = currentList();
    const targets = list.filter((x) => selectedIds.has(x.id));
    if (!targets.length) return;

    if (activeTab === 'history') {
      pushUndoSnapshot(`移入回收站 ${targets.length} 项`);
      historyItems = historyItems.filter((x) => !selectedIds.has(x.id));
      trashItems = [...targets, ...trashItems];
      selectedIds.clear();
      focusedId = historyItems[0]?.id || null;
      if (focusedId) selectedIds.add(focusedId);
      setHistoryToast(`已将 ${targets.length} 项移入回收站，按 ⌘Z 可立即完整撤回。`);
    } else {
      // Restore from trash!
      pushUndoSnapshot(`从回收站恢复 ${targets.length} 项`);
      trashItems = trashItems.filter((x) => !selectedIds.has(x.id));
      historyItems = [...targets, ...historyItems];
      selectedIds.clear();
      focusedId = trashItems[0]?.id || null;
      if (focusedId) selectedIds.add(focusedId);
      setHistoryToast(`已将 ${targets.length} 项从回收站放回复制历史。`);
    }
    renderHistoryPanel();
  }

  function renderQuickLook() {
    if (!qlStageEl || !qlBarTextEl) return;
    const all = [...historyItems, ...trashItems];
    const item = all.find((x) => x.id === focusedId) || currentList()[0];

    if (!item) {
      qlBarTextEl.textContent = '无选中项目';
      qlStageEl.innerHTML = `<div class="empty-hint" style="border:none;">选中左侧任意条目，立即查看原生级 Quick Look 预览。</div>`;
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
      qlBarTextEl.textContent = `色值预览 · ${item.value}`;
      qlStageEl.innerHTML = `
        <div class="ql-color-swatch-hero" style="background:${escapeHtml(item.value)};">
          <span>Warm Apricot</span>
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
            <div class="ql-metric-label">对比度</div>
            <div class="ql-metric-val">${escapeHtml(item.contrast)}</div>
          </div>
        </div>
      `;
      return;
    }

    if (item.type === 'phone') {
      qlBarTextEl.textContent = '敏感信息脱敏保护';
      qlStageEl.innerHTML = `
        <div class="ql-phone-hero">
          <span class="kind-badge kind-phone">手机号 · 隐私保护已开启</span>
          <div class="ql-phone-digits">${escapeHtml(revealPhoneInQL ? item.value : item.title)}</div>
          <p class="ql-web-desc" style="max-width:340px;">屏幕共享或演示时默认隐藏中间 4 位；点击下方按钮可临时核对完整号码。</p>
          <button id="toggle-phone-reveal" class="btn btn-secondary btn-sm" type="button">
            ${revealPhoneInQL ? '重新隐藏中间 4 位' : '临时显示完整号码'}
          </button>
        </div>
      `;
      document.getElementById('toggle-phone-reveal')?.addEventListener('click', () => {
        revealPhoneInQL = !revealPhoneInQL;
        renderQuickLook();
      });
      return;
    }

    qlBarTextEl.textContent = '代码片段 · 语法预览';
    qlStageEl.innerHTML = `
      <div class="ql-web-eyebrow" style="color:var(--purple);">Shell / Swift Release Pipeline</div>
      <pre class="ql-code-pre">${escapeHtml(item.value)}</pre>
      <p class="ql-web-desc">自动识别脚本与命令特征，等宽字体清晰呈现，并保留原始缩进与换行。</p>
    `;
  }

  function renderHistoryPanel() {
    if (!historyListEl) return;
    if (tabTrashBtn) tabTrashBtn.textContent = `回收站 (${trashItems.length})`;
    tabHistoryBtn?.classList.toggle('active', activeTab === 'history');
    tabTrashBtn?.classList.toggle('active', activeTab === 'trash');

    const list = currentList();
    const validIds = new Set(list.map((x) => x.id));
    selectedIds = new Set([...selectedIds].filter((id) => validIds.has(id)));

    if (multiBannerEl && multiLabelEl && batchPrimaryBtn) {
      const showBanner = selectedIds.size >= 1 && list.length > 0;
      multiBannerEl.classList.toggle('hidden', !showBanner);
      multiLabelEl.textContent = `已选中 ${selectedIds.size} 项`;
      batchPrimaryBtn.textContent = activeTab === 'history' ? '移入回收站 (⌫)' : '放回复制历史';
    }

    if (list.length === 0) {
      historyListEl.innerHTML = activeTab === 'history'
        ? `<div class="empty-hint">复制历史为空，点击右上角 ⌘Z 撤销即可瞬间找回。</div>`
        : `<div class="empty-hint">回收站空空如也 ✨<br/>在复制历史中按 Shift 多选并删除几条试试看。</div>`;
      renderQuickLook();
      return;
    }

    historyListEl.innerHTML = list.map((item, idx) => {
      const isSelected = selectedIds.has(item.id);
      return `
        <div class="history-row ${isSelected ? 'selected' : ''}" data-id="${item.id}" data-idx="${idx}">
          <span class="row-check" title="勾选以多选">${isSelected ? '✓' : ''}</span>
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
          for (let i = start; i <= end; i += 1) {
            selectedIds.add(list[i].id);
          }
          setHistoryToast(`Shift 区间多选了 ${selectedIds.size} 项，按 ⌫ 或点击按钮即可批量操作。`);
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

  const policyNotes = {
    never: '永久保留直至手动清空',
    '1d': '超过 24 小时的回收项自动倾倒',
    '7d': '超过 7 天的回收项自动倾倒',
    '30d': '超过 30 天的回收项自动倾倒'
  };
  trashPolicySelect?.addEventListener('change', () => {
    const val = trashPolicySelect.value;
    if (trashPolicyNote) trashPolicyNote.textContent = policyNotes[val] || policyNotes.never;
    setHistoryToast(`已更新回收站策略：${policyNotes[val]}。`);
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
      setHistoryToast('已通过 Space 空格刷新右侧 Quick Look 预览。');
      renderQuickLook();
    }
  });

  updateUndoButton();
  renderHistoryPanel();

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
  const PET_LABELS = {
    Work: '正在办公',
    Tea: '正在喝茶',
    Music: '正在听音乐',
    Read: '正在看书',
    Write: '记了一条便签',
    Blink: '眨了眨眼',
    Wake: '轻轻抬头打招呼'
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
  let petUpright = true; // true = Stack mode (upright ears), false = Classic mode (droopy ears)
  let petFallbackMode = false;
  let petIdleTimer = null;
  let petIntervalSec = 20;
  let petLastIdle = null;

  function applyPetSize(scalePct) {
    // Map 25%..250% with generous 100% = 252px (25% -> 84px, 250% -> 388px)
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

  function setPetUpright(upright) {
    petUpright = Boolean(upright);
    const input = petInputs.get('Upright');
    if (input) {
      input.value = petUpright;
      try { petRuntime?.play('Sheep'); } catch {}
    } else if (petFallbackMode && petFallbackImg) {
      // Last-resort static fallback also switches visually between upright & drooped ears
      petFallbackImg.src = petUpright ? './assets/pet-work.png' : './assets/pet-read.png';
    }
    if (petModeBadge) {
      petModeBadge.textContent = petUpright ? '竖耳 · 粘贴栈模式' : '垂耳 · 传统模式';
      petModeBadge.classList.toggle('is-classic', !petUpright);
    }
    petModeStackBtn?.classList.toggle('active', petUpright);
    petModeClassicBtn?.classList.toggle('active', !petUpright);
    if (petHintEl) {
      petHintEl.textContent = petUpright
        ? '已切换至栈模式（竖耳）· 双击小羊可切回传统模式'
        : '已切换至传统模式（垂耳）· 双击小羊可切回栈模式';
    }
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
    if (petHintEl) {
      petHintEl.textContent = `${PET_LABELS[action] || action} · 双击小羊可切换模式`;
    }

    if (petFallbackMode) {
      if (petFallbackImg && FALLBACK_IMAGES[action]) {
        petFallbackImg.src = FALLBACK_IMAGES[action];
      }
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

  function enablePetFallback(reason) {
    petFallbackMode = true;
    if (petCanvas) petCanvas.style.display = 'none';
    if (petFallbackImg) petFallbackImg.style.display = 'block';
    if (petEngineBadge) petEngineBadge.textContent = '静态高清预览';
    if (petHintEl) petHintEl.textContent = `本地静态预览模式（${reason}）· 点右侧按钮可预览各动作`;
  }

  function base64ToArrayBuffer(b64) {
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i += 1) bytes[i] = bin.charCodeAt(i);
    return bytes.buffer;
  }

  function loadInlineRiveBundle() {
    return new Promise((resolve, reject) => {
      if (window.__WOOLCLIP_RIVE__) {
        resolve(window.__WOOLCLIP_RIVE__);
        return;
      }
      const script = document.createElement('script');
      script.src = './assets/rive/rive-inline.js';
      script.onload = () => {
        if (window.__WOOLCLIP_RIVE__) resolve(window.__WOOLCLIP_RIVE__);
        else reject(new Error('inline bundle empty'));
      };
      script.onerror = () => reject(new Error('inline bundle load failed'));
      document.head.appendChild(script);
    });
  }

  async function loadRiveBuffers() {
    // Prefer direct binary fetch over http(s)://; seamlessly fall back to local inline bundle on file://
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
      enablePetFallback('Rive 运行时未加载');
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
        onLoadError: () => enablePetFallback('WebAssembly 初始化失败')
      });

      window.addEventListener('resize', () => petRuntime?.resizeDrawingSurfaceToCanvas());
      if (typeof ResizeObserver !== 'undefined') {
        new ResizeObserver(() => petRuntime?.resizeDrawingSurfaceToCanvas()).observe(petCanvas);
      }
    } catch {
      enablePetFallback('当前浏览器限制了 WebAssembly 加载');
    }
  }

  document.querySelectorAll('#pet-action-chips .action-chip').forEach((btn) => {
    btn.addEventListener('click', () => triggerPetAction(btn.dataset.action, true));
  });

  petModeStackBtn?.addEventListener('click', () => setPetUpright(true));
  petModeClassicBtn?.addEventListener('click', () => setPetUpright(false));

  // Single click = Wake, Double click = Toggle Stack / Classic Mode
  let clickDelayTimer = null;
  petStageArea?.addEventListener('click', () => {
    clearTimeout(clickDelayTimer);
    clickDelayTimer = setTimeout(() => {
      triggerPetAction('Wake', true);
    }, 210);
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
    if (petIntervalVal) petIntervalVal.textContent = `每 ${petIntervalSec} 秒`;
    schedulePetIdle();
  });

  document.querySelectorAll('.js-pet-layer').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.js-pet-layer').forEach((b) => b.classList.toggle('active', b === btn));
      if (petScheduleStatus) {
        petScheduleStatus.textContent = `当前层级：${btn.dataset.layer}`;
      }
    });
  });

  initRivePet();

  /* ========================================================================
     8. Section 5 Bento Micro-Interactions
     ======================================================================== */
  // Live classifier tester
  const classifyInput = document.getElementById('classify-test-input');
  const classifyBadge = document.getElementById('classify-test-badge');
  function updateClassifyLive() {
    if (!classifyInput || !classifyBadge) return;
    const res = classifyContent(classifyInput.value);
    classifyBadge.className = `classify-live-result ${res.cls}`;
    classifyBadge.innerHTML = `${res.swatch ? `<span class="kind-swatch" style="background:${escapeHtml(res.swatch)};margin-right:6px;"></span>` : ''}${res.label}`;
  }
  classifyInput?.addEventListener('input', updateClassifyLive);
  updateClassifyLive();

  // Mode isolation switcher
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

  // PDF Hard-Wrap cleaner toggle
  const pdfDemoText = document.getElementById('pdf-demo-text');
  const pdfUnwrapBtn = document.getElementById('pdf-unwrap-btn');
  const pdfRaw = '设计不仅关乎它的外观与\n手感，更关乎它在实际\n工作流中如何顺畅运转。';
  const pdfClean = '设计不仅关乎它的外观与手感，更关乎它在实际工作流中如何顺畅运转。';
  let pdfCleaned = false;

  pdfUnwrapBtn?.addEventListener('click', () => {
    pdfCleaned = !pdfCleaned;
    if (pdfDemoText) pdfDemoText.textContent = pdfCleaned ? pdfClean : pdfRaw;
    pdfUnwrapBtn.textContent = pdfCleaned ? '还原 PDF 原始断行' : '一键去 PDF 硬换行';
  });

  // Subtle 5 Menu Bar Icon Styles switcher ("一笔带过")
  const menubarStyleName = document.getElementById('menubar-style-name');
  document.querySelectorAll('#menubar-style-list .mini-menubar-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('#menubar-style-list .mini-menubar-btn').forEach((b) => b.classList.toggle('active', b === btn));
      if (menubarStyleName) menubarStyleName.textContent = btn.dataset.name || '';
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

  document.querySelectorAll('.js-open-video').forEach((btn) => {
    btn.addEventListener('click', openVideoModal);
  });
  videoClose?.addEventListener('click', closeVideoModal);
  videoModal?.addEventListener('click', (e) => {
    if (e.target === videoModal) closeVideoModal();
  });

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
  installModal?.addEventListener('click', (e) => {
    if (e.target === installModal) closeInstallModal();
  });

  document.querySelectorAll('.js-copy-cmd').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const target = document.getElementById(btn.dataset.target || '');
      const text = target?.textContent?.trim();
      if (!text) return;
      try {
        await navigator.clipboard.writeText(text);
        const orig = btn.textContent;
        btn.textContent = '已复制';
        setTimeout(() => { btn.textContent = orig; }, 1400);
      } catch {}
    });
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      closeVideoModal();
      closeInstallModal();
    }
  });
})();
