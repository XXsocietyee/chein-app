/* studio2-site · 去现场看过: the author checks every place of a story by going there.
   Spec: handoff/ui2-1222/r3-phones.html §st (S1 all places · S2 opening hours · S3 at the door) and briefs/studio2-site.md.
   Changed since the drawing (brief, 12-22): the bottom button goes back to the story (review is studio2-versions);
   备选地点 is optional; the questions at the door are the same for every place; the photo never leaves the phone.
   One door per chapter that has a place. Colour = checked (30 days), black and white = expired, empty frame = never.
   A check belongs to a chapter id AND its place: when the place changes, the check is void.
   The page never reads the phone's position. A photo is redrawn on a canvas before it is kept, so no metadata survives. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const ID = 'studio2-site';
  const DAY = 86400000;
  const VALID_DAYS = 30;

  Object.assign(P.stateNames, {
    'site-all': '全部已到访', 'site-expired': '一处过期', 'site-denied': '无法使用相机', 'site-hours': '营业时间', 'site-closed': '全周未营业',
    'site-door': '门口照片', 'site-q1': '问题 1 容纳四人', 'site-q2': '问题 2 营业时间标识', 'site-q3': '问题 3 轮椅通行',
    'site-done': '已到访', 'site-none': '暂无地点',
  });
  P.parents[ID] = 'studio2-editor';

  /* ---------------- engine (ported to Studio2SiteLogic.swift) ---------------- */
  const E = {};
  const pad = (n) => String(n).padStart(2, '0');
  E.placeKey = (p) => (p ? [p.name, p.latitude.toFixed(5), p.longitude.toFixed(5)].join('|') : '');
  /* 30 calendar days later at the same wall-clock time (a clock change in between does not move it) */
  E.expiry = (at) => { const d = new Date(at); d.setDate(d.getDate() + VALID_DAYS); return d.getTime(); };
  E.status = (ch, rec, now) => {
    if (!ch.place || !rec || rec.chapterID !== ch.id || rec.placeKey !== E.placeKey(ch.place)) return 'no';
    return now < E.expiry(rec.at) ? 'ok' : 'old';
  };
  /* opening hours: per weekday (Mon first) null = closed, else {o, c, b} in minutes; c may pass 24:00, b = [start, end] break */
  E.segs = (d) => (!d ? [] : d.b ? [[d.o, d.b[0]], [d.b[1], d.c]] : [[d.o, d.c]]);
  E.isOpen = (days, i, t) => {
    if (E.segs(days[i]).some(([a, z]) => t >= a && t < z)) return true;
    return E.segs(days[(i + 6) % 7]).some(([a, z]) => t >= a - 1440 && t < z - 1440); // the night before ran past midnight
  };
  /* only the weekdays the author filled in are open or closed; the others are unknown (filled: indices, default all) */
  const ALL = [0, 1, 2, 3, 4, 5, 6];
  E.closedDays = (days, t, filled) => (filled || ALL).slice().sort().filter((i) => !E.isOpen(days, i, t));
  E.openDays = (days, t, filled) => (filled || ALL).slice().sort().filter((i) => E.isOpen(days, i, t));
  const W = ['一', '二', '三', '四', '五', '六', '日'];
  E.hoursTitle = (days, t, filled) => {
    const known = filled || ALL;
    if (!known.length) return '未填写营业时间';
    const no = E.closedDays(days, t, known), yes = E.openDays(days, t, known), all = known.length === 7;
    const list = (a) => a.map((i) => W[i]).join('、');
    if (!yes.length && all) return '全周未营业';
    if (!no.length && all) return '每天营业';
    if (!no.length) return '周' + list(yes) + '营业';
    if (no.length > 3 && all && yes.length) return '仅周' + list(yes) + '营业';
    return '周' + list(no) + '未营业';
  };
  E.clock = (m) => (m >= 1440 ? '次日 ' : '') + Math.floor((m % 1440) / 60) + ':' + pad(m % 60);
  E.missing = (chs, recs, now) => chs.filter((c) => c.place && E.status(c, recs[c.id], now) !== 'ok').length;
  P.s2site = E;

  /* ---------------- sample draft (same shape as Studio2Draft; names are samples) ---------------- */
  const T = (x) => ({ text: { style: 'body', runs: [{ text: x }] } });
  const PL = {
    c1: { name: '外滩源 33 号', address: '中山东一路 33 号', latitude: 31.2428, longitude: 121.4893, radius: 50 },
    c2: { name: '海关大楼', address: '中山东一路 13 号', latitude: 31.2377, longitude: 121.4906, radius: 50 },
    c3: { name: '圆明园路', address: '近北京东路', latitude: 31.2425, longitude: 121.4878, radius: 30 },
    c4: { name: '外白渡桥', address: '中山东一路、北苏州路口', latitude: 31.2449, longitude: 121.4904, radius: 50 },
  };
  const PHOTO = { c1: 'assets/gameplay/xm-sh-bulgari.jpg', c2: 'assets/gameplay/xm-sh-peninsula.jpg', c3: 'assets/gameplay/xm-sh-rockbund.jpg', c4: 'assets/city-camera.jpg' };
  const H = (o, c, b) => ({ o: o * 60, c: c * 60, b: b ? [b[0] * 60, b[1] * 60] : null });
  function sampleDraft(none) {
    if (none) return { id: 'd1', title: '雨夜的来信', chapters: [{ id: 'c1', title: '序章', place: null, blocks: [T('雨停的时候，你捡到一封没有署名的信。')] }] };
    return { id: 'd1', title: '雨夜的来信', chapters: [
      { id: 'c1', title: '外滩源', place: PL.c1, blocks: [{ placeGate: {} }, T('门口捡到一封没有署名的信。')] },
      { id: 'c2', title: '钟楼下', place: PL.c2, blocks: [{ placeGate: {} }, T('信封里只有一张旧船票。')] },
      { id: 'c3', title: '靠窗的位子', place: PL.c3, blocks: [{ placeGate: {} }, T('二楼靠窗的位子上，有人留了一杯茶。')] },
      { id: 'c4', title: '外白渡桥', place: PL.c4, blocks: [{ placeGate: {} }, T('桥上的风很大。')] },
    ] };
  }
  const rec = (ch, daysAgo, extra) => Object.assign({ chapterID: ch.id, placeKey: E.placeKey(ch.place), at: Date.now() - daysAgo * DAY, photo: PHOTO[ch.id], answers: { crowd: true, sign: true, wheel: false } }, extra || {});
  /* nothing entered yet: every weekday unknown, never 每天都开门 */
  const defaultHours = () => ({ days: [null, null, null, null, null, null, null], filled: [], arrive: 15 * 60 + 20, rain: '', stand: '', wheel: '' });

  /* page model, reseeded when the review panel picks a state */
  let M = null;
  function seed(state) {
    const d = sampleDraft(state === 'site-none');
    const m = { state, draft: d, recs: {}, hours: {}, view: 'list', cam: null, hv: null, flash: null, sheet: null };
    if (state !== 'site-none') {
      const [c1, c2, c3, c4] = d.chapters;
      m.recs.c1 = rec(c1, 3); m.recs.c2 = rec(c2, 3, { answers: { crowd: true, sign: false, wheel: true } });
      if (state === 'site-all') { m.recs.c3 = rec(c3, 1, { answers: { crowd: true, sign: true, wheel: false } }); m.recs.c4 = rec(c4, 1); }
      else if (state === 'site-expired') { m.recs.c3 = rec(c3, VALID_DAYS + 4); m.recs.c4 = rec(c4, 2); }
      else m.recs.c3 = rec(c3, VALID_DAYS + 4);
      d.chapters.forEach((c) => { m.hours[c.id] = defaultHours(); });
      m.hours.c3 = { days: [null, H(10, 21), H(10, 21), H(10, 21), H(10, 21), H(9, 22), H(9, 18)], filled: [0, 1, 2, 3, 4, 5, 6], arrive: 15 * 60 + 20, rain: '二楼走廊', stand: '门口右手边', wheel: '一级台阶' };
      if (state === 'site-closed') m.hours.c3.arrive = 22 * 60 + 40;
      if (state === 'site-hours' || state === 'site-closed') openHours(m, 2, 'list');
      const camAt = { 'site-door': 0, 'site-denied': 0, 'site-q1': 1, 'site-q2': 2, 'site-q3': 3, 'site-done': 4 }[state];
      if (camAt !== undefined) {
        openCam(m, 2, state === 'site-denied');
        const c = m.cam;
        if (camAt > 0) { c.photo = PHOTO.c3; c.k = 1; }
        if (camAt > 1) c.k = camAt;
        if (state === 'site-q3' || state === 'site-done') { c.ans.crowd = true; c.ans.sign = true; }
        if (state === 'site-q2') c.ans.crowd = true;
        if (state === 'site-done') c.ans.wheel = false;
      }
    }
    return m;
  }
  function openCam(m, i, denied) {
    const ch = m.draft.chapters[i];
    m.view = 'cam';
    m.cam = { i, k: 0, photo: null, denied: !!denied, ans: {}, steps: ['crowd', 'sign', 'wheel'] };
  }
  function openHours(m, i, back) {
    const ch = m.draft.chapters[i];
    const h = m.hours[ch.id] || defaultHours();
    m.view = 'hours';
    m.hv = { i, back, h: JSON.parse(JSON.stringify(h)) };
  }
  const Q = {
    crowd: ['可容纳四人？', '可容纳', '不可容纳', '容纳四人'],
    sign: ['有营业时间标识？', '有标识', '未标注', '营业时间标识'],
    wheel: ['轮椅可通行？', '可通行', '不可通行', '轮椅通行'],
  };
  function answer(m, yes) {
    const c = m.cam, key = c.steps[c.k - 1];
    c.ans[key] = yes;
    c.k += 1;
  }
  function saveCam(m) {
    const c = m.cam, ch = m.draft.chapters[c.i];
    m.recs[ch.id] = { chapterID: ch.id, placeKey: E.placeKey(ch.place), at: Date.now(), photo: c.photo, answers: Object.assign({}, c.ans) };
    /* 轮椅可通行？ fills an empty 轮椅通行 row; the author can change it */
    const h = m.hours[ch.id] || defaultHours();
    if (!h.wheel && c.ans.wheel !== undefined) h.wheel = c.ans.wheel ? '可通行' : '不可通行';
    m.hours[ch.id] = h;
    m.flash = ch.id;
  }
  const md = (t) => { const d = new Date(t); return `${d.getMonth() + 1}月${d.getDate()}日`; };

  /* ---------------- styles (spec .s2p / .sit / .hrs / .cmr, scoped under .studio2-site) ---------------- */
  const R = '.studio2-site';
  const CSS = `
.phone:has(.studio2-site-scr:not(.under):not(.leave) .studio2-site.studio2-site-lt) .status{color:#111}
.phone:has(.studio2-site-scr:not(.under):not(.leave) .studio2-site.studio2-site-lt) .status svg{filter:invert(1) brightness(.1)}
.studio2-site-scr{background:#f3f4f4!important;overflow:hidden!important}
${R}{position:absolute;inset:0;background:#f3f4f4;color:#111;font:14px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden}
${R}.studio2-site-dk{background:#000;color:#fff}
${R} svg.i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${R} button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
${R} button:active{transform:scale(.97)}
${R} :focus-visible{outline:2px solid #000;outline-offset:2px}
${R}.studio2-site-dk :focus-visible{outline-color:#fff}
${R} .scroll{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none}
${R} .scroll::-webkit-scrollbar{display:none}
${R} .in{padding:50px 14px 110px}
${R} .hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
${R} .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
${R} .rb svg.i{width:19px;height:19px}
${R} .H{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:16px 4px 0}
${R} .S{color:#7a7a7a;font-size:13.5px;padding:4px 4px 16px;font-variant-numeric:tabular-nums}
${R} .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
${R} .tb{border:0;background:none;color:#6b6b6b;font-size:14.5px;height:44px;width:100%;cursor:pointer}
${R} .btm{position:absolute;left:0;right:0;bottom:0;padding:34px 14px 22px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 34%);z-index:9;display:flex;gap:8px}
${R} .dr{position:relative;display:block;width:100%;height:98px;border:0;border-radius:24px;margin-top:8px;padding:0;overflow:hidden;text-align:left;color:#fff;background:#fff;cursor:pointer}
${R} .dr .ph{position:absolute;inset:0;background-size:cover;background-position:center;transition:filter .7s}
${R} .dr .ph:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.62),rgba(0,0,0,.12) 78%)}
${R} .dr.old .ph{filter:grayscale(1) contrast(.86) brightness(.92)}
${R} .dr .tx{position:absolute;left:18px;bottom:14px;right:66px}
${R} .dr b{display:block;font-size:19px;font-weight:700;letter-spacing:-.01em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${R} .dr small{font-size:13px;opacity:.92}
${R} .dr.no{background:transparent;color:#111;box-shadow:inset 0 0 0 1.5px #c6c7c7}
${R} .dr.no .ph{display:none}
${R} .dr.no small{color:#6b6b6b;opacity:1}
${R} .dr .cam{position:absolute;right:14px;top:50%;margin-top:-20px;width:40px;height:40px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center}
${R} .dr.no .cam{background:#111;color:#fff}
${R} .dr.ok .cam{display:none}
${R} .skd{height:98px;border-radius:24px;margin-top:8px;background:linear-gradient(90deg,#e6e7e7 30%,#eeefef 50%,#e6e7e7 70%);background-size:300% 100%;animation:studio2-site-sh 1.4s linear infinite}
${R} .skd.t{height:38px;width:55%;border-radius:12px;margin:18px 4px 22px}
@keyframes studio2-site-sh{from{background-position:100% 0}to{background-position:-200% 0}}
${R} .er{padding:60px 4px 0}
${R} .er p{color:#6b6b6b;font-size:15px;margin:6px 0 0}
${R} .hrs{background:#fff;border-radius:26px;padding:16px 14px 12px;position:relative;touch-action:none}
${R} .hrs .plot{position:relative;height:188px;display:grid;grid-template-columns:repeat(7,1fr)}
${R} .hrs .d{position:relative}
${R} .hrs .d i{position:absolute;left:50%;width:20px;margin-left:-10px;border-radius:10px;background:#c9caca;transition:background .22s}
${R} .hrs .d.in i{background:#111}
${R} .hrs .d.cl i{background:none;box-shadow:inset 0 0 0 1.5px #d2d3d3}
${R} .hrs .dn{display:grid;grid-template-columns:repeat(7,1fr);text-align:center;padding-top:3px}
${R} .hrs .dn button{border:0;background:none;font-size:13.5px;color:#8a8a8a;height:36px;cursor:pointer;padding:0}
${R} .hrs .dn button.o{font-weight:600;color:#111}
${R} .hrs .ln{position:absolute;left:0;right:0;height:44px;margin-top:-22px;cursor:ns-resize;z-index:3;border:0;background:none;padding:0;touch-action:none}
${R} .hrs .ln:active{transform:none}
${R} .hrs .ln:before{content:"";position:absolute;left:0;right:0;top:21px;height:2px;background:#111;box-shadow:0 0 0 1.5px #fff}
${R} .hrs .ln span{position:absolute;left:50%;top:7px;transform:translateX(-50%);height:30px;border-radius:15px;background:#111;color:#fff;font-size:14.5px;font-weight:600;padding:0 13px;line-height:30px;font-variant-numeric:tabular-nums;white-space:nowrap;box-shadow:0 0 0 3px #fff}
${R} .lst{background:#fff;border-radius:24px;padding:0 16px;margin-top:10px}
${R} .lst .r{display:flex;align-items:center;gap:12px;min-height:54px;font-size:15.5px;width:100%;border:0;background:none;color:#111;padding:0;text-align:left;cursor:pointer}
${R} .lst .r:active{transform:none}
${R} .lst .r+.r{border-top:1px solid #ededed}
${R} .lst .r svg.i{width:21px;height:21px}
${R} .lst .r em{margin-left:auto;font-style:normal;color:#6b6b6b;font-size:14.5px;text-align:right}
${R} .lst .r em.e{color:#a5a5a5}
${R} .vw{position:absolute;left:0;right:0;top:0;height:520px;background:#1c1c1e center/cover;transition:all .55s cubic-bezier(.2,.9,.25,1)}
${R} .vw:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.5),rgba(0,0,0,0) 26%,rgba(0,0,0,0) 78%,#000)}
${R}.studio2-site-q .vw{left:14px;right:14px;top:104px;height:390px;border-radius:26px}
${R}.studio2-site-q.studio2-site-z .vw{height:236px}
${R}.studio2-site-q .vw:after{border-radius:26px;background:none}
${R} .fr{position:absolute;left:36px;right:36px;top:150px;height:270px;z-index:2;transition:opacity .2s;pointer-events:none}
${R} .fr i{position:absolute;width:34px;height:34px;border:3px solid #fff}
${R} .fr i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0;border-radius:14px 0 0 0}
${R} .fr i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0;border-radius:0 14px 0 0}
${R} .fr i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0;border-radius:0 0 0 14px}
${R} .fr i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0;border-radius:0 0 14px 0}
${R}.studio2-site-q .fr,${R}.studio2-site-den .fr{opacity:0}
${R} .fl{position:absolute;inset:0;background:#fff;opacity:0;z-index:8;pointer-events:none}
${R} .xw{position:absolute;left:14px;top:52px;z-index:6}
${R} .xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
${R} .xb svg.i{width:19px;height:19px}
${R} .pg{position:absolute;left:64px;right:64px;top:69px;display:flex;gap:4px;z-index:5}
${R} .pg i{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.32);transition:background .3s}
${R} .pg i.f{background:#fff}
${R} .pn{position:absolute;left:0;right:0;bottom:0;padding:0 16px 28px;z-index:5;text-align:center}
${R} .pn h4{font-size:25px;font-weight:700;letter-spacing:-.01em;line-height:1.25;margin:0 0 18px}
${R} .pn p{color:#a1a1a6;font-size:15px;margin:-10px 0 18px}
${R} .shut{width:76px;height:76px;border-radius:50%;background:#fff;border:0;box-shadow:0 0 0 4px #000,0 0 0 7px #fff;cursor:pointer;margin:8px auto 14px;display:block}
${R} .wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
${R} .wb.g{background:#2c2c2e;color:#fff}
${R} label.wb{position:relative}
${R} label.wb input,${R} label.tb input{position:absolute;width:1px;height:1px;opacity:0}
${R} label.tb{display:flex;align-items:center;justify-content:center;position:relative}
${R} label.tb:focus-within{outline:2px solid #fff;outline-offset:2px;border-radius:12px}
${R} .spin{display:flex;flex-direction:column;align-items:center;gap:14px;color:#a1a1a6;font-size:15px;padding:24px 0 60px}
${R} .spin i{width:30px;height:30px;border-radius:50%;border:3px solid #3a3a3c;border-top-color:#fff;animation:studio2-site-rot .8s linear infinite}
@keyframes studio2-site-rot{to{transform:rotate(360deg)}}
${R} .hrs .d.un i{background:#f1f2f2}
${R} label.wb:focus-within{outline:2px solid #fff;outline-offset:2px}
${R} .yn{display:grid;grid-template-columns:1fr 1fr;gap:8px}
${R}.studio2-site-dk .tb{color:#a1a1a6;margin-top:8px}
${R} .sum{text-align:left;margin:0 0 18px}
${R} .sum div{display:flex;align-items:center;gap:11px;height:42px;font-size:16px}
${R} .sum div+div{border-top:1px solid #2c2c2e}
${R} .sum div span{color:#a1a1a6;margin-left:auto}
${R} .den{position:absolute;left:0;right:0;top:150px;text-align:center;color:#a1a1a6;z-index:3}
${R} .den svg.i{width:46px;height:46px;stroke-width:1.4;color:#fff}
${R} .dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:18;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%;padding:0}
${R} .dim:active{transform:none}
${R} .shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:#fff;color:#111;z-index:19;padding:16px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
${R}.studio2-site-op .dim{opacity:1;pointer-events:auto}
${R}.studio2-site-op .shx{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
${R} .shx .hx{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:12px}
${R} .shx .hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
${R} .shx .rb{box-shadow:none;background:#efefef;width:34px;height:34px}
${R} .shx input[type=text]{width:100%;height:50px;border-radius:14px;border:0;background:#f1f1f1;color:#111;font:16px/1 inherit;font-family:inherit;padding:0 14px;outline:none;box-sizing:border-box;margin-bottom:12px}
${R} .shx input[type=text]:focus{box-shadow:0 0 0 2px #000}
${R} .shx .op1{display:flex;align-items:center;width:100%;min-height:50px;border:0;background:none;border-top:1px solid #ededed;font-size:16px;color:#111;padding:0 4px;cursor:pointer;text-align:left}
${R} .shx .op1:first-of-type{border-top:0}
${R} .shx .op1 svg.i{margin-left:auto;width:18px;height:18px}
${R} .shx .op1[aria-checked=false] svg.i{visibility:hidden}
${R} .shx .tr{display:flex;align-items:center;gap:10px;min-height:50px;font-size:16px;border-top:1px solid #ededed}
${R} .shx .tr:first-of-type{border-top:0}
${R} .shx .tr span{flex:1}
${R} .shx select{height:36px;border-radius:10px;border:0;background:#f1f1f1;color:#111;font:inherit;font-size:15px;padding:0 8px;font-variant-numeric:tabular-nums}
${R} .shx .sw{width:51px;height:31px;border-radius:16px;background:#e3e3e3;border:0;position:relative;cursor:pointer;padding:0;transition:background .2s}
${R} .shx .sw:active{transform:none}
${R} .shx .sw:after{content:"";position:absolute;left:2px;top:2px;width:27px;height:27px;border-radius:50%;background:#fff;box-shadow:0 2px 6px rgba(0,0,0,.18);transition:transform .25s cubic-bezier(.2,.9,.25,1.2)}
${R} .shx .sw[aria-checked=true]{background:#111}
${R} .shx .sw[aria-checked=true]:after{transform:translateX(20px)}
${R} .shx .kb{margin-top:12px}
${R} .sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
.reduce-motion ${R} *,.reduce-motion ${R}{transition:none!important;animation:none!important}`;
  if (!document.getElementById('studio2-site-css')) { const st = document.createElement('style'); st.id = 'studio2-site-css'; st.textContent = CSS; document.head.appendChild(st); }

  /* ---------------- icons (spec symbols) ---------------- */
  const PATHS = {
    back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7"/>',
    cam: '<path d="M4.5 8h3l1.5-2.5h6L16.5 8h3A1.5 1.5 0 0121 9.5v8a1.5 1.5 0 01-1.5 1.5h-15A1.5 1.5 0 013 17.5v-8A1.5 1.5 0 014.5 8z"/><circle cx="12" cy="13" r="3.5"/>',
    umb: '<path d="M12 3.5V5M3.5 13a8.5 8 0 0117 0zM12 13v5.5a2 2 0 004 0"/>',
    foot: '<circle cx="12" cy="5.5" r="2.3"/><path d="M12 9.5v6M8.5 11.5h7M12 15.5l-2.5 5M12 15.5l2.5 5"/>',
    whl: '<circle cx="10.5" cy="4.5" r="1.7"/><path d="M10.5 8v6h5l2.5 5.5M10.5 10.5h4.5M8.2 11.5a5 5 0 106.3 6.5"/>',
    img: '<rect x="3.5" y="5" width="17" height="14" rx="3"/><path d="M4 16l4.5-4.5 5 5M13 14l2.5-2.5 4.5 4.5"/>',
  };
  const ic = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${PATHS[n]}</svg>`;

  /* ---------------- views ---------------- */
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const doorText = (st, r) => (st === 'ok' ? `已到访 · ${md(E.expiry(r.at))}前有效` : { old: '照片已过期', no: '未到访' }[st]);

  function listView(m) {
    const now = Date.now(), chs = m.draft.chapters;
    const placed = chs.map((c, i) => ({ c, i })).filter((x) => x.c.place);
    if (!placed.length) {
      return `<div class="studio2-site studio2-site-lt"><div class="scroll"><div class="in">${top()}<div class="H">暂无地点</div><div class="S">${esc(m.draft.title)}</div></div></div>
        <div class="btm"><button class="kb" data-a="story">回到故事</button></div></div>`;
    }
    const n = E.missing(chs, m.recs, now);
    const doors = placed.map(({ c, i }) => {
      const r = m.recs[c.id], st = E.status(c, r, now), fl = m.flash === c.id;
      const ph = st === 'no' ? '' : `<span class="ph" style="background-image:url(${r.photo})"></span>`;
      const txt = doorText(st, r);
      const act = st === 'ok' ? '营业时间' : st === 'old' ? '重新拍摄' : '拍摄';
      // a door that was just checked is drawn grey first and turns to colour (paint() removes .old)
      return `<button class="dr ${st}${fl && st === 'ok' && !reduce() ? ' old fl' : ''}" data-door="${i}" aria-label="第 ${i + 1} 章 ${esc(c.title)}，${esc(c.place.name)}，${txt}，${act}">${ph}<span class="tx"><b>${esc(c.title || c.place.name)}</b><small>第 ${i + 1} 章 · ${txt}</small></span><span class="cam">${ic('cam')}</span></button>`;
    }).join('');
    return `<div class="studio2-site studio2-site-lt"><div class="scroll"><div class="in">${top()}
      <div class="H" aria-live="polite">${n ? `剩余 ${n} 处` : '全部已到访'}</div><div class="S">${esc(m.draft.title)} · ${placed.length} 个地点</div>
      <div class="drs">${doors}</div></div></div>
      <div class="btm"><button class="kb" data-a="story">回到故事</button></div></div>`;
  }
  const top = (label) => `<div class="hd1"><button class="rb" data-a="${label ? 'list' : 'story'}" aria-label="返回">${ic('back')}</button></div>`;

  function loadingView() {
    return `<div class="studio2-site studio2-site-lt"><div class="scroll"><div class="in" role="status" aria-label="加载中">${top()}<div class="skd t"></div><div class="skd"></div><div class="skd"></div><div class="skd"></div><div class="skd"></div></div></div></div>`;
  }
  function errorView() {
    return `<div class="studio2-site studio2-site-lt"><div class="scroll"><div class="in">${top()}<div class="er" role="alert"><div class="H" style="padding:0">读取失败</div></div></div></div>
      <div class="btm"><button class="kb" data-a="retry">重试</button></div></div>`;
  }

  /* opening hours plot */
  const A0 = 8 * 60;
  const axis = (days) => { const z = Math.max(23 * 60, ...days.filter(Boolean).map((d) => d.c)); return [A0, Math.min(z, 30 * 60)]; };
  function bars(days, A, Z, filled) {
    const px = (v) => ((Math.max(A, Math.min(Z, v)) - A) / (Z - A)) * 188;
    return days.map((d, i) => {
      if (!filled.includes(i)) return '<div class="d un"><i style="top:0;height:188px"></i></div>'; // not filled in: light, empty
      const prev = E.segs(days[(i + 6) % 7]).map(([a, z]) => [a - 1440, z - 1440]).filter(([, z]) => z > A);
      const segs = E.segs(d).concat(prev).filter(([a, z]) => z > A && a < Z);
      const inner = segs.length ? segs.map(([a, z]) => `<i style="top:${px(a)}px;height:${Math.max(4, px(z) - px(a))}px"></i>`).join('') : '<i style="top:0;height:188px"></i>';
      return `<div class="d${segs.length ? '' : ' cl'}">${inner}</div>`;
    }).join('');
  }
  const dayText = (d) => (!d ? '不营业' : `${E.clock(d.o)} 至 ${E.clock(d.c)}${d.b ? `，${E.clock(d.b[0])} 至 ${E.clock(d.b[1])} 休息` : ''}`);
  function hoursView(m) {
    const hv = m.hv, ch = m.draft.chapters[hv.i], h = hv.h;
    const [A, Z] = axis(h.days);
    return `<div class="studio2-site studio2-site-lt"><div class="scroll"><div class="in">${top(true)}
      <div class="H" aria-live="polite">${E.hoursTitle(h.days, h.arrive, h.filled)}</div><div class="S">第 ${hv.i + 1} 章 · ${esc(ch.title)}</div>
      <div class="hrs"><div class="plot">${bars(h.days, A, Z, h.filled)}<button class="ln" role="slider" aria-label="到达时间" aria-valuemin="${A}" aria-valuemax="${Z}"><span></span></button></div>
      <div class="dn">${W.map((w, i) => `<button data-day="${i}" aria-label="周${w}，${h.filled.includes(i) ? dayText(h.days[i]) : '未填写'}，编辑营业时间">${w}</button>`).join('')}</div></div>
      <div class="lst">
        <button class="r" data-row="rain">${ic('umb')}备选地点<em class="${h.rain ? '' : 'e'}">${h.rain ? esc(h.rain) : '选填'}</em></button>
        <button class="r" data-row="stand">${ic('foot')}等候位置<em class="${h.stand ? '' : 'e'}">${h.stand ? esc(h.stand) : '未填写'}</em></button>
        <button class="r" data-row="wheel">${ic('whl')}轮椅通行<em class="${h.wheel ? '' : 'e'}">${h.wheel ? esc(h.wheel) : '未填写'}</em></button>
      </div></div></div>
      <div class="btm"><button class="kb" data-a="hsave">保存</button></div>${sheetShell()}</div>`;
  }
  const sheetShell = () => `<button class="dim" data-a="shclose" tabindex="-1" aria-hidden="true"></button><div class="shx" role="dialog" aria-modal="true" aria-label="编辑"></div>`;

  /* at the door */
  function camView(m) {
    const c = m.cam, ch = m.draft.chapters[c.i], n = c.steps.length;
    const done = c.k > n, img = c.photo || PHOTO[ch.id] || 'assets/city-camera.jpg';
    let pn;
    const bad = c.bad ? '<p role="alert">无法读取照片</p>' : '';
    if (c.k === 0 && c.busy) {
      pn = '<div class="spin" role="status"><i></i>处理中</div>';
    } else if (c.k === 0 && c.denied) {
      pn = `<h4>无法使用相机</h4>${bad}<label class="wb">${ic('img')}从相册选择<input type="file" accept="image/*" data-a="lib"></label><button class="tb" data-toast="已打开系统设置">设置</button>`;
    } else if (c.k === 0) {
      /* 拍照 stays the main button; the library is the second way */
      pn = `<h4>门口照片</h4>${bad}<button class="shut" data-a="shoot" aria-label="拍摄"></button><label class="tb">从相册选择<input type="file" accept="image/*" data-a="lib"></label>`;
    } else if (!done) {
      const q = Q[c.steps[c.k - 1]];
      pn = `<h4>${q[0]}</h4><div class="yn"><button class="wb g" data-ans="0">${q[2]}</button><button class="wb" data-ans="1">${q[1]}</button></div><button class="tb" data-a="retake">重新拍摄</button>`;
    } else {
      const rows = c.steps.map((k) => `<div>${Q[k][3]}<span>${c.ans[k] ? Q[k][1] : Q[k][2]}</span></div>`).join('');
      pn = `<h4>已到访</h4><div class="sum">${rows}<div>有效期至<span>${md(E.expiry(Date.now()))}</span></div></div><button class="wb" data-a="csave">保存</button>`;
    }
    const cls = ['studio2-site', 'studio2-site-dk', c.k > 0 ? 'studio2-site-q' : '', done ? 'studio2-site-z' : '', c.k === 0 && c.denied ? 'studio2-site-den' : ''].filter(Boolean).join(' ');
    const vw = c.k === 0 && c.denied ? '' : `<div class="vw" style="background-image:url(${img})" role="img" aria-label="${c.k ? '门口照片' : '取景'}"></div>`;
    const den = c.k === 0 && c.denied ? `<div class="den" aria-hidden="true">${ic('cam')}</div>` : '';
    const step = done ? '已到访' : c.k ? `第 ${c.k} 项，共 ${n} 项` : '拍摄';
    return `<div class="${cls}">${vw}${den}<div class="fl"></div><div class="xw"><button class="xb" data-a="list" aria-label="关闭">${ic('x')}</button></div>
      <div class="pg" aria-hidden="true">${Array.from({ length: n + 1 }, (_, i) => `<i class="${i < c.k || done ? 'f' : ''}"></i>`).join('')}</div>
      <div class="fr" aria-hidden="true"><i></i><i></i><i></i><i></i></div><div class="sr" aria-live="polite">${step}</div><div class="pn">${pn}</div></div>`;
  }

  function view(m) {
    if (m.state === 'loading') return loadingView();
    if (m.state === 'error') return errorView();
    if (m.view === 'cam') return camView(m);
    if (m.view === 'hours') return hoursView(m);
    return listView(m);
  }

  /* strip every byte of metadata: the photo is redrawn on a canvas and only the pixels are kept */
  function cleanPhoto(file, done) {
    const url = URL.createObjectURL(file), im = new Image();
    im.onload = () => {
      const k = Math.min(1, 1200 / Math.max(im.naturalWidth, im.naturalHeight));
      const cv = document.createElement('canvas'); cv.width = Math.round(im.naturalWidth * k); cv.height = Math.round(im.naturalHeight * k);
      cv.getContext('2d').drawImage(im, 0, 0, cv.width, cv.height); URL.revokeObjectURL(url);
      done(cv.toDataURL('image/jpeg', 0.86));
    };
    im.onerror = () => { URL.revokeObjectURL(url); done(null); };
    im.src = url;
  }

  P.page({
    id: ID, title: '去现场看过', area: '主题工作室 · studio2', route: null,
    states: ['normal', 'site-all', 'site-expired', 'site-denied', 'site-hours', 'site-closed', 'site-door', 'site-q1', 'site-q2', 'site-q3', 'site-done', 'site-none', 'loading', 'error'],
    refs: {},
    nav: false, tabbar: false, large: false,
    render: ({ state }) => { M = seed(state || 'normal'); return `<div class="studio2-site-host" style="position:absolute;inset:0">${view(M)}</div>`; },
    bind: (screen, ctx) => {
      screen.classList.add('studio2-site-scr');
      const host = screen.querySelector('.studio2-site-host'); if (!host) return;
      const m = M;
      let lastFocus = null;
      const paint = (focus) => {
        host.innerHTML = view(m);
        if (m.view === 'hours') bindHours();
        if (m.view === 'list' && m.flash) { m.flash = null; const d = host.querySelector('.dr.fl'); if (d) { d.classList.remove('fl'); setTimeout(() => d.classList.remove('old'), 120); } }
        if (focus) { const el = host.querySelector(focus); if (el) el.focus({ preventScroll: true }); }
      };
      const hap = (n) => { if (P.haptic) P.haptic(n); };

      /* --- hours: drag the line, keyboard, day sheet, row sheets --- */
      function bindHours() {
        const h = m.hv.h, pl = host.querySelector('.plot'), ln = host.querySelector('.ln');
        const [A, Z] = axis(h.days), px = (v) => ((v - A) / (Z - A)) * 188;
        const set = (v) => {
          h.arrive = Math.max(A + 20, Math.min(Z - 20, Math.round(v / 10) * 10));
          ln.style.top = px(h.arrive) + 'px';
          ln.querySelector('span').textContent = E.clock(h.arrive) + ' 到达';
          ln.setAttribute('aria-valuenow', h.arrive); ln.setAttribute('aria-valuetext', E.clock(h.arrive) + '，' + E.hoursTitle(h.days, h.arrive, h.filled));
          const yes = E.openDays(h.days, h.arrive, h.filled);
          host.querySelectorAll('.plot .d').forEach((d, i) => d.classList.toggle('in', yes.includes(i)));
          host.querySelectorAll('.dn button').forEach((b, i) => b.classList.toggle('o', yes.includes(i)));
          const t = E.hoursTitle(h.days, h.arrive, h.filled), H1 = host.querySelector('.H');
          if (H1.textContent !== t) H1.textContent = t;
        };
        let y0 = null, v0 = 0;
        pl.addEventListener('pointerdown', (e) => { const r = pl.getBoundingClientRect(); pl.setPointerCapture(e.pointerId); y0 = e.clientY; v0 = e.target.closest('.ln') ? h.arrive : A + ((e.clientY - r.top) / r.height) * (Z - A); set(v0); });
        pl.addEventListener('pointermove', (e) => { if (y0 === null) return; set(v0 + ((e.clientY - y0) / pl.getBoundingClientRect().height) * (Z - A)); });
        ['pointerup', 'pointercancel'].forEach((n) => pl.addEventListener(n, () => { if (y0 !== null) hap('selection'); y0 = null; }));
        ln.addEventListener('keydown', (e) => {
          const s = { ArrowDown: 10, ArrowRight: 10, ArrowUp: -10, ArrowLeft: -10, PageDown: 60, PageUp: -60 }[e.key];
          if (s) { e.preventDefault(); set(h.arrive + s); } else if (e.key === 'Home') { e.preventDefault(); set(A); } else if (e.key === 'End') { e.preventDefault(); set(Z); }
        });
        set(h.arrive);
      }
      const T30 = (from, to) => { const o = []; for (let v = from; v <= to; v += 30) o.push(v); return o; };
      const sel = (name, v, opts, label) => `<select data-f="${name}" aria-label="${label}">${opts.map((x) => `<option value="${x}"${x === v ? ' selected' : ''}>${E.clock(x)}</option>`).join('')}</select>`;
      function daySheet(i) {
        const h = m.hv.h, known = h.filled.includes(i);
        const d = h.days[i] || { o: 600, c: 1320, b: null }, on = !known || !!h.days[i]; // a day not filled in starts open 10–22 to adjust
        m.sheet = { kind: 'day', i, d: JSON.parse(JSON.stringify(d)), on, offerSame: !h.filled.length, same: false };
        drawSheet();
      }
      function drawSheet() {
        const s = m.sheet, box = host.querySelector('.shx'); if (!s || !box) return;
        let body = '';
        if (s.kind === 'day') {
          const d = s.d;
          body = `<div class="hx"><b>周${W[s.i]}</b><button class="rb" data-a="shclose" aria-label="关闭">${ic('x')}</button></div>
            <div class="tr"><span>营业</span><button class="sw" role="switch" aria-checked="${s.on}" data-f="on" aria-label="周${W[s.i]}营业"></button></div>
            ${s.offerSame ? `<div class="tr"><span>应用到每天</span><button class="sw" role="switch" aria-checked="${s.same}" data-f="same" aria-label="应用到每天"></button></div>` : ''}
            ${s.on ? `<div class="tr"><span>时间</span>${sel('o', d.o, T30(0, 1410), '开门时间')}<span style="flex:0">至</span>${sel('c', d.c, T30(d.o + 30, 1800), '关门时间')}</div>
            <div class="tr"><span>休息时段</span><button class="sw" role="switch" aria-checked="${!!d.b}" data-f="br" aria-label="休息时段"></button></div>
            ${d.b ? `<div class="tr"><span>休息</span>${sel('b0', d.b[0], T30(d.o + 30, d.c - 60), '休息开始')}<span style="flex:0">至</span>${sel('b1', d.b[1], T30(d.b[0] + 30, d.c - 30), '休息结束')}</div>` : ''}` : ''}
            <button class="kb" data-a="dayok">完成</button>`;
        } else if (s.kind === 'wheel') {
          const opts = ['可通行', '一级台阶', '不可通行', '未知'];
          body = `<div class="hx"><b>轮椅通行</b><button class="rb" data-a="shclose" aria-label="关闭">${ic('x')}</button></div><div role="radiogroup" aria-label="轮椅通行">${opts.map((o) => `<button class="op1" role="radio" aria-checked="${m.hv.h.wheel === o}" data-pick="${o}">${o}${ic('check')}</button>`).join('')}</div>`;
        } else {
          const t = s.kind === 'rain' ? ['备选地点', '选填'] : ['等候位置', ''];
          body = `<div class="hx"><b>${t[0]}</b><button class="rb" data-a="shclose" aria-label="关闭">${ic('x')}</button></div><input type="text" maxlength="20" value="${esc(m.hv.h[s.kind] || '')}" placeholder="${t[1]}" aria-label="${t[0]}" enterkeyhint="done"><button class="kb" data-a="txtok">好</button>`;
        }
        box.setAttribute('aria-label', s.kind === 'day' ? '周' + W[s.i] : s.kind);
        box.innerHTML = body;
        host.querySelector('.studio2-site').classList.add('studio2-site-op');
        const f = box.querySelector('input,[aria-checked=true],select,.sw') || box.querySelector('button'); if (f) setTimeout(() => f.focus({ preventScroll: true }), reduce() ? 0 : 60);
      }
      function closeSheet() {
        m.sheet = null; const r = host.querySelector('.studio2-site'); if (r) r.classList.remove('studio2-site-op');
        if (lastFocus && lastFocus.isConnected) lastFocus.focus({ preventScroll: true });
      }
      const repaintHours = (focus) => { const sc = host.querySelector('.scroll'), y = sc ? sc.scrollTop : 0; paint(focus); const s2 = host.querySelector('.scroll'); if (s2) s2.scrollTop = y; };

      host.addEventListener('change', (e) => {
        const f = e.target.dataset && e.target.dataset.f, s = m.sheet;
        if (e.target.dataset.a === 'lib' && e.target.files && e.target.files[0]) {
          const file = e.target.files[0]; m.cam.busy = true; m.cam.bad = false; paint();
          cleanPhoto(file, (url) => { if (!host.isConnected || !m.cam) return; m.cam.busy = false; if (!url) { m.cam.bad = true; paint(m.cam.denied ? 'label.wb' : '.shut'); return; } m.cam.photo = url; m.cam.k = 1; m.cam.denied = false; paint('[data-ans="1"]'); });
          return;
        }
        if (!s || s.kind !== 'day' || !f) return;
        const v = +e.target.value, d = s.d;
        if (f === 'o') { d.o = v; if (d.c <= v) d.c = v + 30; if (d.b && (d.b[0] <= v || d.b[1] >= d.c)) d.b = null; }
        if (f === 'c') { d.c = v; if (d.b && d.b[1] >= v) d.b = null; }
        if (f === 'b0') { d.b[0] = v; if (d.b[1] <= v) d.b[1] = v + 30; }
        if (f === 'b1') d.b[1] = v;
        drawSheet(); const el = host.querySelector(`.shx [data-f="${f}"]`); if (el) el.focus();
      });

      host.addEventListener('click', (e) => {
        const sw = e.target.closest('.sw');
        if (sw && m.sheet && m.sheet.kind === 'day') {
          const s = m.sheet;
          if (sw.dataset.f === 'on') s.on = !s.on;
          else if (sw.dataset.f === 'same') s.same = !s.same;
          else if (sw.dataset.f === 'br') s.d.b = s.d.b ? null : (s.d.c - s.d.o >= 180 ? [s.d.o + 120, Math.min(s.d.c - 30, s.d.o + 180)] : null);
          if (sw.dataset.f === 'br' && !s.d.b && s.d.c - s.d.o < 180 && sw.getAttribute('aria-checked') === 'false') P.toast('营业时间过短');
          drawSheet(); const el = host.querySelector(`.shx [data-f="${sw.dataset.f}"]`); if (el) el.focus(); hap('selection'); return;
        }
        const pick = e.target.closest('[data-pick]');
        if (pick) { m.hv.h.wheel = pick.dataset.pick; closeSheet(); repaintHours('[data-row="wheel"]'); return; }
        const door = e.target.closest('[data-door]');
        if (door) {
          const i = +door.dataset.door, ch = m.draft.chapters[i], st = E.status(ch, m.recs[ch.id], Date.now());
          if (st === 'ok') openHours(m, i, 'list'); else openCam(m, i, false);
          paint(m.view === 'cam' ? '.shut' : '.ln'); return;
        }
        const day = e.target.closest('[data-day]');
        if (day) { lastFocus = day; daySheet(+day.dataset.day); return; }
        const row = e.target.closest('[data-row]');
        if (row) { lastFocus = row; m.sheet = { kind: row.dataset.row }; drawSheet(); return; }
        const an = e.target.closest('[data-ans]');
        if (an) {
          answer(m, an.dataset.ans === '1'); hap('selection'); paint(m.cam.k > m.cam.steps.length ? '[data-a="csave"]' : '[data-ans="1"]');
          const h4 = host.querySelector('.pn h4'); if (h4 && !reduce() && h4.animate) h4.animate([{ opacity: 0, transform: 'translateX(18px)' }, { opacity: 1, transform: 'none' }], { duration: 240, easing: 'cubic-bezier(.2,.9,.25,1)' });
          return;
        }
        const b = e.target.closest('[data-a]'); if (!b) return;
        const a = b.dataset.a;
        if (a === 'lib') return; // the file input inside the label
        if (a === 'story') { P.nav.pop(); return; }
        if (a === 'list') { m.view = 'list'; m.cam = null; m.hv = null; paint('.drs .dr'); return; }
        if (a === 'retry') { m.state = 'loading'; paint(); setTimeout(() => { if (!host.isConnected) return; m.state = 'normal'; paint(); }, 700); return; }
        if (a === 'shoot') {
          const fl = host.querySelector('.fl'); if (fl && !reduce() && fl.animate) fl.animate([{ opacity: 0.9 }, { opacity: 0 }], { duration: 320 });
          hap('medium');
          const ch = m.draft.chapters[m.cam.i];
          m.cam.photo = PHOTO[ch.id] || 'assets/city-camera.jpg'; m.cam.k = 1; paint('[data-ans="1"]'); return;
        }
        if (a === 'retake') { m.cam.k = 0; m.cam.ans = {}; m.cam.photo = null; paint('.shut'); return; }
        if (a === 'csave') { saveCam(m); hap('success'); const i = m.cam.i; m.cam = null; openHours(m, i, 'cam'); paint('.ln'); return; }
        if (a === 'hsave') { const ch = m.draft.chapters[m.hv.i]; m.hours[ch.id] = m.hv.h; m.view = 'list'; m.hv = null; paint(`[data-door]`); return; }
        if (a === 'shclose') { closeSheet(); return; }
        if (a === 'dayok') {
          const s = m.sheet, h = m.hv.h, day = s.on ? s.d : null;
          if (s.offerSame && s.same) { h.days = ALL.map(() => (day ? JSON.parse(JSON.stringify(day)) : null)); h.filled = ALL.slice(); }
          else { h.days[s.i] = day; if (!h.filled.includes(s.i)) h.filled.push(s.i); }
          closeSheet(); repaintHours(`[data-day="${s.i}"]`); return;
        }
        if (a === 'txtok') { const inp = host.querySelector('.shx input'); m.hv.h[m.sheet.kind] = inp.value.trim(); const k = m.sheet.kind; closeSheet(); repaintHours(`[data-row="${k}"]`); return; }
      });
      host.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && m.sheet) { e.preventDefault(); closeSheet(); return; }
        if (e.key === 'Enter' && !e.isComposing && e.target.matches('.shx input[type=text]')) { e.preventDefault(); const ok = host.querySelector('[data-a="txtok"]'); if (ok) ok.click(); }
      });
      paint();
    },
  });
})(window.Proto);
