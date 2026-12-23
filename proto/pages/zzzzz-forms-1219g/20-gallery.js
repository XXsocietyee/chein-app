/* owner-1219g · form kit reference page (#/forms-kit) + whats-new section owner-1219g.
   The page shows every §3 / §5 pattern in our style, one state per pattern, so the native build has one place to match:
   fields (empty / focused / filled / error), helper + counter, picker → search sheet, split, one-time code, segmented,
   amount, dock (primary / secondary / disabled / loading), confirm card, info sheet, permission priming, consent. */
(function (P) {
  'use strict';
  const FK = P.fk; if (!FK) return;
  const esc = P.esc;
  const F = FK.field; const A = FK.area; const K = FK.pick; const G = FK.gt;
  const STATES = ['normal', 'fields', 'picker', 'otp', 'buttons', 'confirm', 'info', 'priming', 'priming-loc', 'consent'];
  const sec = (t) => `<div class="fk-gt" style="margin-top:28px">${esc(t)}</div>`;
  const page = (title, sub, body, dock) => `<div class="fk"><div class="lt">${esc(title)}</div>${sub ? `<p class="fk-sub">${esc(sub)}</p>` : ''}<div class="fk-body">${body}</div>${dock || '<div style="height:40px"></div>'}</div>`;
  const prime = (o) => `<div class="fk"><div class="fk-prime"><div class="ill">${P.icon(o.icon, 72)}</div><h1>${esc(o.title)}</h1><p>${esc(o.body)}</p></div>${FK.dock({ pri: { t: o.ok, then: { toast: o.toast } }, sec: { t: '暂不', on: { back: '' } } })}</div>`;
  P.page({
    id: 'forms-kit', title: '表单规范', area: '核心 · 设计规范', route: null, parent: 'whats-new-1218',
    states: STATES,
    nav: () => ({ title: '', right: [{ icon: 'fk-help', label: '帮助', on: { 'fk-info': JSON.stringify({ title: '表单规范', body: '现版 Revolut 的表单行为，用城瘾自己的色板和字体：胶囊字段、浮动标签、行内错误、底部主按钮。' }) } }] }),
    render: ({ state }) => {
      if (state === 'priming') return prime({ icon: 'fk-bell', title: '开启通知', body: '开场提醒、队友邀请和到站核验结果会第一时间告诉你。', ok: '开启通知', toast: '系统通知授权弹窗' });
      if (state === 'priming-loc') return prime({ icon: 'fk-pin', title: '开启定位', body: '只在游戏中用于到站核验和附近活动，可随时关闭。', ok: '开启定位', toast: '系统定位授权弹窗' });
      if (state === 'consent') return P.pages.login && P.pages.login.render({ state: 'consent', params: {} });
      if (state === 'fields') return page('字段状态', '空 · 输入中 · 已填 · 出错', [
        F({ k: 'a', label: '姓名' }),
        F({ k: 'b', label: '姓名', value: '林', focus: true, max: 20 }),
        F({ k: 'c', label: '姓名', value: '林野', max: 20, help: '选填' }),
        F({ k: 'd', label: '姓名', value: '林', error: '至少 2 个字', min: 2, req: 1 }),
        F({ k: 'e', label: '票价', pre: '¥', amount: true, re: 'amount', value: '68.00', help: '系统小数键盘' }),
        A({ k: 'f', label: '俱乐部介绍', value: '每周五晚在外滩走一条夜行路线。', max: 200 }),
      ].join(''));
      if (state === 'otp') return page('输入验证码', '已发送到 +86 138 0000 0000', FK.otp({ k: 'code', value: '48', focus: true, hint: '没收到？' }) + FK.otp({ k: 'code2', value: '482900', error: '验证码不对，请重新输入', resend: false }), FK.dock({ pri: { t: '登录', then: { toast: '已登录' } } }));
      if (state === 'buttons') return page('按钮', '一个主按钮，次按钮同宽在下', `${FK.btn({ t: '不可用', disabled: true }, 'pri')}${FK.btn({ t: '提交中', busy: true }, 'pri')}`, FK.dock({ pri: { t: '确认', then: { toast: '已确认' } }, sec: { t: '返回', on: { back: '' } } }));
      return page('表单规范', '现版 Revolut 的表单模式 · 城瘾的样式', [
        G('字段'), F({ k: 'n', label: '昵称', req: 1, min: 2, max: 16, help: '30 天内可修改 3 次' }),
        F({ k: 'p', label: '手机号', pre: '+86', re: 'phone', req: 1, act: { t: '本机号码', fk: 'local' } }),
        G('选择'), K({ k: 'city', label: '城市', value: '上海', code: '沪', items: [['上海', '沪'], ['北京', '京'], ['杭州', '浙'], ['成都', '川'], ['广州', '粤']], sheetTitle: '选择城市' }),
        FK.seg(['单位', '个人'], 0, 'g'),
        G('分栏'), FK.split([{ k: 'y', label: '年', re: 'digits', kb: 'num' }, { k: 'm', label: '月', re: 'digits', kb: 'num' }, { k: 'd', label: '日', re: 'digits', kb: 'num' }], { help: '三栏等宽，填满自动跳到下一栏' }),
        G('开关'), FK.toggle({ k: 't', label: '设为默认', sub: '报名时自动选中', on: true }),
        G('弹层'),
        `<div class="fk-cs"><div class="doc" data-state="confirm"><span class="tx">确认卡片</span>${P.icon('chev', 13)}</div><div class="doc" data-state="info"><span class="tx">说明弹层</span>${P.icon('chev', 13)}</div><div class="doc" data-state="picker"><span class="tx">搜索选择弹层</span>${P.icon('chev', 13)}</div><div class="doc" data-state="priming"><span class="tx">权限预告</span>${P.icon('chev', 13)}</div><div class="doc" data-state="consent"><span class="tx">同意页</span>${P.icon('chev', 13)}</div></div>`,
      ].join(''), FK.dock({ pri: { t: '保存', then: { toast: '已保存' } }, sec: { t: '取消', on: { back: '' } } }));
    },
    bind: (root, ctx) => {
      FK.after(root, {}, ctx.state === 'fields' ? 'html' : ctx.state);
      if (ctx.state === 'confirm') FK.openConfirm({ title: '把验证码发到这个号码？', value: '+86 138 0000 0000', flag: 'CN', legal: '我们会发送一条短信验证码，可能产生运营商短信费用。', ok: '确认', cancel: '返回' }, () => P.toast('验证码已发送'), true);
      if (ctx.state === 'info') FK.openInfo({ title: '为什么要生日', body: '只用于计算年龄，不对外展示。不满 18 周岁报名时需要监护人授权。' }, true);
      if (ctx.state === 'picker') { const f = root.querySelector('.fk-f.pick'); FK.openPick(JSON.parse(f.dataset.fkPick), f, true); }
      if (ctx.state === 'otp') { const b = root.querySelectorAll('[data-fk-otp]')[1]; if (b) b.dataset.auto = 'off'; }
    },
  });
  P.review = P.review || {};
  P.review['forms-kit'] = { kind: 'new', status: 'pending', date: '12-19', note: '12-19 owner-1219g：表单规范页 — 现版 Revolut 表单模式（胶囊字段、浮动标签、清除、提示 + 计数、行内错误、选择 → 搜索弹层、分栏、验证码、分段、金额、底部按钮 + 键盘、确认卡片、说明弹层、权限预告、同意页），城瘾的色板', g1219: true };

  /* ---------- whats-new owner-1219g ---------- */
  const ROWS = [
    ['一套色板', 'One palette', '俱乐部的主理人页面（导演台、管理、创建、编辑、结算 … 23 页）不再用另一套浅色 / 冷灰；全部与首页、设置同一组深色 token。只有真正的商家页面保持浅色。骨架、分段、搜索、步进器、开关的冷灰改为暖色。', 'Club operator pages (director, workbench, create, edit, settlement … 23 pages) no longer use a separate light / cold-grey shade; all use the same dark tokens as home and settings. Only true merchant pages stay light. Skeletons, segmented tracks, search pills, steppers and toggles move from cold grey to the warm tokens.', [['club-director', 'running'], ['club-workbench', 'normal'], ['club-edit', 'normal'], ['club-settlement', 'normal'], ['clubs', 'normal'], ['home', 'normal'], ['settings', 'normal']]],
    ['表单规范页', 'Form kit page', '现版 Revolut 的全部表单模式，城瘾的样式：字段四态、选择 → 搜索弹层、分栏、验证码、分段、金额、按钮、确认卡片、说明弹层、权限预告、同意页。', 'Every current-Revolut form pattern in our style: field states, picker → search sheet, split fields, one-time code, segmented, amount, buttons, confirm card, info sheet, permission priming, consent.', [['forms-kit', 'normal'], ['forms-kit', 'fields'], ['forms-kit', 'picker'], ['forms-kit', 'confirm'], ['forms-kit', 'info'], ['forms-kit', 'priming'], ['forms-kit', 'consent']]],
    ['登录：手机号 → 确认卡片 → 验证码', 'Login: phone → confirm card → code', '国家或地区选择、+86 手机号、获取验证码先弹居中确认卡片，再进 6 位验证码（3-3 分组、自动跳格、可粘贴、重新发送倒计时）；首次使用的同意页。底部有暖色光晕。', 'Country picker, +86 phone, “get code” first shows the centred confirm card, then the 6-box code (3-3, auto-advance, paste, resend countdown); first-run consent page. Soft warm glow at the bottom.', [['login', 'f-empty'], ['login', 'f-focused'], ['login', 'f-error'], ['login', 'f-loading'], ['login', 'code'], ['login', 'code-error'], ['login', 'consent']]],
    ['年龄与监护', 'Age gate and guardian', '生日改为年 / 月 / 日三栏等宽字段；监护人表单（称呼、孩子生日、关系）；孩子输入 6 位邀请码。', 'Birth date as three equal 年 / 月 / 日 fields; guardian form (name, child’s birth date, relation); child enters the 6-digit invite code.', [['age-gate', 'f-empty'], ['age-gate', 'f-error'], ['guardian-auth', 'f-filled'], ['guardian-auth', 'child-enter'], ['guardian-auth', 'code-invalid']]],
    ['参与人、发票抬头、申诉', 'Participant, invoice title, appeal', '参与人信息（姓名、手机号 + 本机号码、关系、默认）；发票抬头（单位 / 个人分段，税号校验）；到站申诉（理由选择、说明、照片）。', 'Participant (name, phone + “this phone”, relation, default); invoice title (company / personal segmented, tax-ID check); arrival appeal (reason picker, note, photos).', [['address-edit', 'f-empty'], ['address-edit', 'f-error'], ['invoice-title-edit', 'f-filled'], ['invoice-title-edit', 'f-error'], ['play-arrive', 'f-empty'], ['play-arrive', 'f-filled']]],
    ['队伍与俱乐部', 'Teams and clubs', '发起组队（场次选择、队名、人数分段、仅邀请）；创建俱乐部第 3 步资料；编辑俱乐部资料（全部字段同一形状，解散为次按钮样式）。', 'Team create (session picker, name, size segmented, invite only); club create step 3; club edit (every field the same shape, dissolve as a secondary-style button).', [['team-create', 'f-empty'], ['team-create', 'f-error'], ['club-create', 'f-filled'], ['club-create', 'f-error'], ['club-edit', 'normal'], ['club-edit', 'f-error']]],
    ['发布与编辑器字段', 'Publishing and editor fields', '新建帖文（发布到、正文 500 字计数、照片、谁可以回复）；主题信息（名称、介绍、城市、时长两栏、票价金额）；玩法信息（名称、类型、规则、答案、奖励分 / 提示次数两栏）。', 'New post (post to, body with 500 counter, photos, who can reply); topic basics (name, intro, city, duration in two fields, price amount); play basics (name, type, rules, answer, points / hints in two fields).', [['post-compose', 'f-empty'], ['post-compose', 'f-filled'], ['publish-topic', 'f-filled'], ['publish-topic', 'f-error'], ['template-editor', 'f-filled']]],
    ['导入：游戏、AR 模型、收藏品', 'Import: game, AR model, collectible', '导入游戏（链接 + 粘贴、封面、名称、分类、简介）；显形站 3D 模型（文件选择、超过 20 MB 行内报错、出现方式、宽高两栏）；商家收藏品信息（浅色）。', 'Game import (link + paste, cover, name, category, intro); station 3D model (file picker, inline “over 20 MB” error, placement, width / height); merchant collectible details (light).', [['game-import', 'f-empty'], ['game-import', 'f-error'], ['station-reveal', 'f-filled'], ['station-reveal', 'f-error'], ['sc-make', 'f-filled']]],
    ['邀请商家、编辑资料', 'Merchant invite, profile edit', '导演台邀请商家（商家搜索选择、站点、每人结算价、留言，发送前确认卡片）；个人资料编辑（昵称校验、介绍、路线偏好、常驻城市）。', 'Director merchant invite (merchant search picker, stop, per-person price, note, confirm card before sending); profile edit (nickname check, bio, route preference, home city).', [['club-director', 'f-filled'], ['club-director', 'f-loading'], ['profile-edit', 'f-focused'], ['profile-edit', 'f-error']]],
    ['对称', 'Symmetry', '所有页面左右边距统一为 16；卡片与分组圆角 20，字段与按钮为胶囊；表单节奏：标题 → 副标题 8 → 第一个字段 24 → 字段间 12 → 提示 6。', 'One 16 pt side margin on every page; cards and groups r20, fields and buttons capsules; form rhythm: title → subtitle 8 → first field 24 → fields 12 apart → helper 6.', [['home', 'normal'], ['club-detail', 'normal'], ['settings', 'normal']]],
  ];
  const wnHtml = () => {
    const en = P.lang && P.lang() === 'en'; const T = (z, e) => (en ? e : z);
    return `<div class="wn-sec"><b translate="no">${esc(T('12-19 · 表单、色板、对称（owner-1219g）', '12-19 · forms, palette, symmetry (owner-1219g)'))}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219g · handoff/FORMS-REVOLUT-1219.md</small></div>`
      + ROWS.map(([hz, he, dz, de, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(T(hz, he))}</b></div><p class="wn-fb" translate="no">${esc(T(dz, de))}</p><div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${P.ui.attrs({ push: id, pstate: st || 'normal' })} translate="no">#/${esc(id)}${st && st !== 'normal' ? '?state=' + esc(st) : ''}</button>`).join('')}</div></div>`).join('');
  };
  const start0 = P.start;
  P.start = function () {
    const d = P.pages['whats-new-1218'];
    if (d && !d._wn1219g) {
      d._wn1219g = true;
      if (!d.states.includes('owner-1219g')) d.states.splice(1, 0, 'owner-1219g');
      const r = d.render;
      d.render = (ctx) => {
        if (ctx.state === 'owner-1219g') return `${wnHtml()}<div style="height:60px"></div>`;
        const h = r(ctx);
        return ctx.state === 'normal' ? h.replace(/(<p class="wn-intro"[\s\S]*?<\/p>)/, `$1${wnHtml()}`) : h;
      };
      P.stateNames['owner-1219g'] = '表单 · 色板 · 对称 12-19';
    }
    if (P.order && P.order.indexOf('forms-kit') < 0) P.order.push('forms-kit');
    return start0.apply(this, arguments);
  };
})(window.Proto);
