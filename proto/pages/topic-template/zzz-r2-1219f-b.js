/* R2 owner-1219f · topic-b — publish editors rebuilt on the R2 kit (pages/ticketing-a/00-r2-1219f.js) and P.c7.
   Pages: publish-topic, project-edit, publish-map, publish-template, template-editor, publish-activity, publishkit,
   game-import, station-reveal, ar-reveal. Class S editors (Form / Section / TextField / Picker / Toggle): inset-grouped
   rows, footer validation, no bordered inputs, no step pills, no bottom 上一步; one primary action in R.cta; results are
   inline status (dot + word) or a result screen with one action; draft / conflict choices are dialogs.
   Owner #16: game import and AR model import are first-class flows; direction A seal when an import passes review.

   How the editors stay live:
   - publish-topic / project-edit re-render through def.render (publish-topic.js rerender), so this file owns the whole
     markup and drives the original delegated [data-ttact] actions; the editor state comes from P.tt.pub / P.tt.fabuState.
   - template-editor / publish-activity repaint their own body (paintED / paintAC) with the mini-program markup, so their
     form states keep that markup and are re-skinned here (scoped CSS) plus a DOM fix-up that re-runs after every
     repaint (MutationObserver); their non-form states (loading, errors, results) are rebuilt.
   - game-import / station-reveal are rebuilt completely (render + bind + sheets, own state). ar-reveal keeps its camera
     view; chrome, copy and tokens are aligned. */
(function (P) {
  'use strict';
  const R = P.r2;
  if (!R || !P.pages) return;
  const T = R.T;
  const esc = P.esc;
  const at = P.ui.attrs;
  const tt = P.tt || {};
  const D = (P.data && P.data.tt) || {};
  const C = R.C;
  const I = (n, s) => P.icon(P.icons[n] ? n : 'info', s || 20);
  const EN = () => P.lang && P.lang() === 'en';
  const topScreen = () => [...document.querySelectorAll('#stack .screen')].filter((x) => !x.classList.contains('leave')).pop() || null;
  const alive = (root) => root && root.isConnected && !root.classList.contains('leave') && topScreen() === root;

  /* ---------- Form parts (NATIVE-RULES §2 Forms: Form + Section(header:footer:) + TextField / Picker / Toggle) ---------- */
  const H = (t, trail, id) => `<div class="tb-h"${id ? ` id="${id}"` : ''}><span>${esc(t)}</span>${trail ? `<span class="tb-hr">${trail}</span>` : ''}</div>`;
  const F = (t, bad) => (t ? `<p class="tb-f${bad ? ' bad' : ''}">${t}</p>` : '');
  const L = (rows, cls) => `<div class="r2-list tb-l${cls ? ' ' + cls : ''}">${rows.filter(Boolean).join('')}</div>`;
  const tog = (on, on2, label) => `<button class="toggle${on ? ' on' : ''}"${at(on2)} role="switch" aria-checked="${on}" aria-pressed="${on}" aria-label="${esc(label)}"></button>`;
  const trow = (icon, title, on, act, sub) => R.row({ icon, title: esc(title), sub, value: tog(on, act, title) });
  const tf = (label, attrs, val, ph) => `<label class="r2-row tb-tf"><span class="tb-tfl">${esc(label)}</span><input${attrs} value="${esc(val || '')}" placeholder="${esc(ph || '')}" aria-label="${esc(label)}"></label>`;
  const red = (t) => `<span class="tb-red">${esc(t)}</span>`;
  const accent = (t, icon) => `<span class="tb-acc">${icon ? I(icon, 18) : ''}${esc(t)}</span>`;
  const spin = () => '<span class="tb-spin" role="progressbar" aria-label="进行中"></span>';
  // inline status (dot + word, one short line, optional trailing action)
  const status = (c, word, sub, act) => `<div class="r2-list tb-l tb-st"><div class="r2-row"><span class="r2-rt"><b>${R.dot(c, word, { live: c === C.warn })}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</span>${act ? `<button class="tb-sta"${at(act[1])}>${esc(act[0])}</button>` : ''}</div></div>`;
  // result screen (ContentUnavailableView-style) with one action in R.cta
  const result = (o) => `<div class="tb-res">${o.art || ''}${o.kick ? `<span class="r2-kick">${esc(o.kick)}</span>` : ''}<h1 class="${o.moment ? 'r2-moment' : 'tb-rt'}"${o.moment ? ' data-hero-title' : ''}>${esc(o.title)}</h1>${o.sub ? `<p class="tb-rs">${esc(o.sub)}</p>` : ''}${o.dot ? `<div class="tb-rd">${o.dot}</div>` : ''}</div>${o.after || ''}${o.cta ? R.cta(o.cta) : '<div class="r2-pad"></div>'}`;
  const artIc = (icon, tone) => `<span class="tb-art ${tone || ''}">${I(icon, 34)}</span>`;
  const artSpin = () => `<span class="tb-art">${spin()}</span>`;
  const sealMoment = (img, glyph, off) => `<div class="tb-mom">${R.stamp(img, { cls: 'sq' })}${R.seal(glyph, { z: 66, rot: -8, off: !!off, cls: 'tb-mseal' + (off ? '' : ' stamp-in') })}</div>`;
  const hap = (k) => { if (P.haptic && navigator.userActivation && navigator.userActivation.hasBeenActive) P.haptic(k); };
  const backTo = (st) => `<button class="glass-btn plain" data-state="${st}" aria-label="${esc(T('返回', 'Back'))}">${P.icon('back', 21)}</button>`;

  /* ======================================================================================== 1. publish-topic / project-edit */
  const money = (n) => (n > 0 ? '¥' + n : T('免费', 'Free'));
  const fmtDate = (s) => { if (!s) return ''; const m = s.match(/^(\d+)-(\d+)-(\d+)(?: (\d+:\d+))?/); return m ? (EN() ? `${+m[2]}/${+m[3]}` : `${+m[2]}月${+m[3]}日`) + (m[4] ? ' ' + m[4] : '') : s; };
  const chTitle = (c, i) => { if (c.opening) return c.title || T('序章', 'Prologue'); const raw = c.title || ''; if (/^第.{1,3}章/.test(raw)) return raw; return (EN() ? 'Chapter ' + (i + 1) : '第' + (i + 1) + '章') + (raw ? ' ' + raw : ''); };
  const detailMissing = (S) => [!S.desc, !S.coverV, !(S.cats || []).length].filter(Boolean).length;
  const ticketMissing = (S) => {
    const dates = ['start', 'end'].concat(S.merchantOpen ? ['recruit'] : []).filter((k) => !S.dates[k]).length;
    const tickets = S.tickets.length ? 0 : 1;
    const identity = (S.realName ? 0 : 1) + (S.idNo ? 0 : 1);
    return { dates, tickets, identity, total: dates + tickets + identity };
  };
  const left = (n) => (EN() ? `${n} to fill in` : `还差 ${n} 项`);
  const GLYPH = ['序', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
  const LOCK = { title: T('已开售，这项不能改', 'Locked while on sale'), msg: T('日期、章节结构、票种与价格开售后锁定', 'Dates, chapter structure, tickets and prices lock once on sale'), ok: T('知道了', 'OK'), cancel: false, then: { close: '' } };
  const POPS = {
    'draft-conflict': { title: T('另一台设备有更新的草稿', 'A newer draft is on another device'), msg: T('要保留哪一份？', 'Which one do you want to keep?'), ok: T('用本机草稿', 'Use this device'), cancel: T('用云端版本', 'Use saved version'), then: { toast: T('已使用本机草稿', 'Using this device’s draft') } },
    'resume-unknown': { title: T('上次发布结果待确认', 'Last publish not confirmed'), msg: T('先确认项目列表，再选草稿', 'Check your projects, then pick a draft'), ok: T('用本机草稿', 'Use this device'), cancel: T('用已保存版本', 'Use saved version'), then: { toast: T('已使用本机草稿', 'Using this device’s draft') } },
    'exit-blocked': { title: T('草稿还没保存', 'Draft not saved'), msg: T('现在返回会丢失这次修改', 'Leaving now loses these changes'), ok: T('仍要返回', 'Leave anyway'), danger: true, cancel: T('继续编辑', 'Keep editing'), then: { back: '' } },
    resave: { title: T('还差一步', 'One more step'), msg: T('「外滩信号塔」换了玩法，保存后生效', '“Bund Signal Tower” has a new game; save to apply'), ok: T('保存', 'Save'), cancel: T('稍后', 'Later'), then: { ttact: 'save-draft' } },
    remap: { title: T('结局章节已删除', 'Ending chapter deleted'), msg: T('请重新选择结局章节', 'Choose a new ending chapter'), ok: T('知道了', 'OK'), cancel: false },
    onsale: { title: T('发布并开售？', 'Publish and start selling?'), msg: T('发布后票价锁定，玩家即可购票', 'Prices lock and players can buy tickets'), ok: T('发布', 'Publish'), cancel: T('再看看', 'Not yet'), then: { ttact: 'publish', force: 'onsale' } },
    'publish-warn': { title: T('第 2 站还没有玩法', 'Stop 2 has no game'), msg: T('玩家到了这一站无事可做', 'Players will have nothing to do there'), ok: T('仍要发布', 'Publish anyway'), cancel: T('去补上', 'Fix it'), then: { ttact: 'publish', force: 'go' } },
    'copy-notice': { title: T('复制后要重新选择', 'Reselect after copying'), msg: T('归零挑战的节点、节点玩法的资源', 'Reset-challenge stops and stop game assets'), ok: T('知道了', 'OK'), cancel: false },
    staging: { title: T('删除这个素材？', 'Delete this item?'), msg: T('它还没放进章节，删除后无法恢复', 'It isn’t in a chapter yet and can’t be restored'), ok: T('删除', 'Delete'), danger: true, then: { ttact: 'mat-del-do', id: 'm1' } },
  };
  const RESULT_STATES = ['submitting', 'review', 'published-ok', 'published-fe', 'merchant-ok', 'edit-published', 'edit-local', 'publish-unknown'];

  function editorState(id, mode, params, b0) {
    if (mode === 'pub' && tt.pub) return tt.pub.getS(params || {});
    const top = topScreen();
    if (top && top.dataset.page === id && top.querySelector('[data-fabu-body]') && tt.fabuState) return tt.fabuState();
    // first render of this page: let the page's own bind point the shared editor at it (no timers, no pop-ups), then read
    try { b0(document.createElement('div'), { state: '__probe', params: params || {} }); } catch (e) { /* ignore */ }
    return tt.fabuState ? tt.fabuState() : null;
  }

  function chapterBlock(S, c, ci, lock, L2) {
    const storyDone = !!(c.story && c.story.trim());
    const games = c.nodes.filter((n) => n.gameId).length;
    const glyph = c.opening ? '序' : GLYPH[(ci + (S.chapters[0] && S.chapters[0].opening ? 0 : 1)) % GLYPH.length];
    const head = R.row({ seal: glyph, rot: -4, title: esc(chTitle(c, ci)) + (c.ending ? ` <span class="tb-tag">${esc(T('结局', 'Ending'))}</span>` : ''), sub: `${R.dot(storyDone ? C.ok : C.bad, storyDone ? T('剧情已写', 'Story written') : T('缺剧情', 'Story missing'))}<span class="tb-sep">${c.nodes.length} ${T('站', 'stops')}${c.nodes.length ? ` · ${T('玩法', 'games')} ${games}/${c.nodes.length}` : ''}</span>`, on: S.mode === 1 ? { ttact: 'story-open', ci } : L2('ch-edit', { ci }), aria: chTitle(c, ci) });
    const nodes = c.nodes.map((n, ni) => {
      const g = (D.findGame && D.findGame(n.gameId)) || {};
      return `<div class="tb-n" data-fabu-node="${esc(n.id)}" data-dnd-slot="${ni}"${lock ? '' : ' data-dnd-grab'}>${R.row({ img: g.cover, title: `<i class="tb-no">${ni + 1}</i>${esc(n.name || T('添加地点', 'Add a place'))}`, sub: esc([n.addr, g.title].filter(Boolean).join(' · ')), on: lock ? { dialog: LOCK } : { ttact: 'node-edit', ci, ni } })}</div>`;
    }).join('');
    const acts = `<div class="tb-acts"><button${at(L2('node-new', { ci }))}>${I('plus', 16)}${esc(T('创建节点', 'Add stop'))}</button><button${at(L2('ch-edit', { ci }))}>${esc(T('章节设置', 'Chapter settings'))}</button></div>`;
    return `<div class="tb-ch" data-fabu-ch="${esc(c.id)}" data-dnd-slot="${ci}"${lock ? '' : ' data-dnd-grab'}><div class="r2-list tb-l">${head}<div data-dnd="node:${ci}">${nodes}</div>${acts}</div></div>`;
  }

  function page1(S, mode, lock) {
    const L2 = (name, extra) => (lock ? { dialog: LOCK } : Object.assign({ ttact: name }, extra || {}));
    const dm = detailMissing(S); const tm = ticketMissing(S);
    const stops = S.chapters.reduce((n, c) => n + c.nodes.length, 0);
    const saved = S.saved === 'saved' ? R.dot(C.ok, T('已存云端', 'Saved to cloud')) : R.dot(C.idle, T('已存本机', 'Saved on this device'));
    const name = `${H(T('主题名称', 'Topic name'))}<div class="r2-list tb-l" id="fabu-name"><div class="r2-row tb-tf tb-name"><textarea class="tb-title tt5-auto" rows="1" maxlength="30" placeholder="${esc(T('未命名主题', 'Untitled topic'))}" data-ttin="S.name" aria-label="${esc(T('主题名称', 'Topic name'))}">${esc(S.name)}</textarea></div></div>${F(S.name.trim() ? saved : `<span class="tb-red">${esc(T('必填', 'Required'))}</span> · ${saved}`)}`;
    const topic = H(T('主题', 'Topic')) + L([
      R.row({ img: S.coverV || null, icon: S.coverV ? null : 'doc', title: esc(T('主题详情', 'Details')), sub: `<span class="${dm ? 'topic-template-fabu-miss' : ''}" data-ttlive="detailSum">${dm ? esc(T(`* 还有 ${dm} 项未填`, `* ${dm} to fill in`)) : esc(T('已填完', 'Complete'))}</span>`, on: { sheet: 'detail', full: '' } }),
      R.row({ icon: S.mode === 2 ? 'compass' : 'flag', title: esc(T('模式', 'Mode')), value: esc(S.mode === 2 ? T('自由探索', 'Free roam') : T('城市定向', 'City route')), on: { ttact: 'mode-open' } }),
      R.row({ icon: 'ticket', title: esc(T('票务设置', 'Tickets')), value: tm.total ? red(left(tm.total)) : esc(T('已填完', 'Complete')), on: { state: 'step3' } }),
      S.mode === 1 ? R.row({ icon: 'person', title: esc(T('角色', 'Characters')), value: esc(S.cast.length + (EN() ? '' : ' 位')), on: { sheet: 'cast' } }) : '',
      S.mode === 1 ? trow('eye', T('角色露面', 'Show characters'), S.castOn, { ttact: 'tog', k: 'castOn' }) : '',
    ]);
    const pending = (S.pending || []).length ? H(T('待编排', 'Unsorted'), `${S.pending.length}`) + L(S.pending.map((m) => R.row({ icon: 'fabu-photo', title: esc(m.name || T('未命名素材', 'Untitled')), value: esc(T('未入章', 'Not placed')), on: { ttact: 'mat-del', id: m.id } }))) : '';
    const list = S.chapters.length
      ? `<div data-dnd="ch">${S.chapters.map((c, i) => chapterBlock(S, c, i, lock, L2)).join('')}</div>` + L([
        R.row({ title: accent(T('添加章节', 'Add chapter'), 'plus'), on: L2('ch-new'), chev: false }),
        S.mode === 1 ? R.row({ title: accent(S.chapters.some((c) => c.opening) ? T('编辑序章', 'Edit prologue') : T('添加序章', 'Add prologue'), 'plus'), on: L2('ch-new', { opening: 1 }), chev: false }) : '',
      ], 'tb-more') + F(T('长按章节或站点拖动排序', 'Press and hold to reorder'))
      : R.empty({ icon: 'pin', title: T('还没有章节', 'No chapters yet'), action: [T('添加章节', 'Add chapter'), L2('ch-new')] });
    const chapters = `${H(T('章节', 'Chapters'), S.chapters.length ? `${S.chapters.length} ${T('章', 'ch.')} · ${stops} ${T('站', 'stops')}` : '')}<div data-fabu-chapters>${list}</div>`;
    return name + topic + pending + chapters;
  }

  function page2(S, mode, lock) {
    const L2 = (name, extra) => (lock ? { dialog: LOCK } : Object.assign({ ttact: name }, extra || {}));
    const tm = ticketMissing(S);
    const drow = (key, label, icon) => R.row({ icon, title: esc(label), value: S.dates[key] ? esc(fmtDate(S.dates[key])) : red(T('未设置', 'Not set')), on: L2('date-open', { target: key }) });
    const stepper = (val, act, label) => `<div class="stepper tb-stp"><button${at(Object.assign({ d: -1 }, act))} aria-label="${esc(T('减少', 'Less'))}">−</button><span class="num">${esc(label(val))}</span><button${at(Object.assign({ d: 1 }, act))} aria-label="${esc(T('增加', 'More'))}">+</button></div>`;
    const seg = (cur, k, items) => `<div class="tb-seg" role="radiogroup">${items.map((t, i) => `<button class="${cur === i ? 'on' : ''}" role="radio" aria-checked="${cur === i}"${at({ ttact: 'set', k, v: String(i) })}>${esc(t)}</button>`).join('')}</div>`;
    const dates = H(T('档期', 'Dates'), '', 'fabu-dates') + L([drow('start', T('开始', 'Starts'), 'calendar'), drow('end', T('结束', 'Ends'), 'calendar'), S.merchantOpen ? drow('recruit', T('招商截止', 'Merchant deadline'), 'clock') : '']) + F(tm.dates ? left(tm.dates) : '', true);
    const collab = H(T('合作', 'Partners')) + L([
      trow('store', T('开放给商家承接', 'Open to merchants'), S.merchantOpen, { ttact: 'tog', k: 'merchantOpen' }),
      trow('people', T('邀请俱乐部带队', 'Invite clubs to host'), S.clubInvite, { ttact: 'tog', k: 'clubInvite' }),
      trow('people', T('支持组队', 'Teams'), S.teamOn, { ttact: 'tog', k: 'teamOn' }),
      S.teamOn ? R.row({ icon: 'clock', title: esc(T('组队时机', 'When')), value: seg(S.teamWhen, 'teamWhen', [T('报名时', 'At sign-up'), T('报名后', 'After')]) }) : '',
      S.teamOn ? R.row({ icon: 'person', title: esc(T('队伍上限', 'Team size')), value: stepper(S.teamMax, { ttact: 'team-max' }, (v) => v + (EN() ? '' : ' 人')) }) : '',
    ]) + `<div class="tb-fl"><button class="r2-note"${at({ push: 'topic-merchant-info' })}>${I('info', 16)}<span>${esc(T('招商需要主理人身份', 'Merchants need a club director'))}</span></button></div>`;
    const tickets = H(T('票种', 'Tickets'), '', 'fabu-tickets') + L(S.tickets.map((t, i) => `<div data-fabu-tk="${esc(t.id)}">${R.row({ icon: 'ticket', title: esc(t.name || T('未命名票种', 'Untitled ticket')), sub: esc(`${t.stock} ${T('张', 'tickets')}${t.child ? ' · ' + T('1 大 1 小', '1 adult + 1 child') : ''}`), value: `<b>${esc(money(t.price))}</b>${lock ? I('lock', 14) : ''}`, on: L2('tk-edit', { i }) })}</div>`).concat([
      R.row({ title: accent(S.tickets.length ? T('添加票种', 'Add ticket') : T('添加票种', 'Add ticket'), 'plus'), on: L2('tk-new'), chev: false }),
      R.row({ title: accent(T('添加亲子票', 'Add family ticket'), 'plus'), on: L2('tk-new', { child: 1 }), chev: false }),
    ])) + F(tm.tickets ? T('至少添加一个票种', 'Add at least one ticket') : '', true);
    const ident = H(T('发布者实名', 'Your legal name'), '', 'fabu-identity') + L([
      tf(T('姓名', 'Name'), ' data-ttin="S.realName"', S.realName, T('与身份证一致', 'As on your ID')),
      tf(T('身份证号', 'ID number'), ' data-ttin="S.idNo" maxlength="18" inputmode="numeric"', S.idNo, T('18 位', '18 digits')),
    ]) + F(tm.identity ? left(tm.identity) : '', true) + `<div class="tb-fl"><button class="r2-note"${at({ dialog: { title: T('修改实名', 'Change legal name'), msg: T('联系客服修改，工作日 10:00–19:00', 'Contact support, weekdays 10:00–19:00'), ok: T('联系客服', 'Contact support'), then: { toast: T('已为你接入客服', 'Connecting you to support') } } })}>${I('info', 16)}<span>${esc(T('修改实名请联系客服', 'Change your name via support'))}</span></button></div>`;
    return dates + collab + tickets + ident;
  }

  function ptRender(ctx, mode, r0, b0) {
    const id = mode === 'edit' ? 'project-edit' : 'publish-topic';
    const st = ctx.state;
    let h0 = '';
    try { h0 = r0.call(this, ctx); } catch (e) { /* original side effects only */ }
    const W = (h, cls) => `<div data-fabu-body class="tb${cls ? ' ' + cls : ''}">${h}</div>`;
    if (st === 'signed-out') return W(R.signedOut());
    if (st === 'no-permission') return W(R.empty({ icon: 'lock', title: T('无法打开这份主题', 'Can’t open this topic'), sub: T('它不属于当前账号', 'It belongs to another account'), action: [T('我的项目', 'My projects'), { push: 'my-projects' }] }));
    if (st === 'loading') return W(R.skeleton('detail'));
    if (st === 'error') return W(R.error({ title: T('这份主题没加载出来', 'Couldn’t load this topic'), action: [T('重新加载', 'Reload'), { busy: '', 'busy-then': { state: 'normal' } }] }));
    if (st === 'step2') {
      // story editor (owner review 5 layout) in place of step 2 — its own header goes, the nav bar carries back
      return h0.replace(/<div class="topic-template-fabu-sheethd">[\s\S]*?<\/div>/, '').replace(/<div class="topic-template-fabu-sheetlike"[^>]*>(<div class="grab"><\/div>)?/, '<div class="tb-story">').replace('<div data-fabu-body>', '<div data-fabu-body class="tb tb-s2">');
    }
    const S = editorState(id, mode, ctx.params, b0);
    if (!S) return h0;
    const pj = mode === 'edit' && D.findProject ? D.findProject(ctx.params.id) : null;
    const cover = S.coverV || (pj && pj.cover) || (tt.cover ? tt.cover('topic-old-movie') : '');
    const sample = !S.chapters.length && RESULT_STATES.includes(st);
    const nm = S.name || (pj && pj.title) || (sample && D.projects ? D.projects[0].title : T('未命名主题', 'Untitled topic'));
    const chN = sample ? (D.chapters || []).length : S.chapters.length;
    const stops = sample ? (D.chapters || []).reduce((n, c) => n + c.nodes.length, 0) : S.chapters.reduce((n, c) => n + c.nodes.length, 0);
    const kvs = R.kv([[T('章节', 'Chapters'), String(chN)], [T('站点', 'Stops'), String(stops)], [T('票种', 'Tickets'), String(sample ? 1 : S.tickets.length)]]);
    const toProjects = R.btn(T('查看我的项目', 'My projects'), { push: 'my-projects' });
    if (st === 'submitting') return W(result({ art: artSpin(), title: mode === 'edit' ? T('正在提交修改', 'Submitting changes') : T('正在发布', 'Publishing'), dot: R.dot(C.warn, T('内容安全检查', 'Content check'), { live: true }) }), 'tb-r');
    if (st === 'review') {
      const withdraw = { dialog: { title: T('撤回这次提交？', 'Withdraw this submission?'), msg: T('主题回到草稿，可以修改后再提交', 'The topic goes back to draft'), ok: T('撤回', 'Withdraw'), danger: true, then: { state: mode === 'edit' ? 'normal' : 'draft' } } };
      return W(result({ art: artIc('clock', 'warn'), title: T('已提交审核', 'Submitted for review'), dot: R.dot(C.warn, T('审核中', 'In review'), { live: true }),
        after: L([R.row({ img: cover, title: esc(nm), sub: esc(`${S.mode === 2 ? T('自由探索', 'Free roam') : T('城市定向', 'City route')} · ${stops} ${T('站', 'stops')}`), on: { sheet: 'preview', full: '' } })]) + L([R.row({ title: red(T('撤回提交', 'Withdraw')), on: withdraw, chev: false })]),
        cta: toProjects }), 'tb-r');
    }
    const OK = { 'published-ok': [T('城市路线已发布', 'Your city route is live'), '发'], 'published-fe': [T('自由探索已发布', 'Your free roam is live'), '发'], 'merchant-ok': [T('已发布 · 开放招商', 'Live · open to merchants'), '商'], 'edit-published': [T('修改已发布', 'Changes are live'), '改'], 'edit-local': [T('已发布', 'Published'), '发'] };
    if (OK[st]) {
      const extra = st === 'edit-local' ? status(C.warn, T('之后的修改还在本机', 'Later edits are on this device'), '', [T('继续编辑', 'Keep editing'), { state: 'normal' }]) : '';
      return W(result({ art: sealMoment(cover, OK[st][1]), moment: true, kick: nm, title: OK[st][0], after: kvs + extra, cta: toProjects }), 'tb-r');
    }
    if (st === 'publish-unknown') return W(result({ art: artIc('warn', 'warn'), title: T('发布结果待确认', 'Publish not confirmed'), sub: T('草稿已保留，不会重复发布', 'Your draft is kept and won’t publish twice'), cta: R.btn(T('去我的项目确认', 'Check my projects'), { push: 'my-projects' }) }), 'tb-r');

    // ---- the editor (page 1 = 创作, page 2 = 票务设置)
    const lock = mode === 'edit' && !!S.locked && ['published', 'step3', 'normal', 'submitting', 'review'].includes(st);
    const page = st === 'step3' || st === 'failed' ? 2 : 1;
    let top = '';
    const save = (t) => [t || T('重试', 'Retry'), { ttact: 'save-draft' }];
    if (S.needsResave) top += status(C.warn, T('「外滩信号塔」换了玩法', 'Bund Signal Tower has a new game'), T('保存一次才生效', 'Save once to apply'), save(T('保存', 'Save')));
    const TOP = {
      draft: () => status(C.ok, T('草稿已存云端', 'Draft saved to cloud'), '', [T('我的项目', 'My projects'), { push: 'my-projects' }]),
      'saved-cloud': () => status(C.ok, T('草稿已存云端', 'Draft saved to cloud'), '', [T('我的项目', 'My projects'), { push: 'my-projects' }]),
      'save-unknown': () => status(C.warn, T('保存结果待确认', 'Save not confirmed'), T('修改都还在本机', 'Your edits are on this device'), save()),
      'save-kept': () => status(C.warn, T('没存到云端', 'Not saved to cloud'), T('草稿在本机', 'Draft is on this device'), save()),
      'draft-recheck': () => status(C.ok, T('已核对上次保存', 'Last save checked'), T('再点一次发布', 'Tap publish again')),
      'draft-fail': () => status(C.bad, T('草稿没存到云端', 'Draft not saved to cloud'), T('草稿在本机', 'Draft is on this device'), save()),
      'rejected-unsaved': () => status(C.bad, T('未通过，修改还没保存', 'Rejected · edits not saved'), T('内容都还在', 'Your content is kept'), save(T('保存', 'Save'))),
      rejected: () => status(C.bad, T('未通过审核', 'Not approved'), ((pj && pj.reason) || (D.findProject && D.findProject('pj4').reason) || '').replace(/，.*$/, ''), [T('申诉', 'Appeal'), { push: 'appeal' }]),
      failed: () => status(C.bad, T('发布失败', 'Publish failed'), T('草稿在本机', 'Draft is on this device')),
      published: () => status(C.ok, T('已上架 · 售票中', 'Live · on sale'), T('日期、结构、票价已锁定', 'Dates, structure and prices locked'), [T('分享', 'Share'), { sheet: 'share' }]),
      'off-shelf': () => status(C.bad, T('已下架', 'Off sale'), T('已售出的票需要退款', 'Sold tickets need refunds'), [T('处理退款', 'Refunds'), { push: 'refund' }]),
    };
    if (TOP[st]) top += TOP[st]();
    else if (lock && ['normal', 'step3'].includes(st)) top += status(C.idle, T('已开售 · 部分锁定', 'On sale · partly locked'), '', [T('为什么', 'Why'), { dialog: LOCK }]);
    else if (mode === 'edit' && ['normal', 'step3', 'draft'].indexOf(st) >= 0) top += status(C.idle, T('编辑已发布的主题', 'Editing a live topic'), T('保存后重新审核', 'Saving sends it for review'));
    const undo = S.undo ? `<div class="tb-undo" role="status"><span>${esc(S.undo.label)}</span><button data-ttact="undo">${esc(T('撤销', 'Undo'))}</button></div>` : '';
    let cta;
    if (page === 2) cta = st === 'failed' ? R.btn(T('重试', 'Retry'), { ttact: 'retry' }) : R.btn(mode === 'edit' ? T('提交审核', 'Submit for review') : T('发布', 'Publish'), { ttact: 'publish' });
    else if (st === 'rejected') cta = R.btn(T('重新提交', 'Resubmit'), { ttact: 'publish' });
    else if (st === 'off-shelf') cta = R.btn(T('重新上架', 'Put back on sale'), { busy: '', 'busy-then': { state: 'review' } });
    else if (st === 'published') cta = R.btn(T('保存修改', 'Save changes'), { ttact: 'save-edit' });
    else cta = R.btn(T('下一步', 'Next'), { state: 'step3' });
    const body = page === 2 ? page2(S, mode, lock) : page1(S, mode, lock);
    return W(top + body + undo + R.cta(cta), page === 2 ? 'tb-p2' : 'tb-p1');
  }

  function ptNav(mode) {
    return (ctx) => {
      const st = ctx.state;
      const base = mode === 'edit' ? T('编辑主题', 'Edit topic') : T('发布主题', 'New topic');
      if (['signed-out', 'no-permission', 'loading', 'error'].includes(st) || RESULT_STATES.includes(st)) return { title: '' };
      const pv = { icon: 'eye', label: T('预览', 'Preview'), on: { sheet: 'preview', full: '' } };
      if (st === 'step2') return { title: T('故事流', 'Story'), left: backTo('normal'), right: [pv] };
      if (st === 'step3' || st === 'failed') return { title: T('票务设置', 'Tickets'), left: backTo('normal'), right: [pv] };
      const pj = mode === 'edit' && D.findProject ? D.findProject(ctx.params.id) : null;
      const items = mode === 'edit' ? [
        { t: T('保存修改', 'Save changes'), ttact: 'save-edit' },
        { t: T('分享', 'Share'), sheet: 'share' },
        { t: T('项目详情', 'Project details'), push: 'project-detail', params: JSON.stringify({ id: pj ? pj.id : 'pj1' }) },
        { t: T('取消发布', 'Unpublish'), destructive: true, dialog: { title: T('取消发布？', 'Unpublish?'), msg: T('主题回到草稿，审核一并撤回', 'The topic goes back to draft'), ok: T('取消发布', 'Unpublish'), cancel: T('再想想', 'Not now'), danger: true, then: { state: 'draft' } } },
        { t: T('下架', 'Take off sale'), destructive: true, dialog: { title: T('确认下架？', 'Take off sale?'), msg: T('玩家将无法购买，已售的票需要退款', 'Players can’t buy; sold tickets need refunds'), ok: T('下架', 'Take off sale'), danger: true, then: { state: 'off-shelf' } } },
      ] : [
        { t: T('保存草稿', 'Save draft'), ttact: 'save-draft' },
        { t: T('从模板开始', 'Start from a template'), push: 'template' },
        { t: T('清空本地草稿', 'Clear local draft'), destructive: true, dialog: { title: T('清空本地草稿？', 'Clear local draft?'), msg: T('未发布的章节和素材会从本机删除', 'Unpublished chapters and items are removed'), ok: T('清空', 'Clear'), danger: true, then: { ttact: 'clear-draft' } } },
      ];
      return { title: base, right: [{ icon: 'map', label: T('地图', 'Map'), on: { ttact: 'map-open' } }, pv, { icon: 'ellipsis', label: T('更多', 'More'), on: { asheet: { items } } }] };
    };
  }

  function wirePT(id, mode) {
    const d = P.pages[id]; if (!d) return;
    const r0 = d.render; const b0 = d.bind;
    d.render = function (ctx) { return ptRender.call(this, ctx, mode, r0, b0); };
    d.nav = ptNav(mode);
    d.bind = function (root, ctx) {
      const pop = POPS[ctx.state];
      b0.call(this, root, pop ? Object.assign({}, ctx, { state: 'normal' }) : ctx);
      root.querySelectorAll('.tb-title').forEach((t) => t.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') ev.preventDefault(); }));
      if (pop) setTimeout(() => { if (alive(root)) P.openDialog(pop); }, 420);
    };
  }
  wirePT('publish-topic', 'pub');
  wirePT('project-edit', 'edit');

  /* ---------- publish-map: the route on the map (pins = stop seals) ---------- */
  (function () {
    const d = P.pages['publish-map']; if (!d) return;
    d.nav = { clear: true, title: '' };
    d.render = function (ctx) {
      const st = ctx.state;
      let S = null;
      try { S = (ctx.params && ctx.params.mode === 'edit' && tt.fabuState) ? tt.fabuState() : (tt.pub ? tt.pub.getS({}) : null); } catch (e) { S = null; }
      let pts = [];
      if (S && st !== 'empty' && tt.fabuMapNodes) { try { pts = tt.fabuMapNodes(S); } catch (e) { pts = []; } }
      const demo = st !== 'empty' && !pts.length;
      if (demo) pts = [[30, 24], [62, 31], [38, 44], [66, 53], [34, 64], [60, 72]].map((p, i) => ({ n: { name: ['思南公馆', '周公馆', '上海音乐厅', '大世界', '和平饭店', '外滩信号塔'][i], mx: p[0], my: p[1] }, ci: Math.floor(i / 2), ni: i % 2 }));
      const path = pts.map((x, i) => (i ? 'L' : 'M') + (x.n.mx * 4.02).toFixed(1) + ' ' + (x.n.my * 8.74).toFixed(1)).join(' ');
      const pins = pts.map((x, i) => `<button class="tb-pin" style="left:${x.n.mx}%;top:${x.n.my}%"${at({ toast: (EN() ? 'Stop ' : '第 ') + (i + 1) + (EN() ? ' · ' : ' 站 · ') + x.n.name })} aria-label="${esc(x.n.name)}">${R.seal(String(i + 1), { z: 30, rot: [-5, 3, -2, 6][i % 4] })}<span>${esc(x.n.name)}</span></button>`).join('');
      const chN = S && !demo ? S.chapters.length : 3;
      const card = st === 'empty'
        ? `<div class="tb-mcard">${R.empty({ icon: 'pin', title: T('还没有站点', 'No stops yet'), action: [T('回到章节添加', 'Add stops'), { back: '' }] })}</div>`
        : `<div class="tb-mcard"><div class="r2-row"><span class="r2-lead ic">${I('route', 20)}</span><span class="r2-rt"><b>${esc(S && S.name && !demo ? S.name : T('城市线索路线', 'City clue route'))}</b><span>${chN} ${esc(T('章', 'chapters'))} · ${pts.length} ${esc(T('站', 'stops'))}</span></span></div>${st === 'no-permission' ? `<div class="r2-row tb-mloc">${R.dot(C.warn, T('定位未开启', 'Location off'))}<span class="tb-msub">${esc(T('地图停在市中心', 'Showing the city centre'))}</span><button class="tb-sta"${at({ toast: T('已打开定位设置', 'Opening location settings') })}>${esc(T('开启', 'Turn on'))}</button></div>` : ''}</div>`;
      return `<div class="tb-map" role="img" aria-label="${esc(T('路线地图', 'Route map'))}"><img class="tb-mapimg" src="assets/gameplay/map-9914601-dark.jpg" alt=""><svg class="tb-route" viewBox="0 0 402 874" preserveAspectRatio="none" aria-hidden="true"><path d="${path}"/></svg>${pins}${card}</div>`;
    };
  })();

  /* ======================================================================================== 2. publish-template (intro) */
  (function () {
    const d = P.pages['publish-template']; if (!d) return;
    d.render = function (ctx) {
      const st = ctx.state;
      const field = st === 'normal' || st === 'failed' || st === 'error';
      const copy = `<div class="tb-pi-copy"><span class="r2-kick">${esc(T('节点玩法', 'Stop games'))}</span><h1 class="r2-moment" data-hero-title>${T('把走过的一段路<br>做成玩法', 'Turn a walk you love<br>into a game')}</h1><p>${esc(T('别人也能照着走一遍', 'so others can walk it too'))}</p></div>`;
      const err = st === 'error' ? status(C.warn, T('精选示例没加载出来', 'Examples didn’t load'), '', [T('重试', 'Retry'), { busy: '', 'busy-then': { state: 'normal' } }])
        : st === 'failed' ? status(C.bad, T('创建页没有打开', 'Couldn’t open the editor'), '', [T('重试', 'Retry'), { ttact: 'pt-create' }]) : '';
      if (st === 'loading') return `<div class="tb-pi-load">${R.skeleton('cards')}</div>`;
      return `<div class="topic-template-pi tb-pi">
        ${field ? '<div class="topic-template-pi-field" role="img" aria-label="精选玩法封面" data-ttact="pt-orbit"></div>' : `<div class="tb-pi-empty">${R.seal('玩', { z: 72, rot: -6, off: true })}</div>`}
        ${copy}
        <div class="tb-pi-cta">${err}<button class="r2-btn primary" data-ttact="pt-create">${esc(T('开始创建', 'Start creating'))}</button><button class="r2-btn plain"${at({ push: 'game-import' })}>${I('plus-doc', 18)}${esc(T('导入已有游戏', 'Import a game'))}</button></div>
        <div class="topic-template-pi-wash"></div></div>`;
    };
    // the orbit only runs in normal/failed in the original bind; error keeps the covers too
    const b0 = d.bind;
    d.bind = function (root, ctx) { b0.call(this, root, ctx.state === 'error' ? Object.assign({}, ctx, { state: 'normal' }) : ctx); };
  })();

  /* ======================================================================================== 3. template-editor (re-skin + rebuilt edge states) */
  const ensureObs = (root, fix) => {
    fix(root);
    if (root._tbObs) return;
    let busy = false;
    root._tbObs = new MutationObserver(() => { if (busy) return; busy = true; try { fix(root); } finally { setTimeout(() => { busy = false; }, 0); } });
    root._tbObs.observe(root, { childList: true, subtree: true });
  };
  // mini-program banners → inline status (dot + word, one short line, the banner's own button as the trailing action)
  const toStatus = (scope) => {
    scope.querySelectorAll('.topic-template-pt-banner:not(.tb-done)').forEach((bn) => {
      const bad = bn.classList.contains('err');
      const div = bn.querySelector(':scope > div'); const b = div && div.querySelector('b'); const btn = div && div.querySelector('button');
      const rest = bad && div ? [...div.childNodes].filter((n) => n.nodeType === 3).map((n) => n.textContent.trim()).join('').split(/[，。]/)[0] : '';
      bn.classList.add('tb-done', 'r2-list', 'tb-l', 'tb-st');
      bn.innerHTML = `<div class="r2-row"><span class="r2-rt"><b>${R.dot(bad ? C.bad : C.ok, b ? b.textContent : '')}</b>${rest ? `<span>${esc(rest)}</span>` : ''}</span></div>`;
      if (btn) { btn.className = 'tb-sta'; btn.removeAttribute('style'); bn.firstChild.appendChild(btn); }
      const host = bn.parentElement;
      if (host && host.firstElementChild !== bn && !(host.firstElementChild && host.firstElementChild.classList.contains('lt'))) host.insertBefore(bn, host.firstElementChild);
      else if (host && host.firstElementChild && host.firstElementChild.classList.contains('lt') && host.firstElementChild.nextElementSibling !== bn) host.firstElementChild.insertAdjacentElement('afterend', bn);
    });
  };
  (function () {
    const d = P.pages['template-editor']; if (!d) return;
    const r0 = d.render; const b0 = d.bind; const n0 = d.nav;
    const parse = (html) => { const box = document.createElement('div'); box.innerHTML = html; return box; };
    d.render = function (ctx) {
      const st = ctx.state;
      const h0 = r0.call(this, ctx);
      if (st === 'loading') return R.skeleton('detail');
      if (st === 'error') return R.error({ title: T('玩法没加载出来', 'Couldn’t load this game'), action: [T('重新加载', 'Reload'), { busy: '', 'busy-then': { state: 'normal' } }] });
      if (st === 'load-access') return R.noPerm(T('无法打开这个玩法', 'Can’t open this game'));
      if (st === 'load-op') return R.empty({ icon: 'clock', title: T('采用还没确认', 'Not confirmed yet'), sub: T('稍后在「我的玩法」查看', 'Check My games later'), action: [T('我的玩法', 'My games'), { push: 'my-templates' }] });
      if (st === 'load-invalid') return R.empty({ icon: 'warn', title: T('找不到这个玩法', 'Game not found'), sub: T('编号无效', 'Invalid link'), action: [T('返回', 'Go back'), { back: '' }] });
      if (st === 'signed-out') return R.signedOut();
      if (st === 'submitting') return result({ art: artSpin(), title: T('正在提交审核', 'Submitting'), dot: R.dot(C.warn, T('内容安全检查', 'Content check'), { live: true }) });
      if (st === 'review') {
        const box = parse(h0); const img = box.querySelector('.topic-template-pt-sum img'); const b = box.querySelector('.topic-template-pt-sum b'); const s = box.querySelector('.topic-template-pt-sum span');
        return result({ art: artIc('clock', 'warn'), title: T('已提交审核', 'Submitted for review'), dot: R.dot(C.warn, T('审核中', 'In review'), { live: true }),
          after: L([R.row({ img: img ? img.getAttribute('src') : null, icon: img ? null : 'sparkle', title: esc(b ? b.textContent : ''), sub: esc(s ? s.textContent : ''), on: { ttact: 'pt-preview' } }), R.row({ icon: 'pencil', title: esc(T('继续编辑', 'Keep editing')), on: { ttact: 'pt-editagain' } })]),
          cta: R.btn(T('查看我的项目', 'My projects'), { push: 'my-projects', params: { tab: 'template' } }) });
      }
      return h0.replace(/class="topic-template-pt-ed/, 'class="tb-te topic-template-pt-ed');
    };
    d.nav = function (ctx) {
      const n = typeof n0 === 'function' ? n0(ctx) : (n0 || {});
      const out = Object.assign({}, n);
      if (['loading', 'error', 'load-access', 'load-op', 'load-invalid', 'signed-out', 'submitting', 'review'].includes(ctx.state)) return { title: ctx.state === 'loading' ? T('编辑玩法', 'Edit game') : '' };
      out.title = T('编辑玩法', 'Edit game');
      out.right = (n.right || []).filter((x) => typeof x !== 'string');
      return out;
    };
    const fix = (root) => {
      const ed = root.querySelector('.topic-template-pt-ed');
      if (!ed) return;
      if (!ed.classList.contains('tb-te')) ed.classList.add('tb-te');
      toStatus(ed);
      // the AR model import lives on this station: one 显形 row under 参与方式 (owner #16, first-class)
      root.querySelectorAll('.tb-te .rv-entry').forEach((r) => { const box = r.closest('.topic-template-pt-box'); if (box) { const sec = box.previousElementSibling; if (sec && sec.classList.contains('topic-template-pt-sec')) sec.remove(); box.remove(); } });
      if (!ed.querySelector('.tb-ar')) {
        const join = ed.querySelector('#pt-sec-join');
        const box = join && join.nextElementSibling;
        const html = `<div class="topic-template-pt-sec tb-ar-h"><b>${esc(T('扫码 · 显形', 'Scan · reveal'))}</b></div><div class="r2-list tb-l tb-ar">${R.row({ icon: 'sparkle', tint: 'var(--r2-accent)', title: esc(T('显形与 3D 模型', 'Reveal & 3D model')), sub: esc(T('扫中这一站时出现在镜头里', 'Appears in the camera at this stop')), on: { push: 'station-reveal' } })}</div>`;
        if (box) box.insertAdjacentHTML('afterend', html);
      }
    };
    d.bind = function (root, ctx) {
      // the fresh editor opens the game picker itself, but only while it is the top page (a deep link that builds it as a
      // parent must not pop a sheet over the child page)
      const fresh = !!root.querySelector('.tt-fresh-page') && !root.dataset.gameOpened;
      root.dataset.gameOpened = '1';
      b0.call(this, root, ctx);
      if (fresh) setTimeout(() => { if (alive(root)) P.openSheet('game'); }, 80);
      if (ctx.state === 'submitting') setTimeout(() => { if (alive(root) && root.dataset.ptState === 'submitting') P.nav.setState('review'); }, 1500);
      ensureObs(root, fix);
    };
  })();

  /* ======================================================================================== 4. publish-activity (re-skin + rebuilt edge states) */
  (function () {
    const d = P.pages['publish-activity']; if (!d) return;
    const r0 = d.render; const b0 = d.bind; const n0 = d.nav;
    const STEP_T = [T('基本信息', 'Basics'), T('活动内容', 'Details'), T('票务与合作', 'Tickets')];
    const stepOf = (st) => (st === 'step2' ? 1 : ['step3', 'identity', 'failed', 'editing', 'net-fail', 'submitting'].includes(st) ? 2 : 0);
    d.render = function (ctx) {
      const st = ctx.state;
      const h0 = r0.call(this, ctx);
      if (st === 'loading' || st === 'checking') return R.skeleton('list');
      if (st === 'load-error') return R.error({ title: T('活动没加载出来', 'Couldn’t load this event'), action: [T('重新加载', 'Reload'), { busy: '', 'busy-then': { state: 'normal' } }] });
      if (st === 'error') return R.error({ icon: 'person', title: T('暂时无法确认身份', 'Can’t verify you right now'), action: [T('重试', 'Try again'), { busy: '', 'busy-then': { state: 'normal' } }] });
      if (st === 'signed-out') return R.signedOut();
      if (st === 'no-permission') return R.empty({ icon: 'lock', title: T('需要主理人身份', 'Club directors only'), sub: T('主理人才能发布单场活动', 'Only directors can publish events'), action: [T('申请成为主理人', 'Become a director'), { push: 'club-apply' }] });
      if (st === 'submitting') return result({ art: artSpin(), title: T('正在发布活动', 'Publishing your event'), dot: R.dot(C.warn, T('内容安全检查', 'Content check'), { live: true }) });
      if (st === 'success' || st === 'updated') {
        const box = document.createElement('div'); box.innerHTML = h0;
        const meta = box.querySelector('.topic-template-pt-res p'); const up = st === 'updated';
        return result({ art: sealMoment('assets/fe-night.jpg', up ? '改' : '成'), moment: true, kick: T('外滩夜行 · 周五场', 'Bund night walk · Friday'), title: up ? T('活动已更新', 'Event updated') : T('活动已发布', 'Event published'), sub: meta ? meta.textContent : '', cta: R.btn(T('查看项目', 'View project'), { push: 'my-projects', params: { tab: 'activity' } }) });
      }
      return h0.replace('class="topic-template-pa', 'class="tb-pa topic-template-pa');
    };
    d.nav = function (ctx) {
      const n = typeof n0 === 'function' ? n0(ctx) : (n0 || {});
      if (['loading', 'checking', 'load-error', 'error', 'signed-out', 'no-permission', 'submitting', 'success', 'updated'].includes(ctx.state)) return { title: '' };
      return Object.assign({}, n, { title: STEP_T[stepOf(ctx.state)], left: (n.left || '').replace('class="glass-btn"', 'class="glass-btn plain"') });
    };
    const fix = (root) => {
      const pa = root.querySelector('.topic-template-pa');
      if (!pa) return;
      if (!pa.classList.contains('tb-pa')) pa.classList.add('tb-pa');
      toStatus(pa);
      const st = root.dataset.ptState || 'normal';
      const lt = pa.querySelector(':scope > .lt');
      const want = STEP_T[stepOf(st)];
      if (lt && lt.textContent !== want) lt.textContent = want;
    };
    d.bind = function (root, ctx) {
      const st = ctx.state;
      // result screens: no automatic push away (one action, the person decides)
      b0.call(this, root, st === 'success' || st === 'updated' ? Object.assign({}, ctx, { state: 'done-' + st }) : ctx);
      if (st === 'submitting') setTimeout(() => { if (alive(root) && root.dataset.ptState === 'submitting') P.nav.setState('success'); }, 1600);
      ensureObs(root, fix);
    };
  })();

  /* ---------- publishkit: a sub-package placeholder that bounces to home ---------- */
  (function () {
    const d = P.pages.publishkit; if (!d) return;
    d.render = () => `<div class="tb-res" style="padding-top:260px">${artSpin()}</div>`;
  })();

  /* ======================================================================================== 5. game-import (rebuilt) */
  (function () {
    const d = P.pages['game-import']; if (!d) return;
    const COVER = 'assets/fe-night.jpg';
    const SAMPLE = { name: '夜行外滩', cat: '解谜 · 线索推理', desc: '跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。2–4 人，约 40 分钟。', cover: COVER, shots: ['assets/gameplay/cover-9914301.jpg', 'assets/gameplay/cover-9914001.jpg', 'assets/shanghai-slice.jpg'] };
    const CATS = [
      { t: '解谜', en: 'Puzzle', ic: 'sparkle', items: [['密室解谜', 'Escape room'], ['线索推理', 'Clue hunt'], ['拼图', 'Jigsaw']] },
      { t: '答题', en: 'Quiz', ic: 'info', items: [['知识问答', 'Trivia'], ['猜地点', 'Guess the place']] },
      { t: '寻宝', en: 'Hunt', ic: 'pin', items: [['定向寻宝', 'Orienteering'], ['拍照打卡', 'Photo spots']] },
      { t: '剧情', en: 'Story', ic: 'bubble', items: [['互动剧情', 'Interactive story'], ['角色扮演', 'Role play']] },
      { t: '休闲', en: 'Casual', ic: 'play', items: [['小游戏', 'Mini game'], ['节奏', 'Rhythm']] },
    ];
    const G = { src: null, url: '', name: '', cat: '', desc: '', cover: '', shots: [], touched: false, scroll: 0 };
    const SH = { tab: 0, cat: '', up: '' };
    const filled = () => !!(G.name.trim() && G.cat && G.desc.trim() && G.cover);
    const catLabel = (v) => { if (!v || !EN()) return v; const [g, n] = v.split(' · '); const grp = CATS.find((x) => x.t === g); const it = grp && grp.items.find((x) => x[0] === n); return grp ? grp.en + ' · ' + (it ? it[1] : n) : v; };
    function prep(st) {
      if (st === 'normal' && !G.touched) Object.assign(G, { src: null, url: '', name: '', cat: '', desc: '', cover: '', shots: [] });
      if (['filled', 'reading', 'checking', 'ready', 'confirm', 'done'].includes(st) && !G.name) Object.assign(G, JSON.parse(JSON.stringify(SAMPLE)));
      if (['reading', 'checking', 'ready', 'confirm'].includes(st) && !G.src) Object.assign(G, { src: 'link', url: 'games.example.com/night-walk' });
      if (st === 'failed') { if (!G.name) Object.assign(G, JSON.parse(JSON.stringify(SAMPLE))); Object.assign(G, { src: 'link', url: 'games.example.com/broken' }); }
      if (st === 'filled' && !G.touched) Object.assign(G, { src: null, url: '' });
    }
    const SRC = { link: ['link', T('链接', 'Link')], scan: ['qr', T('二维码', 'QR code')], file: ['file', T('文件', 'File')] };
    function sourceSec(st) {
      const busy = st === 'reading' || st === 'checking';
      const ready = st === 'ready' || st === 'confirm';
      if (!G.src) {
        return H(T('游戏来源', 'Source')) + L([
          R.row({ icon: 'link', tint: 'var(--r2-accent)', title: esc(T('粘贴链接', 'Paste a link')), sub: esc(T('网页小游戏的地址', 'Web game address')), on: { gib: 'paste' } }),
          R.row({ icon: 'qr', title: esc(T('扫描二维码', 'Scan a QR code')), sub: esc(T('扫电脑上的导出页', 'From the export page on your computer')), on: { gib: 'scan' } }),
          R.row({ icon: 'file', title: esc(T('从「文件」选择', 'Choose from Files')), sub: esc(T('压缩包 · 最大 50MB', 'Zip · up to 50 MB')), on: { sheet: 'up' } }),
        ]) + F(T('只能导入你有权发布的游戏', 'Only import games you have the rights to'));
      }
      const s = SRC[G.src];
      const srcRow = R.row({ icon: s[0], title: esc(G.url || 'night-walk.zip'), sub: esc(s[1]), value: st === 'failed' ? R.dot(C.bad, T('读不出来', 'Unreadable')) : ready ? R.dot(C.ok, T('可以导入', 'Ready')) : busy ? '' : '', on: busy ? null : { gib: 'change' } });
      const step = (state, t) => `<div class="r2-row tb-step">${state === 'done' ? `<span class="tb-si ok">${I('check', 18)}</span>` : state === 'run' ? `<span class="tb-si">${spin()}</span>` : `<span class="tb-si idle">${I('clock', 18)}</span>`}<span class="r2-rt"><b>${esc(t)}</b></span></div>`;
      let rows = [srcRow];
      if (busy) rows = rows.concat([step(st === 'reading' ? 'run' : 'done', T('读取游戏', 'Read the game')), step(st === 'checking' ? 'run' : 'wait', T('安全检查', 'Safety check')), step('wait', T('适配手机', 'Fit to phone'))]);
      let out = H(T('游戏来源', 'Source')) + L(rows) + (st === 'failed' ? F(T('链接打不开，或文件已损坏', 'The link won’t open or the file is damaged'), true) : '');
      if (ready) {
        out += H(T('检查结果', 'Checks')) + R.stats([{ v: '4.2', unit: 'MB', l: T('网页游戏', 'Web game') }, { v: '12+', l: T('适合年龄', 'Age'), raw: true }, { v: '0', l: T('外部跳转', 'Outside links') }], { cols: 3 }) + `<div style="height:16px"></div>` + L([
          R.row({ icon: 'shield', tint: 'var(--r2-jade)', title: esc(T('安全检查通过', 'Safety check passed')), sub: esc(T('没有外部跳转和付费入口', 'No outside links or payments')) }),
          R.row({ icon: 'pin', title: esc(T('会用到定位', 'Uses location')), sub: esc(T('玩家可以拒绝', 'Players can say no')) }),
          R.row({ icon: 'play', title: esc(T('试玩一下', 'Try it')), sub: esc(T('和玩家看到的一样', 'Exactly what players see')), on: { toast: T('打开试玩', 'Opening the trial') } }),
        ]);
      }
      return out;
    }
    function infoSec(st) {
      const locked = st === 'reading' || st === 'checking';
      const dis = locked ? ' disabled' : '';
      const shots = G.shots.map((src, i) => `<button class="tb-shot" data-gib="shotrm" data-i="${i}" aria-label="${esc(T('删除截图', 'Remove screenshot'))} ${i + 1}"${dis}><img src="${esc(src)}" alt=""><span class="x">${I('xmark', 10)}</span></button>`).join('') + (G.shots.length < 6 ? `<button class="tb-shot add" data-gib="shotadd"${dis}>${I('plus', 20)}<span>${esc(T('截图', 'Shot'))}</span></button>` : '');
      return H(T('游戏信息', 'Game info')) + `<div class="tb-cov">${G.cover ? `<button class="tb-covb" data-gib="cover"${dis} aria-label="${esc(T('更换封面', 'Change cover'))}">${R.stamp(G.cover, { cls: 'tb-gstamp' })}<span class="tb-chip">${I('camera', 13)}${esc(T('更换', 'Change'))}</span></button>` : `<button class="tb-covb add" data-gib="cover"${dis}>${I('camera', 26)}<span>${esc(T('添加封面', 'Add a cover'))}</span></button>`}<div class="tb-shots">${shots}</div></div>`
        + L([
          `<label class="r2-row tb-tf"><span class="tb-tfl">${esc(T('名称', 'Name'))}</span><input id="gi-name" maxlength="20" placeholder="${esc(T('给游戏起个名字', 'Name your game'))}" value="${esc(G.name)}"${dis}><span class="tb-cnt" id="gi-name-c">${G.name.length}/20</span></label>`,
          R.row({ icon: null, title: esc(T('分类', 'Category')), value: G.cat ? esc(catLabel(G.cat)) : `<span class="tb-ph">${esc(T('选择', 'Choose'))}</span>`, on: locked ? null : { gib: 'cat' } }),
          `<div class="r2-row tb-ta"><textarea id="gi-desc" class="tt5-auto" rows="3" maxlength="200" placeholder="${esc(T('怎么玩、适合谁、玩多久', 'How to play, who it’s for, how long'))}"${dis}>${esc(G.desc)}</textarea></div>`,
        ]) + F(`<span id="gi-desc-c">${G.desc.length}/200</span>${filled() ? '' : ' · <span class="tb-red">' + esc(T('封面、名称、分类、简介必填', 'Cover, name, category and description are required')) + '</span>'}`);
    }
    function donePage() {
      const name = G.name || SAMPLE.name;
      return result({ art: sealMoment(G.cover || COVER, '游', true), moment: true, kick: T('导入游戏', 'Game import'), title: T('已放进「我的游戏」', 'Added to My games'), sub: name,
        dot: R.dot(C.warn, T('审核中 · 通过后盖印', 'In review · sealed when approved'), { live: true }),
        after: H(T('接下来', 'Next')) + L([
          `<div class="r2-row tb-step"><span class="tb-si ok">${I('check', 18)}</span><span class="r2-rt"><b>${esc(T('已导入', 'Imported'))}</b><span>${esc(T('只有你能看到', 'Only you can see it'))}</span></span></div>`,
          `<div class="r2-row tb-step"><span class="tb-si">${spin()}</span><span class="r2-rt"><b>${esc(T('审核', 'Review'))}</b><span>${esc(T('通常 1 个工作日', 'Usually 1 working day'))}</span></span></div>`,
          `<div class="r2-row tb-step"><span class="tb-si idle">${R.seal('游', { z: 22, off: true })}</span><span class="r2-rt"><b>${esc(T('通过 · 盖印', 'Approved · sealed'))}</b><span>${esc(T('可以用在玩法模板里', 'Use it in your stop games'))}</span></span></div>`,
        ]), cta: R.btn(T('用它做玩法模板', 'Make a stop game with it'), { push: 'template-editor', params: { game: 'import' } }) });
    }
    d.nav = { title: T('导入游戏', 'Import a game') };
    d.render = function (ctx) {
      const st = ctx.state;
      if (st === 'signed-out') return R.signedOut();
      prep(st);
      if (st === 'done') return donePage();
      const can = (st === 'ready' || st === 'confirm') && filled();
      return `<div class="tb tb-gi">${sourceSec(st)}${infoSec(st)}${R.cta(`<button class="r2-btn primary" data-gib="confirm"${can ? '' : ' disabled'}>${esc(T('导入游戏', 'Import game'))}</button>`)}</div>`;
    };
    const opt = (on, icon, name, sub, attrs) => `<button class="r2-row tap tb-opt${on ? ' on' : ''}" role="radio" aria-checked="${on}" ${attrs}><span class="r2-lead ic">${I(icon, 20)}</span><span class="r2-rt"><b>${esc(name)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</span><span class="tb-ck">${on ? I('check', 16) : ''}</span></button>`;
    const sheetHead = (title, can, act) => `<div class="ios-sh"><button class="ios-x" data-close aria-label="${esc(T('关闭', 'Close'))}">${I('xmark', 16)}</button><h4>${esc(title)}</h4><button class="ios-ok" data-gib="${act}"${can ? '' : ' disabled'} aria-label="${esc(T('完成', 'Done'))}">${I('check', 16)}</button></div>`;
    const SHEETS = {
      cat: () => {
        const g = CATS[SH.tab];
        return `<div class="tb-gsh" data-gib-sheet="cat">${sheetHead(T('选择分类', 'Category'), !!SH.cat, 'catdone')}<div class="seg tb-gseg" role="tablist">${CATS.map((x, i) => `<button role="tab" class="${i === SH.tab ? 'sel' : ''}" aria-selected="${i === SH.tab}" data-gib="cattab" data-i="${i}">${esc(EN() ? x.en : x.t)}</button>`).join('')}</div>
          <div class="r2-list tb-l">${g.items.map(([n, en]) => { const v = `${g.t} · ${n}`; return opt(SH.cat === v, g.ic, EN() ? en : n, '', `data-gib="catpick" data-v="${esc(v)}"`); }).join('')}</div></div>`;
      },
      up: () => `<div class="tb-gsh" data-gib-sheet="up">${sheetHead(T('从「文件」选择', 'Choose a file'), !!SH.up, 'updone')}<div class="r2-list tb-l">
          ${opt(SH.up === 'files', 'file', T('「文件」App', 'Files'), T('压缩包', 'Zip archive'), 'data-gib="uppick" data-v="files"')}
          ${opt(SH.up === 'icloud', 'tray', 'iCloud', '', 'data-gib="uppick" data-v="icloud"')}
          ${opt(SH.up === 'recent', 'clock', 'night-walk.zip', T('最近使用 · 4.2 MB', 'Recent · 4.2 MB'), 'data-gib="uppick" data-v="recent"')}</div></div>`,
    };
    d.sheets = { cat: () => SHEETS.cat(), up: () => SHEETS.up() };
    const repaint = () => { const w = document.querySelector('#sheet.on [data-gib-sheet]'); if (w) w.outerHTML = SHEETS[w.dataset.gibSheet](); const sh = document.getElementById('sheet'); if (sh && sh.classList.contains('tall') && sh.querySelector('.tall-hd')) sh.querySelectorAll('[data-gib-sheet] > .ios-sh').forEach((h) => h.remove()); };
    let curState = 'normal';
    const go = (s) => { G.touched = true; const sc = topScreen(); if (sc) G.scroll = sc.scrollTop; P.nav.setState(s); };
    const confirm = () => P.openDialog({ title: T(`导入「${G.name}」？`, `Import “${G.name}”?`), msg: T('审核通过前只有你能看到', 'Only you can see it until it’s approved'), ok: T('导入', 'Import'), cancel: T('取消', 'Cancel'), then: { state: 'done' } });
    document.addEventListener('click', (e) => {
      const b = e.target.closest && e.target.closest('[data-gib]'); if (!b || b.disabled) return;
      const root = topScreen(); if (!root || root.dataset.page !== 'game-import') return;
      const a = b.dataset.gib; e.preventDefault();
      if (a === 'paste') { Object.assign(G, { src: 'link', url: 'games.example.com/night-walk' }); P.toast(T('已粘贴链接', 'Link pasted')); go('reading'); }
      else if (a === 'scan') { Object.assign(G, { src: 'scan', url: 'games.example.com/night-walk' }); P.toast(T('已识别二维码', 'QR code recognised')); go('reading'); }
      else if (a === 'change') P.openActionSheet({ title: T('换一个来源', 'Change source'), items: [{ t: T('粘贴链接', 'Paste a link'), toast: T('已粘贴链接', 'Link pasted'), state: 'reading' }, { t: T('从「文件」选择', 'Choose from Files'), sheet: 'up' }, { t: T('移除来源', 'Remove source'), destructive: true, state: 'filled' }] });
      else if (a === 'confirm') { if (filled()) confirm(); }
      else if (a === 'cover') { G.cover = COVER; P.toast(T('封面已更新', 'Cover updated')); go(curState); }
      else if (a === 'shotadd') { const pool = SAMPLE.shots.concat(['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/home-bg.jpg']); G.shots.push(pool[G.shots.length % pool.length]); go(curState); }
      else if (a === 'shotrm') { G.shots.splice(+b.dataset.i, 1); P.toast(T('已删除截图', 'Screenshot removed')); go(curState); }
      else if (a === 'cat') { SH.cat = G.cat; const gi = CATS.findIndex((g) => G.cat.indexOf(g.t) === 0); SH.tab = gi >= 0 ? gi : 0; P.openSheet('cat'); }
      else if (a === 'cattab') { SH.tab = +b.dataset.i; repaint(); }
      else if (a === 'catpick') { SH.cat = b.dataset.v; repaint(); }
      else if (a === 'catdone') { G.cat = SH.cat; P.closeOverlays(); setTimeout(() => go(curState), 260); }
      else if (a === 'uppick') { SH.up = b.dataset.v; repaint(); }
      else if (a === 'updone') { Object.assign(G, { src: 'file', url: 'night-walk.zip' }); P.closeOverlays(); setTimeout(() => go('reading'), 260); }
    }, true);
    d.bind = function (root, ctx) {
      const st = ctx.state; curState = st;
      const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
      if (G.scroll && st !== 'done') requestAnimationFrame(() => { root.scrollTop = G.scroll; });
      if (st === 'reading') setTimeout(() => { if (alive(root)) go(G.url.indexOf('broken') >= 0 ? 'failed' : 'checking'); }, reduce ? 300 : 1200);
      if (st === 'checking') setTimeout(() => { if (alive(root)) { hap('success'); go('ready'); } }, reduce ? 300 : 1400);
      if (st === 'confirm') setTimeout(() => { if (alive(root)) confirm(); }, 80);
      if (st === 'failed') setTimeout(() => { if (alive(root)) P.openDialog({ icon: 'error', title: T('这个游戏读不出来', 'Couldn’t read this game'), msg: T('换一个链接或文件再试', 'Try another link or file'), ok: T('换一个', 'Try another'), cancel: T('取消', 'Cancel'), then: { state: 'filled' } }); }, 80);
      const refresh = () => { const b = root.querySelector('[data-gib="confirm"]'); if (b) b.disabled = !((st === 'ready' || st === 'confirm') && filled()); };
      const bindText = (id, key, cid, max) => { const el = root.querySelector('#' + id); if (!el) return; el.addEventListener('input', () => { G[key] = el.value; G.touched = true; const c = root.querySelector('#' + cid); if (c) c.textContent = `${el.value.length}/${max}`; refresh(); }); };
      bindText('gi-name', 'name', 'gi-name-c', 20);
      bindText('gi-desc', 'desc', 'gi-desc-c', 200);
    };
  })();

  /* ======================================================================================== 6. station-reveal (AR model import, rebuilt) */
  (function () {
    const d = P.pages['station-reveal']; if (!d) return;
    const CUBE = '<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 2.8 20.5 7.5v9L12 21.2 3.5 16.5v-9zM3.8 7.6 12 12.2l8.2-4.6M12 12.2v8.8"/></svg>';
    const MODES = [
      { key: 'NONE', label: T('不开', 'Off'), sub: T('镜头上叠一张图', 'A picture over the camera') },
      { key: 'PLANE', label: T('放在地上', 'On the ground'), sub: T('识别地面，点一下放下', 'Finds the floor; tap to place') },
      { key: 'MARKER', label: T('认一张图', 'On a picture'), sub: T('认出实物照片，贴着长出来', 'Grows from a photo of the object') },
    ];
    const MODELS = {
      glb: { name: 'xinhao-lantern.glb', size: '6.4 MB', faces: T('4.8 万', '48K'), tex: '2048²' },
      usdz: { name: 'xinhao-lantern.usdz', size: '7.1 MB', faces: T('5.2 万', '52K'), tex: '2048²', from: true },
      heavy: { name: 'stone-lion.glb', size: '9.6 MB', faces: T('18.2 万', '182K'), tex: '4096²', heavy: true },
    };
    const PRESET = {
      normal: { mode: 'PLANE' }, off: { mode: 'NONE' }, marker: { mode: 'MARKER' }, privacy: { mode: 'PLANE', gate: true },
      uploading: { mode: 'PLANE', busy: 'upload' }, converting: { mode: 'PLANE', busy: 'convert' },
      review: { mode: 'PLANE', model: 'glb', review: 'HOLD' }, usdz: { mode: 'PLANE', model: 'usdz', review: 'HOLD' }, heavy: { mode: 'PLANE', model: 'heavy', review: 'HOLD' },
      'too-big': { mode: 'PLANE', err: true }, approved: { mode: 'MARKER', model: 'glb', review: 'APPROVED' },
      rejected: { mode: 'PLANE', model: 'glb', review: 'REJECTED' }, shared: { mode: 'PLANE', share: true },
    };
    const M = { from: '', mode: 'PLANE', model: '', review: '', busy: '', err: false, gate: false, share: false, privacyOk: false, angle: 0, width: 60 };
    const apply = (st) => { Object.assign(M, { mode: 'PLANE', model: '', review: '', busy: '', err: false, gate: false, share: false, angle: 0 }, PRESET[st] || PRESET.normal, { from: st }); if (st === 'privacy') M.privacyOk = false; };
    const modeOf = (k) => MODES.find((m) => m.key === k) || MODES[0];
    const model3d = (cls) => `<div class="ar3-obj ${cls || ''}" aria-hidden="true"><div class="ar3-rot"><i class="f f1"></i><i class="f f2"></i><i class="f f3"></i><i class="f f4"></i><i class="cap"></i><i class="base"></i></div><span class="ar3-shadow"></span></div>`;
    const imports = () => L([
      R.row({ icon: 'file', tint: 'var(--r2-accent)', title: esc(T('从「文件」导入', 'Import from Files')), sub: esc(T('GLB 或 USDZ · 最大 10MB', 'GLB or USDZ · up to 10 MB')), on: { sr: 'files' } }),
      R.row({ icon: 'share', title: esc(T('从扫描 App 导入', 'From a scanning app')), sub: 'Scaniverse · Polycam', on: { sheet: 'sr-fromapp' } }),
      R.row({ icon: 'info', title: esc(T('怎么做 3D 模型', 'How to make a 3D model')), on: { sheet: 'sr-howto' } }),
    ]);
    function modelSec() {
      if (M.busy) {
        const conv = M.busy === 'convert';
        return L([`<div class="r2-row"><span class="r2-lead ic">${CUBE}</span><span class="r2-rt"><b>${esc(conv ? T('正在转成 GLB', 'Converting to GLB') : T('上传中', 'Uploading'))}</b><span>${esc(conv ? 'xinhao-lantern.usdz · 7.1 MB' : 'xinhao-lantern.glb · 6.4 MB')}</span><span class="tb-prog"><i></i></span></span>${spin()}</div>`]);
      }
      if (!M.model) {
        const err = M.err ? status(C.bad, T('文件太大', 'File too large'), 'stone-lion.glb · 14.8 MB') : '';
        return err + imports() + F(M.err ? T('单个文件最大 10MB，压缩后再试', 'Max 10 MB per file; compress and retry') : T('没有模型时显示显形图立牌', 'Without a model players see a stand-up card'), M.err);
      }
      const m = MODELS[M.model];
      const tone = { HOLD: [C.warn, T('待审核', 'In review')], APPROVED: [C.ok, T('已通过', 'Approved')], REJECTED: [C.bad, T('未通过', 'Not approved')] }[M.review] || [C.warn, T('待审核', 'In review')];
      const ok = M.review === 'APPROVED';
      const stage = `<div class="tb-stage" data-sr-stage role="img" aria-label="${esc(T('3D 模型预览，左右拖动转动', '3D preview, drag to turn'))}"><span class="tb-who">${esc(T('本人预览', 'Only you'))}</span>${model3d()}${ok ? R.seal('显', { z: 58, rot: -8, cls: 'tb-aseal stamp-in' }) : ''}<span class="tb-hint">${esc(T('左右拖动转动', 'Drag to turn'))}</span></div>`;
      const facts = R.kv([[T('文件', 'File'), esc(m.name)], [T('大小', 'Size'), m.size], [T('面数', 'Faces'), m.heavy ? `<span class="tb-warn">${esc(m.faces)}</span>` : esc(m.faces)], [T('贴图', 'Texture'), m.heavy ? `<span class="tb-warn">${esc(m.tex)}</span>` : esc(m.tex)], m.from ? [T('格式', 'Format'), 'USDZ → GLB'] : null]);
      const st = status(tone[0], tone[1], M.review === 'REJECTED' ? T('像是 AI 生成的模型', 'Looks AI-generated') : ok ? T('玩家扫中这一站就能看到', 'Players see it when they scan here') : T('通过前玩家看到立牌', 'Players see the card until approved'), M.review === 'REJECTED' ? [T('原因', 'Why'), { dialog: { title: T('未通过', 'Not approved'), msg: T('第一版只收实物扫描的模型，请换成扫描模型后重新提审', 'Only scans of real objects for now; replace it and resubmit'), ok: T('知道了', 'OK'), cancel: false } }] : null);
      const heavy = m.heavy ? status(C.warn, T('模型偏大', 'Heavy model'), T('建议 10 万面、2048² 以内', 'Keep under 100K faces, 2048²')) : '';
      const acts = L([
        M.review === 'REJECTED' ? R.row({ icon: 'refresh', tint: 'var(--r2-accent)', title: esc(T('重新提审', 'Resubmit')), on: { sr: 'resubmit' } }) : R.row({ icon: 'repeat', title: esc(T('转动模型', 'Turn the model')), on: { sr: 'rotate' }, chev: false }),
        R.row({ icon: 'file', title: esc(T('替换', 'Replace')), on: { asheet: { title: T('替换 3D 模型', 'Replace 3D model'), items: [{ t: T('从「文件」导入', 'Import from Files'), state: 'uploading' }, { t: T('从扫描 App 导入', 'From a scanning app'), sheet: 'sr-fromapp' }] } } }),
        R.row({ title: red(T('删除模型', 'Delete model')), on: { dialog: { title: T('删除 3D 模型？', 'Delete 3D model?'), msg: T('玩家会看到显形图立牌', 'Players will see the stand-up card'), ok: T('删除', 'Delete'), cancel: T('取消', 'Cancel'), danger: true, alert: true, then: { state: 'normal' } } }, chev: false }),
      ]);
      return `<div class="r2-list tb-l tb-pv">${stage}</div><div style="height:12px"></div>${st}<div style="height:12px"></div>${heavy}${heavy ? '<div style="height:12px"></div>' : ''}${facts}<div style="height:12px"></div>${acts}`;
    }
    d.nav = { title: T('显形', 'Reveal') };
    d.render = function (ctx) {
      if (M.from !== ctx.state) apply(ctx.state);
      const mode = modeOf(M.mode);
      const station = L([R.row({ seal: '3', rot: -4, title: esc(T('外滩信号塔', 'Bund Signal Tower')), sub: esc(T('第 3 站 · 扫码 · 显形', 'Stop 3 · Scan · reveal')) })]);
      const pic = H(T('显形图', 'Reveal picture')) + `<button class="tb-img" style="background-image:url(assets/fe-night.jpg)"${at({ toast: T('已更换显形图', 'Picture changed') })} aria-label="${esc(T('更换显形图', 'Change picture'))}"><span class="tb-chip">${I('camera', 13)}${esc(T('更换', 'Change'))}</span></button><div style="height:12px"></div>`
        + L([`<div class="r2-row"><span class="r2-rt"><b>${esc(T('图片宽度', 'Width'))}</b></span><input class="tb-range" type="range" min="20" max="100" step="5" value="${M.width}" data-sr-width aria-label="${esc(T('图片宽度', 'Width'))}"><span class="r2-val" data-sr-wv>${M.width}%</span></div>`]);
      const how = H(T('出现方式', 'How it appears')) + L([R.row({ icon: 'sparkle', title: esc(mode.label), sub: esc(mode.sub), on: { sheet: 'sr-mode' } })]) + F(T('手机跑不动时自动改成叠图', 'Falls back to a picture on older phones'));
      const marker = M.mode === 'MARKER' ? H(T('识别图', 'Marker photo')) + `<button class="tb-img sq" style="background-image:url(assets/shanghai-slice.jpg)"${at({ toast: T('已更换识别图', 'Marker changed') })} aria-label="${esc(T('更换识别图', 'Change marker'))}"><span class="tb-chip">${I('camera', 13)}${esc(T('更换', 'Change'))}</span></button>` + F(T('现场实物的正面照片', 'A front photo of the real object')) : '';
      const model = M.mode !== 'NONE' ? H(T('3D 模型', '3D model'), `<span class="tb-opt-l">${esc(T('选填', 'Optional'))}</span>`) + modelSec() : '';
      const reward = H(T('奖励', 'Reward')) + L([tf(T('奖励分', 'Points'), ' type="number" inputmode="numeric" min="0" max="200"', '20', '0–200')]);
      const cta = M.review === 'REJECTED' ? R.btn(T('重新提审', 'Resubmit'), { sr: 'resubmit' }) : R.btn(T('保存', 'Save'), { toast: T('已保存', 'Saved') });
      return `<div class="tb tb-sr">${station}${pic}${how}${marker}${model}${reward}${R.cta(cta)}</div>`;
    };
    const opt = (on, name, sub, attrs) => `<button class="r2-row tap tb-opt${on ? ' on' : ''}" role="radio" aria-checked="${on}" ${attrs}><span class="r2-rt"><b>${esc(name)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</span><span class="tb-ck">${on ? I('check', 16) : ''}</span></button>`;
    const steps = (arr) => L(arr.map((t, i) => `<div class="r2-row tb-step"><span class="tb-si num">${i + 1}</span><span class="r2-rt"><b>${esc(t)}</b></span></div>`));
    d.sheets = {
      'sr-mode': () => `<h4>${esc(T('出现方式', 'How it appears'))}</h4><div class="tb-gsh">${L(MODES.map((m) => opt(M.mode === m.key, m.label, m.sub, at({ sr: 'mode', v: m.key }))))}${F(T('放在地上、认一张图可以加 3D 模型', 'On the ground / on a picture can use a 3D model'))}</div>`,
      'sr-howto': () => ({ tall: true, title: T('导入 3D 模型', 'Import a 3D model'), html: `<div class="tb-gsh">
        ${H(T('用 iPhone 扫', 'Scan with iPhone'))}${steps([T('实物放在光线均匀处', 'Even light around the object'), T('绕一圈，高中低三个角度', 'Walk around it at three heights'), T('导出 USDZ', 'Export as USDZ')])}${F(T('物体扫描需要带激光雷达的 iPhone Pro', 'Object Capture needs an iPhone Pro with LiDAR'))}
        ${H(T('用扫描 App', 'With a scanning app'))}${steps([T('打开扫好的模型', 'Open the scanned model'), T('分享，格式选 GLB / USDZ', 'Share as GLB or USDZ'), T('选「城瘾」或存到「文件」', 'Pick Chein or save to Files')])}
        ${H(T('文件要求', 'File rules'))}${R.kv([[T('格式', 'Format'), 'GLB / USDZ'], [T('大小', 'Size'), T('最大 10MB', 'Up to 10 MB')], [T('面数', 'Faces'), T('10 万以内', 'Under 100K')], [T('贴图', 'Texture'), '2048²']])}
        ${H(T('暂不接受', 'Not accepted yet'))}${L([R.row({ icon: 'warn', tint: 'var(--r2-red)', title: esc(T('AI 从图片生成的模型', 'AI-generated from photos')), sub: esc(T('备案后再开放', 'After registration')) })])}
        <button class="r2-note"${at({ sheet: 'r2-note' })} data-r2-note="${esc(T('上传后进入审核，通过前只有你能看到。只上传你有权使用的东西：别人的作品、带商标或人像的物品请先取得授权。', 'Uploads are reviewed and only you can see them until approved. Only upload things you have the right to use.'))}" data-r2-title="${esc(T('审核与授权', 'Review and rights'))}">${I('info', 16)}<span>${esc(T('审核与授权', 'Review and rights'))}</span></button>
      </div><div class="dock-legal"><button class="btn primary"${at({ sr: 'files' })}>${esc(T('从「文件」导入', 'Import from Files'))}</button></div>` }),
      'sr-fromapp': () => `<h4>${esc(T('从扫描 App 导入', 'From a scanning app'))}</h4><div class="tb-gsh">${steps([T('打开扫好的模型', 'Open the scanned model'), T('点「分享」，选 GLB 或 USDZ', 'Tap Share, pick GLB or USDZ'), T('在分享面板里选「城瘾」', 'Pick Chein in the share sheet')])}<div style="height:16px"></div><button class="r2-btn primary tb-wide" data-close>${esc(T('知道了', 'Got it'))}</button></div>`,
      'sr-share': () => `<h4>${esc(T('收到一个 3D 模型', 'A 3D model arrived'))}</h4><div class="tb-gsh">${L([R.row({ icon: 'file', title: 'xinhao-lantern.usdz', sub: esc(T('来自 Polycam · 7.1 MB', 'From Polycam · 7.1 MB')) })])}${H(T('用在哪一站', 'Use at'))}${L([opt(true, T('第 3 站 · 外滩信号塔', 'Stop 3 · Bund Signal Tower'), T('放在地上', 'On the ground'), ''), opt(false, T('第 5 站 · 和平饭店', 'Stop 5 · Peace Hotel'), T('认一张图', 'On a picture'), '')])}${F(T('USDZ 会自动转成 GLB', 'USDZ converts to GLB'))}<div style="height:8px"></div><button class="r2-btn primary tb-wide"${at({ sr: 'useShared' })}>${esc(T('用在这一站', 'Use here'))}</button></div>`,
      'sr-privacy': () => `<div class="tb-gsh tb-gate"><span class="tb-art">${I('lock', 30)}</span><b class="tb-rt">${esc(T('隐私保护', 'Privacy'))}</b>${L([R.row({ icon: 'shield', title: esc(T('只在用到时收集', 'Only collected when used')) }), R.row({ icon: 'gear', title: esc(T('随时可以撤回', 'Withdraw any time')), sub: esc(T('设置 · 隐私与定位', 'Settings · Privacy')) })])}</div><div class="dock-legal"><p class="legal-pin">${esc(T('继续即表示同意《用户服务协议》《隐私保护指引》', 'By continuing you agree to the Terms and Privacy Policy'))}</p><button class="btn primary"${at({ sr: 'agree' })}>${esc(T('同意并继续', 'Agree and continue'))}</button><button class="btn line" data-close>${esc(T('暂不同意', 'Not now'))}</button></div>`,
    };
    let SR = null;
    document.addEventListener('click', (e) => {
      const b = e.target.closest && e.target.closest('[data-sr]'); if (!b || b.disabled || !SR) return;
      e.stopPropagation(); e.preventDefault();
      const a = b.dataset.sr; const inSheet = !!b.closest('.sheet,.asheet,.dialog');
      const after = (fn) => { if (inSheet) { P.closeOverlays(); setTimeout(fn, 280); } else fn(); };
      if (a === 'mode') { M.mode = b.dataset.v; hap('selection'); after(SR.repaint); }
      else if (a === 'files') after(() => { if (!M.privacyOk) { P.openSheet('sr-privacy'); return; } P.toast(T('已选择 xinhao-lantern.glb', 'Picked xinhao-lantern.glb')); SR.go('uploading'); });
      else if (a === 'agree') { M.privacyOk = true; after(() => { P.toast(T('已选择 xinhao-lantern.glb', 'Picked xinhao-lantern.glb')); SR.go('uploading'); }); }
      else if (a === 'useShared') { M.privacyOk = true; after(() => SR.go('converting')); }
      else if (a === 'rotate') { if (SR.rotate) SR.rotate(); }
      else if (a === 'resubmit') { P.toast(T('已重新提审', 'Resubmitted')); SR.go('review'); }
    }, true);
    d.bind = function (root, ctx) {
      const st = ctx.state;
      SR = { repaint: () => P.nav.setState(st), go: (s) => { M.from = ''; P.nav.setState(s); }, rotate: null };
      if (M.busy) setTimeout(() => { if (!alive(root)) return; hap('success'); SR.go(M.busy === 'convert' ? 'usdz' : 'review'); }, matchMedia('(prefers-reduced-motion: reduce)').matches ? 300 : 1400);
      if (M.gate) setTimeout(() => { if (alive(root)) P.openSheet('sr-privacy'); }, 380);
      if (M.share) setTimeout(() => { if (alive(root)) P.openSheet('sr-share'); }, 380);
      if (st === 'approved') hap('success');
      const range = root.querySelector('[data-sr-width]');
      if (range) range.addEventListener('input', () => { M.width = +range.value; const v = root.querySelector('[data-sr-wv]'); if (v) v.textContent = M.width + '%'; });
      const stage = root.querySelector('[data-sr-stage]');
      if (stage) {
        const rot = stage.querySelector('.ar3-rot');
        const set = () => rot.style.setProperty('--a', (30 + M.angle) + 'deg');
        set();
        let x0 = null; let a0 = 0;
        stage.addEventListener('pointerdown', (e) => { x0 = e.clientX; a0 = M.angle; rot.style.transition = 'none'; if (stage.setPointerCapture) stage.setPointerCapture(e.pointerId); });
        stage.addEventListener('pointermove', (e) => { if (x0 == null) return; M.angle = a0 + (e.clientX - x0) * 0.8; set(); });
        const end = () => { x0 = null; rot.style.transition = ''; };
        stage.addEventListener('pointerup', end); stage.addEventListener('pointercancel', end);
        SR.rotate = () => { M.angle += 45; set(); };
      }
    };
  })();

  /* ======================================================================================== 7. ar-reveal (class C: camera view kept) */
  (function () {
    const d = P.pages['ar-reveal']; if (!d) return;
    const r0 = d.render;
    d.render = function (ctx) {
      let h = r0.call(this, ctx);
      const placed = ['plane-placed', 'marker-tracked', 'fallback'].includes(ctx.state);
      h = h.replace(/<div class="arp-top">[\s\S]*?<\/div>/, `<div class="arp-top tb-artop"><button class="glass-btn tb-arx" data-back aria-label="${esc(T('关闭', 'Close'))}">${I('xmark', 18)}</button><span class="tb-arcap">${R.dot(placed ? C.ok : C.live, placed ? T('已显形', 'Revealed') : T('显形 · AR', 'Reveal · AR'), { live: !placed })}</span><span class="tb-arsp"></span></div>`);
      h = h.replace('看不到？改成叠图', esc(T('改成叠图', 'Use a picture')));
      h = h.replace(/<b>外滩信号塔<\/b>/g, `<b>${esc(T('外滩信号塔', 'Bund Signal Tower'))}</b>`);
      if (placed) h = h.replace('<div class="arp-bub">', `<div class="arp-bub tb-arbub">${R.seal('显', { z: 40, rot: -8, cls: 'stamp-in' })}<span><b>${esc(T('外滩信号塔', 'Bund Signal Tower'))}</b>`).replace(/(<div class="arp-bub tb-arbub">[\s\S]*?)<\/div>(\s*<\/div>\s*)$/, '$1</span></div>$2');
      if (EN()) h = h.replace('对准这一站的码', 'Aim at this stop’s code').replace('对着地面慢慢移动手机', 'Move your phone slowly over the floor').replace('点一下屏幕，把它放在这儿', 'Tap to place it here').replace('对准这张图', 'Aim at this picture').replace(/欢迎来到外滩信号塔。[^<]*/, 'Welcome to the Bund Signal Tower. This lamp has told passing ships the time since 1907.');
      return h;
    };
    // same timings as the page's own bind; haptics only after a tap (no browser vibrate intervention on deep links)
    const AUTO = { 'plane-find': 'plane-found', 'marker-find': 'marker-tracked' };
    d.bind = function (root, ctx) {
      const next = AUTO[ctx.state];
      if (next) setTimeout(() => { if (alive(root)) { hap('selection'); P.nav.setState(next); } }, matchMedia('(prefers-reduced-motion: reduce)').matches ? 500 : 1800);
      if (['plane-placed', 'marker-tracked', 'fallback'].includes(ctx.state)) hap('success');
    };
  })();

  /* ======================================================================================== styles */
  const css = `
/* R2 tokens for sheets / dialogs opened over these pages (the kit defines them on the screen only) */
.phone:has(.stack>.screen:last-child:is([data-page="publish-topic"],[data-page="project-edit"],[data-page="publish-map"],[data-page="publish-template"],[data-page="template-editor"],[data-page="publish-activity"],[data-page="game-import"],[data-page="station-reveal"])) :is(.sheet,.asheet,.dialog){
  --r2-paper:#15110D;--r2-card:#2E261F;--r2-raised:#3A3027;--r2-ink:#F2EBDF;--r2-ink2:#B3A797;--r2-ink3:#9A8E7F;--r2-line:rgba(242,235,223,.10);
  --r2-accent:#FF6F61;--r2-seal:#B8281F;--r2-on-seal:#FFF3EA;--r2-jade:#5FC2A4;--r2-gold:#D9B54A;--r2-red:#FF6961;--r2-btn:#F2EBDF;--r2-on-btn:#15110D;
  --r2-serif:"R2 Serif","Songti SC","Noto Serif SC","Source Han Serif SC",serif}
/* ---- Form parts ---- */
.tb-h{display:flex;align-items:baseline;justify-content:space-between;gap:10px;margin:28px 36px 8px;font:400 13px var(--sys);color:var(--r2-ink2);letter-spacing:.2px}
.tb-h:first-child{margin-top:8px}
.tb-hr{color:var(--r2-ink3);font-variant-numeric:tabular-nums}
.tb-f{margin:8px 36px 0;font:400 13px/1.4 var(--sys);color:var(--r2-ink3)}
.tb-f.bad,.tb-red{color:var(--r2-red)!important}
.tb-l+.tb-l{margin-top:12px}
.tb-tf{gap:12px!important}
.tb-tf .tb-tfl{flex:0 0 auto;min-width:72px;font:400 17px var(--sys);color:var(--r2-ink)}
.tb-tf input,.tb-tf textarea,.tb-ta textarea{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--r2-ink);font:400 17px/1.35 var(--sys);padding:0;text-align:left;resize:none}
.tb-tf input::placeholder,.tb-tf textarea::placeholder,.tb-ta textarea::placeholder{color:var(--r2-ink3)}
.tb-ta{align-items:flex-start!important}
.tb-ta textarea{min-height:66px}
.tb-name textarea.tb-title{font:700 24px/1.25 var(--sysd);min-height:32px}
.tb-cnt{font:400 13px var(--sys);color:var(--r2-ink3);font-variant-numeric:tabular-nums}
.tb-ph{color:var(--r2-ink3)}
.tb-acc{display:inline-flex;align-items:center;gap:8px;color:var(--r2-accent);font-weight:500}
.tb-tag{display:inline-block;margin-left:6px;padding:1px 7px;border-radius:7px;font:600 12px/1.5 var(--sys);color:var(--r2-gold);background:color-mix(in srgb,var(--r2-gold) 16%,transparent);vertical-align:2px}
.tb-sep{margin-left:8px;color:var(--r2-ink2)}
.tb .r2-rt>span{display:flex;align-items:center;flex-wrap:wrap;gap:0}
.tb-no{font-style:normal;display:inline-block;min-width:20px;color:var(--r2-ink3);font-variant-numeric:tabular-nums}
.tb-n+.tb-n .r2-row::before,.tb-l>.r2-row+div .r2-row::before,.tb-l>div+div>.tb-n:first-child .r2-row::before,.tb-l>div[data-fabu-tk]+div .r2-row::before,.tb-l>div[data-fabu-tk]+.r2-row::before{content:"";position:absolute;top:0;left:70px;right:0;border-top:.5px solid var(--r2-line)}
.tb-ch{margin-bottom:14px}
.tb-acts{display:flex;gap:0;border-top:.5px solid var(--r2-line);margin-left:16px}
.tb-acts button{all:unset;cursor:pointer;flex:1;display:flex;align-items:center;justify-content:center;gap:6px;height:50px;font:500 15px var(--sys);color:var(--r2-accent)}
.tb-acts button+button{color:var(--r2-ink2);border-left:.5px solid var(--r2-line)}
.tb-more .r2-row{min-height:54px}
.tb-st .r2-row{min-height:58px}
.tb-st .r2-rt b{font-size:15px}
.tb-st .r2-dot{font:600 15px var(--sys);color:var(--r2-ink)}
.tb-st .r2-dot i{width:8px;height:8px}
.tb-sta{all:unset;cursor:pointer;font:500 15px var(--sys);color:var(--r2-accent);padding:8px 0 8px 10px;white-space:nowrap}
.tb>.tb-st:first-child,.tb-p1>.tb-st,.tb-p2>.tb-st{margin-bottom:4px}
.tb-p1>.tb-st+.tb-h,.tb-p2>.tb-st+.tb-h{margin-top:20px}
.tb-fl{margin:2px 16px 0}
.tb-seg{display:inline-flex;padding:2px;border-radius:9px;background:color-mix(in srgb,var(--r2-ink) 10%,transparent)}
.tb-seg button{all:unset;cursor:pointer;padding:6px 12px;border-radius:7px;font:500 13px var(--sys);color:var(--r2-ink)}
.tb-seg button.on{background:var(--r2-btn);color:var(--r2-on-btn)}
.tb-stp{display:inline-flex}
.tb-undo{position:sticky;bottom:104px;z-index:16;margin:16px 20px 0;display:flex;align-items:center;justify-content:space-between;gap:10px;padding:12px 16px;border-radius:18px;background:var(--r2-raised);font:500 15px var(--sys);color:var(--r2-ink);box-shadow:0 10px 26px rgba(0,0,0,.35)}
.tb-undo button{all:unset;cursor:pointer;color:var(--r2-accent);font-weight:600}
.tb-spin{width:24px;height:24px;border-radius:50%;border:2.5px solid color-mix(in srgb,var(--r2-ink) 18%,transparent);border-top-color:var(--r2-ink);animation:tb-spin .8s linear infinite;display:inline-block;flex:0 0 auto}
@keyframes tb-spin{to{transform:rotate(360deg)}}
/* ---- result screens ---- */
.tb-res{display:flex;flex-direction:column;align-items:center;text-align:center;padding:40px 28px 8px}
.tb-art{width:76px;height:76px;border-radius:50%;display:grid;place-items:center;background:color-mix(in srgb,var(--r2-ink) 8%,transparent);color:var(--r2-ink);margin-bottom:20px}
.tb-art.warn{color:#FF9F0A;background:color-mix(in srgb,#FF9F0A 14%,transparent)}
.tb-art.ok{color:var(--r2-jade);background:color-mix(in srgb,var(--r2-jade) 14%,transparent)}
.tb-art .tb-spin{width:30px;height:30px}
.tb-rt{margin:0;font:700 24px/1.2 var(--sysd);color:var(--r2-ink)}
.tb-res .r2-moment{font-size:30px;margin-top:2px}
.tb-rs{margin:10px 0 0;font:400 15px/1.45 var(--sys);color:var(--r2-ink2)}
.tb-rd{margin-top:12px}
.tb-rd .r2-dot{font-size:15px}
.tb-res+.tb-l,.tb-res+.r2-kv,.tb-res+.tb-h{margin-top:28px}
.tb-mom{position:relative;width:216px;margin:0 auto 26px}
.tb-mom .r2-stamp img{aspect-ratio:1}
.tb-mseal{position:absolute!important;right:-18px;bottom:-16px;box-shadow:0 8px 20px rgba(0,0,0,.4)}
.tb-mseal.off{box-shadow:none;background:color-mix(in srgb,var(--r2-paper) 70%,transparent)}
.tb-step{min-height:56px!important}
.tb-si{flex:0 0 28px;height:28px;display:grid;place-items:center;border-radius:50%;color:var(--r2-ink2)}
.tb-si.ok{color:var(--r2-jade)}
.tb-si.idle{color:var(--r2-ink3)}
.tb-si.num{background:color-mix(in srgb,var(--r2-ink) 10%,transparent);color:var(--r2-ink);font:600 13px var(--sys)}
.tb-si .tb-spin{width:18px;height:18px;border-width:2px}
.tb-l .tb-step+.tb-step::before{left:58px}
/* ---- publish-topic: story (step 2) ---- */
.tb-s2 .tb-story{margin:0 12px;padding:4px 4px 24px}
.tb-s2 .tt5-meta{margin:0 8px 12px}
.tb-s2 .topic-template-fabu-addbar{background:var(--r2-card)!important;border-radius:18px!important}
.tb-s2 .tt5-cover{border-radius:4px!important;background-color:var(--r2-card)!important}
.tb-s2 .tt5-title{color:var(--r2-ink)!important;font:900 28px/1.2 var(--r2-serif)!important;background:none!important}
.tb-s2 .tt5-bk{background:var(--r2-card)!important;border-radius:18px!important}
.tb-s2 textarea,.tb-s2 input{color:var(--r2-ink)!important}
/* ---- publish-map ---- */
.screen[data-page="publish-map"]{background:var(--r2-paper)!important;color:var(--r2-ink)!important}
.screen[data-page="publish-map"] .nav .glass-btn{color:var(--r2-ink)!important;background:color-mix(in srgb,var(--r2-card) 70%,transparent)!important;border:.5px solid var(--r2-line)!important;backdrop-filter:blur(18px)!important;-webkit-backdrop-filter:blur(18px)!important}
.phone:has(.stack>.screen[data-page="publish-map"]:last-child) .status{color:#F2EBDF!important}
.tb-map{position:absolute;inset:0;overflow:hidden;background:#15110D}
.tb-mapimg{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;filter:sepia(.25) saturate(.8) brightness(.9)}
.tb-map::after{content:"";position:absolute;inset:0;background:color-mix(in srgb,#15110D 10%,transparent);pointer-events:none}
.tb-route{position:absolute;inset:0;width:100%;height:100%;z-index:1}
.tb-route path{fill:none;stroke:#FF6F61;stroke-width:3;stroke-dasharray:2 7;stroke-linecap:round;opacity:.9}
.tb-pin{all:unset;cursor:pointer;position:absolute;z-index:2;transform:translate(-50%,-50%);display:flex;flex-direction:column;align-items:center;gap:4px}
.tb-pin .r2-seal{box-shadow:0 4px 12px rgba(0,0,0,.45)}
.tb-pin span{font:600 12px var(--sys);color:#F2EBDF;text-shadow:0 1px 3px #000;white-space:nowrap}
.tb-mcard{position:absolute;left:12px;right:12px;bottom:28px;z-index:3;border-radius:28px;background:color-mix(in srgb,#231D17 86%,transparent);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:.5px solid rgba(242,235,223,.12);overflow:hidden}
.tb-mcard .r2-cuv{padding:28px 24px 24px}
.tb-mloc{gap:10px!important;border-top:.5px solid var(--r2-line);min-height:56px!important}
.tb-msub{flex:1;font:400 13px var(--sys);color:var(--r2-ink2)}
/* ---- publish-template intro ---- */
.tb-pi .topic-template-pi-field{opacity:.9}
.tb-pi-copy{position:absolute;left:24px;right:118px;top:46%;transform:translateY(-50%);z-index:2;pointer-events:none}
.tb-pi-copy .r2-moment{font-size:32px;line-height:1.18}
.tb-pi-copy p{margin:12px 0 0;font:400 17px var(--sys);color:var(--r2-ink2)}
.tb-pi-cta{position:absolute;left:20px;right:20px;bottom:30px;z-index:3;display:flex;flex-direction:column;gap:8px}
.tb-pi-cta .tb-st{margin:0 0 6px}
.tb-pi-cta .r2-btn.primary{width:100%}
.tb-pi-empty{position:absolute;right:40px;top:190px;opacity:.8}
.tb-pi-load{padding-top:120px}
.screen[data-page="publish-template"]:has(.tb-pi){background:var(--r2-paper)!important}
.tb-pi .topic-template-pi-wash{background:radial-gradient(80% 60% at 50% 40%,color-mix(in srgb,#B8281F 55%,transparent),rgba(0,0,0,.6))}
/* ---- template-editor re-skin (mini-program markup, system parts) ---- */
.tb-te{padding-bottom:0!important}
.tb-te .topic-template-pt-sec{margin:28px 36px 8px!important;padding:0!important;display:flex;align-items:baseline;justify-content:space-between}
.tb-te .topic-template-pt-sec>b{font:400 13px var(--sys)!important;color:var(--r2-ink2)!important}
.tb-te .topic-template-pt-sec .req,.tb-te .topic-template-pt-req{color:var(--r2-red)!important}
.tb-te .topic-template-pt-sec .topic-template-pt-pill,.tb-te .topic-template-pt-pill{background:none!important;color:var(--r2-accent)!important;font:500 15px var(--sys)!important;padding:0!important;height:auto!important;border:0!important}
.tb-te .topic-template-pt-box{background:var(--r2-card)!important;border-radius:22px!important;margin:0 20px!important;padding:4px 16px!important;border:0!important;box-shadow:none!important}
.tb-te .topic-template-pt-box.is-err{box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--r2-red) 60%,transparent)!important}
.tb-te .topic-template-pt-row{min-height:64px!important;padding:10px 0!important;background:none!important;border-radius:0!important;margin:0!important}
.tb-te .topic-template-pt-row+.topic-template-pt-row,.tb-te .topic-template-pt-line+.topic-template-pt-line,.tb-te .topic-template-pt-row+.topic-template-pt-line,.tb-te .topic-template-pt-line+.topic-template-pt-row{border-top:.5px solid var(--r2-line)!important}
.tb-te .topic-template-pt-row .tx b,.tb-te .topic-template-pt-line>span{font:400 17px var(--sys)!important;color:var(--r2-ink)!important}
.tb-te .topic-template-pt-row .tx span,.tb-te .topic-template-pt-row .val{font:400 15px var(--sys)!important;color:var(--r2-ink2)!important}
.tb-te .topic-template-pt-line{min-height:56px!important;display:flex;align-items:center;justify-content:space-between;gap:12px}
.tb-te .topic-template-pt-in,.tb-te .topic-template-pt-ta{background:none!important;border:0!important;border-radius:0!important;padding:14px 0!important;color:var(--r2-ink)!important;font:400 17px/1.4 var(--sys)!important;box-shadow:none!important}
.tb-te .topic-template-pt-in+.topic-template-pt-in,.tb-te .topic-template-pt-ta+.topic-template-pt-in{border-top:.5px solid var(--r2-line)!important}
.tb-te .topic-template-pt-lbl,.tb-te .topic-template-pt-sub{font:400 13px var(--sys)!important;color:var(--r2-ink3)!important;margin:12px 0 0!important}
.tb-te .topic-template-pt-errmsg{color:var(--r2-red)!important;font:400 13px var(--sys)!important;background:none!important;padding:4px 0 8px!important}
.tb-te .topic-template-pt-gi{border-radius:10px!important}
.tb-te .topic-template-pt-step .no,.tb-te .topic-template-pt-beathd .no,.tb-te .topic-template-pt-fbsteps i{background:color-mix(in srgb,var(--r2-ink) 10%,transparent)!important;color:var(--r2-ink)!important}
.tb-te .topic-template-pt-fbsteps{color:var(--r2-ink2)!important}
.tb-te .topic-template-pt-add,.tb-te .topic-template-pt-addmod{background:none!important;border:0!important;color:var(--r2-accent)!important;font:500 17px var(--sys)!important;justify-content:flex-start!important;min-height:52px;padding:0!important}
.tb-te .topic-template-pt-addmod{margin:20px 20px 0!important;padding:0 16px!important;background:var(--r2-card)!important;border-radius:22px!important;width:auto!important}
.tb-te .topic-template-pt-hero{margin:28px 20px 0!important;background:var(--r2-card)!important;border-radius:22px!important;overflow:hidden;padding:0!important}
.tb-te .topic-template-pt-cover{border-radius:0!important;background:color-mix(in srgb,var(--r2-ink) 6%,transparent)!important}
.tb-te .topic-template-pt-namerow{padding:12px 16px!important}
.tb-te .topic-template-pt-namerow textarea{color:var(--r2-ink)!important;font:700 22px/1.3 var(--sysd)!important}
.tb-te .topic-template-pt-namefoot{padding:0 16px!important}
.tb-te .topic-template-pt-cat{border-radius:14px!important}
.tb-te .topic-template-pt-fold{cursor:pointer}
.tb-te .topic-template-pt-fold>b{font:600 17px var(--sys)!important;color:var(--r2-ink)!important}
.tb-te .pt-dnd-hint{margin:8px 36px 0!important;font:400 13px var(--sys)!important;color:var(--r2-ink3)!important;text-align:left!important}
.tb-te .topic-template-pt-bar{position:sticky!important;bottom:0!important;z-index:15!important;display:flex!important;gap:10px!important;padding:14px 20px 34px!important;margin-top:28px!important;background:linear-gradient(color-mix(in srgb,var(--r2-paper) 0%,transparent),var(--r2-paper) 36%)!important;border:0!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.tb-te .topic-template-pt-bar .btn.secondary{display:none!important}
.tb-te .topic-template-pt-bar .btn.primary{flex:1!important;height:52px!important;border-radius:26px!important;background:var(--r2-btn)!important;color:var(--r2-on-btn)!important;font:600 17px var(--sys)!important}
.tb-ar .r2-row{min-height:64px}
.tb-done{margin:4px 20px 0!important;padding:0!important;border:0!important;display:block!important;background:var(--r2-card)!important;color:var(--r2-ink)!important}
.tb-done+*{margin-top:20px}
.screen[data-page="template-editor"]:has(.tb-te.tt-fresh-page){background:var(--r2-paper)!important;color:var(--r2-ink)!important}
.screen[data-page="template-editor"]:has(.tb-te.tt-fresh-page) .nav .t,.screen[data-page="template-editor"]:has(.tb-te.tt-fresh-page) .glass-btn{color:var(--r2-ink)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child:has(.tb-te.tt-fresh-page)) .status{color:#F2EBDF!important}
.tb-te.tt-fresh-page .topic-template-pt-row .tx b{color:var(--r2-ink)!important}
.tb-te.tt-fresh-page .topic-template-pt-box .topic-template-pt-pill{background:none!important;color:var(--r2-accent)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]){background:#231D17!important;color:#F2EBDF!important;border-color:rgba(242,235,223,.10)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .grab::before{background:#231D17!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .grab::after{background:rgba(242,235,223,.25)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) :is(.topic-template-pt-eh b,.topic-template-pt-eh button,.topic-template-pt-grow .tx b,.tall-hd,.tall-t){color:#F2EBDF!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-gtabs button{background:rgba(242,235,223,.09)!important;color:#F2EBDF!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-gtabs button.sel{background:#F2EBDF!important;color:#15110D!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-grow{border-bottom-color:rgba(242,235,223,.10)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-grow .tx span,.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-sfoot{color:#B3A797!important;border-top-color:rgba(242,235,223,.10)!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-ck{border-color:#9A8E7F!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .topic-template-pt-pill{background:rgba(242,235,223,.09)!important;color:#F2EBDF!important}
.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .btn.primary,.phone:has(.stack>.screen[data-page="template-editor"]:last-child) #sheet:has([data-pt-sheet="game"]) .rv-btn.pri{background:#F2EBDF!important;color:#15110D!important}
/* ---- publish-activity re-skin ---- */
.tb-pa{padding-bottom:0!important}
.tb-pa>.lt{margin-left:20px}
.tb-pa .topic-template-pa-cap{display:none!important}
.tb-pa .topic-template-pa-f{margin:0!important;padding:0!important}
.tb-pa .topic-template-pa-f>label{display:flex!important;gap:2px;margin:28px 36px 8px!important;font:400 13px var(--sys)!important;color:var(--r2-ink2)!important}
.tb-pa .topic-template-pa-f>label em{color:var(--r2-red)!important;font-style:normal}
.tb-pa .topic-template-pa-c{margin:0 20px!important;min-height:56px;background:var(--r2-card)!important;border:0!important;border-radius:22px!important;padding:6px 16px!important;display:flex;align-items:center;gap:10px;color:var(--r2-ink)!important;box-shadow:none!important}
.tb-pa .topic-template-pa-f.is-err .topic-template-pa-c{box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--r2-red) 60%,transparent)!important}
.tb-pa .topic-template-pa-c input,.tb-pa .topic-template-pa-c textarea{background:none!important;border:0!important;color:var(--r2-ink)!important;font:400 17px/1.4 var(--sys)!important;padding:10px 0!important}
.tb-pa .topic-template-pa-c .ph{color:var(--r2-ink3)!important;font:400 17px var(--sys)!important}
.tb-pa .topic-template-pa-c .v{color:var(--r2-ink)!important;font:400 17px var(--sys)!important}
.tb-pa .topic-template-pa-c svg{color:var(--r2-ink3)}
.tb-pa .topic-template-pt-errmsg{margin:8px 36px 0!important;padding:0!important;background:none!important;color:var(--r2-red)!important;font:400 13px var(--sys)!important}
.tb-pa .topic-template-pt-errmsg svg{display:none}
.tb-pa .topic-template-pa-split{display:grid!important;grid-template-columns:1fr 1fr;gap:0}
.tb-pa .topic-template-pa-split .topic-template-pa-f>label{margin-left:36px!important}
.tb-pa .topic-template-pa-split .topic-template-pa-f:last-child>label{margin-left:16px!important}
.tb-pa .topic-template-pa-split .topic-template-pa-f:first-child .topic-template-pa-c{margin-right:6px!important}
.tb-pa .topic-template-pa-split .topic-template-pa-f:last-child .topic-template-pa-c{margin-left:6px!important}
.tb-pa .topic-template-pa-co-box{margin:0 20px!important;background:var(--r2-card)!important;border:0!important;border-radius:22px!important;padding:4px 16px!important}
.tb-pa .topic-template-pa-addmore,.tb-pa .topic-template-pa-addtk{all:unset;cursor:pointer;display:flex!important;align-items:center;gap:8px;min-height:52px;color:var(--r2-accent)!important;font:500 17px var(--sys)!important}
.tb-pa .topic-template-pa-addtk{margin:16px 20px 0!important;padding:0 16px;background:var(--r2-card)!important;border-radius:22px}
.tb-pa .topic-template-pa-review{display:none!important}
.tb-pa .topic-template-pa-addtk{display:flex!important;width:auto!important;height:auto!important;min-height:52px!important;margin:16px 20px 0!important;padding:0 16px!important;border-radius:22px!important;background:var(--r2-card)!important;border:0!important;color:var(--r2-accent)!important;font:500 17px var(--sys)!important;justify-content:flex-start!important}
.tb-pa .topic-template-pa-plus{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)!important;color:var(--r2-ink2)!important;border:0!important}
.tb-pa .topic-template-pa-consent{margin:12px 20px 0!important;color:var(--r2-ink2)!important}
.tb-pa .btn.danger.small{all:unset;cursor:pointer;display:block;margin:8px 36px 0;color:var(--r2-red);font:500 15px var(--sys)}
.screen[data-page="publish-activity"] .tb-pa .topic-template-pa-bar{position:sticky!important;bottom:0!important;z-index:15!important;padding:14px 20px 34px!important;margin-top:28px!important;background:linear-gradient(color-mix(in srgb,var(--r2-paper) 0%,transparent),var(--r2-paper) 36%)!important;border:0!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="publish-activity"] .tb-pa .topic-template-pa-bar .btn.primary{height:52px!important;border-radius:26px!important;background:var(--r2-btn)!important;color:var(--r2-on-btn)!important}
.screen[data-page="publish-activity"] .tb-pa .topic-template-pa-bar .btn.primary.is-off{opacity:.4}
.screen[data-page="publish-activity"] .nav .glass-btn{color:var(--r2-ink)!important}
/* ---- game-import ---- */
.tb-cov{display:flex;gap:10px;margin:0 20px 12px;align-items:stretch}
.tb-covb{all:unset;cursor:pointer;position:relative;flex:0 0 150px}
.tb-covb .r2-stamp{width:150px}
.tb-covb .r2-stamp img{aspect-ratio:3/4}
.tb-covb.add{height:200px;border-radius:22px;background:var(--r2-card);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;color:var(--r2-ink2);font:500 15px var(--sys)}
.tb-chip{position:absolute;left:14px;bottom:14px;display:inline-flex;align-items:center;gap:5px;padding:5px 10px;border-radius:12px;background:rgba(21,17,13,.62);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);color:#F2EBDF;font:500 12px var(--sys)}
.tb-shots{flex:1;min-width:0;display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;align-items:center}
.tb-shots::-webkit-scrollbar{display:none}
.tb-shot{all:unset;cursor:pointer;position:relative;flex:0 0 72px;height:128px;border-radius:14px;overflow:hidden;background:var(--r2-card)}
.tb-shot img{width:100%;height:100%;object-fit:cover;display:block}
.tb-shot .x{position:absolute;top:6px;right:6px;width:20px;height:20px;border-radius:50%;background:rgba(0,0,0,.55);color:#fff;display:grid;place-items:center}
.tb-shot.add{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;color:var(--r2-ink2);font:500 12px var(--sys)}
.tb-gi .r2-stats{margin-top:2px}
.tb-opt .tb-ck{flex:0 0 24px;height:24px;border-radius:50%;border:1.5px solid var(--r2-ink3);display:grid;place-items:center;color:var(--r2-on-btn)}
.tb-opt.on .tb-ck{background:var(--r2-btn);border-color:var(--r2-btn)}
.tb-gsh{padding:0 0 18px}
.tb-gsh .tb-h:first-child{margin-top:4px}
.tb-gseg{margin-bottom:14px!important}
.tb-gate{display:flex;flex-direction:column;align-items:center;gap:10px;padding-top:6px}
.tb-gate .tb-l{align-self:stretch;margin-top:14px}
.tb-wide{width:calc(100% - 40px);margin:0 20px}
/* ---- station-reveal ---- */
.tb-img{all:unset;cursor:pointer;position:relative;display:block;box-sizing:border-box;width:calc(100% - 40px);margin:0 20px;height:190px;border-radius:22px;background:var(--r2-card) center/cover}
.tb-img.sq{height:240px}
.tb-range{flex:1;accent-color:var(--r2-btn);min-width:0}
.tb-opt-l{color:var(--r2-ink3)}
.tb-prog{display:block!important;height:4px;border-radius:2px;margin-top:8px;background:color-mix(in srgb,var(--r2-ink) 12%,transparent);overflow:hidden}
.tb-prog i{display:block;height:100%;width:0;background:var(--r2-accent);animation:tb-prog 1.3s ease-out forwards}
@keyframes tb-prog{to{width:100%}}
.tb-pv{overflow:hidden}
.tb-stage{position:relative;height:250px;display:grid;place-items:center;background:radial-gradient(120% 90% at 50% 30%,#3A3027,#15110D 72%);touch-action:pan-y;cursor:grab}
.tb-who{position:absolute;left:14px;top:14px;padding:4px 10px;border-radius:12px;background:rgba(21,17,13,.6);color:var(--r2-ink2);font:500 12px var(--sys)}
.tb-hint{position:absolute;left:0;right:0;bottom:12px;text-align:center;color:var(--r2-ink3);font:400 12px var(--sys)}
.tb-aseal{position:absolute!important;right:18px;bottom:18px;box-shadow:0 8px 18px rgba(0,0,0,.45)}
.tb-warn{color:#FF9F0A}
/* ---- ar-reveal (camera view, class C) ---- */
.tb-artop{display:flex!important;align-items:center;justify-content:space-between}
.tb-arx{width:44px;height:44px;border-radius:50%;display:grid;place-items:center;color:#F2EBDF!important;background:rgba(35,29,23,.55)!important;backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(242,235,223,.16)!important}
.tb-arcap{height:36px;padding:0 14px;border-radius:18px;display:inline-flex;align-items:center;background:rgba(35,29,23,.55);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(242,235,223,.14)}
.tb-arcap .r2-dot{color:#F2EBDF;font:600 13px var(--sys)}
.tb-arsp{width:44px}
.screen[data-page="ar-reveal"] .arp-pill,.screen[data-page="ar-reveal"] .arp-bub{background:rgba(35,29,23,.62)!important;border:.5px solid rgba(242,235,223,.12)}
.screen[data-page="ar-reveal"] .arp-pill b,.screen[data-page="ar-reveal"] .arp-bub{color:#F2EBDF}
.screen[data-page="ar-reveal"] .arp-pill span{color:#B3A797}
.screen[data-page="ar-reveal"] .arp-give{background:#F2EBDF!important;color:#15110D!important;height:34px;padding:0 14px;border-radius:17px}
.tb-arbub{display:flex;gap:14px;align-items:flex-start}
.tb-arbub>span{display:flex;flex-direction:column;gap:4px;font:400 15px/1.5 var(--sys);color:#B3A797}
.tb-arbub>span b{font:600 17px var(--sys);color:#F2EBDF}
@media (prefers-reduced-motion: reduce){.tb-spin,.tb-prog i{animation:none}.tb-prog i{width:100%}}
`;
  if (!document.getElementById('r2-1219f-b-css')) { const st = document.createElement('style'); st.id = 'r2-1219f-b-css'; st.textContent = css; document.head.appendChild(st); }
})(window.Proto);
