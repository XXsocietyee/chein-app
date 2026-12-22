/* station-codes (ui2-1222, spec handoff/ui2-1222/r3-phones.html #pr): print the QR code of every station of a club session,
   then check on site that each one is on the right door.
   1 layout: the page is the sheet of paper. 一页四张 / 一张一页 / 小贴纸; when the size changes every code moves from its old
     place to the new one. Tapping a code leaves it out (it stays dimmed in place so it can be tapped back). The title counts
     codes and sheets. 打印 opens the browser's print panel with real A4 pages; ↓ saves the same pages as a PDF file.
   2 check: tap a station, scan the code on its door. Right = 贴对了. Wrong = 贴错门了 with the station whose code was found and the
     two to swap. A code of another session, an old set, or not ours has its own message. Camera refused → type the letters under
     the code. 贴完了 lights up only when every station is right.
   3 ⋯ → 换一套码 with a confirmation: the printed codes stop working at once (the mini-program calls this 更换签到码).
   Codes: CHEIN- + 3–24 capital letters or digits (studio engine scan game format). A code holds nothing else: no answer, link or name.
   The QR codes below are real (alphanumeric, correction level Q, quiet zone of 4 modules) and scan with any reader.
   Sample stations and codes are prototype data; the native page gets them from the server. */
(function (P) {
  'use strict';
  const esc = P.esc;
  /* ---------- QR encoder: alphanumeric mode, correction level Q, versions 1–6, best of 8 masks ---------- */
  const QR = (function () {
    const ALN = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:';
    const ECB = [0, 13, 22, 18, 26, 18, 24]; // Q: correction codewords per block
    const NBL = [0, 1, 1, 2, 2, 4, 4]; // Q: blocks
    const raw = (v) => { let r = (16 * v + 128) * v + 64; if (v >= 2) { const n = Math.floor(v / 7) + 2; r -= (25 * n - 10) * n - 55; } return Math.floor(r / 8); };
    const dataCap = (v) => raw(v) - ECB[v] * NBL[v];
    const gmul = (x, y) => { let z = 0; for (let i = 7; i >= 0; i--) { z = (z << 1) ^ ((z >>> 7) * 0x11d); z ^= ((y >>> i) & 1) * x; } return z & 255; };
    const rsDiv = (deg) => { const r = new Array(deg).fill(0); r[deg - 1] = 1; let root = 1; for (let i = 0; i < deg; i++) { for (let j = 0; j < deg; j++) { r[j] = gmul(r[j], root); if (j + 1 < deg) r[j] ^= r[j + 1]; } root = gmul(root, 2); } return r; };
    const rsRem = (data, div) => { const r = div.map(() => 0); data.forEach((b) => { const f = b ^ r.shift(); r.push(0); div.forEach((c, i) => { r[i] ^= gmul(c, f); }); }); return r; };
    function encode(text, force) { // force: one mask (tests only)
      const s = String(text); if (![...s].every((c) => ALN.includes(c))) throw new Error('not alphanumeric');
      let v = 1; const need = (ver) => 4 + (ver < 10 ? 9 : 11) + Math.floor(s.length / 2) * 11 + (s.length % 2) * 6;
      while (v <= 6 && need(v) > dataCap(v) * 8) v++; if (v > 6) throw new Error('too long');
      const bits = []; const put = (val, n) => { for (let i = n - 1; i >= 0; i--) bits.push((val >>> i) & 1); };
      put(2, 4); put(s.length, 9);
      for (let i = 0; i + 1 < s.length; i += 2) put(ALN.indexOf(s[i]) * 45 + ALN.indexOf(s[i + 1]), 11);
      if (s.length % 2) put(ALN.indexOf(s[s.length - 1]), 6);
      const cap = dataCap(v) * 8; put(0, Math.min(4, cap - bits.length)); put(0, (8 - bits.length % 8) % 8);
      for (let p = 0xec; bits.length < cap; p ^= 0xec ^ 0x11) put(p, 8);
      const data = []; for (let i = 0; i < bits.length; i += 8) data.push(parseInt(bits.slice(i, i + 8).join(''), 2));
      // blocks and interleave
      const nb = NBL[v], ec = ECB[v], tot = raw(v), short = nb - tot % nb, sl = Math.floor(tot / nb), div = rsDiv(ec);
      const blocks = []; for (let i = 0, k = 0; i < nb; i++) { const dl = sl - ec + (i < short ? 0 : 1); const d = data.slice(k, k + dl); k += dl; const e = rsRem(d, div); if (i < short) d.push(0); blocks.push(d.concat(e)); }
      const cw = []; for (let i = 0; i < blocks[0].length; i++) blocks.forEach((b, j) => { if (i !== sl - ec || j >= short) cw.push(b[i]); });
      // matrix
      const n = v * 4 + 17, M = [], F = []; for (let y = 0; y < n; y++) { M.push(new Array(n).fill(false)); F.push(new Array(n).fill(false)); }
      const set = (x, y, d) => { M[y][x] = d; F[y][x] = true; };
      for (let i = 0; i < n; i++) { set(6, i, i % 2 === 0); set(i, 6, i % 2 === 0); }
      const finder = (cx, cy) => { for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const d = Math.max(Math.abs(dx), Math.abs(dy)), x = cx + dx, y = cy + dy; if (x >= 0 && x < n && y >= 0 && y < n) set(x, y, d !== 2 && d !== 4); } };
      finder(3, 3); finder(n - 4, 3); finder(3, n - 4);
      if (v >= 2) { const a = v * 4 + 10; for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) set(a + dx, a + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1); }
      const fmt = (mask) => { const d = (3 << 3) | mask; let r = d; for (let i = 0; i < 10; i++) r = (r << 1) ^ ((r >>> 9) * 0x537); const b = ((d << 10) | r) ^ 0x5412;
        const g = (i) => ((b >>> i) & 1) !== 0;
        for (let i = 0; i <= 5; i++) set(8, i, g(i)); set(8, 7, g(6)); set(8, 8, g(7)); set(7, 8, g(8)); for (let i = 9; i < 15; i++) set(14 - i, 8, g(i));
        for (let i = 0; i < 8; i++) set(n - 1 - i, 8, g(i)); for (let i = 8; i < 15; i++) set(8, n - 15 + i, g(i)); set(8, n - 8, true); };
      fmt(0);
      // zigzag
      let i = 0; for (let r = n - 1; r >= 1; r -= 2) { if (r === 6) r = 5; for (let vv = 0; vv < n; vv++) for (let j = 0; j < 2; j++) { const x = r - j, up = ((r + 1) & 2) === 0, y = up ? n - 1 - vv : vv; if (!F[y][x] && i < cw.length * 8) { M[y][x] = ((cw[i >>> 3] >>> (7 - (i & 7))) & 1) !== 0; i++; } } }
      const MK = [(x, y) => (x + y) % 2, (x, y) => y % 2, (x) => x % 3, (x, y) => (x + y) % 3, (x, y) => (Math.floor(x / 3) + Math.floor(y / 2)) % 2, (x, y) => x * y % 2 + x * y % 3, (x, y) => (x * y % 2 + x * y % 3) % 2, (x, y) => ((x + y) % 2 + x * y % 3) % 2];
      const apply = (m) => { for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (!F[y][x] && MK[m](x, y) === 0) M[y][x] = !M[y][x]; };
      const score = () => { let p = 0;
        const line = (get) => { for (let a = 0; a < n; a++) {
          let run = 1; for (let b = 1; b <= n; b++) { if (b < n && get(a, b) === get(a, b - 1)) run++; else { if (run >= 5) p += run - 2; run = 1; } }
          const at = (b) => (b >= 0 && b < n ? get(a, b) : false);
          for (let b = -4; b < n; b++) { if ([1, 0, 1, 1, 1, 0, 1].every((q, k) => at(b + k) === !!q)) { const l = [1, 2, 3, 4].every((k) => !at(b - k)), r = [7, 8, 9, 10].every((k) => !at(b + k)); if (l || r) p += 40; } } } };
        line((a, b) => M[a][b]); line((a, b) => M[b][a]);
        for (let y = 0; y + 1 < n; y++) for (let x = 0; x + 1 < n; x++) { const c = M[y][x]; if (c === M[y][x + 1] && c === M[y + 1][x] && c === M[y + 1][x + 1]) p += 3; }
        let dark = 0; M.forEach((row) => row.forEach((c) => { if (c) dark++; })); p += Math.floor(Math.abs(dark * 20 - n * n * 10) / (n * n)) * 10; return p; };
      let best = 0, bs = Infinity; for (let m = 0; m < 8; m++) if (force === undefined || force === m) { apply(m); fmt(m); const sc = score(); if (sc < bs) { bs = sc; best = m; } apply(m); }
      apply(best); fmt(best);
      return { size: n, version: v, mask: best, dark: (x, y) => M[y][x] };
    }
    // one path per dark run per row, crisp edges, quiet zone of four modules
    function svg(text, cls) {
      const q = encode(text), n = q.size, Z = 4; let d = '';
      for (let y = 0; y < n; y++) { let x = 0; while (x < n) { if (!q.dark(x, y)) { x++; continue; } let e = x; while (e < n && q.dark(e, y)) e++; d += `M${x + Z} ${y + Z}h${e - x}v1h-${e - x}z`; x = e; } }
      return `<svg class="${cls || ''}" viewBox="0 0 ${n + 2 * Z} ${n + 2 * Z}" shape-rendering="crispEdges" role="img" aria-label="${text}"><rect width="100%" height="100%" fill="#fff"/><path d="${d}" fill="#000"/></svg>`;
    }
    return { encode, svg };
  })();

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  const FORMAT = /^CHEIN-[A-Z0-9]{3,24}$/;
  const PER = { four: 4, one: 1, stc: 12 };
  const COLS = { four: 2, one: 1, stc: 3 };
  const sheets = (n, mode) => (n > 0 ? Math.ceil(n / PER[mode]) : 0);
  // what the letters typed under a code become: upper case, no spaces, prefix optional
  const normal = (t) => { const s = String(t || '').toUpperCase().replace(/[\s\u3000]/g, ''); return s && !s.startsWith('CHEIN-') ? 'CHEIN-' + s : s; };
  // what a scan at station i means
  const judge = (raw, st, i, old) => {
    const c = String(raw || '').trim();
    if (!FORMAT.test(c)) return { k: 'alien' };
    if (st[i].code === c) return { k: 'ok' };
    const j = st.findIndex((x) => x.code === c);
    if (j >= 0) return { k: 'bad', j, swap: [Math.min(i, j) + 1, Math.max(i, j) + 1] };
    if ((old || []).includes(c)) return { k: 'old' };
    return { k: 'foreign' };
  };

  /* ---------- sample data (prototype only) ---------- */
  const NAMES = ['外滩源', '钟楼下', '靠窗的位子', '外白渡桥', '老商会', '新天地', '老公寓', '邮政大楼', '圆明园路', '乍浦路桥', '黄浦公园', '虎丘路', '北京东路', '滇池路'];
  const ABC = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; // no 0/O or 1/I, so the letters are easy to type
  const mint = (seed, n) => { let x = seed; const R = () => (x = (x * 16807) % 2147483647) / 2147483647; return Array.from({ length: n }, () => { let s = 'CHEIN-'; for (let k = 0; k < 8; k++) s += ABC[Math.floor(R() * ABC.length)]; return s; }); };
  const OTHER_SESSION = 'CHEIN-4KX9TQ2M';
  const NOT_OURS = 'TABLE-07';

  function seed(state) {
    const n = state === 'many' ? 14 : 4;
    const codes = mint(state === 'new-set' ? 90217 : 311, n);
    const s = {
      mode: state === 'one' ? 'one' : state === 'stickers' ? 'stc' : 'four',
      st: NAMES.slice(0, n).map((name, i) => ({ name, code: codes[i] })),
      off: new Set(state === 'left-out' ? [1] : state === 'none' ? [0, 1, 2, 3] : []),
      old: state === 'new-set' ? mint(311, n) : [],
      pg: 0, view: 'lay', res: [], wall: [], cam: 'ask', ov: null, at: -1, last: -1, renewed: state === 'new-set',
    };
    s.wall = s.st.map((x) => x.code);
    s.res = s.st.map(() => null);
    const chk = ['check', 'scanning', 'wrong-door', 'foreign', 'not-ours', 'camera-refused', 'all-right'];
    if (chk.includes(state)) { s.view = 'chk'; s.cam = 'yes'; s.res[0] = { k: 'ok' }; }
    if (state === 'scanning') { s.ov = 'scan'; s.at = 1; }
    if (state === 'wrong-door') { s.wall[2] = s.st[3].code; s.wall[3] = s.st[2].code; s.res[2] = judge(s.wall[2], s.st, 2); s.last = 2; }
    if (state === 'foreign') { s.wall[1] = OTHER_SESSION; s.res[1] = judge(OTHER_SESSION, s.st, 1); s.last = 1; }
    if (state === 'not-ours') { s.wall[1] = NOT_OURS; s.res[1] = judge(NOT_OURS, s.st, 1); s.last = 1; }
    if (state === 'camera-refused') { s.cam = 'no'; s.ov = 'type'; s.at = 1; }
    if (state === 'all-right') s.res = s.st.map(() => ({ k: 'ok' }));
    if (state === 'renew') s.ov = 'renew';
    return s;
  }

  /* ---------- icons ---------- */
  const PATHS = {
    back: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12.5l4.5 4.5L19 7', chev: 'M9 6l6 6-6 6', chevl: 'M15 6l-6 6 6 6',
    print: 'M7.5 9V4h9v5M7.5 16.5H5A1.5 1.5 0 013.5 15v-4.5A1.5 1.5 0 015 9h14a1.5 1.5 0 011.5 1.5V15a1.5 1.5 0 01-1.5 1.5h-2.5M7.5 14h9v6h-9z',
    down: 'M12 4v11M8 11.5l4 4 4-4M5 19.5h14', swap: 'M4 9h14l-3.5-3.5M20 15H6l3.5 3.5', lock: 'M7 11V8a5 5 0 0110 0v3M6 11h12v9H6z',
    qr: 'M5.5 4h3.5A1.5 1.5 0 0110.5 5.5V9A1.5 1.5 0 019 10.5H5.5A1.5 1.5 0 014 9V5.5A1.5 1.5 0 015.5 4zM15 4h3.5A1.5 1.5 0 0120 5.5V9a1.5 1.5 0 01-1.5 1.5H15A1.5 1.5 0 0113.5 9V5.5A1.5 1.5 0 0115 4zM5.5 13.5H9a1.5 1.5 0 011.5 1.5v3.5A1.5 1.5 0 019 20H5.5A1.5 1.5 0 014 18.5V15a1.5 1.5 0 011.5-1.5zM14 14h2v2M20 14v6M14 20h2.5',
    kb: 'M4 6.5h16a1 1 0 011 1v9a1 1 0 01-1 1H4a1 1 0 01-1-1v-9a1 1 0 011-1zM7 10h.01M10 10h.01M13 10h.01M16 10h.01M8 14h8',
    renew: 'M4 12a8 8 0 0113.7-5.6L20 8.5M20 4v4.5h-4.5M20 12a8 8 0 01-13.7 5.6L4 15.5M4 20v-4.5h4.5', retry: 'M4 12a8 8 0 1 0 2.3-5.6M4 4v4h4',
  };
  const ic = (n) => n === 'dots'
    ? '<svg class="sc-i" viewBox="0 0 24 24" aria-hidden="true"><path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3"/></svg>'
    : `<svg class="sc-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;
  const RM = () => !!document.querySelector('#phone.reduce-motion, .phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- 1 layout ---------- */
  const on = (s) => s.st.map((_, i) => i).filter((i) => !s.off.has(i));
  const title1 = (s) => { const n = on(s).length; return n ? `${n} 个码，${sheets(n, s.mode)} 张纸` : '一个码也没选'; };
  const cellOf = (i, mode) => { const per = PER[mode], c = COLS[mode], r = per / c, k = i % per; return { pg: Math.floor(i / per), x: (k % c) * (100 / c), y: Math.floor(k / c) * (100 / r), w: 100 / c, h: 100 / r }; };
  const pages = (s) => Math.ceil(s.st.length / PER[s.mode]);
  const keyHtml = (s, i) => {
    const x = s.st[i], out = s.off.has(i);
    return `<button type="button" class="sc-k${out ? ' off' : ''}" data-k="${i}" aria-pressed="${!out}" aria-label="第 ${i + 1} 站 ${esc(x.name)}，${out ? '不打印' : '打印'}">${QR.svg(x.code, 'sc-q')}<b>${i + 1} · ${esc(x.name)}</b><code>${x.code}</code><small>打开城瘾扫一扫</small></button>`;
  };
  const seg = (s) => `<div class="sc-sgm" role="group" aria-label="大小"><i></i>${[['four', '一页四张'], ['one', '一张一页'], ['stc', '小贴纸']].map(([v, t]) => `<button type="button" data-v="${v}" class="${s.mode === v ? 'on' : ''}" aria-pressed="${s.mode === v}">${t}</button>`).join('')}</div>`;
  const layout = (s) => `
    <div class="sc-lay">
      <button type="button" class="sc-xb sc-tl" data-back aria-label="关闭">${ic('x')}</button>
      <button type="button" class="sc-xb sc-tr" data-sc="menu" aria-label="更多" aria-haspopup="menu">${ic('dots')}</button>
      <h1 class="sc-bh sc-t1" aria-live="polite">${title1(s)}</h1>
      <div class="sc-segw">${seg(s)}</div>
      <div class="sc-desk"><div class="sc-pap sc-b2"></div><div class="sc-pap sc-b1"></div><div class="sc-pap sc-top" aria-label="纸">${s.st.map((_, i) => keyHtml(s, i)).join('')}</div></div>
      <div class="sc-pgr"><button type="button" class="sc-rb" data-sc="prev" aria-label="上一张">${ic('chevl')}</button><span class="sc-pn"></span><button type="button" class="sc-rb" data-sc="next" aria-label="下一张">${ic('chev')}</button></div>
      <p class="sc-note">${s.renewed ? '新码，旧的已失效' : ''}</p>
      <div class="sc-foot"><button type="button" class="sc-wb" data-sc="print">${ic('print')}<span>打印</span></button><button type="button" class="sc-xb sc-sv" data-sc="pdf" aria-label="存成 PDF">${ic('down')}</button></div>
    </div>`;

  /* ---------- 2 check ---------- */
  const okCount = (s) => s.res.filter((r) => r && r.k === 'ok').length;
  const LINE = { ok: '贴对了', foreign: '别的场次的码', old: '换掉的旧码', alien: '不是城瘾的码' };
  const MARK = { ok: 'check', bad: 'swap', foreign: 'x', old: 'x', alien: 'x' };
  const head2 = (s) => {
    const r = s.last >= 0 ? s.res[s.last] : null; const n = okCount(s), t = s.st.length;
    if (r && r.k === 'bad') return ['贴错门了', `把第 ${r.swap[0]} 站和第 ${r.swap[1]} 站的换过来，再扫一次`];
    if (r && r.k === 'foreign') return ['不是这一场的码', `第 ${s.last + 1} 站贴的是别的场次的码，换成这一场的`];
    if (r && r.k === 'old') return ['这是旧码', `第 ${s.last + 1} 站贴的码已经换掉了，贴新打印的`];
    if (r && r.k === 'alien') return ['不是城瘾的码', `第 ${s.last + 1} 站扫到的不是站点码，贴这一站的码`];
    return [n === t ? `${t} 张都贴对了` : `还差 ${t - n} 张`, '站到门口，点这一站，扫墙上的码'];
  };
  const card = (s, i) => {
    const r = s.res[i], k = r ? r.k : '';
    const line = !r ? '点一下，开始扫' : k === 'bad' ? `扫到第 ${r.j + 1} 站的码` : LINE[k];
    const cls = k === 'ok' ? 'ok' : k ? 'bad' : '';
    return `<button type="button" data-s="${i}" class="${cls}" aria-label="第 ${i + 1} 站 ${esc(s.st[i].name)}，${line}"><em>${i + 1}</em><span class="sc-m">${ic(MARK[k] || 'qr')}</span><b>${esc(s.st[i].name)}</b><small>${line}</small></button>`;
  };
  const check = (s) => { const [h, sub] = head2(s); const all = okCount(s) === s.st.length; return `
    <div class="sc-chk">
      <div class="sc-scroll">
        <div class="sc-top2"><button type="button" class="sc-xb" data-sc="lay" aria-label="返回">${ic('back')}</button></div>
        <h1 class="sc-bh" aria-live="polite">${h}</h1><p class="sc-bs">${sub}</p>
        <div class="sc-g22">${s.st.map((_, i) => card(s, i)).join('')}</div>
      </div>
      <div class="sc-foot sc-f2"><button type="button" class="sc-wb${all ? '' : ' off'}" data-sc="done"${all ? '' : ' disabled'}>贴完了</button></div>
    </div>`; };

  /* ---------- overlays: menu, alerts, scanner, typing ---------- */
  const menu = () => `<div class="sc-menu" role="menu"><button type="button" role="menuitem" data-sc="go-chk">${ic('qr')}<span>挨个扫一遍</span></button><button type="button" role="menuitem" class="red" data-sc="ask-renew">${ic('renew')}<span>换一套码</span></button></div>`;
  const alert = (t, msg, okT, okA, danger, noT, noA) => `<div class="sc-al" tabindex="-1" role="alertdialog" aria-modal="true" aria-labelledby="sc-al-t"><b id="sc-al-t">${t}</b>${msg ? `<p>${msg}</p>` : ''}<div class="sc-alb"><button type="button" data-sc="${noA || 'shut'}">${noT || '取消'}</button><button type="button" class="${danger ? 'red' : 'pri'}" data-sc="${okA}">${okT}</button></div></div>`;
  const scanner = (s) => { const i = Math.max(0, s.at); const x = s.st[i]; return `
    <div class="sc-cam" role="dialog" aria-modal="true" aria-label="扫第 ${i + 1} 站的码">
      <div class="sc-door"><div class="sc-wall">${QR.svg(s.wall[i], 'sc-q')}</div></div>
      <div class="sc-vf" aria-hidden="true"><i></i><i></i><i></i><i></i><u></u></div>
      <div class="sc-camh"><button type="button" class="sc-xb" data-sc="shut" aria-label="关闭">${ic('x')}</button><span><b>第 ${i + 1} 站 · ${esc(x.name)}</b><small>对准门上的码</small></span></div>
      <button type="button" class="sc-tx" data-sc="type">${ic('kb')}<span>扫不出来，输入码下面的字母</span></button>
    </div>`; };
  const typer = (s) => { const i = Math.max(0, s.at); return `
    <div class="sc-shx" role="dialog" aria-modal="true" aria-labelledby="sc-ty-t">
      <div class="sc-hx"><b id="sc-ty-t">第 ${i + 1} 站 · ${esc(s.st[i].name)}</b><button type="button" class="sc-rb" data-sc="shut" aria-label="关闭">${ic('x')}</button></div>
      ${s.cam === 'no' ? '<p class="sc-hint">相机没打开。输入码下面的字母</p>' : '<p class="sc-hint">输入码下面的字母</p>'}
      <label class="sc-fld"><span>CHEIN-</span><input type="text" inputmode="latin" autocapitalize="characters" autocomplete="off" spellcheck="false" maxlength="30" aria-label="码下面的字母" enterkeyhint="done"></label>
      <p class="sc-err" aria-live="polite"></p>
      <button type="button" class="sc-wb off" data-sc="typed" disabled>核对</button>
      ${s.cam === 'no' ? '<button type="button" class="sc-ln" data-sc="settings">去设置打开相机</button>' : ''}
    </div>`; };
  const overlay = (s) => {
    switch (s.ov) {
      case 'menu': return menu();
      case 'renew': return alert('换一套码？', '打印出来的码马上失效，要重新打印、重新贴。', '换一套', 'renew', true);
      case 'cam-ask': return alert('“城瘾”想访问你的相机', '扫贴在门口的站点码', '好', 'cam-yes', false, '不允许', 'cam-no');
      case 'scan': return scanner(s);
      case 'type': return typer(s);
      default: return '';
    }
  };

  /* ---------- other states ---------- */
  const plain = (inner) => `<div class="sc-plain"><button type="button" class="sc-xb sc-tl" data-back aria-label="返回">${ic('back')}</button><div class="sc-pl">${inner}</div></div>`;
  function html(state) {
    if (state === 'loading') return `<div class="sc-lay" aria-busy="true"><button type="button" class="sc-xb sc-tl" data-back aria-label="关闭">${ic('x')}</button><span class="sc-sk sc-skt"></span><span class="sc-sk sc-sks"></span><div class="sc-desk"><div class="sc-pap sc-top sc-skp"></div></div><div class="sc-foot"><span class="sc-sk sc-skb"></span><span class="sc-sk sc-skc"></span></div></div>`;
    if (state === 'error') return plain('<b>站点码没加载出来</b><button type="button" class="sc-wb" data-sc="reload">重试</button>');
    if (state === 'not-open') return plain('<b>站点码还没开放</b><small>这个功能还在准备</small><button type="button" class="sc-wb" data-back>返回</button>');
    if (state === 'no-permission') return plain(`<span class="sc-lk">${ic('lock')}</span><b>只有主办和管理员能打印站点码</b><button type="button" class="sc-wb" data-back>返回</button>`);
    return '<div class="sc-body"></div><button type="button" class="sc-dim" data-sc="shut" aria-label="关闭" tabindex="-1"></button><div class="sc-ov"></div>';
  }

  /* ---------- print and PDF: real A4 pages ---------- */
  const MM = { four: { q: 66, b: 6, c: 4, s: 3.2 }, one: { q: 150, b: 12, c: 7, s: 5 }, stc: { q: 44, b: 4.2, c: 3.4, s: 0 } };
  function printSheets(s) {
    const list = on(s), per = PER[s.mode], c = COLS[s.mode], r = per / c, z = MM[s.mode], out = [];
    for (let p = 0; p < list.length; p += per) {
      out.push(`<section class="station-codes-sheet" style="grid-template-columns:repeat(${c},1fr);grid-template-rows:repeat(${r},1fr)">${list.slice(p, p + per).map((i) => { const x = s.st[i]; return `<div class="station-codes-cell"${per > 1 ? ' data-cut' : ''}>${QR.svg(x.code, '').replace('<svg ', `<svg style="width:${z.q}mm;height:${z.q}mm" `)}<b style="font-size:${z.b}mm">${i + 1} · ${esc(x.name)}</b><code style="font-size:${z.c}mm">${x.code}</code>${z.s ? `<small style="font-size:${z.s}mm">打开城瘾扫一扫</small>` : ''}</div>`; }).join('')}</section>`);
    }
    return out.join('');
  }
  function doPrint(s) {
    let box = document.querySelector('.station-codes-print');
    if (!box) { box = document.createElement('div'); box.className = 'station-codes-print'; document.body.appendChild(box); }
    box.innerHTML = printSheets(s);
    document.body.classList.add('station-codes-printing');
    const done = () => { document.body.classList.remove('station-codes-printing'); box.innerHTML = ''; window.removeEventListener('afterprint', done); };
    window.addEventListener('afterprint', done);
    window.print();
    setTimeout(done, 0); // print() blocks until the panel closes in most browsers
  }
  // A4 at 200 dpi, one JPEG per page, wrapped in a minimal PDF (vector-free but sharp: 12 px per module on stickers)
  function sheetCanvas(s, list) {
    const D = 200 / 25.4, W = Math.round(210 * D), H = Math.round(297 * D), cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const g = cv.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, W, H);
    const per = PER[s.mode], c = COLS[s.mode], r = per / c, z = MM[s.mode], cw = W / c, ch = H / r;
    list.forEach((i, k) => {
      const x0 = (k % c) * cw, y0 = Math.floor(k / c) * ch, x = s.st[i];
      if (per > 1) { g.save(); g.setLineDash([12, 10]); g.strokeStyle = '#bbb'; g.lineWidth = 2; g.strokeRect(x0 + 1, y0 + 1, cw - 2, ch - 2); g.restore(); }
      const q = QR.encode(x.code), n = q.size + 8, side = z.q * D, m = side / n, qx = Math.round(x0 + (cw - side) / 2), lines = z.s ? 3 : 2;
      const textH = (z.b + z.c + z.s + 6) * D, qy = Math.round(y0 + (ch - side - textH) / 2);
      g.fillStyle = '#000';
      for (let yy = 0; yy < q.size; yy++) for (let xx = 0; xx < q.size; xx++) if (q.dark(xx, yy)) g.fillRect(Math.floor(qx + (xx + 4) * m), Math.floor(qy + (yy + 4) * m), Math.ceil(m), Math.ceil(m));
      g.textAlign = 'center'; g.textBaseline = 'top'; let ty = qy + side + 2 * D;
      g.font = `700 ${z.b * D}px -apple-system,"PingFang SC","Noto Sans CJK SC",sans-serif`; g.fillText(`${i + 1} · ${x.name}`, x0 + cw / 2, ty); ty += (z.b + 2) * D;
      g.font = `500 ${z.c * D}px ui-monospace,Menlo,monospace`; g.fillText(x.code, x0 + cw / 2, ty); ty += (z.c + 2) * D;
      if (lines === 3) { g.fillStyle = '#6b6b6b'; g.font = `${z.s * D}px -apple-system,"PingFang SC",sans-serif`; g.fillText('打开城瘾扫一扫', x0 + cw / 2, ty); }
    });
    return cv;
  }
  function pdfBlob(jpegs, W, H) {
    const enc = new TextEncoder(), parts = [], offs = []; let len = 0;
    const add = (x) => { const b = typeof x === 'string' ? enc.encode(x) : x; parts.push(b); len += b.length; };
    const obj = (n, body) => { offs[n] = len; add(`${n} 0 obj\n`); body.forEach(add); add('\nendobj\n'); };
    const n = jpegs.length, pw = 595.28, ph = 841.89;
    add('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
    obj(1, ['<< /Type /Catalog /Pages 2 0 R >>']);
    obj(2, [`<< /Type /Pages /Count ${n} /Kids [${jpegs.map((_, k) => `${3 + k * 3} 0 R`).join(' ')}] >>`]);
    jpegs.forEach((j, k) => {
      const p = 3 + k * 3, im = p + 1, ct = p + 2, draw = `q ${pw} 0 0 ${ph} 0 0 cm /Im Do Q`;
      obj(p, [`<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pw} ${ph}] /Resources << /XObject << /Im ${im} 0 R >> >> /Contents ${ct} 0 R >>`]);
      obj(im, [`<< /Type /XObject /Subtype /Image /Width ${W} /Height ${H} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${j.length} >>\nstream\n`, j, '\nendstream']);
      obj(ct, [`<< /Length ${draw.length} >>\nstream\n${draw}\nendstream`]);
    });
    const xref = len, total = 3 + n * 3;
    add(`xref\n0 ${total}\n0000000000 65535 f \n${offs.slice(1, total).map((o) => `${String(o).padStart(10, '0')} 00000 n \n`).join('')}trailer\n<< /Size ${total} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF`);
    return new Blob(parts, { type: 'application/pdf' });
  }
  async function doPdf(s) {
    const list = on(s), per = PER[s.mode], jpegs = []; let W = 0, H = 0;
    for (let p = 0; p < list.length; p += per) {
      const cv = sheetCanvas(s, list.slice(p, p + per)); W = cv.width; H = cv.height;
      const url = cv.toDataURL('image/jpeg', 0.95), bin = atob(url.split(',')[1]), u = new Uint8Array(bin.length);
      for (let k = 0; k < bin.length; k++) u[k] = bin.charCodeAt(k);
      jpegs.push(u);
    }
    const a = document.createElement('a'); a.href = URL.createObjectURL(pdfBlob(jpegs, W, H)); a.download = 'station-codes.pdf';
    document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 4000);
  }
  P.stationCodes = { QR, FORMAT, judge, normal, sheets, mint }; // read by the check script and the review panel only

  /* ---------- page ---------- */
  P.page({
    id: 'station-codes', title: '站点码', area: '俱乐部 · 聚会（新）', route: null, parent: 'club-topic-detail',
    nav: false, large: false, dockHide: true,
    states: ['normal', 'one', 'stickers', 'left-out', 'none', 'many', 'check', 'scanning', 'wrong-door', 'foreign', 'not-ours', 'camera-refused', 'all-right', 'renew', 'new-set', 'loading', 'error', 'not-open', 'no-permission'],
    render: ({ state }) => `<div class="station-codes" tabindex="-1">${html(state)}</div>`,
    bind: (screen, ctx) => {
      const root = screen.querySelector('.station-codes'); if (!root) return;
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const $ = (q) => root.querySelector(q);
      if (ctx.state === 'error') { root.addEventListener('click', (e) => { const b = e.target.closest('[data-sc="reload"]'); if (!b) return; b.textContent = '正在加载'; b.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 700); }); return; }
      if (['loading', 'not-open', 'no-permission'].includes(ctx.state)) return;
      const s = seed(ctx.state); let busy = null, scanT = 0;

      /* ----- layout paint: every code keeps its element, so a size change moves it from the old place to the new one ----- */
      const placeKeys = () => {
        const n = pages(s); if (s.pg >= n) s.pg = n - 1;
        root.querySelectorAll('.sc-k').forEach((k) => {
          const i = +k.dataset.k, c = cellOf(i, s.mode), vis = c.pg === s.pg;
          Object.assign(k.style, { left: c.x + '%', top: c.y + '%', width: c.w + '%', height: c.h + '%', opacity: vis ? '' : '0', pointerEvents: vis ? '' : 'none', zIndex: vis ? 2 : 1 });
          k.tabIndex = vis ? 0 : -1; k.setAttribute('aria-hidden', String(!vis));
          const out = s.off.has(i); k.classList.toggle('off', out); k.setAttribute('aria-pressed', String(!out)); k.setAttribute('aria-label', `第 ${i + 1} 站 ${s.st[i].name}，${out ? '不打印' : '打印'}`);
        });
        const desk = $('.sc-desk'); desk.classList.remove('four', 'one', 'stc'); desk.classList.add(s.mode); desk.classList.toggle('stack', n > 1);
        const pg = $('.sc-pgr'); pg.classList.toggle('on', n > 1); $('.sc-pn').textContent = `${s.pg + 1} / ${n}`;
        pg.querySelector('[data-sc="prev"]').disabled = s.pg === 0; pg.querySelector('[data-sc="next"]').disabled = s.pg >= n - 1;
        $('.sc-t1').textContent = title1(s);
        const live = on(s).length > 0; root.querySelectorAll('[data-sc="print"],[data-sc="pdf"]').forEach((b) => { b.disabled = !live; b.classList.toggle('off', !live); });
      };
      const moveSeg = (anim) => {
        const sg = $('.sc-sgm'); if (!sg) return; const i = sg.querySelector('i'), b = sg.querySelector(`[data-v="${s.mode}"]`);
        if (!anim || RM()) i.style.transition = 'none';
        i.style.width = b.offsetWidth + 'px'; i.style.transform = `translateX(${b.offsetLeft - 3}px)`;
        if (!anim || RM()) { void i.offsetWidth; i.style.transition = ''; }
        sg.querySelectorAll('button').forEach((x) => { const y = x === b; x.classList.toggle('on', y); x.setAttribute('aria-pressed', String(y)); });
      };
      const paint = () => {
        $('.sc-body').innerHTML = s.view === 'lay' ? layout(s) : check(s);
        if (s.view === 'lay') { placeKeys(); moveSeg(false); let n = 0; const again = () => { const sg = $('.sc-sgm'); if (!sg || !root.isConnected) return; if (sg.offsetWidth) moveSeg(false); else if (n++ < 60) requestAnimationFrame(again); }; requestAnimationFrame(again); }
        paintOv();
      };
      const paintCheck = () => { const y = $('.sc-scroll') ? $('.sc-scroll').scrollTop : 0; $('.sc-body').innerHTML = check(s); $('.sc-scroll').scrollTop = y; };

      /* ----- overlays ----- */
      const paintOv = () => {
        clearTimeout(scanT);
        const ov = $('.sc-ov'); ov.className = 'sc-ov' + (s.ov ? ' on ' + s.ov : ''); ov.innerHTML = overlay(s);
        $('.sc-dim').classList.toggle('on', !!s.ov && s.ov !== 'scan');
        if (s.ov === 'scan') runScan();
        if (s.ov === 'type') { const inp = ov.querySelector('input'); setTimeout(() => { if (inp.isConnected) inp.focus(); }, RM() ? 0 : 380); inp.addEventListener('input', onType); inp.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); const b = ov.querySelector('[data-sc="typed"]'); if (!b.disabled) b.click(); } }); }
        const f = ov.querySelector('[data-sc="go-chk"],.sc-al'); if (f && s.ov !== 'type') setTimeout(() => { if (f.isConnected) f.focus(); }, 30);
      };
      const shut = () => { s.ov = null; paintOv(); };
      const result = (i, raw) => {
        const r = judge(raw, s.st, i, s.old); s.res[i] = r; s.last = r.k === 'ok' ? -1 : i;
        if (r.k === 'ok') { const pend = s.res.findIndex((x) => x && x.k !== 'ok'); if (pend >= 0) s.last = pend; }
        s.ov = null; paintOv(); paintCheck();
        const card = root.querySelector(`.sc-g22 [data-s="${i}"]`); if (card && !RM()) card.animate([{ transform: 'scale(.94)' }, { transform: 'scale(1.02)' }, { transform: 'none' }], { duration: 360, easing: 'cubic-bezier(.2,.9,.25,1)' });
        if (navigator.vibrate) try { navigator.vibrate(r.k === 'ok' ? 10 : [12, 60, 12]); } catch (e) { /* no haptics */ }
      };
      // the camera "sees" whatever is on that door; it reads the real QR drawn there (a reviewer can also type the letters)
      const runScan = () => { const i = s.at; scanT = setTimeout(() => { if (root.isConnected && s.ov === 'scan' && s.at === i) result(i, s.wall[i]); }, RM() ? 700 : 1300); };
      const onType = (e) => {
        const inp = e.target, v = inp.value.toUpperCase().replace(/[^A-Z0-9-]/g, ''); if (v !== inp.value) inp.value = v;
        const c = normal(v), ok = FORMAT.test(c), b = $('.sc-ov [data-sc="typed"]');
        b.disabled = !ok; b.classList.toggle('off', !ok);
        $('.sc-ov .sc-err').textContent = v && !ok && v.replace(/^CHEIN-/, '').length >= 3 ? '码是 CHEIN- 后面 3 到 24 位字母或数字' : '';
      };
      const openStation = (i) => {
        s.at = i;
        const r = s.res[i];
        // after a wrong result the person fixes the door first; the next scan sees the fixed door
        if (r && r.k === 'bad') { const j = r.j, t = s.wall[i]; s.wall[i] = s.wall[j]; s.wall[j] = t; if (s.res[j] && s.res[j].k === 'bad' && s.res[j].j === i) s.res[j] = null; }
        else if (r && r.k !== 'ok') s.wall[i] = s.st[i].code;
        s.ov = s.cam === 'ask' ? 'cam-ask' : s.cam === 'no' ? 'type' : 'scan'; paintOv();
      };

      /* ----- renew: the old codes stop at once ----- */
      const renew = () => {
        const b = $('.sc-ov [data-sc="renew"]'); if (b) { b.disabled = true; b.textContent = '正在换'; }
        busy = setTimeout(() => {
          if (!root.isConnected) return;
          s.old = s.old.concat(s.st.map((x) => x.code));
          const fresh = mint(Date.now() % 2147483646 + 1, s.st.length); s.st.forEach((x, i) => { x.code = fresh[i]; });
          s.wall = s.wall.map(() => ''); s.res = s.st.map(() => null); s.last = -1; s.renewed = true; s.view = 'lay'; s.ov = null; paint(); P.toast('已换成新码');
        }, 650);
      };

      /* ----- events ----- */
      root.addEventListener('click', (e) => {
        const k = e.target.closest('.sc-k');
        if (k) { const i = +k.dataset.k; s.off.has(i) ? s.off.delete(i) : s.off.add(i); placeKeys(); return; }
        const v = e.target.closest('.sc-sgm [data-v]');
        if (v) { if (v.dataset.v === s.mode) return; const first = s.st.findIndex((_, i) => cellOf(i, s.mode).pg === s.pg); s.mode = v.dataset.v; s.pg = cellOf(Math.max(0, first), s.mode).pg; moveSeg(true); placeKeys(); return; }
        const c = e.target.closest('.sc-g22 [data-s]'); if (c) { openStation(+c.dataset.s); return; }
        const a = e.target.closest('[data-sc]'); if (!a || a.disabled) return;
        switch (a.dataset.sc) {
          case 'menu': s.ov = s.ov === 'menu' ? null : 'menu'; paintOv(); break;
          case 'shut': if (busy && s.ov === 'renew') break; shut(); break;
          case 'prev': s.pg = Math.max(0, s.pg - 1); placeKeys(); break;
          case 'next': s.pg = Math.min(pages(s) - 1, s.pg + 1); placeKeys(); break;
          case 'print': doPrint(s); break;
          case 'pdf': a.disabled = true; doPdf(s).then(() => { P.toast('已存成 PDF'); }, () => { P.toast('PDF 没生成，再试一次'); }).then(() => { a.disabled = false; }); break;
          case 'go-chk': s.ov = null; s.view = 'chk'; paint(); break;
          case 'lay': s.view = 'lay'; paint(); break;
          case 'ask-renew': s.ov = 'renew'; paintOv(); break;
          case 'renew': renew(); break;
          case 'cam-yes': s.cam = 'yes'; s.ov = 'scan'; paintOv(); break;
          case 'cam-no': s.cam = 'no'; s.ov = 'type'; paintOv(); break;
          case 'type': s.ov = 'type'; paintOv(); break;
          case 'typed': { const inp = $('.sc-ov input'); result(s.at, normal(inp.value)); break; }
          case 'settings': P.toast('打开「设置」'); break;
          case 'done': P.toast(`已贴完 ${s.st.length} 张`); P.nav.pop(); break;
          default: break;
        }
      });
      root.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && s.ov) { e.preventDefault(); if (s.ov === 'cam-ask') { s.cam = 'no'; s.ov = 'type'; } else s.ov = null; paintOv(); return; }
        if (s.view === 'lay' && !s.ov && (e.key === 'ArrowLeft' || e.key === 'ArrowRight') && pages(s) > 1 && !e.target.closest('.sc-sgm')) { s.pg = Math.max(0, Math.min(pages(s) - 1, s.pg + (e.key === 'ArrowRight' ? 1 : -1))); placeKeys(); }
      });
      // swipe the paper to the next sheet
      let sx = null;
      root.addEventListener('pointerdown', (e) => { if (e.target.closest('.sc-desk')) sx = e.clientX; });
      root.addEventListener('pointerup', (e) => { if (sx === null) return; const d = e.clientX - sx; sx = null; if (Math.abs(d) > 50 && pages(s) > 1) { s.pg = Math.max(0, Math.min(pages(s) - 1, s.pg + (d < 0 ? 1 : -1))); placeKeys(); } });
      paint();
      if (ctx.state === 'new-set') setTimeout(() => { if (root.isConnected) P.toast('已换成新码'); }, 350);
    },
  });

  /* review panel names for the states this page adds */
  P.stateNames = P.stateNames || {};
  Object.entries({ one: '一张一页', stickers: '小贴纸', 'left-out': '点掉一张', none: '一个也没选', many: '十二站以上', check: '挨个扫', scanning: '正在扫', 'wrong-door': '贴错门了', foreign: '别的场次的码', 'not-ours': '不是城瘾的码', 'camera-refused': '相机没打开 · 输入字母', 'all-right': '全部贴对', renew: '换一套码 · 确认', 'new-set': '换好了新码', 'not-open': '还没开放', 'no-permission': '没有权限' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });

  /* ---------- styles (ported from the spec, every rule under .station-codes; print rules under station-codes-*) ---------- */
  const st = document.createElement('style');
  st.textContent = `
.station-codes{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;outline:0}
.station-codes button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.station-codes button:active{transform:scale(.97)}
.station-codes :focus-visible{outline:2px solid #fff;outline-offset:2px}
.station-codes .sc-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.station-codes .sc-body{position:absolute;inset:0}
.station-codes .sc-xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.station-codes .sc-tl{position:absolute;left:14px;top:52px;z-index:6}
.station-codes .sc-tr{position:absolute;right:14px;top:52px;z-index:6}
.station-codes .sc-rb{width:34px;height:34px;border-radius:50%;background:#2c2c2e;color:#fff;border:0;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;flex:0 0 auto}
.station-codes .sc-rb .sc-i{width:18px;height:18px}
.station-codes .sc-rb:disabled{opacity:.35;cursor:default}
.station-codes .sc-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.station-codes .sc-wb.off,.station-codes .sc-wb:disabled{background:#2c2c2e;color:#a1a1a6;cursor:default}
.station-codes .sc-wb.off:active,.station-codes .sc-wb:disabled:active{transform:none}
.station-codes .sc-bh{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:14px 18px 0;margin:0}
.station-codes .sc-bs{color:#a1a1a6;font-size:13.5px;padding:4px 18px 0;margin:0;font-variant-numeric:tabular-nums}
/* 1 layout */
.station-codes .sc-lay{position:absolute;inset:0}
.station-codes .sc-t1{position:absolute;left:0;right:0;top:96px;padding-top:8px;font-variant-numeric:tabular-nums}
.station-codes .sc-segw{position:absolute;left:14px;right:14px;top:160px;display:flex;justify-content:center}
.station-codes .sc-sgm{display:flex;background:#1c1c1e;border-radius:19px;padding:3px;height:38px;position:relative}
.station-codes .sc-sgm button{border:0;background:none;color:#a1a1a6;font-size:13.5px;font-weight:600;padding:0 13px;border-radius:16px;position:relative;z-index:1;cursor:pointer;white-space:nowrap;min-width:44px}
.station-codes .sc-sgm button.on{color:#000}
.station-codes .sc-sgm i{position:absolute;top:3px;bottom:3px;left:3px;border-radius:16px;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.12);transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.station-codes .sc-desk{position:absolute;left:0;right:0;top:214px;height:436px;display:flex;justify-content:center;isolation:isolate;touch-action:pan-y}
.station-codes .sc-pap{position:absolute;top:0;left:50%;margin-left:-150px;width:300px;height:424px;background:#fff;color:#111;box-shadow:0 18px 50px rgba(0,0,0,.6);transition:transform .4s cubic-bezier(.2,.9,.25,1)}
.station-codes .sc-b1,.station-codes .sc-b2{z-index:-1;opacity:0;transition:transform .4s cubic-bezier(.2,.9,.25,1),opacity .3s}
.station-codes .sc-b1{background:#efefef}
.station-codes .stack .sc-b1,.station-codes .stack .sc-b2{opacity:1}
.station-codes .stack .sc-b1{transform:translate(9px,7px)}
.station-codes .stack .sc-b2{transform:translate(18px,14px);background:#dedede}
.station-codes .sc-k{position:absolute;border:0;background:none;color:#111;padding:0;text-align:center;cursor:pointer;transition:left .42s cubic-bezier(.2,.9,.25,1),top .42s cubic-bezier(.2,.9,.25,1),width .42s cubic-bezier(.2,.9,.25,1),height .42s cubic-bezier(.2,.9,.25,1),opacity .25s;display:flex;flex-direction:column;align-items:center;justify-content:center;outline:1px dashed #c4c4c4;outline-offset:-.5px;overflow:hidden}
.station-codes .sc-k:focus-visible{outline:2px solid #111;outline-offset:-2px}
.station-codes .sc-k svg.sc-q{display:block;width:62%;height:auto;flex:0 0 auto}
.station-codes .sc-k code{white-space:nowrap}
.station-codes .sc-k b{font-size:15px;font-weight:700;margin-top:2px;line-height:1.2;white-space:nowrap}
.station-codes .sc-k code{font:500 10px/1.3 ui-monospace,Menlo,monospace;letter-spacing:.04em;margin-top:2px}
.station-codes .sc-k small{font-size:11px;color:#6b6b6b}
.station-codes .one .sc-k b{font-size:29px}
.station-codes .one .sc-k code{font-size:15px;margin-top:4px}
.station-codes .one .sc-k small{font-size:16px;margin-top:3px}
.station-codes .stc .sc-k svg.sc-q{width:64%}
.station-codes .stc .sc-k b{font-size:11px;margin-top:0;white-space:nowrap}
.station-codes .stc .sc-k code{font-size:12px;margin:-2px 0 -4px;letter-spacing:0;white-space:nowrap;transform:scale(.6)}
.station-codes .stc .sc-k small{display:none}
.station-codes .sc-k.off svg.sc-q,.station-codes .sc-k.off b,.station-codes .sc-k.off code,.station-codes .sc-k.off small{opacity:.14}
.station-codes .sc-pgr{position:absolute;left:0;right:0;top:654px;display:flex;align-items:center;justify-content:center;gap:14px;opacity:0;visibility:hidden;transition:opacity .25s}
.station-codes .sc-pgr.on{opacity:1;visibility:visible}
.station-codes .sc-pn{min-width:54px;text-align:center;color:#a1a1a6;font-size:13.5px;font-variant-numeric:tabular-nums}
.station-codes .sc-note{position:absolute;left:18px;right:18px;top:700px;margin:0;text-align:center;color:#a1a1a6;font-size:13.5px}
.station-codes .sc-foot{position:absolute;left:14px;right:14px;bottom:34px;display:grid;grid-template-columns:1fr 54px;gap:8px;z-index:4}
.station-codes .sc-foot .sc-sv{width:54px;height:54px;background:#2c2c2e}
.station-codes .sc-foot .sc-sv:disabled{color:#636366;cursor:default}
.station-codes .sc-f2{display:block;padding-top:28px;bottom:0;left:0;right:0;padding:28px 14px 34px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 40%)}
/* 2 check */
.station-codes .sc-chk{position:absolute;inset:0}
.station-codes .sc-scroll{position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;padding-bottom:130px}
.station-codes .sc-scroll::-webkit-scrollbar{display:none}
.station-codes .sc-top2{padding:52px 14px 0}
.station-codes .sc-g22{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:18px 14px 0}
.station-codes .sc-g22 button{height:158px;border:0;border-radius:26px;background:#1c1c1e;color:#fff;text-align:left;padding:16px;position:relative;cursor:pointer;transition:background .3s,color .3s,transform .16s cubic-bezier(.2,.8,.2,1)}
.station-codes .sc-g22 button em{position:absolute;left:16px;top:16px;font-style:normal;font-size:40px;font-weight:800;letter-spacing:-.03em;line-height:1;display:block}
.station-codes .sc-g22 button b{position:absolute;left:16px;right:12px;bottom:34px;font-size:16px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.station-codes .sc-g22 button small{position:absolute;left:16px;right:12px;bottom:15px;font-size:13px;color:#a1a1a6;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.station-codes .sc-g22 .sc-m{position:absolute;right:14px;top:14px;width:30px;height:30px;border-radius:50%;background:#2c2c2e;display:flex;align-items:center;justify-content:center}
.station-codes .sc-g22 .sc-m .sc-i{width:17px;height:17px}
.station-codes .sc-g22 button.ok{background:#fff;color:#111}
.station-codes .sc-g22 button.ok small{color:#6b6b6b}
.station-codes .sc-g22 button.ok .sc-m{background:#111;color:#fff}
.station-codes .sc-g22 button.bad{box-shadow:inset 0 0 0 2px #fff}
.station-codes .sc-g22 button.bad small{color:#fff}
/* overlays */
.station-codes .sc-dim{position:absolute;inset:0;background:rgba(0,0,0,.45);z-index:38;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%;padding:0}
.station-codes .sc-dim.on{opacity:1;pointer-events:auto}
.station-codes .sc-dim:active{transform:none}
.station-codes .sc-ov{position:absolute;inset:0;z-index:40;pointer-events:none}
.station-codes .sc-ov>*{pointer-events:auto}
.station-codes .sc-menu{position:absolute;right:14px;top:96px;width:224px;border-radius:22px;background:rgba(44,44,46,.94);-webkit-backdrop-filter:blur(30px);backdrop-filter:blur(30px);padding:6px;transform-origin:top right;animation:station-codes-pop .28s cubic-bezier(.2,.9,.25,1.1)}
.station-codes .sc-menu button{display:flex;align-items:center;gap:12px;width:100%;min-height:46px;border:0;background:none;color:#fff;font-size:16px;padding:0 14px;border-radius:16px;cursor:pointer;text-align:left}
.station-codes .sc-menu button:hover{background:rgba(255,255,255,.06)}
.station-codes .sc-menu button+button{box-shadow:0 -.5px 0 rgba(255,255,255,.12)}
.station-codes .sc-menu .red span{font-weight:600}
.station-codes .sc-al{position:absolute;left:50%;top:50%;width:286px;transform:translate(-50%,-50%);border-radius:34px;background:#2c2c2e;padding:22px 18px 16px;text-align:center;animation:station-codes-al .3s cubic-bezier(.2,.9,.25,1.1)}
.station-codes .sc-al:focus{outline:0}
.station-codes .sc-al b{display:block;font-size:17px;font-weight:600;line-height:1.3}
.station-codes .sc-al p{margin:6px 0 0;color:#d0d0d4;font-size:14px;line-height:1.45}
.station-codes .sc-alb{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:18px}
.station-codes .sc-alb button{height:46px;border-radius:23px;border:0;background:#3a3a3c;color:#fff;font-size:16px;font-weight:500;cursor:pointer}
.station-codes .sc-alb .pri,.station-codes .sc-alb .red{background:#fff;color:#000;font-weight:600}
.station-codes .sc-alb button:disabled{opacity:.6}
.station-codes .sc-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:#1c1c1e;color:#fff;padding:16px;animation:station-codes-up .42s cubic-bezier(.2,.9,.25,1)}
.station-codes .sc-hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
.station-codes .sc-hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
.station-codes .sc-hint{margin:8px 0 14px;color:#a1a1a6;font-size:14px}
.station-codes .sc-fld{display:flex;align-items:center;height:54px;border-radius:16px;background:#2c2c2e;padding:0 14px;font:500 19px/1 ui-monospace,Menlo,monospace;letter-spacing:.06em;cursor:text}
.station-codes .sc-fld span{color:#8e8e93}
.station-codes .sc-fld input{flex:1;min-width:0;border:0;background:none;color:#fff;font:inherit;letter-spacing:inherit;outline:0;padding:0 0 0 2px;text-transform:uppercase}
.station-codes .sc-fld:focus-within{box-shadow:inset 0 0 0 2px #fff}
.station-codes .sc-err{min-height:20px;margin:6px 2px 8px;color:#fff;font-size:13px}
.station-codes .sc-ln{display:block;margin:8px auto 0;border:0;background:none;color:#fff;font-size:15px;font-weight:600;padding:10px 14px;min-height:44px;cursor:pointer;text-decoration:underline;text-underline-offset:3px}
.station-codes .sc-cam{position:absolute;inset:0;background:#000;animation:station-codes-up .42s cubic-bezier(.2,.9,.25,1);overflow:hidden}
.station-codes .sc-door{position:absolute;inset:0;background:radial-gradient(120% 80% at 50% 45%,#3a3a3a,#141414 70%);display:flex;align-items:center;justify-content:center;perspective:900px}
.station-codes .sc-wall{width:150px;padding:0;background:#fff;box-shadow:0 10px 30px rgba(0,0,0,.5);transform:rotateY(-14deg) rotateX(6deg) rotate(-2deg);margin-top:-30px}
.station-codes .sc-wall svg{display:block;width:100%;height:auto}
.station-codes .sc-vf{position:absolute;left:50%;top:50%;width:236px;height:236px;transform:translate(-50%,calc(-50% - 30px))}
.station-codes .sc-vf i{position:absolute;width:34px;height:34px;border:4px solid #fff}
.station-codes .sc-vf i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0;border-radius:18px 0 0 0}
.station-codes .sc-vf i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0;border-radius:0 18px 0 0}
.station-codes .sc-vf i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0;border-radius:0 0 0 18px}
.station-codes .sc-vf i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0;border-radius:0 0 18px 0}
.station-codes .sc-vf u{position:absolute;left:14px;right:14px;top:10px;height:2px;background:rgba(255,255,255,.85);box-shadow:0 0 14px rgba(255,255,255,.7);animation:station-codes-scan 1.3s ease-in-out infinite alternate}
.station-codes .sc-camh{position:absolute;left:14px;right:14px;top:52px;display:flex;align-items:center;gap:12px}
.station-codes .sc-camh span{display:flex;flex-direction:column}
.station-codes .sc-camh b{font-size:17px;font-weight:600}
.station-codes .sc-camh small{color:#d0d0d4;font-size:13px}
.station-codes .sc-tx{position:absolute;left:50%;bottom:44px;transform:translateX(-50%);display:flex;align-items:center;gap:8px;height:48px;border-radius:24px;border:0;background:rgba(30,30,32,.72);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;font-size:15px;font-weight:600;padding:0 18px;white-space:nowrap;cursor:pointer}
.station-codes .sc-tx:active{transform:translateX(-50%) scale(.97)}
/* other states */
.station-codes .sc-plain{position:absolute;inset:0}
.station-codes .sc-pl{position:absolute;left:24px;right:24px;top:300px;display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px}
.station-codes .sc-pl b{font-size:22px;font-weight:700}
.station-codes .sc-pl small{color:#a1a1a6;font-size:14px}
.station-codes .sc-pl .sc-wb{width:200px;margin-top:18px}
.station-codes .sc-lk{width:64px;height:64px;border-radius:50%;background:#1c1c1e;display:flex;align-items:center;justify-content:center;margin-bottom:8px}
.station-codes .sc-lk .sc-i{width:26px;height:26px}
.station-codes .sc-sk{display:block;background:#1c1c1e;border-radius:14px;position:relative;overflow:hidden}
.station-codes .sc-sk:after,.station-codes .sc-skp:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(255,255,255,0),rgba(255,255,255,.06),rgba(255,255,255,0));transform:translateX(-100%);animation:station-codes-sh 1.2s infinite}
.station-codes .sc-skt{position:absolute;left:18px;top:124px;width:210px;height:34px}
.station-codes .sc-sks{position:absolute;left:50%;top:160px;width:240px;height:38px;transform:translateX(-50%);border-radius:19px}
.station-codes .sc-skp{background:#1c1c1e;box-shadow:none;overflow:hidden}
.station-codes .sc-skb{height:54px;border-radius:27px}
.station-codes .sc-skc{width:54px;height:54px;border-radius:50%}
@keyframes station-codes-sh{to{transform:translateX(100%)}}
@keyframes station-codes-pop{from{opacity:0;transform:scale(.6)}to{opacity:1;transform:none}}
@keyframes station-codes-al{from{opacity:0;transform:translate(-50%,-50%) scale(1.12)}to{opacity:1;transform:translate(-50%,-50%)}}
@keyframes station-codes-up{from{transform:translateY(100%)}to{transform:none}}
@keyframes station-codes-scan{to{top:220px}}
.reduce-motion .station-codes *{animation:none!important;transition:none!important}
@media (prefers-reduced-motion:reduce){.station-codes *{animation:none!important;transition:none!important}}
.station-codes-print{display:none}
@media print{
  body.station-codes-printing>*:not(.station-codes-print){display:none!important}
  html:has(body.station-codes-printing),body.station-codes-printing{margin:0!important;padding:0!important;background:#fff!important;display:block!important;height:auto!important;min-height:0!important;overflow:visible!important}
  body.station-codes-printing .station-codes-print{display:block;position:static!important;margin:0;padding:0}
  .station-codes-print .station-codes-sheet{width:210mm;height:297mm;display:grid;box-sizing:border-box;break-after:page;page-break-after:always;page:station-codes;-webkit-print-color-adjust:exact;print-color-adjust:exact}
  .station-codes-print .station-codes-cell{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:1.2mm;color:#000;font-family:-apple-system,"PingFang SC",sans-serif}
  .station-codes-print .station-codes-cell[data-cut]{outline:.25mm dashed #bbb;outline-offset:-.15mm}
  .station-codes-print .station-codes-cell svg{display:block;shape-rendering:crispEdges}
  .station-codes-print .station-codes-cell code{font-family:ui-monospace,Menlo,monospace;letter-spacing:.04em}
  .station-codes-print .station-codes-cell small{color:#555}
}
@page station-codes{size:A4;margin:0}
`;
  document.head.appendChild(st);
})(window.Proto);
