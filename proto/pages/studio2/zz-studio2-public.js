/* studio2-public · 公开: put a free story in front of everyone, in three steps.
   1 资格 (the author's permission, 30 days) · 2 审核 (this one version) · 3 范围 (which region, and how many of every
   100 team leaders). The step you are on is big, finished steps shrink to a tile, later ones are a quiet row.
   There is one button, always for the next thing. The engine (E) is the logic the native page ports to
   Studio2PublicModel.swift; its rules are the server's (publisher grant, public review, public pointer):
   - applying for the permission never makes anything public; a new permission never brings an old release back
   - a review belongs to one version and one permission; after a refusal the next request is an appeal, read by someone else
   - a release needs: the version is live for invited teams, a valid permission, a passed review made with that permission
   - the region comes from what people filled in themselves, never from GPS; the share counts team leaders */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PG = 'studio2-public';

  Object.assign(P.stateNames, {
    'pass-none': '还没申请资格', 'pass-id': '先实名登记', 'pass-ask': '申请资格', 'pass-wait': '资格审核中', 'pass-no': '资格没通过',
    'pass-back': '资格申请已撤回', 'pass-soon': '资格快到期', 'pass-out': '资格到期', 'pass-off': '资格已停用', 'pass-drop': '放弃资格',
    'check-none': '这一版还没送审', 'check-wait': '这一版审核中', 'check-no': '这一版没通过', 'check-back': '送审已撤回',
    'check-off': '审核被收回', 'check-void': '审核已失效', 'not-live': '这一版还没上线', region: '选地区', confirm: '公开确认',
    'reason-bad': '原因里有联系方式', live: '已公开', more: '放给更多人', swap: '换成这一版', stop: '停止公开', stopped: '已停止公开',
    'appeal-won': '申诉已通过', unknown: '结果没收到', changed: '状态变了', 'signed-out': '未登录', loading: '加载中', error: '读取失败', closed: '还没开放',
  });
  P.parents[PG] = 'studio2-versions';

  /* ---------------- engine (ported 1:1 to Studio2PublicModel.swift) ---------------- */
  const E = {};
  E.DAYS = 30;
  E.SHARES = [1, 10, 25, 50, 100];
  /* pass.status: none | pending | active | rejected | withdrawn | revoked | expired */
  E.passOK = (m) => m.pass.status === 'active' && m.pass.left > 0 && m.registered;
  E.canAsk = (m) => m.registered && !['pending', 'active'].includes(m.pass.status);
  /* check.status: none | pending | approved | rejected | withdrawn | revoked | invalidated */
  E.canSend = (m) => E.passOK(m) && ['none', 'rejected', 'withdrawn', 'revoked', 'invalidated'].includes(m.check.status);
  E.checkOK = (m) => m.check.status === 'approved' && m.check.pass === m.pass.no;
  /* refused or taken back by a reviewer, with the same permission: the next request is an appeal, read by someone else */
  E.isAppeal = (m) => m.check.byReviewer && ['rejected', 'revoked'].includes(m.check.status) && m.check.pass === m.pass.no;
  E.step = (m) => (!E.passOK(m) ? 1 : !E.checkOK(m) ? 2 : 3);
  E.isOut = (m) => !!(m.release && m.release.share > 0);
  E.isMine = (m) => E.isOut(m) && m.release.version === m.version.no;
  E.canRelease = (m) => E.step(m) === 3 && m.version.live;
  /* 1 to 200 characters, one line, no link, phone number, or way to contact someone (it is stored in the public record) */
  E.reasonOK = (t) => {
    const v = String(t || '').trim(), n = Array.from(v).length, f = v.normalize('NFKC');
    if (n < 1 || n > 200 || /[\u0000-\u001f\u007f]/.test(v)) return false;
    if (/(?:[a-z][a-z0-9+.-]*:\/\/|https?:|www\.|mailto:|(?:[a-z0-9-]+\.)+[a-z]{2,})/i.test(f)) return false;
    return !/1[3-9][0-9]{9}|私信|聊天记录|私聊|微信号/.test(f);
  };
  E.change = (m) => (!E.isOut(m) ? 'first' : !E.isMine(m) ? 'swap' : m.share !== m.release.share || m.region !== m.release.region ? 'edit' : 'same');
  E.reasons = (k, m) => ({ first: ['第一次公开', '先给少数人看看'], swap: [`换成第 ${m.version.no} 版`, '以前那版有问题'], edit: m.release && m.share < m.release.share ? ['先少放一点', '发现了问题'] : ['反馈不错，多放一些', '换个地区试试'], stop: ['要改故事', '发现了问题', '活动结束了'] }[k] || []);
  E.release = (m, reason) => {
    if (!E.canRelease(m) || !E.SHARES.includes(m.share) || !E.reasonOK(reason)) return false;
    const swap = E.isOut(m) && !E.isMine(m);
    m.release = { version: m.version.no, share: m.share, region: m.region };
    m.log.unshift({ t: swap ? `换成第 ${m.version.no} 版` : `${m.share}% · ${E.city(m.region)}`, r: String(reason).trim(), d: '刚刚' });
    m.won = false; return true;
  };
  E.stop = (m, reason) => {
    if (!E.isOut(m) || !E.reasonOK(reason)) return false;
    m.release = { version: m.release.version, share: 0, region: m.release.region };
    m.log.unshift({ t: '停止公开', r: String(reason).trim(), d: '刚刚' }); return true;
  };
  /* the server takes CN or CN- plus the six digits of a city (city level, the municipalities too: backend 12-22); people see names only */
  E.CITIES = [['CN', '全国'], ['CN-310100', '上海'], ['CN-110100', '北京'], ['CN-440100', '广州'], ['CN-440300', '深圳'], ['CN-330100', '杭州'], ['CN-320500', '苏州'], ['CN-320100', '南京'], ['CN-510100', '成都'], ['CN-500100', '重庆'], ['CN-420100', '武汉'], ['CN-610100', '西安'], ['CN-370200', '青岛'], ['CN-120100', '天津']];
  E.city = (code) => (E.CITIES.find((c) => c[0] === code) || ['', '其他地区'])[1];
  E.find = (q) => { const t = String(q || '').trim(); return E.CITIES.filter((c) => !t || c[1].includes(t)); };

  /* ---------------- sample model (original fiction) ---------------- */
  const COVER = 'assets/fe-night.jpg';
  const build = (state) => {
    const m = {
      registered: true, work: '雨夜的来信',
      pass: { status: 'active', no: 7, left: 22, date: '12月14日', until: '1月13日', reason: '' },
      version: { no: 3, live: true },
      check: { status: 'approved', pass: 7, date: '12月20日', reason: '', byReviewer: false },
      release: null, log: [], share: 10, region: 'CN', ok: { a: false, b: false }, agree: false,
      sheet: null, reason: '', own: false, q: '', won: false, note: '',
    };
    const p = (o) => Object.assign(m.pass, o), c = (o) => Object.assign(m.check, o);
    const noPass = (o) => { p(Object.assign({ status: 'none', no: 0, left: 0, date: '', until: '' }, o)); c({ status: 'none', pass: 0, date: '' }); };
    const out = (o) => { m.release = Object.assign({ version: 3, share: 10, region: 'CN' }, o); m.share = m.release.share; m.region = m.release.region; m.log = [{ t: '10% · 全国', r: '反馈不错，多放一些', d: '12月21日' }, { t: '1% · 全国', r: '第一次公开', d: '12月20日' }]; };
    if (state === 'pass-none' || state === 'pass-ask') noPass();
    if (state === 'pass-ask') m.sheet = 'ask';
    if (state === 'pass-id') { noPass(); m.registered = false; }
    if (state === 'pass-wait') noPass({ status: 'pending', date: '12月21日' });
    if (state === 'pass-no') noPass({ status: 'rejected', date: '12月21日', reason: '你的上一个故事还有一处没改完。改好后再申请。' });
    if (state === 'pass-back') noPass({ status: 'withdrawn', date: '12月21日' });
    if (state === 'pass-soon') { p({ left: 3, date: '11月25日', until: '12月25日' }); out(); }
    if (state === 'pass-out') { p({ status: 'expired', left: 0, date: '11月20日', until: '12月20日' }); out({ share: 0 }); }
    if (state === 'pass-off') { p({ status: 'revoked', left: 0, reason: '有人举报故事用了没授权的照片，核实属实。' }); out({ share: 0 }); }
    if (state === 'pass-drop') { out(); m.sheet = 'drop'; }
    if (state.startsWith('check-')) c({ status: 'none', pass: 0, date: '' });
    if (state === 'check-wait') c({ status: 'pending', pass: 7, date: '12月21日' });
    if (state === 'check-no') c({ status: 'rejected', pass: 7, date: '12月21日', byReviewer: true, reason: '第 2 章的照片里能看清路人的脸。' });
    if (state === 'check-back') c({ status: 'withdrawn', pass: 7, date: '12月21日' });
    if (state === 'check-off') { c({ status: 'revoked', pass: 7, date: '12月21日', byReviewer: true, reason: '有人举报第 3 章的地址是真实住家。' }); out({ share: 0 }); }
    if (state === 'check-void') c({ status: 'invalidated', pass: 6, date: '11月20日' });
    if (state === 'not-live') m.version.live = false;
    if (state === 'region') m.sheet = 'region';
    if (state === 'confirm') { m.sheet = 'go'; m.reason = '第一次公开'; }
    if (state === 'reason-bad') { m.sheet = 'go'; m.own = true; m.reason = '想聊剧情加微信号 yuye'; }
    if (['live', 'more', 'stop', 'unknown'].includes(state)) out();
    if (state === 'more') m.share = 50;
    if (state === 'swap') { out({ version: 2 }); m.share = 10; }
    if (state === 'stop') m.sheet = 'stop';
    if (state === 'stopped') { out({ share: 0 }); m.share = 10; m.log.unshift({ t: '停止公开', r: '要改故事', d: '12月21日' }); }
    if (state === 'appeal-won') { m.won = true; out({ share: 0 }); m.share = 10; }
    if (state === 'unknown') { m.note = 'unknown'; m.share = 50; }
    if (state === 'changed') m.note = 'changed';
    return m;
  };

  /* ---------------- drawings ---------------- */
  const reduce = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  /* 30 ticks, one a day: the days left are bright, the days gone are dim */
  const ring = (left, cls) => {
    let s = '';
    for (let i = 0; i < E.DAYS; i++) s += `<line x1="100" y1="7" x2="100" y2="24" transform="rotate(${i * 12} 100 100)" class="${i < left ? 'on' : ''}" style="--i:${i}"/>`;
    return `<svg class="rg ${cls || ''}" viewBox="0 0 200 200" aria-hidden="true">${s}</svg>`;
  };
  /* 100 team leaders around you; the nearest see it first (a sunflower layout, so any share is an even disc) */
  const CROWD = Array.from({ length: 100 }, (_, i) => { const r = 9.35 * Math.sqrt(i + 0.6), a = i * 2.399963; return [100 + r * Math.cos(a), 100 + r * Math.sin(a)]; });
  const crowd = (n) => `<svg class="cr" viewBox="0 0 200 200" aria-hidden="true">${CROWD.map((p, i) => `<circle cx="${p[0].toFixed(1)}" cy="${p[1].toFixed(1)}" r="6.5" class="${i < n ? 'on' : ''}" style="--i:${i}"/>`).join('')}</svg>`;

  /* ---------------- styles (scoped) ---------------- */
  const S = '.' + PG;
  const css = `
  .phone:has(.${PG}-scr:not(.under):not(.leave)) .status{color:#111}
  .phone:has(.${PG}-scr:not(.under):not(.leave)) .status svg{filter:invert(1) brightness(.1)}
  .screen.${PG}-scr{background:#f3f4f4!important;overflow:hidden!important}
  ${S}{position:absolute;inset:0;background:#f3f4f4;color:#111;font:14px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif}
  ${S} button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
  ${S} button:active{transform:scale(.97)}
  ${S} :focus-visible{outline:2px solid #000;outline-offset:2px}
  ${S} svg.i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
  ${S}-sc{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding:54px 14px 150px}
  ${S}-sc::-webkit-scrollbar{display:none}
  ${S} .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto;position:relative}
  ${S} .rb:after{content:"";position:absolute;inset:-3px}
  ${S} .rb svg.i{width:19px;height:19px}
  ${S} .hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
  ${S} .H{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:16px 4px 0}
  ${S} .S{color:#6b6b6b;font-size:14.5px;padding:4px 4px 0;font-variant-numeric:tabular-nums}
  ${S} .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
  ${S} button:disabled{opacity:1;filter:none}
  ${S} .kb:disabled{background:#dcdddd;color:#6b6b6b;cursor:default}
  ${S} .tb:disabled{color:#9a9a9a;cursor:default}
  ${S} .tb{border:0;background:none;color:#5f5f5f;font-size:14.5px;height:44px;width:100%;cursor:pointer}
  ${S}-btm{position:absolute;left:0;right:0;bottom:0;padding:34px 14px 28px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 28%);z-index:9}
  ${S}-btm:has(.tb){padding-bottom:16px}
  /* step 1: the permission, a black pass */
  ${S} .pass{position:relative;aspect-ratio:374/392;border-radius:32px;background:#0c0c0c;color:#fff;margin-top:16px;display:flex;align-items:center;justify-content:center;overflow:hidden}
  ${S} .pass:before{content:"";position:absolute;inset:0;background:radial-gradient(90% 70% at 20% 0,rgba(255,255,255,.13),rgba(255,255,255,0) 62%)}
  ${S} .pass .rg{width:78%;position:relative}
  ${S} .rg line{stroke:rgba(255,255,255,.22);stroke-width:4.4;stroke-linecap:round}
  ${S} .rg line.on{stroke:#fff}
  ${S} .pass .c{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}
  ${S} .pass .c b{font-size:74px;font-weight:800;letter-spacing:-.04em;line-height:1;font-variant-numeric:tabular-nums}
  ${S} .pass .c b.w{font-size:31px;letter-spacing:-.01em;line-height:1.25}
  ${S} .pass .c small{font-size:14.5px;color:rgba(255,255,255,.72);margin-top:5px;font-variant-numeric:tabular-nums}
  ${S} .pass.o{background:#fff;color:#111;box-shadow:inset 0 0 0 1px #e4e5e5}
  ${S} .pass.o:before{display:none}
  ${S} .pass.o .rg line{stroke:#c9caca}
  ${S} .pass.o .c small{color:#6b6b6b}
  ${S} .pass.wait .rg line{animation:${PG}-sw 2.4s calc(var(--i)*80ms) linear infinite}
  @keyframes ${PG}-sw{0%{stroke:#fff}45%,100%{stroke:rgba(255,255,255,.22)}}
  /* step 2: this version */
  ${S} .ver{position:relative;aspect-ratio:374/300;border-radius:32px;overflow:hidden;margin-top:16px;background:#111 center/cover}
  ${S} .ver:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.78))}
  ${S} .ver .t{position:absolute;left:20px;right:20px;bottom:17px;z-index:2;color:#fff}
  ${S} .ver .t b{font-size:32px;font-weight:800;letter-spacing:-.015em;display:block;line-height:1.15}
  ${S} .ver .t small{font-size:14px;color:rgba(255,255,255,.85)}
  ${S} .bdg{position:absolute;left:14px;top:14px;z-index:2;background:#fff;color:#000;font-size:12.5px;font-weight:700;border-radius:99px;padding:5px 11px}
  ${S} .cks{background:#fff;border-radius:26px;margin-top:10px;padding:4px 18px}
  ${S} .ck{display:flex;align-items:center;gap:12px;width:100%;min-height:60px;border:0;background:none;color:#111;text-align:left;padding:0;font-size:16.5px!important;font-weight:600!important;cursor:pointer}
  ${S} .ck + .ck{box-shadow:0 -1px 0 #ededed}
  ${S} .ck:active{transform:none!important}
  ${S} .ck span{flex:1}
  ${S} .bx{width:28px;height:28px;border-radius:50%;box-shadow:inset 0 0 0 2px #b9b9b9;display:flex;align-items:center;justify-content:center;flex:0 0 28px;color:#fff;transition:background .2s,box-shadow .2s}
  ${S} .bx svg{width:16px;height:16px;fill:none;stroke:currentColor;stroke-width:2.6;stroke-linecap:round;stroke-linejoin:round;stroke-dasharray:22;stroke-dashoffset:22;transition:stroke-dashoffset .28s .04s cubic-bezier(.2,.8,.2,1)}
  ${S} [aria-checked="true"] .bx{background:#111;box-shadow:inset 0 0 0 2px #111}
  ${S} [aria-checked="true"] .bx svg{stroke-dashoffset:0}
  ${S} .bub{position:relative;background:#fff;border-radius:24px;padding:15px 18px;margin:16px 0 0;color:#111;line-height:1.5}
  ${S} .bub:before{content:"";position:absolute;left:34px;top:-7px;width:16px;height:16px;background:#fff;transform:rotate(45deg);border-radius:4px}
  ${S} .bub b{display:block;font-size:16.5px;line-height:1.5;font-weight:600}
  ${S} .bub small{color:#6b6b6b;font-size:13px;display:block;margin-top:3px}
  /* step 3: who sees it */
  ${S} .who{background:#fff;border-radius:32px;margin-top:16px;padding:20px 16px 16px;text-align:center}
  ${S} .cr{width:236px;height:236px;display:block;margin:0 auto}
  ${S} .cr circle{fill:#dfe0e0;transform-box:fill-box;transform-origin:center;transform:scale(.62);transition:transform .5s cubic-bezier(.2,1.3,.35,1),fill .25s;transition-delay:calc(var(--i)*3.2ms)}
  ${S} .cr circle.on{fill:#0c0c0c;transform:none}
  ${S} .num{display:flex;align-items:baseline;justify-content:center;gap:8px;margin-top:8px}
  ${S} .num b{font-size:46px;font-weight:800;letter-spacing:-.035em;line-height:1.1;font-variant-numeric:tabular-nums}
  ${S} .num span{font-size:15px;color:#6b6b6b}
  ${S} .shr{position:relative;display:grid;grid-template-columns:repeat(5,1fr);background:#f0f1f1;border-radius:24px;height:48px;margin-top:14px;padding:4px}
  ${S} .shr i{position:absolute;left:4px;top:4px;bottom:4px;width:calc((100% - 8px)/5);border-radius:20px;background:#0c0c0c;transform:translateX(calc(var(--k)*100%));transition:transform .42s cubic-bezier(.2,1.1,.3,1)}
  ${S} .shr button{position:relative;border:0;background:none;color:#111;font-size:15px;font-weight:600;padding:0;cursor:pointer;font-variant-numeric:tabular-nums;transition:color .2s}
  ${S} .shr button.on{color:#fff}
  ${S} .rw{display:flex;align-items:center;gap:10px;width:100%;min-height:58px;border:0;background:#fff;color:#111;border-radius:24px;margin-top:10px;padding:0 14px 0 18px;text-align:left;font-size:16.5px!important;font-weight:600!important;cursor:pointer}
  ${S} .rw em{margin-left:auto;font-style:normal;font-weight:500;color:#5f5f5f}
  ${S} .rw svg.i{width:17px;height:17px;color:#9a9a9a}
  /* finished steps · later steps · history */
  ${S} .tls{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:10px}
  ${S} .tl{display:flex;align-items:center;gap:11px;min-height:76px;border:0;border-radius:24px;background:#fff;color:#111;text-align:left;padding:10px 12px;cursor:pointer;min-width:0}
  ${S} .tl.one{grid-column:1/-1}
  ${S} .tl .v{width:54px;height:54px;border-radius:17px;background:#0c0c0c center/cover;flex:0 0 54px;display:flex;align-items:center;justify-content:center;position:relative;overflow:hidden}
  ${S} .tl .v .rg{width:46px}
  ${S} .tl .v .rg line{stroke-width:7}
  ${S} .tl .v b{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:#fff;font-size:15px;font-weight:800;font-variant-numeric:tabular-nums}
  ${S} .tl span{min-width:0}
  ${S} .tl span b{display:block;font-size:15.5px;font-weight:700;line-height:1.3}
  ${S} .tl span small{display:block;color:#6b6b6b;font-size:13px;line-height:1.35;font-variant-numeric:tabular-nums}
  ${S} .nx{padding:10px 4px 0}
  ${S} .nx div{display:flex;align-items:center;gap:12px;min-height:48px;font-size:16px;color:#6b6b6b}
  ${S} .nx i{width:26px;height:26px;border-radius:50%;box-shadow:inset 0 0 0 1.5px #bdbebe;color:#6b6b6b;font-style:normal;font-size:13px;font-weight:700;display:flex;align-items:center;justify-content:center;flex:0 0 26px}
  ${S} .lg{padding:16px 4px 0}
  ${S} .lg div{display:grid;grid-template-columns:1fr auto;align-items:baseline;min-height:52px;padding:7px 0;gap:0 10px}
  ${S} .lg div + div{box-shadow:0 -1px 0 #e4e5e5}
  ${S} .lg b{font-size:15.5px;font-weight:600;font-variant-numeric:tabular-nums}
  ${S} .lg em{font-style:normal;color:#6b6b6b;font-size:13px}
  ${S} .lg small{grid-column:1/-1;color:#6b6b6b;font-size:13.5px;overflow-wrap:anywhere}
  ${S} .ntc{display:flex;align-items:center;gap:12px;background:#111;color:#fff;border-radius:24px;margin-top:14px;padding:12px 12px 12px 18px;font-size:15.5px;font-weight:600}
  ${S} .ntc span{flex:1}
  ${S} .ntc button{border:0;background:#fff;color:#111;border-radius:18px;height:36px;padding:0 15px;font-size:14px;font-weight:600;cursor:pointer;position:relative;flex:0 0 auto}
  ${S} .ntc button:after{content:"";position:absolute;inset:-4px 0}
  /* sheet */
  ${S}-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:18;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%}
  ${S}-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 48px 48px;background:#fff;color:#111;z-index:19;padding:16px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
  ${S}.op ${S}-dim{opacity:1;pointer-events:auto}
  ${S}.op ${S}-shx{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
  ${S}-shx .hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
  ${S}-shx .hx b{font-size:21px;font-weight:700;letter-spacing:-.01em}
  ${S}-shx .rb{box-shadow:none;background:#efefef;width:34px;height:34px}
  ${S}-shx p{color:#5f5f5f;font-size:14.5px;line-height:1.55;margin:4px 0 0}
  ${S}-shx .cks{padding:0 2px;margin:8px 0 12px;background:none}
  ${S} .fct{display:flex;gap:8px;margin:14px 0 4px}
  ${S} .fct div{flex:1;background:#f3f4f4;border-radius:20px;padding:12px 14px}
  ${S} .fct b{display:block;font-size:22px;font-weight:800;letter-spacing:-.02em;line-height:1.25;font-variant-numeric:tabular-nums}
  ${S} .fct small{color:#6b6b6b;font-size:13px}
  ${S} .rsn{display:flex;gap:8px;flex-wrap:wrap;margin:14px 0 16px}
  ${S} .rsn button{border:0;background:#f0f1f1;color:#111;border-radius:18px;height:36px;padding:0 14px;font-size:14px;cursor:pointer;position:relative}
  ${S} .rsn button:after{content:"";position:absolute;inset:-4px 0}
  ${S} .rsn button.on{background:#111;color:#fff;font-weight:600}
  ${S} .own{width:100%;min-height:76px;border:0;border-radius:18px;background:#f3f4f4;font:16px/1.5 -apple-system,"PingFang SC",sans-serif;color:#111;padding:12px 14px;margin:-6px 0 6px;resize:none;outline:none;display:block;box-sizing:border-box}
  ${S} .own:focus{box-shadow:0 0 0 2px #111}
  ${S} .kep{display:block;color:#6b6b6b;font-size:13px;margin:0 4px 2px}
  ${S} .bad{display:block;color:#111;font-size:13.5px;font-weight:600;margin:0 4px 12px;min-height:20px}
  ${S} .sch{width:100%;height:46px;border:0;border-radius:23px;background:#f0f1f1;font:16px -apple-system,"PingFang SC",sans-serif;color:#111;padding:0 18px;margin:12px 0 4px;outline:none;box-sizing:border-box}
  ${S} .sch:focus{box-shadow:0 0 0 2px #111}
  ${S} .cty{height:316px;overflow-y:auto;scrollbar-width:none;margin:0 -2px}
  ${S} .cty::-webkit-scrollbar{display:none}
  ${S} .cty button{display:flex;align-items:center;width:100%;min-height:50px;border:0;background:none;color:#111;text-align:left;padding:0 6px;font-size:16.5px;cursor:pointer}
  ${S} .cty button + button{box-shadow:0 -1px 0 #ededed}
  ${S} .cty button.on{font-weight:700}
  ${S} .cty button svg.i{margin-left:auto}
  ${S} .cty p{padding:20px 6px}
  /* loading · error · not open */
  ${S} .vsk i{display:block;border-radius:14px;background:linear-gradient(90deg,#e6e7e7,#eef0f0,#e6e7e7);background-size:200% 100%;animation:${PG}-sh 1.2s linear infinite;margin-top:14px;height:20px}
  @keyframes ${PG}-sh{to{background-position:-200% 0}}
  ${S} .mid{padding:150px 10px 0;text-align:center}
  ${S} .mid b{display:block;font-size:22px;font-weight:700}
  ${S} .mid p{color:#6b6b6b;font-size:14.5px;margin:6px 0 22px}
  ${S} .mid .kb{width:auto;padding:0 28px;margin:0 auto}
  .reduce-motion ${S} *{transition:none!important;animation:none!important}
  @media (prefers-reduced-motion:reduce){${S} *{transition:none!important;animation:none!important}}
  `;
  { const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st); }

  const ic = { back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', go: '<path d="M9 5l7 7-7 7"/>', ok: '<path d="M5 12.5l4.5 4.5L19 7.5"/>' };
  const svg = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${ic[n]}</svg>`;
  const backBtn = `<button class="rb" data-t="back" aria-label="返回">${svg('back')}</button>`;
  const tick = `<i class="bx" aria-hidden="true"><svg viewBox="0 0 24 24">${ic.ok}</svg></i>`;
  const check = (k, on, t) => `<button class="ck" role="checkbox" data-t="${k}" aria-checked="${!!on}"><span>${t}</span>${tick}</button>`;

  /* ---------------- views ---------------- */
  const passTile = (m, one) => `<button class="tl${one ? ' one' : ''}" data-t="pass" aria-label="公开资格，还有 ${m.pass.left} 天，${m.pass.until}到期"><span class="v">${ring(m.pass.left)}<b>${m.pass.left}</b></span><span><b>还有 ${m.pass.left} 天</b><small>${m.pass.until}到期</small></span></button>`;
  const verTile = (m) => `<button class="tl" data-t="versions" aria-label="第 ${m.version.no} 版，审核已通过"><span class="v" style="background-image:url(${COVER})"></span><span><b>第 ${m.version.no} 版</b><small>已通过</small></span></button>`;
  const later = (a) => `<div class="nx">${a.map((x) => `<div><i aria-hidden="true">${x[0]}</i>${x[1]}</div>`).join('')}</div>`;
  const reasonBub = (t, who) => (t ? `<div class="bub"><b>${esc(t)}</b><small>${who || '审核员'}</small></div>` : '');
  const logs = (m) => (m.log.length ? `<div class="lg" role="list" aria-label="公开记录">${m.log.map((x) => `<div role="listitem"><b>${esc(x.t)}</b><em>${esc(x.d)}</em><small>${esc(x.r)}</small></div>`).join('')}</div>` : '');

  function stepPass(m) {
    const p = m.pass, st = p.status;
    const L = {
      none: ['', '30 天', '公开资格'], withdrawn: ['', '30 天', '申请已撤回'], pending: ['', '审核中', `${p.date}提交`],
      rejected: ['', '没通过', p.date], revoked: ['', '已停用', '公开资格'], expired: ['', '到期了', p.until],
    }[st] || ['', '30 天', '公开资格'];
    const open = ['none', 'withdrawn'].includes(st);
    const sub = !m.registered ? '先做一次实名登记' : { expired: '故事已停止公开', revoked: '故事已停止公开', pending: '通过后就能送审故事' }[st] || '免费的故事，三步就能公开';
    return {
      H: '公开', S: sub,
      body: `<div class="pass${open ? ' o' : ''}${st === 'pending' ? ' wait' : ''}" role="img" aria-label="${L[1]}，${L[2]}">${ring(0)}<div class="c"><b class="w">${L[1]}</b><small>${L[2]}</small></div></div>${reasonBub(p.reason)}${later([[2, '审核这一版'], [3, '选给谁看']])}`,
      btm: !m.registered ? btn('id', '去实名登记') : st === 'pending' ? btn('', '审核中', true) + txt('ask-back', '撤回申请') : btn('ask', open && st === 'none' ? '申请资格' : '重新申请'),
    };
  }
  function stepCheck(m) {
    const c = m.check, st = c.status, bad = ['rejected', 'revoked'].includes(st) && c.byReviewer;
    const badge = { pending: '审核中', rejected: '没通过', revoked: '审核被收回', withdrawn: '已撤回', invalidated: '要重新送审' }[st];
    const S1 = { pending: `${c.date}送审`, rejected: `${c.date}审核`, revoked: '故事已停止公开', invalidated: '换了新资格，旧的审核不能再用' }[st] || '公开前再看一遍这一版';
    const ready = m.ok.a && m.ok.b;
    const cks = `<div class="cks">${check('ok-a', m.ok.a, '素材都有授权')}${check('ok-b', m.ok.b, '没有真人的隐私')}</div>`;
    return {
      H: '审核', S: S1,
      body: `<div class="ver" role="img" aria-label="${esc(m.work)}，第 ${m.version.no} 版" style="background-image:url(${COVER})">${badge ? `<span class="bdg">${badge}</span>` : ''}<div class="t"><b>第 ${m.version.no} 版</b><small>${esc(m.work)}</small></div></div>${bad ? reasonBub(c.reason) : ''}${st === 'pending' ? '' : cks}<div class="tls">${passTile(m, true)}</div>${later([[3, '选给谁看']])}`,
      btm: st === 'pending' ? btn('', '审核中', true) + txt('check-back', '撤回送审') : bad ? btn('edit', '去改故事') + `<button class="tb" data-t="send"${ready ? '' : ' disabled'}>不用改，换一位审核员看</button>` : btn('send', ready ? '送审' : '先确认两件事', !ready),
    };
  }
  function whoCard(m) {
    const k = E.SHARES.indexOf(m.share);
    return `<div class="who">${crowd(m.share)}<div class="num" aria-live="polite"><b data-num>${m.share}</b><span>/ 100 个队长看得到</span></div><div class="shr" role="radiogroup" aria-label="给多少队长看" style="--k:${k}"><i aria-hidden="true"></i>${E.SHARES.map((n) => `<button role="radio" data-t="share" data-n="${n}" class="${n === m.share ? 'on' : ''}" aria-checked="${n === m.share}" tabindex="${n === m.share ? 0 : -1}" aria-label="每 100 个队长里 ${n} 个">${n}%</button>`).join('')}</div></div>
      <button class="rw" data-t="region" aria-label="地区，${E.city(m.region)}"><span>地区</span><em>${E.city(m.region)}</em>${svg('go')}</button>`;
  }
  function releaseBtn(m) {
    if (!m.version.live) return btn('versions', '先让这一版上线');
    const k = E.change(m);
    if (k === 'same') return txt('stop', '停止公开'); // the title already says 已公开
    const t = k === 'first' ? '公开' : k === 'swap' ? `换成第 ${m.version.no} 版` : m.region !== m.release.region ? '改范围' : m.share > m.release.share ? '放给更多人' : '放给少一点人';
    return btn('go', t) + (E.isOut(m) ? txt('stop', '停止公开') : '');
  }
  function stepWho(m) {
    const out = E.isOut(m), mine = E.isMine(m);
    const sub = m.won ? '申诉已通过，再公开一次就好' : !m.version.live ? '第 ' + m.version.no + ' 版还没上线' : out ? (mine ? `第 ${m.version.no} 版 · ${E.city(m.release.region)}` : `现在公开的是第 ${m.release.version} 版`) : m.release ? '已停止公开' : `第 ${m.version.no} 版可以公开了`;
    const nt = { unknown: '<div class="ntc" role="status"><span>还没收到结果</span><button data-t="again">再查一次</button></div>', changed: '<div class="ntc" role="status"><span>刚在别处改过，请再看一遍</span><button data-t="seen">好</button></div>' }[m.note] || '';
    return { H: out ? '已公开' : '给谁看', S: sub, body: `${nt}${whoCard(m)}<div class="tls">${passTile(m)}${verTile(m)}</div>${logs(m)}`, btm: m.note === 'unknown' ? btn('', '等结果', true) : releaseBtn(m) };
  }
  const btn = (k, t, off) => `<button class="kb" data-t="${k}"${off ? ' disabled' : ''}>${t}</button>`;
  const txt = (k, t) => `<button class="tb" data-t="${k}">${t}</button>`;

  /* ---------------- sheets ---------------- */
  const head = (t) => `<div class="hx"><b id="${PG}-sht">${t}</b><button class="rb cl" data-t="close" aria-label="关闭">${svg('x')}</button></div>`;
  function reasonBlock(m, k) {
    const bad = m.own && m.reason.trim() && !E.reasonOK(m.reason);
    return `<div class="rsn" role="radiogroup" aria-label="原因">${E.reasons(k, m).map((r) => `<button role="radio" data-t="reason" data-r="${esc(r)}" class="${!m.own && m.reason === r ? 'on' : ''}" aria-checked="${!m.own && m.reason === r}">${esc(r)}</button>`).join('')}<button role="radio" data-t="own" class="${m.own ? 'on' : ''}" aria-checked="${m.own}">自己写</button></div>${m.own ? `<textarea class="own" aria-label="原因" aria-describedby="${PG}-kep ${PG}-bad" placeholder="为什么改">${esc(m.reason)}</textarea><small class="kep" id="${PG}-kep">会留在公开记录里</small><small class="bad" id="${PG}-bad" aria-live="polite">${bad ? badText(m.reason) : ''}</small>` : ''}`;
  }
  const need = (m) => (m.own ? '写一个原因' : '选一个原因');
  const badText = (t) => (Array.from(t.trim()).length > 200 ? '最多 200 字' : '不能有链接、电话或微信号');
  function sheetBody(m) {
    const k = m.sheet;
    if (k === 'ask') return `${head('申请公开资格')}<p>通过后 30 天有效。现在还不会公开任何故事。</p><div class="cks">${check('agree', m.agree, '故事免费公开，原创和内容由我负责')}</div>${btn('ask-ok', '提交', !m.agree)}`;
    if (k === 'pass') return `${head('公开资格')}<div class="fct"><div><b>${m.pass.left} 天</b><small>还剩</small></div><div><b>${m.pass.until}</b><small>到期</small></div></div><p>到期后故事会停止公开，要重新申请。</p><div style="height:12px"></div>${btn('close', '好')}${txt('drop', '放弃资格')}`;
    if (k === 'drop') return `${head('放弃资格？')}<p>${E.isOut(m) ? '故事会停止公开。' : ''}以后重新申请通过，也要再公开一次。</p><div style="height:14px"></div>${btn('drop-ok', '放弃资格')}${txt('close', '留着')}`;
    if (k === 'region') {
      const l = E.find(m.q);
      return `${head('哪里的人看得到')}<input class="sch" type="search" aria-label="找城市" placeholder="找城市" value="${esc(m.q)}"><div class="cty" role="radiogroup" aria-label="地区">${cities(m, l)}</div><p>按大家自己填的城市算，不看定位。</p>`;
    }
    if (k === 'go') {
      const c = E.change(m), t = c === 'swap' ? `换成第 ${m.version.no} 版？` : c === 'edit' ? '改成这样？' : '公开这个故事？', ok = E.reasonOK(m.reason);
      return `${head(t)}<div class="fct"><div><b>${m.share}%</b><small>的队长</small></div><div><b>${E.city(m.region)}</b><small>第 ${m.version.no} 版</small></div></div>${reasonBlock(m, c)}${btn('go-ok', ok ? (c === 'first' ? '公开' : '确定') : need(m), !ok)}`;
    }
    if (k === 'stop') { const ok = E.reasonOK(m.reason); return `${head('停止公开？')}<p>没开局的人就看不到这个故事了。</p>${reasonBlock(m, 'stop')}${btn('stop-ok', ok ? '停止公开' : need(m), !ok)}`; }
    return '';
  }
  const cities = (m, l) => (l.length ? l.map((c) => `<button role="radio" data-t="city" data-c="${c[0]}" class="${m.region === c[0] ? 'on' : ''}" aria-checked="${m.region === c[0]}">${c[1]}${m.region === c[0] ? svg('ok') : ''}</button>`).join('') : '<p>没找到这个城市</p>');
  const frame = (m) => `<button class="${PG}-dim" data-t="close" aria-label="关闭" tabindex="-1"></button><div class="${PG}-shx" role="dialog" aria-modal="true" aria-labelledby="${PG}-sht"${m.sheet ? '' : ' aria-hidden="true"'}>${m.sheet ? sheetBody(m) : ''}</div>`;

  const midView = (t, p, b) => `<div class="${PG}-sc"><div class="hd1">${backBtn}</div><div class="mid"><b>${t}</b><p>${p}</p>${b}</div></div>`;
  function view(state, m) {
    if (state === 'loading') return `<div class="${PG}-sc" role="progressbar" aria-label="加载中"><div class="hd1">${backBtn}</div><div class="vsk"><i style="width:38%;height:36px;margin-top:18px"></i><i style="width:56%"></i><i style="height:auto;aspect-ratio:374/392;border-radius:32px"></i><i style="height:58px;border-radius:24px"></i></div></div>`;
    if (state === 'error') return midView('读不到公开状态', '网络断了，或者服务器没有回应。', '<button class="kb" data-t="retry">重试</button>');
    if (state === 'closed') return midView('公开', '这里还没开放。', '<button class="kb" data-t="back">返回</button>');
    if (state === 'signed-out') return midView('公开', '登录后才能公开故事。', '<button class="kb" data-t="login">登录</button>');
    const v = [stepPass, stepCheck, stepWho][E.step(m) - 1](m);
    return `<div class="${PG}-sc"><div class="hd1">${backBtn}</div><div class="H" role="heading" aria-level="1">${v.H}</div><div class="S">${v.S}</div>${v.body}</div><div class="${PG}-btm">${v.btm}</div>${frame(m)}`;
  }

  let M = null;
  P.page({
    id: PG, title: '公开', area: '主题工作室', route: null,
    states: ['normal', 'pass-none', 'pass-id', 'pass-ask', 'pass-wait', 'pass-no', 'pass-back', 'pass-soon', 'pass-out', 'pass-off', 'pass-drop',
      'check-none', 'check-wait', 'check-no', 'check-back', 'check-off', 'check-void', 'not-live', 'region', 'confirm', 'reason-bad',
      'live', 'more', 'swap', 'stop', 'stopped', 'appeal-won', 'unknown', 'changed', 'signed-out', 'loading', 'error', 'closed'],
    nav: false, tabbar: false, large: false,
    render: ({ state }) => { M = build(state); return `<div class="${PG}${M.sheet ? ' op' : ''}">${view(state, M)}</div>`; },
    bind: (root, { state }) => {
      const host = root.querySelector('.' + PG); if (!host) return;
      const m = M; let st = state, opener = null;
      root.classList.add(PG + '-scr');
      const $ = (s) => host.querySelector(s);
      const tap = (k) => { if (P.haptic) P.haptic(k); };
      const paint = (focus) => {
        const y = $(`.${PG}-sc`) ? $(`.${PG}-sc`).scrollTop : 0, step = host.dataset.step;
        host.classList.toggle('op', !!m.sheet);
        host.innerHTML = view(st, m); host.dataset.step = E.step(m);
        if ($(`.${PG}-sc`)) $(`.${PG}-sc`).scrollTop = step === host.dataset.step ? y : 0;
        if (focus && $(focus)) $(focus).focus({ preventScroll: true });
      };
      host.dataset.step = E.step(m);
      const bottom = () => { const b = $(`.${PG}-btm`); b.innerHTML = [stepPass, stepCheck, stepWho][E.step(m) - 1](m).btm; };
      const sheetPaint = (focus) => { const sh = $(`.${PG}-shx`), y = $('.cty') ? $('.cty').scrollTop : 0; sh.innerHTML = sheetBody(m); if ($('.cty')) $('.cty').scrollTop = y; if (focus && sh.querySelector(focus)) sh.querySelector(focus).focus({ preventScroll: true }); };
      const open = (k, from) => {
        opener = from || opener; m.sheet = k; sheetPaint();
        const sh = $(`.${PG}-shx`); sh.removeAttribute('aria-hidden');
        requestAnimationFrame(() => { host.classList.add('op'); const f = sh.querySelector('[data-t="agree"],[data-t="reason"],[data-t="close"]'); if (f) setTimeout(() => f.focus({ preventScroll: true }), reduce() ? 0 : 200); });
      };
      const close = () => { m.sheet = null; host.classList.remove('op'); $(`.${PG}-shx`).setAttribute('aria-hidden', 'true'); if (opener && opener.isConnected) opener.focus({ preventScroll: true }); };
      /* move the share without repainting, so the crowd fills and the thumb slides */
      const setShare = (n) => {
        const from = m.share; if (n === from) return;
        m.share = n; tap('selection');
        host.querySelectorAll('.cr circle').forEach((c, i) => { c.style.setProperty('--i', String(n > from ? Math.max(0, i - from) : Math.max(0, from - i))); c.classList.toggle('on', i < n); });
        $('.shr').style.setProperty('--k', String(E.SHARES.indexOf(n)));
        host.querySelectorAll('.shr button').forEach((b) => { const on = +b.dataset.n === n; b.classList.toggle('on', on); b.setAttribute('aria-checked', String(on)); b.tabIndex = on ? 0 : -1; });
        const num = $('[data-num]');
        if (reduce()) num.textContent = n;
        else { const t0 = performance.now(); (function f(t) { if (!num.isConnected || m.share !== n) return; const u = Math.min(1, (t - t0) / 420), q = 1 - Math.pow(1 - u, 3); num.textContent = Math.round(from + (n - from) * q); if (u < 1) requestAnimationFrame(f); })(t0); }
        bottom();
      };
      const done = (msg, focus) => { m.sheet = null; m.reason = ''; m.own = false; paint(focus || '.kb'); tap('success'); P.toast(msg); };

      host.addEventListener('click', (e) => {
        const b = e.target.closest('[data-t]'); if (!b || b.disabled) return;
        const k = b.dataset.t;
        if (k === 'back') { P.nav.pop(); return; }
        if (k === 'close') { close(); return; }
        if (k === 'login') { P.nav.push('login'); return; }
        if (k === 'versions') { P.nav.push('studio2-versions'); return; }
        if (k === 'edit') { P.nav.push('studio2-editor'); return; }
        if (k === 'id') { P.nav.push('publish-topic', {}, 'step3'); return; } // the real-name form that already exists
        if (k === 'ask') { m.agree = false; open('ask', b); return; }
        if (k === 'agree') { m.agree = !m.agree; b.setAttribute('aria-checked', String(m.agree)); $('[data-t="ask-ok"]').disabled = !m.agree; tap('selection'); return; }
        if (k === 'ask-ok') { if (!E.canAsk(m) || !m.agree) return; Object.assign(m.pass, { status: 'pending', date: '刚刚', reason: '' }); done('已提交'); return; }
        if (k === 'ask-back') { if (m.pass.status !== 'pending') return; m.pass.status = 'withdrawn'; done('申请已撤回'); return; }
        if (k === 'pass') { open('pass', b); return; }
        if (k === 'drop') { open('drop'); return; }
        if (k === 'drop-ok') { if (E.isOut(m)) m.release.share = 0; Object.assign(m.pass, { status: 'revoked', left: 0, reason: '' }); done('资格已放弃'); return; }
        if (k === 'ok-a' || k === 'ok-b') {
          const f = k.slice(-1); m.ok[f] = !m.ok[f]; b.setAttribute('aria-checked', String(m.ok[f])); tap('selection'); bottom(); return;
        }
        if (k === 'send') {
          if (!E.canSend(m) || !m.ok.a || !m.ok.b) return;
          const ap = E.isAppeal(m); Object.assign(m.check, { status: 'pending', pass: m.pass.no, date: '刚刚', reason: '', byReviewer: false }); m.ok = { a: false, b: false };
          done(ap ? '会换一位审核员看' : '已送审'); return;
        }
        if (k === 'check-back') { if (m.check.status !== 'pending') return; m.check.status = 'withdrawn'; done('送审已撤回'); return; }
        if (m.note === 'unknown' && ['share', 'region'].includes(k)) { P.toast('先等结果'); return; } // nothing new may be sent before the last answer is known
        if (k === 'share') { setShare(+b.dataset.n); return; }
        if (k === 'region') { m.q = ''; open('region', b); return; }
        if (k === 'city') { m.region = b.dataset.c; tap('selection'); m.sheet = null; paint('[data-t="region"]'); return; }
        if (k === 'go') { if (!E.canRelease(m)) return; m.reason = ''; m.own = false; open('go', b); return; }
        if (k === 'stop') { m.reason = ''; m.own = false; open('stop', b); return; }
        if (k === 'reason') { m.own = false; m.reason = b.dataset.r; tap('selection'); sheetPaint(`[data-r="${b.dataset.r}"]`); return; }
        if (k === 'own') { m.own = true; m.reason = ''; sheetPaint('.own'); return; }
        if (k === 'go-ok') {
          const c = E.change(m); if (!E.release(m, m.reason)) return;
          done(c === 'first' ? `${m.share}% 的队长看得到了` : '改好了'); return;
        }
        if (k === 'stop-ok') { if (!E.stop(m, m.reason)) return; done('已停止公开'); return; }
        if (k === 'again') { b.disabled = true; b.textContent = '在查'; setTimeout(() => { if (!host.isConnected) return; m.note = ''; m.release.share = m.share; m.log.unshift({ t: `${m.share}% · ${E.city(m.region)}`, r: '反馈不错，多放一些', d: '刚刚' }); done('改好了'); }, reduce() ? 300 : 900); return; }
        if (k === 'seen') { m.note = ''; paint('.shr .on'); return; }
        if (k === 'retry') { st = 'loading'; paint(); setTimeout(() => { if (!host.isConnected) return; st = 'normal'; Object.assign(m, build('normal')); paint(); }, reduce() ? 300 : 800); }
      });
      host.addEventListener('input', (e) => {
        if (e.target.matches('.own')) {
          m.reason = e.target.value; const ok = E.reasonOK(m.reason), s = $('[data-t="go-ok"],[data-t="stop-ok"]');
          s.disabled = !ok; s.textContent = !ok ? need(m) : m.sheet === 'stop' ? '停止公开' : E.change(m) === 'first' ? '公开' : '确定';
          $('.bad').textContent = m.reason.trim() && !ok ? badText(m.reason) : '';
        }
        if (e.target.matches('.sch')) { m.q = e.target.value; $('.cty').innerHTML = cities(m, E.find(m.q)); }
      });
      host.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && m.sheet) { e.preventDefault(); close(); return; }
        if (['ArrowLeft', 'ArrowRight'].includes(e.key) && e.target.matches('.shr button')) {
          e.preventDefault(); if (m.note === 'unknown') return; const i = E.SHARES.indexOf(m.share) + (e.key === 'ArrowRight' ? 1 : -1);
          if (E.SHARES[i]) { setShare(E.SHARES[i]); $('.shr .on').focus({ preventScroll: true }); }
          return;
        }
        if (e.key === 'Tab' && m.sheet) { // keep focus inside the open sheet
          const f = [...host.querySelectorAll(`.${PG}-shx button:not([disabled]),.${PG}-shx textarea,.${PG}-shx input`)]; if (!f.length) return;
          const i = f.indexOf(document.activeElement);
          if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
        }
      });
    },
  });
  P.s2public = E; // exposed for the review panel and tests
})(window.Proto);
