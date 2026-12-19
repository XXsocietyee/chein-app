/* topic-template lane · 发布 — the professional topic editor (/pages/publish/fabu/index).
   publish-topic (new topic, optional params.fromTemplate) and project-edit (?id=<projectId>) share one renderer
   (renderEditor with a mode flag). Editor state lives in the module-level STORE so it survives state flips;
   every interaction is either declarative (data-*) or wired through one delegated handler on [data-ttact]. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const D = P.data.tt;
  const ui = P.ui;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;

  Object.assign(P.icons, {
    'fabu-list': '<path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M5 6h14M5 12h10M5 18h7"/>',
    'fabu-photo': '<path fill="currentColor" d="M4 5h16a1.5 1.5 0 0 1 1.5 1.5v11A1.5 1.5 0 0 1 20 19H4a1.5 1.5 0 0 1-1.5-1.5v-11A1.5 1.5 0 0 1 4 5m1.5 11.5h13l-4-5.5-3.2 4-2.3-2.7zM8 7.5a1.8 1.8 0 1 0 0 3.6 1.8 1.8 0 0 0 0-3.6"/>',
    'fabu-audio': '<path fill="currentColor" d="M9 18.5a3 3 0 1 1-2-2.8V5l12-2v12.5a3 3 0 1 1-2-2.8V6.4l-8 1.4z"/>',
    'fabu-branch': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M7 4v8a4 4 0 0 0 4 4h6M7 12a4 4 0 0 1 4-4h6M15 6l2 2-2 2M15 14l2 2-2 2"/>',
    'fabu-divider': '<path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 12h4M10 12h4M17 12h4"/>',
    'fabu-para': '<path fill="currentColor" d="M5 5h14v2H5zm0 4h14v2H5zm0 4h14v2H5zm0 4h9v2H5z"/>',
  });

  /* ---------------- constants & sample data ---------------- */
  const CATS = [['city', '城市漫步'], ['food', '美食'], ['coffee', '咖啡'], ['culture', '文化'], ['art', '艺术'], ['photo', '摄影'], ['family', '亲子'], ['sport', '运动'], ['stage', '演出'], ['pet', '宠物'], ['cloth', '穿搭'], ['other', '其他']];
  const COVERS = ['topic-old-movie', 'topic-flavor-tour', 'topic-shanghai-slice', 'topic-fe-night', 'topic-midlife-day', 'topic-anomaly-coordinate', 'topic-fe-coffee', 'topic-treasure-hunter', 'topic-time-pollution'].map((n) => tt.cover(n));
  const PLACES = [
    { name: '思南公馆', addr: '复兴中路 505 号' }, { name: '周公馆', addr: '思南路 73 号' }, { name: '上海音乐厅', addr: '延安东路 523 号' },
    { name: '大世界', addr: '西藏南路 1 号' }, { name: '和平饭店', addr: '南京东路 20 号' }, { name: '外滩信号塔', addr: '中山东二路 1 号' },
    { name: '武康大楼', addr: '淮海中路 1842 号' }, { name: '永康路', addr: '永康路 1 号' }, { name: '新天地', addr: '太仓路 181 号' },
    { name: '豫园', addr: '安仁街 218 号' }, { name: '田子坊', addr: '泰康路 210 弄' }, { name: '苏州河步道', addr: '光复路 1 号' },
  ];
  const STYLES = [['STARDUST', '星尘'], ['PAPER', '纸本'], ['SURVIVAL', '末世'], ['CYBER', '城市']];
  const PALETTES = [['默认', '#7B5BD6'], ['暖黄', '#E8A23A'], ['雾蓝', '#5B8DEF'], ['素白', '#D9D4C7'], ['绯红', '#E5534B']];
  const PRESETS = [['cat', '一猫三主', 'STARDUST', 0], ['letter', '迟到情书', 'PAPER', 1], ['seven', '七封信', 'PAPER', 2], ['painting', '爷爷的画', 'SURVIVAL', 2], ['strike', '旧物罢工', 'CYBER', 0], ['starry', '星夜', 'STARDUST', 2], ['xuan', '宣纸', 'PAPER', 3], ['snow', '雪原', 'SURVIVAL', 2], ['dusk', '黄昏城', 'CYBER', 1]];
  const STYLE_BG = { STARDUST: 'radial-gradient(circle at 30% 20%,#3a2f6b,#0c0a1c 70%)', PAPER: 'linear-gradient(160deg,#e9dfc8,#cbbd9a)', SURVIVAL: 'linear-gradient(170deg,#4a4f55,#1b1d20)', CYBER: 'linear-gradient(150deg,#0d1b3a,#3a0d3a)' };
  const STORY_ADD = [['text', '段落', 'fabu-para'], ['image', '图片', 'fabu-photo'], ['audio', '音频', 'fabu-audio'], ['game', '玩法', 'sparkle'], ['branch', '分支', 'fabu-branch'], ['divider', '分割线', 'fabu-divider']];
  const VISITS = ['GPS（默认）', '扫码', '仅线上'];
  const FACE = ['#E8A23A', '#5B8DEF', '#62B26F', '#E5534B', '#7B5BD6', '#3BB8C4'];
  const LOCK_DIALOG = { title: '这些改动存不下来', msg: '主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。要改这些只能先下架 → 退款 → 重发。其余文案与图片的修改可以正常保存。', ok: '知道了', cancel: false, then: { close: '' } };

  let uid = 0;
  const nid = (p) => (p || 'x') + Date.now().toString(36) + (++uid);
  const clone = (o) => JSON.parse(JSON.stringify(o));
  const gameByTitle = (t) => (D.games.find((g) => g.title === t) || D.games[0]).id;
  const chapterFrom = (c) => ({
    id: c.id + '-' + (++uid), title: c.title, story: c.story, outro: '', reward: '', hostUnlock: false, ending: false, need: 'all', min: c.nodes.length,
    nodes: c.nodes.map((n) => ({ id: n.id + '-' + (++uid), name: n.name, addr: n.addr, gameId: gameByTitle(n.game), desc: '', visit: 0, radius: 300, photos: 1 })),
    blocks: [{ k: nid('b'), type: 'text', text: c.story }].concat(c.nodes.map((n) => ({ k: nid('b'), type: 'game', node: n.name }))),
  });

  function blank() {
    return {
      _src: 'blank', name: '', sub: '', desc: '', plot: '', cats: [], coverV: '', coversH: [], audio: '', mode: 1,
      castOn: false, castNamed: true, idents: [],
      cast: [],
      look: { preset: '', style: 'STARDUST', palette: 0 }, foreshadow: '', passRule: 'all', square: true, club: '',
      chapters: [], tickets: [], dates: { start: '', end: '', recruit: '' }, merchantOpen: false, clubInvite: true, teamOn: false, teamWhen: 0, teamMax: 4,
      realName: '', idNo: '', consented: false, view: 'list', saved: 'local', flash: '', undo: null, failWhy: false, pending: [], needsResave: false,
    };
  }
  function fromTemplate(id) {
    const t = D.findTopic(id);
    const S = blank();
    Object.assign(S, { _src: id, name: t.title, sub: t.sub, desc: t.sub + '。' + t.hours + ' 小时 · ' + t.nodes + ' 个节点，跟着线索走完整条路线。', cats: ['city', 'culture'], coverV: t.cover, coversH: [t.cover], mode: t.type === '自由探索' ? 2 : 1 });
    S.chapters = D.chapters.map(chapterFrom);
    S.tickets = [{ id: nid('k'), name: '标准票', price: t.price, stock: 50, child: false, saleStart: '', saleEnd: '', note: '' }];
    S.saved = 'local';
    return S;
  }
  function forProject(pj) {
    const S = fromTemplate('t1');
    Object.assign(S, { _src: pj.id, name: pj.title.replace(/（草稿）$/, ''), coverV: pj.cover, coversH: [pj.cover], plot: '钟楼在 1937 年停摆，年份藏在老城厢的门牌里。' });
    S.tickets = [{ id: nid('k'), name: '早鸟票', price: 29, stock: 30, child: false, saleStart: '2026-12-01 10:00', saleEnd: '2026-12-19 22:00', note: '建议穿着运动鞋，自备饮用水' }, { id: nid('k'), name: '标准票', price: 39, stock: 80, child: false, saleStart: '2026-12-01 10:00', saleEnd: '2026-12-26 22:00', note: '' }];
    S.dates = { start: '2026-12-20 09:00', end: '2026-12-27 21:00', recruit: '2026-12-15' };
    S.realName = '陈*远'; S.idNo = '3101**********2817'; S.consented = true; S.castOn = true; S.saved = 'saved';
    S.look = { preset: 'letter', style: 'PAPER', palette: 1 };
    return S;
  }

  const STORE = { pub: null, edit: {} };
  const EDIT = { node: null, ch: null, tk: null, role: null, date: null, story: 0, read: 0, gameTab: 0, gameQ: '', locQ: '', mode: 1, calMonth: null };
  let CUR = { mode: 'pub', params: {}, state: 'normal', root: null };

  function getS(mode, params) {
    const p = params || {};
    if (mode === 'edit') {
      const id = p.id || D.projects[0].id;
      if (!STORE.edit[id]) STORE.edit[id] = forProject(D.findProject(id));
      return STORE.edit[id];
    }
    if (!STORE.pub || (p.fromTemplate && STORE.pub._src !== p.fromTemplate)) STORE.pub = p.fromTemplate ? fromTemplate(p.fromTemplate) : blank();
    // Club publish locks 归属俱乐部 and the mode chosen on the club's 发布主题 sheet.
    if (p.clubId && STORE.pub._club !== p.clubId) {
      const named = (P.clubsA && P.clubsA.club({ id: p.clubId })) || null;
      const listed = (P.data.clubs || []).find((c) => c.id === p.clubId);
      STORE.pub.club = (named && named.name) || (listed && listed.name) || STORE.pub.club;
      STORE.pub._club = p.clubId;
      if (p.mode === '1' || p.mode === '2' || p.mode === 1 || p.mode === 2) STORE.pub.mode = +p.mode;
    }
    return STORE.pub;
  }
  const curS = () => getS(CUR.mode, CUR.params);
  // shared with wizard.js (guided 5-step flow): same draft object as the full editor
  tt.pub = { getS: (p) => getS('pub', p || {}), reset: (src) => { STORE.pub = src ? fromTemplate(src) : blank(); return STORE.pub; }, chapterFrom, nid, CATS };

  /* ---------------- validation ---------------- */
  function detailMissing(S) { return [!S.desc && '主题描述', !S.coverV && '竖版封面', !S.cats.length && '主题类别'].filter(Boolean); }
  function ticketMissing(S) {
    const dates = ['start', 'end'].concat(S.merchantOpen ? ['recruit'] : []).filter((k) => !S.dates[k]).length;
    const tickets = S.tickets.length ? 0 : 4;
    // Blank city draft: two dates still read as unset, the seeded ticket has four holes, identity is three fields.
    const identity = (S.realName ? 0 : 1) + (S.idNo ? 0 : 1) + (S.consented ? 0 : 1);
    return { dates, tickets, identity, total: dates + tickets + identity };
  }
  function issues(S) {
    const out = [];
    if (!S.name.trim()) out.push({ k: 'name', label: '主题名称', where: '创作 · 顶部标题' });
    detailMissing(S).forEach((l) => out.push({ k: 'detail', label: l, where: '主题详情' }));
    if (!S.chapters.length) out.push({ k: 'chapters', label: '至少创建一个章节', where: '创作 · 章节' });
    S.chapters.forEach((c, i) => { if (!c.nodes.length) out.push({ k: 'chapters', label: chTitle(c, i) + ' 还没有节点', where: '创作 · 章节' }); });
    if (!S.dates.start) out.push({ k: 'dates', label: '开始日期', where: '票务设置 · 档期' });
    if (!S.dates.end) out.push({ k: 'dates', label: '结束日期', where: '票务设置 · 档期' });
    if (S.merchantOpen && !S.dates.recruit) out.push({ k: 'dates', label: '招商截止日期', where: '票务设置 · 档期' });
    if (!S.tickets.length) out.push({ k: 'tickets', label: '至少添加一个票种', where: '票务设置 · 票务' });
    if (!S.realName || !S.idNo) out.push({ k: 'identity', label: '发布者实名', where: '票务设置 · 发布者实名' });
    return out;
  }
  function chTitle(c, i) {
    if (c.opening) return c.title || '序章';
    const raw = c.title || '';
    if (/^第.{1,3}章/.test(raw)) return raw;
    return '第' + (i + 1) + '章' + (raw ? ' ' + raw : '');
  }
  const money = (n) => (n > 0 ? '¥' + n : '免费');
  const catName = (k) => (CATS.find((c) => c[0] === k) || [k, k])[1];
  const fmtDate = (s) => { if (!s) return '未设置'; const m = s.match(/^(\d+)-(\d+)-(\d+)(?: (\d+:\d+))?/); return m ? `${+m[2]}月${+m[3]}日${m[4] ? ' ' + m[4] : ''}` : s; };

  /* ---------------- CSS ---------------- */
  tt.css('pubtopic', `
    .topic-template-fabu{padding:0 0 8px}
    .topic-template-fabu-title{display:flex;align-items:flex-start;gap:4px;margin:0 16px 14px}
    .topic-template-fabu-title i{color:var(--red);font-style:normal;font-size:15px;margin-top:10px}
    .topic-template-fabu-title textarea{flex:1;min-width:0;background:none;border:0;outline:none;resize:none;color:var(--ink);font:800 28px/1.35 var(--sysd);padding:0;field-sizing:content;min-height:42px}
    .topic-template-fabu-title textarea::placeholder{color:#6d6d72}
    .topic-template-fabu-save{flex:0 0 auto;margin-top:12px;font-size:12px;padding:3px 9px;border-radius:100px;background:rgba(255,255,255,.08);color:var(--ink3)}
    .topic-template-fabu-save.ok{background:rgba(48,209,88,.16);color:#5BE584}
    .topic-template-fabu-save.draft{background:rgba(10,132,255,.18);color:#64A8FF}
    .topic-template-fabu-entry{margin:0 16px 12px;background:var(--elev);border-radius:22px;padding:16px 18px;display:flex;align-items:center;gap:10px;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-fabu-entry:active,.topic-template-fabu-mc:active{transform:scale(.98)}
    .topic-template-fabu-entry .m{flex:1;min-width:0}
    .topic-template-fabu-entry b{display:block;font:700 15px var(--sysd)}
    .topic-template-fabu-entry .s{display:block;font-size:13px;color:var(--ink3);margin-top:4px}
    .topic-template-fabu-miss{color:#FF6961!important}
    .topic-template-fabu-mcs{display:flex;gap:10px;margin:0 16px 12px}
    .topic-template-fabu-mc{flex:1;min-width:0;min-height:141px;padding:18px;border-radius:22px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring);text-align:left;border:0;color:var(--ink);font:inherit}
    .topic-template-fabu-mc .ico{width:37px;height:37px;border-radius:50%;display:grid;place-items:center;background:var(--raised);margin-bottom:18px}
    .topic-template-fabu-mc .eb{display:block;font-size:12px;color:var(--ink3)}
    .topic-template-fabu-mc .nm{display:block;font:700 15px var(--sysd);padding-top:3px}
    .topic-template-fabu-mc .ac{display:flex;align-items:center;gap:2px;font-size:13px;color:var(--ink2);margin-top:6px}
    .topic-template-fabu-faces{display:flex;align-items:center;margin-top:8px}
    .topic-template-fabu-face{width:28px;height:28px;border-radius:50%;display:grid;place-items:center;font:700 12px var(--sys);color:#fff;border:2px solid var(--elev);margin-right:-8px}
    .topic-template-fabu-faces .n{margin-left:16px;font-size:13px;color:var(--ink2)}
    .topic-template-fabu-h{display:flex;align-items:center;justify-content:space-between;margin:22px 16px 10px}
    .topic-template-fabu-h b{font:700 17px var(--sysd)}
    .topic-template-fabu-empty{margin:0 16px;background:var(--elev);border-radius:22px;padding:30px 16px;display:flex;flex-direction:column;align-items:center;gap:12px}
    .topic-template-fabu-empty .ico{width:52px;height:52px;border-radius:50%;background:var(--raised);display:grid;place-items:center}
    .topic-template-fabu-empty b{font:600 15px var(--sys);color:var(--ink2)}
    .topic-template-fabu-ch{margin:0 16px 12px;background:var(--elev);border-radius:22px;padding:14px 14px 12px}
    .topic-template-fabu-chhd{display:flex;align-items:center;gap:6px}
    .topic-template-fabu-chhd .t{flex:1;min-width:0;cursor:pointer;display:flex;align-items:center;gap:4px}
    .topic-template-fabu-chhd .t b{font:700 15px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-fabu-chhd .t svg{opacity:.45;flex:0 0 auto}
    .topic-template-fabu-ib{position:relative}.topic-template-fabu-ib::after{content:"";position:absolute;left:50%;top:50%;width:max(100%,44px);height:max(100%,44px);transform:translate(-50%,-50%)}
    .topic-template-fabu-ib{width:30px;height:30px;border-radius:16px;border:0;background:var(--raised);color:var(--ink2);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;padding:0;transition:transform .2s var(--spring)}
    .topic-template-fabu-ib:active{transform:scale(.88)}
    .topic-template-fabu-ib[disabled]{opacity:.3;pointer-events:none}
    .topic-template-fabu-ib.del{color:#FF6961}
    .topic-template-fabu-tags{display:flex;flex-wrap:wrap;gap:6px;margin:10px 0 4px}
    .topic-template-fabu-tag{display:inline-flex;align-items:center;gap:3px;font-size:12px;padding:3px 8px;border-radius:8px;background:rgba(255,255,255,.08);color:var(--ink2)}
    .topic-template-fabu-tag.ok{background:rgba(48,209,88,.14);color:#5BE584}.topic-template-fabu-tag.bad{background:rgba(255,69,58,.14);color:#FF6961}.topic-template-fabu-tag.warn{background:rgba(255,159,10,.14);color:#FFB340}
    .topic-template-fabu-node{display:flex;align-items:center;gap:8px;padding:8px 0;border-top:.5px solid var(--line)}
    .topic-template-fabu-node:first-child{border-top:0}
    .topic-template-fabu-num{width:26px;height:26px;border-radius:12px;background:var(--ink);color:#000;font:700 13px var(--sys);display:grid;place-items:center;flex:0 0 auto;border:0;cursor:pointer;padding:0}
    .topic-template-fabu-thumb{width:48px;height:48px;border-radius:8px;background:var(--raised) center/cover;flex:0 0 auto;display:grid;place-items:center;color:var(--ink3);cursor:pointer;border:0;padding:0}
    .topic-template-fabu-loc{flex:1;min-width:0;cursor:pointer}
    .topic-template-fabu-loc b{display:block;font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-fabu-loc span{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-fabu-acts{display:flex;gap:8px;margin-top:10px}
    .topic-template-fabu-acts .btn{flex:1;height:38px;font-size:13px}
    .topic-template-fabu-adds{display:flex;gap:10px;margin:4px 16px 0}
    .topic-template-fabu-pill{flex:1;height:46px;border-radius:22px;border:1px dashed rgba(255,255,255,.22);background:none;color:var(--ink);display:flex;align-items:center;justify-content:center;gap:6px;font:600 15px var(--sys);cursor:pointer}
    .topic-template-fabu-bar{position:sticky;bottom:0;z-index:25;display:flex;align-items:center;gap:10px;padding:12px 16px 30px;background:linear-gradient(rgba(0,0,0,0),var(--bg) 35%);margin-top:20px}
    .topic-template-fabu-bar .tabs{display:flex;gap:2px;margin-right:auto}
    .topic-template-fabu-tab{width:44px;height:44px;border-radius:22px;border:0;background:none;color:var(--ink3);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;cursor:pointer}
    .topic-template-fabu-tab.on{color:var(--ink)}
    .topic-template-fabu-tab i{width:4px;height:4px;border-radius:2px;background:transparent}
    .topic-template-fabu-tab.on i{background:var(--ink)}
    .topic-template-fabu-bar .btn{height:48px;width:auto;padding:0 20px}
    .topic-template-fabu-bar .btn.grow{flex:1}
    .topic-template-fabu-map{position:relative;height:250px;margin:0 16px 14px;border-radius:22px;overflow:hidden;background:#11161d;background-image:linear-gradient(rgba(255,255,255,.04) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.04) 1px,transparent 1px);background-size:28px 28px}
    .topic-template-fabu-map svg.r{position:absolute;inset:0;width:100%;height:100%}
    .topic-template-fabu-pin{position:absolute;transform:translate(-50%,-100%);display:flex;flex-direction:column;align-items:center;cursor:pointer;border:0;background:none;padding:0;color:var(--ink)}
    .topic-template-fabu-pin b{width:26px;height:26px;border-radius:12px;display:grid;place-items:center;font:700 12px var(--sys);color:#000;box-shadow:0 2px 8px rgba(0,0,0,.5)}
    .topic-template-fabu-pin span{font-size:12px;margin-top:2px;text-shadow:0 1px 2px #000;white-space:nowrap}
    .topic-template-fabu-map .none{position:absolute;inset:0;display:grid;place-items:center;color:var(--ink3);font-size:13px}
    .topic-template-fabu-undo{position:sticky;bottom:100px;z-index:26;margin:0 16px;display:flex;align-items:center;justify-content:space-between;padding:12px 16px;border-radius:16px;background:#2c2c2e;font-size:13px;box-shadow:0 8px 24px rgba(0,0,0,.4)}
    .topic-template-fabu-mask{position:sticky;top:0;height:874px;margin-bottom:-874px;z-index:40;background:rgba(0,0,0,.55);display:grid;place-items:center;backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
    .topic-template-fabu-mask .bx{background:var(--glass-strong);border:.5px solid var(--glass-edge);border-radius:28px;padding:26px 30px;display:flex;flex-direction:column;align-items:center;gap:10px;min-width:220px}
    .topic-template-fabu-spin{width:34px;height:34px;border-radius:50%;border:3px solid rgba(255,255,255,.25);border-top-color:#fff;animation:spin .8s linear infinite}
    .topic-template-fabu-mask p{margin:0;color:var(--ink2);font-size:13px}
    .topic-template-fabu-result{margin:4px 16px 14px;border-radius:22px;padding:18px;background:var(--elev);display:flex;gap:12px;align-items:flex-start}
    .topic-template-fabu-result .ic{width:40px;height:40px;border-radius:22px;display:grid;place-items:center;flex:0 0 auto}
    .topic-template-fabu-result b{display:block;font:700 17px var(--sysd)}
    .topic-template-fabu-result p{margin:4px 0 0;color:var(--ink2);font-size:13px}
    .topic-template-fabu-result .why{margin-top:8px;padding:10px 12px;border-radius:12px;background:rgba(255,69,58,.12);color:#FF8A80;font-size:13px}
    .topic-template-fabu-result .acts{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
    .topic-template-fabu-sh{display:flex;align-items:center;justify-content:space-between;margin:22px 16px 8px}
    .topic-template-fabu-sh b{font:700 17px var(--sysd)}
    .topic-template-fabu-sh .m{font-size:13px;color:#FF6961;background:none;border:0;cursor:pointer}
    .topic-template-fabu-group{margin:0 16px;background:var(--elev);border-radius:22px;overflow:hidden}
    .topic-template-fabu-row{display:flex;align-items:center;gap:12px;padding:13px 16px;min-height:52px;position:relative;cursor:pointer}
    .topic-template-fabu-row+.topic-template-fabu-row::before{content:"";position:absolute;top:0;left:58px;right:0;border-top:.5px solid var(--line)}
    .topic-template-fabu-row:active{background:rgba(255,255,255,.05)}
    .topic-template-fabu-row .ri{width:30px;height:30px;border-radius:16px;background:var(--raised);display:grid;place-items:center;flex:0 0 auto}
    .topic-template-fabu-row .rk{flex:1;min-width:0;font-weight:600;font-size:15px}
    .topic-template-fabu-row .rk em{color:#FF6961;font-style:normal}
    .topic-template-fabu-row .rk small{display:block;font-weight:400;font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-fabu-row .rv{color:var(--ink3);font-size:13px}
    .topic-template-fabu-row .rv.set{color:var(--ink)}
    .topic-template-fabu-row>svg:last-child{opacity:.4;flex:0 0 auto}
    .topic-template-fabu-row.static{cursor:default}
    .topic-template-fabu-tk{padding:14px 16px;border-top:.5px solid var(--line)}
    .topic-template-fabu-tk:first-child{border-top:0}
    .topic-template-fabu-tk b{font:600 15px var(--sys)}
    .topic-template-fabu-tk .s{font-size:12px;color:var(--ink3);margin-top:3px}
    .topic-template-fabu-tk .ln{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-top:10px}
    .topic-template-fabu-add{display:flex;gap:8px;padding:12px 16px;border-top:.5px solid var(--line)}
    .topic-template-fabu-add .btn{flex:1;height:40px;font-size:13px}
    .topic-template-fabu-in{width:100%;background:var(--raised);border:0;border-radius:12px;color:var(--ink);font:15px var(--sys);padding:12px 14px;outline:none}
    .topic-template-fabu-in:focus{background:var(--strong)}
    textarea.topic-template-fabu-in{min-height:84px;resize:none}
    .topic-template-fabu-sheethd{display:flex;align-items:center;justify-content:space-between;gap:8px;padding:0 16px 12px}
    .topic-template-fabu-sheethd b{font:600 17px var(--sysd);flex:1;text-align:center}
    .topic-template-fabu-sheethd .btn{height:36px;width:auto;padding:0 16px;font-size:13px}
    .topic-template-fabu-sheethd .btn.secondary{min-width:64px}
    .topic-template-fabu-sbox{margin:0 16px 12px;background:rgba(255,255,255,.06);border-radius:16px;padding:14px}
    .topic-template-fabu-sbox>label,.topic-template-fabu-lbl{display:flex;justify-content:space-between;align-items:center;font:600 13px var(--sys);color:var(--ink2);margin:0 2px 8px}
    .topic-template-fabu-sbox+.topic-template-fabu-sbox{margin-top:0}
    .topic-template-fabu-cats{display:flex;flex-wrap:wrap;gap:8px}
    .topic-template-fabu-cat{display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 12px 0 6px;border-radius:16px;border:.5px solid rgba(255,255,255,.14);background:rgba(255,255,255,.06);color:var(--ink);font:500 13px var(--sys);cursor:pointer}
    .topic-template-fabu-cat img{width:24px;height:24px;object-fit:contain}
    .topic-template-fabu-cat.on{background:#F8F8F8;color:#0A0A0A;border-color:transparent;font-weight:600}
    .topic-template-fabu-covers{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none}
    .topic-template-fabu-cv{flex:0 0 auto;border-radius:12px;background:var(--raised) center/cover;border:0;padding:0;cursor:pointer;position:relative;display:grid;place-items:center;color:var(--ink3);font-size:12px}
    .topic-template-fabu-cv.v{width:90px;height:120px}.topic-template-fabu-cv.h{width:160px;height:90px}
    .topic-template-fabu-cv.on{outline:3px solid var(--ink);outline-offset:-3px}
    .topic-template-fabu-cv .x{position:absolute;top:4px;right:4px;width:24px;height:24px;border-radius:12px;background:rgba(0,0,0,.6);display:grid;place-items:center;color:#fff}
    .topic-template-fabu-live{margin:0 16px 14px;border-radius:22px;overflow:hidden;height:180px;position:relative;background:var(--raised) center/cover}
    .topic-template-fabu-live::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.85))}
    .topic-template-fabu-live .c{position:absolute;left:16px;right:16px;bottom:14px;z-index:1}
    .topic-template-fabu-live .c b{display:block;font:800 20px var(--sysd)}
    .topic-template-fabu-live .c span{display:block;font-size:13px;color:var(--ink2);margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-fabu-live .k{position:absolute;top:12px;left:12px;z-index:1;font-size:12px;padding:3px 8px;border-radius:8px;background:rgba(0,0,0,.5);color:var(--ink2)}
    .topic-template-fabu-opt{display:flex;gap:12px;align-items:center;margin:0 16px 10px;padding:16px;border-radius:16px;background:rgba(255,255,255,.06);border:1.5px solid transparent;cursor:pointer}
    .topic-template-fabu-opt.on{border-color:var(--ink);background:rgba(255,255,255,.1)}
    .topic-template-fabu-opt .ic{width:40px;height:40px;border-radius:22px;background:var(--raised);display:grid;place-items:center;flex:0 0 auto}
    .topic-template-fabu-opt b{display:block;font-size:15px}.topic-template-fabu-opt span{font-size:13px;color:var(--ink2)}
    .topic-template-fabu-opt .ck{margin-left:auto;opacity:0}.topic-template-fabu-opt.on .ck{opacity:1}
    .topic-template-fabu-glist .g{display:flex;gap:12px;align-items:center;padding:10px 16px;cursor:pointer}
    .topic-template-fabu-glist .g:active{background:rgba(255,255,255,.06)}
    .topic-template-fabu-glist .g img{width:64px;height:64px;border-radius:12px;object-fit:cover;flex:0 0 auto}
    .topic-template-fabu-glist .g .tx{flex:1;min-width:0}
    .topic-template-fabu-glist .g b{display:block;font-size:15px}.topic-template-fabu-glist .g span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-fabu-glist .g.on{background:rgba(255,255,255,.08)}
    .topic-template-fabu-mark{font-size:12px;padding:2px 7px;border-radius:8px;background:rgba(255,255,255,.1);color:var(--ink2)}
    .topic-template-fabu-segx{display:flex;background:rgba(118,118,128,.24);border-radius:8px;padding:2px}
    .topic-template-fabu-segx button{flex:1;height:32px;border:0;border-radius:8px;background:none;color:var(--ink);font:500 13px var(--sys);cursor:pointer;white-space:nowrap}
    .topic-template-fabu-segx button.on{background:#636366;font-weight:600}
    .topic-template-fabu-cal{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;text-align:center}
    .topic-template-fabu-cal span{font-size:12px;color:var(--ink3);padding:4px 0}
    .topic-template-fabu-cal button{height:38px;border:0;border-radius:16px;background:none;color:var(--ink);font:500 15px var(--sys);cursor:pointer}
    .topic-template-fabu-cal button.on{background:var(--ink);color:#000;font-weight:700}
    .topic-template-fabu-cal button.today{color:var(--link)}
    .topic-template-fabu-cal button[disabled]{color:#4a4a4e;pointer-events:none}
    .topic-template-fabu-wheel{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;padding:2px 0}
    .topic-template-fabu-wheel button{flex:0 0 auto;height:36px;padding:0 13px;border-radius:16px;border:.5px solid rgba(255,255,255,.14);background:rgba(255,255,255,.06);color:var(--ink);font:500 13px var(--mono);cursor:pointer}
    .topic-template-fabu-wheel button.on{background:var(--ink);color:#000;border-color:transparent}
    .topic-template-fabu-total{display:flex;justify-content:space-between;font-size:13px;color:var(--ink2);margin-top:10px}
    .topic-template-fabu-total b{color:var(--ink);font:700 15px var(--sysd)}
    .topic-template-fabu-story{background:#f4f2ee;color:#1c1c1e;min-height:100%}
    .topic-template-fabu-storytop{display:flex;align-items:center;gap:10px;padding:0 16px 10px}
    .topic-template-fabu-storytop .st{flex:1;font-size:13px;color:var(--ink3)}
    .topic-template-fabu-storytop .st em{font-style:normal;color:var(--ink);font-weight:600}
    .topic-template-fabu-addbar{display:flex;gap:4px;overflow-x:auto;scrollbar-width:none;padding:6px 12px 10px;border-bottom:.5px solid var(--line)}
    .topic-template-fabu-addbar button{flex:0 0 auto;width:58px;display:flex;flex-direction:column;align-items:center;gap:4px;border:0;background:none;color:var(--ink);font-size:12px;cursor:pointer;padding:6px 0;border-radius:12px}
    .topic-template-fabu-addbar button:active{background:rgba(255,255,255,.08)}
    .topic-template-fabu-cap{margin:14px 16px;border-radius:16px;background:rgba(255,255,255,.06);overflow:hidden}
    .topic-template-fabu-cap .cv{height:120px;background:var(--raised) center/cover;position:relative;display:grid;place-items:center;color:var(--ink3);cursor:pointer;border:0;width:100%;padding:0}
    .topic-template-fabu-cap .cv .tg{position:absolute;top:10px;left:10px;font-size:12px;padding:3px 8px;border-radius:8px;background:rgba(0,0,0,.55);color:#fff}
    .topic-template-fabu-cap .bd{padding:12px 14px;display:flex;flex-direction:column;gap:8px}
    .topic-template-fabu-cap .bd input{background:none;border:0;outline:none;color:var(--ink);font:700 17px var(--sysd);padding:0}
    .topic-template-fabu-cap .bd textarea{background:none;border:0;outline:none;color:var(--ink2);font:13px/1.6 var(--sys);resize:none;min-height:48px;padding:0}
    .topic-template-fabu-blk{margin:0 16px 10px;border-radius:12px;background:rgba(255,255,255,.04);padding:10px 12px;position:relative}
    .topic-template-fabu-blk .bt{display:flex;align-items:center;gap:6px;margin-bottom:6px;font-size:12px;color:var(--ink3)}
    .topic-template-fabu-blk .bt .sp{flex:1}
    .topic-template-fabu-blk textarea{width:100%;background:none;border:0;outline:none;color:var(--ink);font:15px/1.65 var(--sys);resize:none;min-height:46px;padding:0}
    .topic-template-fabu-blk .div{height:1px;background:repeating-linear-gradient(90deg,var(--ink3) 0 6px,transparent 6px 12px);margin:8px 0}
    .topic-template-fabu-blk .gm{display:flex;gap:10px;align-items:center;cursor:pointer}
    .topic-template-fabu-blk .gm img{width:44px;height:44px;border-radius:8px;object-fit:cover}
    .topic-template-fabu-blk .im{height:120px;border-radius:8px;background:center/cover;cursor:pointer;border:0;width:100%}
    .topic-template-fabu-blk .opt{display:block;margin-top:6px;padding:8px 12px;border-radius:8px;background:rgba(255,255,255,.08);font-size:13px}
    .topic-template-fabu-ib.sm{width:26px;height:26px}
    .topic-template-fabu-pv{padding-bottom:20px}
    .topic-template-fabu-pvtop{display:flex;justify-content:space-between;align-items:center;padding:0 16px 10px}
    .sheet.cover .topic-template-fabu-pvtop{padding-top:56px;min-height:44px}
    .topic-template-fabu-pvtop .btn{height:38px;width:auto;padding:0 18px;font-size:13px}
    .topic-template-fabu-pvhero{height:300px;margin:0 0 14px;position:relative;background:var(--raised) center/cover;display:grid;place-items:center;color:var(--ink3)}
    .topic-template-fabu-pvhero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.88))}
    .topic-template-fabu-pvhero .c{position:absolute;left:16px;right:16px;bottom:18px;z-index:1;text-align:center;display:flex;flex-direction:column;align-items:center;gap:8px}
    .topic-template-fabu-pvhero .c b{font:800 24px var(--sysd)}
    .topic-template-fabu-pvhero .c .m{display:flex;gap:6px;flex-wrap:wrap;justify-content:center}
    .topic-template-fabu-issue{display:flex;align-items:center;gap:8px;padding:12px 14px;cursor:pointer;border-top:.5px solid rgba(255,69,58,.18)}
    .topic-template-fabu-issue:first-child{border-top:0}
    .topic-template-fabu-issue .s{color:#FF6961;font-weight:700}
    .topic-template-fabu-issue .t{flex:1;min-width:0;font-size:13px}
    .topic-template-fabu-issue .t small{display:block;color:var(--ink3);font-size:12px}
    .topic-template-fabu-issue .g{font-size:13px;color:#FF6961}
    .topic-template-fabu-issues{margin:0 16px 14px;border-radius:16px;background:rgba(255,69,58,.1);overflow:hidden}
    .topic-template-fabu-pvdesc{margin:0 16px 6px;font-size:15px;line-height:1.7;color:var(--ink2)}
    .topic-template-fabu-look{height:84px;border-radius:12px;margin:0 16px 10px;display:flex;align-items:flex-end;padding:12px 14px;cursor:pointer;position:relative;overflow:hidden}
    .topic-template-fabu-look b{font:700 15px var(--sysd);position:relative}
    .topic-template-fabu-look i{position:absolute;right:14px;top:14px;width:22px;height:22px;border-radius:12px}
    .topic-template-fabu-presets{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
    .topic-template-fabu-preset{height:72px;border-radius:12px;border:2px solid transparent;cursor:pointer;display:flex;align-items:flex-end;padding:8px;font:600 13px var(--sys);color:#fff;text-shadow:0 1px 3px rgba(0,0,0,.6)}
    .topic-template-fabu-preset.on{border-color:var(--ink)}
    .topic-template-fabu-sw{display:flex;gap:10px}
    .topic-template-fabu-sw button{display:flex;flex-direction:column;align-items:center;gap:4px;border:0;background:none;color:var(--ink2);font-size:12px;cursor:pointer;padding:0}
    .topic-template-fabu-sw button i{width:36px;height:36px;border-radius:16px;border:2px solid transparent}
    .topic-template-fabu-sw button.on i{border-color:var(--ink)}
    .topic-template-fabu-sw button.on{color:var(--ink)}
    .topic-template-fabu-pvbuy{position:sticky;bottom:0;margin-top:18px;padding:12px 16px 16px;display:flex;align-items:center;gap:12px;background:var(--glass-strong);border-top:.5px solid var(--line)}
    .topic-template-fabu-pvbuy .p{font:800 20px var(--sysd)}.topic-template-fabu-pvbuy .p small{font-size:12px;color:var(--ink3);font-weight:500}
    .topic-template-fabu-pvbuy .btn{flex:1;height:46px}
    .topic-template-fabu-read p{margin:0 16px 12px;font-size:15px;line-height:1.8;color:var(--ink)}
    .topic-template-fabu-read h5{margin:16px 16px 8px;font:700 17px var(--sysd)}
    .topic-template-fabu-role{display:flex;align-items:center;gap:12px;padding:10px 0;border-top:.5px solid var(--line)}
    .topic-template-fabu-role:first-child{border-top:0}
    .topic-template-fabu-role .tx{flex:1;min-width:0;cursor:pointer}
    .topic-template-fabu-role b{display:block;font-size:15px}.topic-template-fabu-role span{display:block;font-size:12px;color:var(--ink3)}
    .topic-template-fabu-ident{display:flex;gap:8px;align-items:center;margin-bottom:8px}
    .topic-template-fabu-ident input{flex:1;min-width:0}
    .topic-template-fabu-stack{display:flex;flex-direction:column;gap:8px}
    .topic-template-fabu-why{margin:8px 16px 0;font-size:13px;color:var(--ink2);display:flex;flex-direction:column;gap:6px}
    .topic-template-fabu-why button{align-self:flex-start;background:none;border:0;color:var(--ink2);font-size:13px;display:flex;align-items:center;gap:4px;cursor:pointer;padding:0}
    .topic-template-fabu-skc{margin:0 16px 12px}
    .topic-template-fabu-pend{margin:0 16px 4px}
    .topic-template-fabu-mapblank{position:relative;min-height:620px;background:#F4EFE6}
    .topic-template-fabu-mapnote{position:absolute;left:16px;right:16px;top:12px;display:flex;align-items:center;gap:8px;padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.92);color:#000;font-size:13px;border:1px solid #E8E8E8}
    @media (prefers-reduced-motion: reduce){.topic-template-fabu-spin{animation-duration:2.4s}}
    /* Captured creation hub (publish-fabu__new / __map): light page, white cards, gold unsaved pill. Other editor steps stay on the dark shell. */
    .screen[data-page="publish-topic"]:has(.is-hub),.screen[data-page="publish-topic"]:has(.is-map),.screen[data-page="publish-map"]{display:flex;flex-direction:column;background:#F3F4F4;color:#000}
    .screen[data-page="publish-topic"]:has(.is-map),.screen[data-page="publish-map"]{background:#F4EFE6}
    .screen[data-page="publish-topic"]:has(.is-hub)>.amb,.screen[data-page="publish-topic"]:has(.is-map)>.amb,.screen[data-page="publish-map"]>.amb{display:none}
    .screen[data-page="publish-topic"]:has(.is-hub)>.nav::before,.screen[data-page="publish-topic"]:has(.is-map)>.nav::before,.screen[data-page="publish-map"]>.nav::before{background:none!important}
    .phone:has(.stack>.screen[data-page="publish-topic"]:last-child:has(.is-hub)) .status,
    .phone:has(.stack>.screen[data-page="publish-topic"]:last-child:has(.is-map)) .status,
    .phone:has(.stack>.screen[data-page="publish-map"]:last-child) .status{color:#000}
    .screen[data-page="publish-topic"]:has(.is-hub) .nav .glass-btn,
    .screen[data-page="publish-topic"]:has(.is-map) .nav .glass-btn,
    .screen[data-page="publish-map"] .nav .glass-btn{color:#000!important;background:#fff!important;border:1px solid #E8E8E8!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;box-shadow:none!important}
    .screen[data-page="publish-topic"]:has(.is-hub) [data-fabu-body],
    .screen[data-page="publish-topic"]:has(.is-map) [data-fabu-body]{flex:1;display:flex;flex-direction:column;min-height:0}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-mapblank,
    .screen[data-page="publish-map"] .topic-template-fabu-mapblank{flex:1}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-title{flex-wrap:wrap;row-gap:6px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-title i{color:#D0323B;font-size:14px;margin-top:8px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-title textarea{flex:1 1 calc(100% - 20px);color:#000;font:700 29px/1.2 var(--sysd);letter-spacing:-.3px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-title textarea::placeholder{color:#737373}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-save{flex:0 0 auto;width:max-content;margin:0 0 2px 16px;background:rgba(255,196,0,.16);color:#8A6100}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-entry,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-empty{background:#fff!important;border-radius:20px;color:#000}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-entry{padding:14px 16px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-entry b,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc .nm,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-h b{color:#000}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-entry .s,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc .eb,
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc .ac{color:#6B6B6B}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-miss{color:#D0323B!important}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc{min-height:132px;padding:17px 17px 19px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-mc .ico{width:35px;height:35px;background:#F3F4F4;color:#000;margin-bottom:17px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-entry>svg{color:#6B6B6B;opacity:1}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-empty{padding:28px 16px 32px;gap:8px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-empty .ico{width:44px;height:44px;background:#EEEEEE;color:#6B6B6B}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-empty b{color:#000;font-weight:700}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-bar,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-bar,
    .screen[data-page="publish-map"] .topic-template-fabu-bar{margin-top:auto;background:#F3F4F4;padding-bottom:22px}
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-bar,
    .screen[data-page="publish-map"] .topic-template-fabu-bar{background:#F4EFE6}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-tab,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-tab,
    .screen[data-page="publish-map"] .topic-template-fabu-tab{color:#6B6B6B}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-tab.on,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-tab.on,
    .screen[data-page="publish-map"] .topic-template-fabu-tab.on{color:#000}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-tab i,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-tab i,
    .screen[data-page="publish-map"] .topic-template-fabu-tab i{width:4px;height:4px;border-radius:2px}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-tab.on i,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-tab.on i,
    .screen[data-page="publish-map"] .topic-template-fabu-tab.on i{background:#000}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-bar .btn.secondary,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-bar .btn.secondary,
    .screen[data-page="publish-map"] .topic-template-fabu-bar .btn.secondary{background:#EEEEEE;color:#000;border:0}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-bar .btn.primary,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-bar .btn.primary,
    .screen[data-page="publish-map"] .topic-template-fabu-bar .btn.primary{background:#000;color:#fff}
    .screen[data-page="publish-topic"]:has(.is-hub) .topic-template-fabu-bar .btn,
    .screen[data-page="publish-topic"]:has(.is-map) .topic-template-fabu-bar .btn,
    .screen[data-page="publish-map"] .topic-template-fabu-bar .btn{height:44px;border-radius:999px}
  `);

  /* ---------------- small builders ---------------- */
  const act = (name, extra) => ` data-ttact="${name}"` + Object.entries(extra || {}).map(([k, v]) => ` data-${k}="${esc(v)}"`).join('');
  const ib = (icon, name, extra, label, cls, disabled) => `<button class="topic-template-fabu-ib${cls ? ' ' + cls : ''}"${act(name, extra)} aria-label="${esc(label)}"${disabled ? ' disabled' : ''}>${I(icon, 15)}</button>`;
  const toggle = (on, name, extra, label) => `<button class="toggle${on ? ' on' : ''}"${act(name, extra)} aria-label="${esc(label)}" aria-pressed="${on ? 'true' : 'false'}"></button>`;
  const stepper = (val, name, extra, fmt) => `<div class="stepper"><button${act(name, Object.assign({ d: -1 }, extra))} aria-label="减少">−</button><span class="num" style="min-width:58px;display:grid;place-items:center;font-size:15px">${esc(fmt ? fmt(val) : val)}</span><button${act(name, Object.assign({ d: 1 }, extra))} aria-label="增加">+</button></div>`;
  const ins = (S, id) => (S.flash === id ? ' topic-template-insert' : '');
  const row = (o) => `<div class="topic-template-fabu-row${o.static ? ' static' : ''}"${o.on || ''}>${o.icon ? `<span class="ri">${I(o.icon, 16)}</span>` : ''}<span class="rk">${o.k}${o.sub ? `<small>${esc(o.sub)}</small>` : ''}</span>${o.v != null ? `<span class="rv${o.set ? ' set' : ''}">${esc(o.v)}</span>` : ''}${o.right || ''}${o.chev === false ? '' : I('chev', 13)}</div>`;

  /* ---------------- page 1 · 创作 ---------------- */
  function saveLabel(S, state) {
    if (state === 'draft' || S.saved === 'saved') return `<span class="topic-template-fabu-save ${state === 'draft' ? 'draft' : 'ok'}">${state === 'draft' ? '草稿 · 已存云端' : '已存云端'}</span>`;
    if (S.saved === 'local') return '<span class="topic-template-fabu-save">已存本机</span>';
    return '';
  }
  function mapNodes(S) {
    const out = [];
    S.chapters.forEach((c, ci) => c.nodes.forEach((n, ni) => out.push({ n, ci, ni })));
    const N = Math.max(1, out.length - 1);
    out.forEach((x, i) => { if (x.n.mx == null) { const h = (x.n.name.charCodeAt(0) * 37 + i * 53) % 9; x.n.mx = (i % 2 ? 68 : 30) + h - 4; x.n.my = 22 + (i / N) * 50; } }); // a meandering route from top to bottom
    return out;
  }
  function mapPanel(S, lock) {
    const nodes = [];
    S.chapters.forEach((c, ci) => c.nodes.forEach((n, ni) => nodes.push({ n, ci, ni })));
    if (!nodes.length) return `<div class="topic-template-fabu-map"><div class="none">还没有节点，先在下方创建章节</div></div>`;
    const pos = nodes.map((x, i) => { const h = (x.n.name.charCodeAt(0) * 37 + i * 53) % 100; return [12 + ((i * 71 + h) % 76), 22 + ((h * 3 + i * 29) % 66)]; });
    const path = pos.map((p, i) => (i ? 'L' : 'M') + p[0] * 3.7 + ' ' + p[1] * 2.5).join(' ');
    return `<div class="topic-template-fabu-map"><svg class="r" viewBox="0 0 370 250" preserveAspectRatio="none"><path d="M-10 190 C80 150 140 210 220 160 S330 90 390 110" stroke="#1d3a55" stroke-width="18" fill="none"/><path d="${path}" stroke="rgba(255,255,255,.55)" stroke-width="2" stroke-dasharray="5 5" fill="none"/></svg>${nodes.map((x, i) => `<button class="topic-template-fabu-pin" style="left:${pos[i][0]}%;top:${pos[i][1]}%"${lock ? A({ dialog: LOCK_DIALOG }) : act('node-edit', { ci: x.ci, ni: x.ni })} aria-label="编辑节点 ${esc(x.n.name)}"><b style="background:${FACE[x.ci % FACE.length]}">${i + 1}</b><span>${esc(x.n.name)}</span></button>`).join('')}</div>`;
  }
  function chapterCard(S, c, ci, lock) {
    const L = (name, extra) => (lock ? A({ dialog: LOCK_DIALOG }) : act(name, extra));
    const storyDone = !!(c.story && c.story.trim());
    const games = c.nodes.filter((n) => n.gameId).length;
    const nodes = c.nodes.map((n, ni) => {
      const g = D.findGame(n.gameId);
      return `<div class="topic-template-fabu-node${ins(S, n.id)}" data-fabu-node="${n.id}" data-dnd-slot="${ni}"${lock ? '' : ' data-dnd-grab'}>
        <button class="topic-template-fabu-num"${act('node-edit', { ci, ni })} aria-label="第 ${ni + 1} 个节点">${ni + 1}</button>
        <button class="topic-template-fabu-thumb" style="background-image:url(${g.cover})"${act('node-edit', { ci, ni })} aria-label="更换节点照片"></button>
        <div class="topic-template-fabu-loc"${act('loc-direct', { ci, ni })} role="button" aria-label="选择地点"><b>${esc(n.name || '添加地点')}</b><span>${esc(n.addr || '选择地点')} · ${esc(g.title)}</span></div>
        <button class="topic-template-fabu-ib"${act('node-edit', { ci, ni })} aria-label="编辑节点 ${esc(n.name)}">${I('ellipsis', 15)}</button>
      </div>`;
    }).join('');
    return `<div class="topic-template-fabu-ch${ins(S, c.id)}" data-fabu-ch="${c.id}" data-dnd-slot="${ci}"${lock ? '' : ' data-dnd-grab'}>
      <div class="topic-template-fabu-chhd">
        <div class="t"${act('story-open', { ci })} role="button" aria-label="编辑${esc(chTitle(c, ci))}故事流"><b>${esc(chTitle(c, ci))}</b>${c.ending ? '<span class="topic-template-fabu-tag warn">结局</span>' : ''}${I('chev', 13)}</div>
      </div>
      ${S.mode === 2 ? `<div class="tiny faint" style="margin-top:4px">${S.merchantOpen ? '已开放承接 · 咖啡 · 4 家可承接' : '未开放商家承接'}</div>` : ''}
      <div class="topic-template-fabu-tags">
        <span class="topic-template-fabu-tag ${storyDone ? 'ok' : 'bad'}">${I(storyDone ? 'check' : 'warn', 11)}${storyDone ? '剧情已写' : '缺剧情'}</span>
        <span class="topic-template-fabu-tag">${c.nodes.length} 节点</span>
        ${c.nodes.length ? `<span class="topic-template-fabu-tag">玩法 ${games}/${c.nodes.length}</span>` : ''}
        ${c.reward ? `<span class="topic-template-fabu-tag">${I('gift', 11)}${esc(c.reward)}</span>` : ''}
      </div>
      <div data-dnd="node:${ci}">${nodes}</div>
      <div class="topic-template-fabu-acts">
        ${S.mode === 1 ? `<button class="btn primary"${act('story-open', { ci })}>编辑故事流</button>` : ''}
        <button class="btn secondary"${act('ch-edit', { ci })}>编辑章节</button>
        <button class="btn ${S.mode === 1 ? 'secondary' : 'primary'}"${L('node-new', { ci })}>${I('plus', 15)}创建节点</button>
      </div>
    </div>`;
  }
  function page1(S, mode, state, lock) {
    if (S.view === 'map') return '<div class="topic-template-fabu-mapblank is-map fabu-hero" role="img" aria-label="地图"></div>';
    const dm = detailMissing(S);
    const tm = ticketMissing(S);
    const L = (name, extra) => (lock ? A({ dialog: LOCK_DIALOG }) : act(name, extra));
    const chapters = S.chapters.length
      ? `<div data-dnd="ch">${S.chapters.map((c, i) => chapterCard(S, c, i, lock)).join('')}</div>` + `<div class="topic-template-fabu-adds"><button class="topic-template-fabu-pill"${L('ch-new')}>${I('plus', 16)}添加章节</button>${S.mode === 1 ? `<button class="topic-template-fabu-pill"${L('ch-new', { opening: 1 })}>${I('plus', 16)}${S.chapters.some((c) => c.opening) ? '编辑序章' : '添加序章'}</button>` : ''}</div>`
      : `<div class="topic-template-fabu-empty"><span class="ico">${I('pin', 24)}</span><b>还没有章节</b></div>`;
    const pending = (S.pending || []).length ? `<div class="topic-template-fabu-h"><b>待编排</b><span class="small faint">${S.pending.length} 个素材</span></div><div class="topic-template-fabu-group topic-template-fabu-pend">${(S.pending || []).map((m) => row({ icon: 'fabu-photo', k: esc(m.name || '未命名素材'), v: '未入章', on: act('mat-del', { id: m.id }) })).join('')}</div>` : '';
    const resave = S.needsResave ? `<div class="banner info">${I('info', 16)}<span style="flex:1">「外滩信号塔」要重新打开玩法，点一次保存，才能和这一章的设置一起用</span></div>` : '';
    return `<div class="topic-template-fabu is-hub fabu-hero">${resave}
      <div class="topic-template-fabu-title" id="fabu-name"><i aria-hidden="true">*</i><textarea rows="1" maxlength="30" placeholder="未命名主题" data-ttin="S.name" aria-label="主题名称">${esc(S.name)}</textarea>${saveLabel(S, state)}</div>
      <div class="topic-template-fabu-entry" data-sheet="detail" data-full role="button" aria-label="打开主题详情"><div class="m"><b>主题详情</b><span class="s${dm.length ? ' topic-template-fabu-miss' : ''}" data-ttlive="detailSum">${dm.length ? '* 还有 ' + dm.length + ' 项未填' : '已填完'}</span></div>${I('chev', 15)}</div>
      <div class="topic-template-fabu-mcs">
        <button class="topic-template-fabu-mc"${act('mode-open')} aria-label="切换创作模式"><span class="ico">${I(S.mode === 2 ? 'compass' : 'flag', 18)}</span><span class="eb">模式</span><span class="nm">${S.mode === 2 ? '自由探索' : '城市定向'}</span><span class="ac">切换${I('chev', 11)}</span></button>
        <button class="topic-template-fabu-mc" data-state="step3" aria-label="编辑票务设置"><span class="ico">${I('ticket', 18)}</span><span class="eb">票务</span><span class="nm">票务设置</span>${tm.total ? `<span class="ac topic-template-fabu-miss">* ${P.lang && P.lang() === 'en' ? `${tm.total} item${tm.total === 1 ? '' : 's'} to fill in` : `还有 ${tm.total} 项未填`}</span>` : `<span class="ac">编辑${I('chev', 11)}</span>`}</button>
      </div>
      ${S.mode === 1 ? `<div class="topic-template-fabu-entry"><div class="m" data-sheet="cast" role="button" aria-label="打开角色"><b>角色</b>${S.cast.length ? `<div class="topic-template-fabu-faces">${S.cast.slice(0, 4).map((r) => `<span class="topic-template-fabu-face" style="background:${r.color}">${esc((r.name || '?').slice(0, 1))}</span>`).join('')}<span class="n">${S.cast.length} 位${S.castOn ? '' : ' · 已隐藏'}</span></div>` : ''}</div>${toggle(S.castOn, 'tog', { k: 'castOn' }, '角色')}</div>` : ''}
      ${pending}
      <div class="topic-template-fabu-h"><b>章节</b>${S.chapters.length ? `<span class="small faint">${S.chapters.length} 章 · ${S.chapters.reduce((n, c) => n + c.nodes.length, 0)} 个节点</span>` : ''}</div>
      <div data-fabu-chapters>${chapters}</div>
    </div>`;
  }

  /* ---------------- page 2 · 票务设置 (step3) ---------------- */
  function page2(S, mode, state, lock) {
    const tm = ticketMissing(S);
    const L = (name, extra) => (lock ? A({ dialog: LOCK_DIALOG }) : act(name, extra));
    const miss = (n, k) => (n ? `<button class="m"${act('scroll', { to: k })} aria-label="还有 ${n} 项未填，去填写">* ${P.lang && P.lang() === 'en' ? `${n} item${n === 1 ? '' : 's'} to fill in` : `还有 ${n} 项未填`}</button>` : '');
    const drow = (key, label, icon) => row({ icon, k: `${label}<em> *</em>`, v: fmtDate(S.dates[key]), set: !!S.dates[key], on: L('date-open', { target: key }) });
    const tickets = S.tickets.map((t, i) => `<div class="topic-template-fabu-tk${ins(S, t.id)}" data-fabu-tk="${t.id}">
        <div class="between"><div style="min-width:0"><b>${esc(t.name || '未命名票种')}</b><div class="s">${money(t.price)} · ${S.mode === 1 ? '城市定向' : '自由探索'} · ${t.stock} 张${t.child ? ' · 1 大 1 小' : ''}</div></div><button class="btn secondary small"${act('tk-edit', { i })}>编辑</button></div>
        <div class="ln"><span class="small muted">票价</span>${lock ? `<button class="btn secondary small"${A({ dialog: LOCK_DIALOG })}>${money(t.price)} ${I('lock', 12)}</button>` : stepper(t.price, 'tk-price-row', { i }, money)}</div>
      </div>`).join('');
    return `<div class="topic-template-fabu">
      <div class="lt">票务设置</div>
      <div class="topic-template-fabu-sh" id="fabu-dates"><b>档期</b>${miss(tm.dates, 'fabu-dates')}</div>
      <div class="topic-template-fabu-group">${drow('start', '开始日期', 'calendar')}${drow('end', '结束日期', 'calendar')}${S.merchantOpen ? drow('recruit', '招商截止日期', 'clock') : ''}</div>
      <div class="topic-template-fabu-sh"><b>商家招商</b></div>
      <div class="topic-template-fabu-group">${row({ icon: 'store', k: '开放给商家承接', right: toggle(S.merchantOpen, 'tog', { k: 'merchantOpen' }, '开放给商家承接'), chev: false, static: true })}${row({ icon: 'info', k: '<small style="margin:0;font-size:13px">开放招商需要俱乐部主理人身份，发布时会再核一次</small>', on: A({ push: 'topic-merchant-info' }) })}</div>
      <div class="topic-template-fabu-sh"><b>俱乐部承接</b></div>
      <div class="topic-template-fabu-group">${row({ icon: 'people', k: '邀请俱乐部带队', right: toggle(S.clubInvite, 'tog', { k: 'clubInvite' }, '邀请俱乐部带队'), chev: false, static: true })}</div>
      <div class="topic-template-fabu-sh"><b>玩家组队</b></div>
      <div class="topic-template-fabu-group">${row({ icon: 'people', k: '支持组队', right: toggle(S.teamOn, 'tog', { k: 'teamOn' }, '支持组队'), chev: false, static: true })}
        ${S.teamOn ? row({ icon: 'clock', k: '入口时机', right: `<div class="topic-template-fabu-segx" style="width:140px">${['报名时', '报名后'].map((t, i) => `<button class="${S.teamWhen === i ? 'on' : ''}"${act('set', { k: 'teamWhen', v: i })}>${t}</button>`).join('')}</div>`, chev: false, static: true }) + row({ icon: 'person', k: '队伍人数上限', right: stepper(S.teamMax, 'team-max', {}, (v) => v + ' 人'), chev: false, static: true }) : ''}
      </div>
      <div class="topic-template-fabu-sh" id="fabu-tickets"><b>票务</b>${miss(tm.tickets, 'fabu-tickets')}</div>
      <div class="topic-template-fabu-group">${tickets}<div class="topic-template-fabu-add"${S.tickets.length ? '' : ' style="border-top:0"'}><button class="btn primary"${L('tk-new')}>${I('plus', 15)}${S.tickets.length ? '添加新票种' : '添加票种'}</button><button class="btn secondary"${L('tk-new', { child: 1 })}>亲子票（1 大 1 小）</button></div></div>
      <div class="topic-template-fabu-sh" id="fabu-identity"><b>发布者实名</b>${miss(tm.identity, 'fabu-identity')}</div>
      <div class="topic-template-fabu-group" style="padding:14px 16px;display:flex;flex-direction:column;gap:10px">
        <label class="topic-template-fabu-lbl" style="margin:0">真实姓名</label><input class="topic-template-fabu-in" placeholder="与身份证一致" data-ttin="S.realName" value="${esc(S.realName)}" aria-label="真实姓名">
        <label class="topic-template-fabu-lbl" style="margin:0">身份证号</label><input class="topic-template-fabu-in" placeholder="18 位" maxlength="18" data-ttin="S.idNo" value="${esc(S.idNo)}" aria-label="身份证号">
      </div>
      <div class="group-foot"><button class="btn secondary small"${A({ dialog: { title: '修改实名', msg: '修改实名请联系客服，工作日 10:00–19:00 在线。', ok: '联系客服', then: { toast: '已为你接入客服' } } })}>修改实名请联系客服</button></div>
    </div>`;
  }

  /* ---------------- bottom bar ---------------- */
  function bottomBar(S, mode, state, page) {
    if (page === 2) return `<div class="topic-template-fabu-bar"><div class="tabs"><button class="topic-template-fabu-tab" data-state="normal" aria-label="回到创作">${I('back', 22)}</button></div><button class="btn primary"${act('preview')} aria-label="预览主题，填完后可发布">预览 ${I('chev', 14)}</button></div>`;
    const tabs = `<div class="tabs"><button class="topic-template-fabu-tab${S.view === 'list' ? ' on' : ''}"${act('view-mode', { v: 'list' })} aria-label="内容">${I('fabu-list', 22)}<i></i></button><button class="topic-template-fabu-tab${S.view === 'map' ? ' on' : ''}"${act('view-mode', { v: 'map' })} aria-label="地图">${I('map', 20)}<i></i></button></div>`;
    const draft = mode === 'edit' ? `<button class="btn secondary"${act('save-edit')}>保存修改</button>` : `<button class="btn secondary"${act('save-draft')} aria-label="保存草稿到云端，不发布">保存草稿</button>`;
    return `<div class="topic-template-fabu-bar">${tabs}${draft}<button class="btn primary" data-state="step3" aria-label="下一步：票务设置">下一步 ${I('chev', 14)}</button></div>`;
  }
  function undoBar(S) {
    return S.undo ? `<div class="topic-template-fabu-undo"><span>${esc(S.undo.label)}</span><button class="btn secondary small"${act('undo')}>撤销</button></div>` : '';
  }

  /* ---------------- story editor (step2 content) ---------------- */
  function storyHtml(S, ci, inline) {
    const c = S.chapters[ci];
    if (!c) return '';
    // owner review 5: text sits straight on the background (no card), everything else is a card you long-press to drag;
    // drag to the bottom to delete. No ↑/↓/✕ buttons.
    const blocks = c.blocks.map((b, bi) => {
      if (b.type === 'text') return `<div class="tt5-tx${ins(S, b.k)}" data-dnd-slot="${bi}" style="display:flex;align-items:flex-start;gap:6px"><textarea class="tt5-auto" rows="1" placeholder="${bi === 0 ? '开始撰写…' : '继续写…'}" data-ttin="blk.text" data-ci="${ci}" data-bi="${bi}" aria-label="段落" style="flex:1">${esc(b.text)}</textarea><button class="topic-template-fabu-ib del"${act('text-del', { ci, bi })} aria-label="删除这段文字">${I('xmark', 14)}</button></div>`;
      let body = '';
      if (b.type === 'divider') body = '<div class="dv" aria-label="分割线"></div>';
      else if (b.type === 'image') body = `<div class="im" style="background-image:url(${COVERS[(b.img || 0) % COVERS.length]})" role="img" aria-label="图片"></div><textarea class="tt5-auto cap" rows="1" placeholder="图片说明（选填）" data-ttin="blk.text" data-ci="${ci}" data-bi="${bi}" aria-label="图片说明">${esc(b.text || '')}</textarea>`;
      else if (b.type === 'audio') body = `<div class="au"><button class="pl"${act('blk-audio', { ci, bi })} aria-label="${b.playing ? '暂停' : '预听音频'}">${I(b.playing ? 'pause' : 'play', 15)}</button><div class="wv" aria-hidden="true">${Array.from({ length: 28 }, (_, i) => `<i style="height:${6 + ((i * 37) % 19)}px"></i>`).join('')}</div><span class="tm">0:32</span></div><div class="nm">${esc(b.text || '音频片段')}</div>`;
      else if (b.type === 'branch') body = `<div class="q">${esc(b.text || '写一个问题')}</div><div class="ops"><span>往钟楼走</span><span>先去音乐厅</span></div>`;
      else if (b.type === 'game') {
        const n = c.nodes.find((x) => x.name === b.node) || c.nodes[0];
        const g = n ? D.findGame(n.gameId) : D.games[0];
        body = `<div class="gm"${n ? act('node-edit', { ci, ni: c.nodes.indexOf(n) }) : act('node-new', { ci })} role="button" aria-label="编辑节点"><img src="${g.cover}" alt=""><div><b>${esc(n ? n.name : '未命名')}</b><span>${esc(g.title)} · 计入完成</span></div>${I('chev', 13)}</div>`;
      }
      const label = { divider: '分割线', image: '图片', audio: '音频', branch: '分支任务', game: '玩法节点' }[b.type];
      return `<div class="tt5-bk t-${b.type}${ins(S, b.k)}" data-dnd-slot="${bi}" data-dnd-grab aria-roledescription="可拖动" aria-label="${label}，长按拖动排序，拖到底部删除"><div class="lb">${label}</div>${body}</div>`;
    }).join('');
    return `<div class="topic-template-fabu-storyw tt5-story">
      <div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own${inline ? ' data-state="normal"' : act('story-done')} aria-label="关闭">${I('xmark', 17)}</button><b>${esc(chTitle(c, ci))}</b><button class="tt-gc"${inline ? ' data-state="normal"' : act('story-done')} aria-label="完成">${I('check', 18)}</button></div>
      <div class="tt5-meta"><span><em>草稿</em> · ${S.saved === 'saved' ? '已存云端' : '已存本机'}</span><button class="tt5-pv"${act('preview')}>${I('eye', 15)}预览</button></div>
      <div class="topic-template-fabu-addbar tt5-add">${STORY_ADD.map(([k, l, ic]) => `<button${act(k === 'image' ? 'img-pick' : 'blk-add', { ci, type: k })} aria-label="添加${l}">${I(ic, 20)}${l}</button>`).join('')}</div>
      <button class="tt5-cover" style="${c.cover != null ? `background-image:url(${COVERS[c.cover % COVERS.length]})` : ''}"${act('ch-cover', { ci })} aria-label="${c.cover != null ? '更换封面' : '添加封面'}">${c.cover != null ? '' : `<span>${I('fabu-photo', 18)}添加封面</span>`}<em>章节开始</em></button>
      <input class="tt5-title" placeholder="章节名称" maxlength="30" data-ttin="ch-live.title" data-ci="${ci}" value="${esc(c.title)}" aria-label="章节名称">
      <textarea class="tt5-auto tt5-lead" rows="1" placeholder="开场白：玩家进入本章先看到的话" maxlength="500" data-ttin="ch-live.story" data-ci="${ci}" aria-label="开场白">${esc(c.story)}</textarea>
      <div class="tt5-blocks" data-dnd="blk:${ci}">${blocks}</div>
      <button class="tt5-more"${act('blk-add', { ci, type: 'text' })}>${I('plus', 15)}在文末继续写</button>
      <div class="tt5-end"><span>章节结束</span><textarea class="tt5-auto" rows="1" placeholder="结语：本章完成时弹窗里的话" data-ttin="ch-live.outro" data-ci="${ci}" aria-label="结语">${esc(c.outro)}</textarea></div>
      <p class="tt5-hint">${I('info', 13)} 长按图片、音频、玩法、分支或分割线可拖动排序，拖到底部删除</p>
    </div>`;
  }

  /* ---------------- preview (player view + publish check) ---------------- */
  function previewHtml(S, mode) {
    const iss = issues(S);
    const lk = S.look;
    const minPrice = S.tickets.length ? Math.min.apply(null, S.tickets.map((t) => t.price)) : 0;
    return `<div class="topic-template-fabu-pv">
      <div class="topic-template-fabu-pvtop"><span style="width:44px"></span><span class="small faint">玩家看到的样子</span><button class="btn primary"${act('publish')}${iss.length ? ' aria-disabled="true" style="opacity:.55"' : ''}>${mode === 'edit' ? '保存修改' : '发布'}</button></div>
      <div class="topic-template-fabu-pvhero" style="${S.coverV ? `background-image:url(${S.coverV})` : ''}">${S.coverV ? '' : I('fabu-photo', 40)}<div class="c"><b>${esc(S.name || '未命名主题')}</b><div class="m"><span class="topic-template-pill">${S.mode === 2 ? '自由探索' : '城市定向'}</span>${S.cats.map((k) => `<span class="topic-template-pill">${esc(catName(k))}</span>`).join('')}${S.chapters.length ? `<span class="topic-template-pill">${S.chapters.reduce((n, c) => n + c.nodes.length, 0)} 个节点</span>` : ''}</div></div></div>
      ${iss.length ? `<div class="topic-template-fabu-issues">${iss.map((x) => `<div class="topic-template-fabu-issue"${act('goissue', { k: x.k })} role="button" aria-label="${esc(x.label)}，去修改"><span class="s">*</span><span class="t">${esc(x.label)}<small>${esc(x.where)}</small></span><span class="g">去修改</span>${I('chev', 12)}</div>`).join('')}</div>` : ''}
      ${S.desc ? `<div class="topic-template-fabu-pvdesc">${esc(S.desc)}</div>` : ''}
      ${S.tickets.length ? `<div class="topic-template-fabu-sh"><b>票务</b></div><div class="topic-template-fabu-group">${S.tickets.map((t) => row({ k: esc(t.name || '未命名票种'), v: money(t.price) + ' · ' + t.stock + ' 张', on: act('goissue', { k: 'tickets' }) })).join('')}${row({ k: '档期', v: S.dates.start ? fmtDate(S.dates.start) + ' – ' + fmtDate(S.dates.end) : '未设置', on: act('goissue', { k: 'dates' }) })}</div>` : ''}
      <div class="topic-template-fabu-sh"><b>主题设置</b></div>
      <div class="topic-template-fabu-group">
        ${row({ icon: 'doc', k: '主题详情', v: detailMissing(S).length ? '还有 ' + detailMissing(S).length + ' 项未填' : '已填完', on: A({ sheet: 'detail', full: '' }) })}
        ${row({ icon: S.mode === 2 ? 'compass' : 'flag', k: '模式', v: S.mode === 2 ? '自由探索' : '城市定向', on: act('mode-open') })}
        ${S.mode === 1 ? row({ icon: 'person', k: '角色', v: S.castOn ? S.cast.length + ' 位' : '已隐藏', on: A({ sheet: 'cast' }) }) : ''}
      </div>
      <div class="topic-template-fabu-sh"><b>发布后的合作</b></div>
      <div class="topic-template-fabu-group">${row({ icon: 'store', k: '开放给商家承接', right: toggle(S.merchantOpen, 'tog', { k: 'merchantOpen', resheet: 'preview' }, '开放给商家承接'), chev: false, static: true })}${row({ icon: 'people', k: '邀请俱乐部带队', right: toggle(S.clubInvite, 'tog', { k: 'clubInvite', resheet: 'preview' }, '邀请俱乐部带队'), chev: false, static: true })}${row({ icon: 'lock', k: '内容安全检查', sub: '发布时自动进行', right: '<span class="small faint">必须</span>', chev: false, static: true })}</div>
      <div class="topic-template-fabu-sh"><b>画面风格</b></div>
      <div class="topic-template-fabu-look" style="background:${STYLE_BG[lk.style]};color:${lk.style === 'PAPER' ? '#2a2418' : '#fff'}" data-sheet="look" role="button" aria-label="画面风格，去修改"><b>${esc((STYLES.find((s) => s[0] === lk.style) || STYLES[0])[1])} · ${esc(PALETTES[lk.palette][0])}</b><i style="background:${PALETTES[lk.palette][1]}"></i></div>
      ${S.chapters.length ? `<div class="topic-template-fabu-sh"><b>剧情</b></div><div class="topic-template-fabu-group">${S.chapters.map((c, i) => row({ icon: null, k: `<span class="small faint" style="margin-right:8px">${i + 1}</span>${esc(chTitle(c, i))}`, v: c.nodes.length + ' 站', on: act('read', { ci: i }) })).join('')}<div style="padding:10px 16px"><button class="btn secondary" style="height:40px"${act('read', { ci: 0 })}>阅读剧情</button></div></div>` : ''}
      <div class="topic-template-fabu-sh"><b>通关勋章</b></div>
      <div class="topic-template-fabu-group">${row({ icon: 'medal', k: esc((S.name || '未命名主题') + ' · 通关'), sub: S.passRule === 'all' ? '完成全部节点即通关' : '完成大部分节点即通关', on: A({ sheet: 'detail', full: '' }) })}</div>
      <div class="topic-template-fabu-pvbuy"><span class="p">${money(minPrice)}${S.tickets.length > 1 ? '<small> 起</small>' : ''}</span><button class="btn primary" data-toast="预览中，玩家在这里报名购票">立即报名</button></div>
    </div>`;
  }

  /* ---------------- banners per state ---------------- */
  const PUB_RESULTS = {
    'published-ok': { kind: 'ok', title: '城市路线已发布', sub: '接下来去招商家承接节点、找俱乐部带团。' },
    'published-fe': { kind: 'ok', title: '自由探索已发布', sub: '路线已进入你的项目列表。' },
    'merchant-ok': { kind: 'ok', title: '城市路线已发布', sub: '路线已进入你的项目列表。' },
    'publish-unknown': { kind: 'err', title: '发布结果待确认', sub: '请先确认项目列表' },
    'save-unknown': { kind: 'wait', title: '保存结果待确认', sub: '原保存输入和当前修改均已保留，请再次核对', why: '草稿仍在本机' },
    'save-kept': { kind: 'wait', title: '保存结果待确认', sub: '草稿已存本机，可重试', why: '草稿仍在本机' },
    'draft-recheck': { kind: 'ok', title: '已核对上次保存，请再点发布', sub: '已存草稿，可在「我的项目」继续编辑' },
    'draft-fail': { kind: 'err', title: '草稿还没有保存到云端', sub: '修改后重试', why: '草稿仍在本机' },
    'rejected-unsaved': { kind: 'err', title: '审核未通过，修改尚未保存', sub: '内容仍保留，可以修改后重新提交。' },
    'saved-cloud': { kind: 'ok', title: '草稿已保存到云端', sub: '已存草稿，可在「我的项目」继续编辑' },
    'edit-published': { kind: 'ok', title: '已发布', sub: '这份主题的改动已经发布。' },
    'edit-local': { kind: 'ok', title: '已发布', sub: '已发布提交时的版本；后续修改仍在本机，请继续编辑后另行保存。' },
  };
  const PUB_POPS = {
    'draft-conflict': { title: '另一端草稿已更新', msg: '其他设备上的草稿已更新，是否用本机草稿覆盖？', ok: '使用本地草稿', cancel: '使用已保存版本' },
    'resume-unknown': { title: '上次发布结果待确认', msg: '是否保留本机草稿，或使用当前已保存版本？', ok: '使用本地草稿', cancel: '使用已保存版本' },
    'exit-blocked': { title: '草稿还没有保存', msg: '本机存储空间可能不足，直接返回会丢失本次修改。', ok: '仍要返回', cancel: '继续编辑' },
    resave: { title: '还差一步', msg: '「外滩信号塔」要重新打开玩法，点一次保存，才能和这一章的设置一起用', ok: '知道了', cancel: false },
    remap: { title: '请重新选择章节', msg: '设施1：引用的幕已删除，请重新选择', ok: '知道了', cancel: false },
    onsale: { title: '发布开售', msg: '票价发布后锁定，玩家即可购票。确认发布？', ok: '发布', cancel: '再看看', then: { ttact: 'publish', force: 'onsale' } },
    'publish-warn': { title: '发布前提示', msg: '第2站没有玩法', ok: '继续发布', cancel: '再改改', then: { ttact: 'publish', force: 'go' } },
    'copy-notice': { title: '复制提醒', msg: '复制后需要重新选择：归零挑战需重新选择挑战节点、节点玩法资源绑定', ok: '知道了', cancel: false },
  };
  function resultCard(kind, title, sub, why, actions) {
    const color = kind === 'ok' ? 'rgba(48,209,88,.16);color:#5BE584' : kind === 'wait' ? 'rgba(255,159,10,.16);color:#FFB340' : 'rgba(255,69,58,.16);color:#FF6961';
    const icon = kind === 'ok' ? 'check' : kind === 'wait' ? 'clock' : 'warn';
    return `<div class="topic-template-fabu-result"><span class="ic" style="background:${color}">${I(icon, 20)}</span><div style="flex:1;min-width:0"><b>${esc(title)}</b><p>${esc(sub)}</p>${why ? `<div class="why">${esc(why)}</div>` : ''}${actions ? `<div class="acts">${actions}</div>` : ''}</div></div>`;
  }

  /* ---------------- main renderer (shared) ---------------- */
  function renderEditor(ctx, mode) {
    const { state, params } = ctx;
    const S = getS(mode, params);
    if (state === 'staging' && !(S.pending && S.pending.length)) S.pending = [{ id: 'm1', name: '老照片' }];
    if (state === 'resave') S.needsResave = true;
    const pj = mode === 'edit' ? D.findProject(params.id) : null;
    const wrap = (html) => `<div data-fabu-body>${html}</div>`;
    if (state === 'signed-out') return wrap(`<div class="lt">${mode === 'edit' ? '编辑主题' : '发布主题'}</div>${ui.signedOut({ title: '登录后创建主题', detail: '登录城瘾，创建你的城市路线主题' }).replace('>登录<', '>去登录<')}`);
    if (state === 'no-permission') return wrap(ui.noPermission({ title: '当前请求无法读取主题', detail: '这份主题不属于当前账号，或已被转交给其他主理人', action: { label: '返回我的项目', on: { push: 'my-projects' } } }));
    if (state === 'loading') return wrap(`<div class="gap12" style="margin:6px 16px 0"><div class="sk" style="height:40px;width:60%"></div><div class="sk" style="height:72px"></div><div class="row"><div class="sk" style="height:141px;flex:1"></div><div class="sk" style="height:141px;flex:1"></div></div><div class="sk" style="height:60px"></div><div class="sk" style="height:24px;width:30%;margin-top:10px"></div><div class="sk" style="height:180px"></div><div class="sk" style="height:180px"></div></div>`);
    if (state === 'error') return wrap(`${P.ui.error({ title: '这份主题加载失败', detail: '网络开小差了，内容没有丢失', on: { busy: '', 'busy-then': { state: 'normal' } }, label: '重试' }).replace(/<button[\s\S]*<\/button>/, '')}<div class="topic-template-fabu-bar" style="position:absolute;left:0;right:0;bottom:0"><button class="btn primary grow" data-busy data-busy-then='{"state":"normal"}'>重新加载</button></div>`);
    if (state === 'step2') {
      if (!S.chapters.length) { S.chapters.push(chapterFrom({ id: 'ch', title: '第一章', story: '', nodes: [] })); S.chapters[0].blocks = [{ k: nid('b'), type: 'text', text: '' }]; }
      const ci = Math.min(EDIT.story, S.chapters.length - 1);
      return wrap(`<div class="topic-template-fabu-sheetlike" style="margin:0 6px;border-radius:30px 30px 0 0;background:var(--surface2);padding-top:8px;min-height:760px"><div class="grab"></div>${storyHtml(S, ci, true)}</div>`);
    }
    if (mode === 'edit' && state === 'published') S.locked = true;
    if (mode === 'edit' && ['off-shelf', 'draft'].includes(state)) S.locked = false;
    const lock = mode === 'edit' && !!S.locked && ['published', 'step3', 'normal', 'submitting', 'review'].includes(state);
    const page = state === 'step3' || state === 'failed' ? 2 : 1;
    let top = '';
    let bar = bottomBar(S, mode, state, page);
    if (lock && state !== 'published' && ['normal', 'step3'].includes(state)) top = `<div class="banner">${I('lock', 16)}<span style="flex:1">已过审开卖：日期、章节节点结构、票种与价格已锁定</span><button class="btn secondary small"${A({ dialog: LOCK_DIALOG })}>为什么</button></div>`;
    else if (mode === 'edit' && ['normal', 'step3'].includes(state)) top = `<div class="banner info">${I('info', 16)}<span style="flex:1">正在编辑已发布的「${esc(S.name || pj.title)}」· 保存修改后需重新审核</span></div>`;
    if (state === 'draft') top = `<div class="banner info">${I('check', 16)}<span style="flex:1">草稿已保存到云端，不发布、不送审</span><button class="btn secondary small" data-push="my-projects">我的项目</button></div>`;
    if (state === 'published') top = resultCard('ok', '已上架 · 正在售票', '主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。其余文案与图片的修改可以正常保存。', '', `<button class="btn secondary small" data-push="project-detail" data-params='${JSON.stringify({ id: pj.id })}'>查看项目</button><button class="btn secondary small" data-sheet="share">分享</button>`);
    if (state === 'off-shelf') {
      top = resultCard('err', '已下架', '玩家已无法购买；已售出的票需要先处理退款。修改后可重新提交上架。', '', `<button class="btn primary small" data-busy data-busy-then='{"state":"review"}'>重新上架</button><button class="btn secondary small" data-push="refund">处理退款</button>`);
    }
    if (state === 'review') {
      top = resultCard('wait', '已提交审核', '主题与引用的玩法将一起审核。审核通过后会出现在你的项目里，可以去招商家承接节点、找俱乐部带团。', '', `<button class="btn primary small" data-push="my-projects">查看我的项目</button><button class="btn secondary small" data-sheet="preview" data-full>预览玩家视角</button>`);
      bar = `<div class="topic-template-fabu-bar"><span class="topic-template-fabu-tag warn" style="margin-right:auto">${I('clock', 12)}审核中</span>${mode === 'edit' ? `<button class="btn secondary"${A({ asheet: { title: '撤回后可以继续修改', items: [{ t: '撤回审核', destructive: true, dialog: { title: '撤回这次提交？', msg: '撤回后主题回到草稿，可以修改后重新提交。', ok: '撤回', danger: true, then: { state: 'normal' } } }] } })}>撤回</button>` : `<button class="btn secondary"${A({ dialog: { title: '撤回这次提交？', msg: '撤回后主题回到草稿，可以修改后重新提交。', ok: '撤回', danger: true, then: { state: 'draft' } } })}>撤回</button>`}<button class="btn primary" data-push="my-projects">查看我的项目</button></div>`;
    }
    if (state === 'rejected') {
      const reason = (pj && pj.reason) || D.findProject('pj4').reason;
      top = resultCard('err', '审核未通过', '内容仍保留，可以修改后重新提交。', '原因：' + reason, `<button class="btn secondary small"${act('goissue', { k: 'detail' })}>去修改</button><button class="btn secondary small" data-push="appeal">申诉</button>`);
      bar = `<div class="topic-template-fabu-bar"><button class="btn secondary" data-state="step3">票务设置</button><button class="btn primary grow"${act('publish')}>修改后重新提交</button></div>`;
    }
    if (state === 'failed') {
      top = resultCard('err', '这次还没有发布出去', '修改后重试', '草稿仍在本机', `<button class="btn primary small"${act('retry')} aria-label="重新发布">重试</button>`);
    }
    const pubRes = PUB_RESULTS[state];
    if (pubRes) {
      let why = pubRes.why || '';
      if (state === 'publish-unknown') why = mode === 'edit'
        ? '发布结果暂时无法确认，请到项目列表确认原主题。采用已保存版本前不会再次发布，本地草稿已保留。'
        : '发布结果暂时无法确认，请到项目列表确认。为避免重复创建，当前草稿不会再次发布，内容仍在本机。';
      if (state === 'merchant-ok') why = (S.chapters.length || 2) + ' 个章节';
      top = resultCard(pubRes.kind, pubRes.title, pubRes.sub, why, `<button class="btn secondary small" data-push="my-projects">我的项目</button>`);
    }
    let mask = '';
    if (state === 'submitting') mask = `<div class="topic-template-fabu-mask" role="status"><div class="bx"><span class="topic-template-fabu-spin"></span><b>${mode === 'edit' ? '保存中...' : '发布中...'}</b><p>正在做内容安全检查</p></div></div>`;
    const body = page === 2 ? page2(S, mode, state, lock) : page1(S, mode, state, lock);
    return wrap(mask + top + body + undoBar(S) + bar);
  }

  /* ---------------- sheets ---------------- */
  function makeSheets(mode) {
    const SS = (ctx) => getS(mode, ctx.params);
    return {
      detail: (ctx) => {
        const S = SS(ctx);
        return { full: true, html: `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${I('xmark', 17)}</button><b>主题详情</b><button class="tt-gc"${act('close-re')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-live" data-ttlive="cover" style="${S.coverV ? `background-image:url(${S.coverV})` : ''}"><span class="k">实时预览</span><div class="c"><b data-ttlive="name">${esc(S.name || '未命名主题')}</b><span data-ttlive="desc">${esc(S.desc || '主题描述会显示在这里')}</span></div></div>
          <div class="topic-template-fabu-sbox"><label>主题名称</label><input class="topic-template-fabu-in" maxlength="30" placeholder="未命名主题" data-ttin="S.name" value="${esc(S.name)}"></div>
          <div class="topic-template-fabu-sbox" id="fabu-desc"><label>主题描述 <span class="tiny faint" data-ttlive="descN">${S.desc.length}/200</span></label><textarea class="topic-template-fabu-in" maxlength="200" placeholder="填写主题描述" data-ttin="S.desc">${esc(S.desc)}</textarea></div>
          <div class="topic-template-fabu-sbox"><label>主题类别 <span class="tiny faint">${S.cats.length ? S.cats.map(catName).join('、') : '选择类别'}</span></label><div class="topic-template-fabu-cats">${CATS.map(([k, l]) => `<button class="topic-template-fabu-cat${S.cats.includes(k) ? ' on' : ''}"${act('cat', { k })}><img src="${tt.img('cat/' + k + '.png')}" alt="">${l}</button>`).join('')}</div></div>
          <div class="topic-template-fabu-sbox"><label>竖版封面 <span class="tiny faint">${S.coverV ? '已上传' : '上传 3:4'}</span></label><div class="topic-template-fabu-covers">${S.coverV ? `<button class="topic-template-fabu-cv v on" style="background-image:url(${S.coverV})"${act('cover-v-del')} aria-label="删除竖版封面"><span class="x">${I('xmark', 12)}</span></button>` : ''}<button class="topic-template-fabu-cv v" data-sheet="covers" aria-label="${S.coverV ? '更换竖版封面' : '上传竖版封面'}">${I('plus', 20)}</button></div></div>
          <div class="topic-template-fabu-sbox"><label>横版封面 <span class="tiny faint">上传 16:9</span></label><div class="topic-template-fabu-covers">${S.coversH.map((c, i) => `<button class="topic-template-fabu-cv h" style="background-image:url(${c})"${act('cover-h-del', { i })} aria-label="删除横版封面 ${i + 1}"><span class="x">${I('xmark', 12)}</span></button>`).join('')}<button class="topic-template-fabu-cv h"${act('cover-h-add')} aria-label="${S.coversH.length ? '继续上传横版封面' : '上传横版封面'}">${I('plus', 20)}</button></div></div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">
            ${row({ icon: 'fabu-audio', k: '主题配乐', v: S.audio || '未上传', set: !!S.audio, on: act('audio') })}
            ${row({ icon: 'sparkle', k: '画面风格', v: (STYLES.find((s) => s[0] === S.look.style) || STYLES[0])[1], set: true, on: A({ sheet: 'look' }) })}
            ${row({ icon: 'star', k: '伏笔', v: S.foreshadow || '添加', set: !!S.foreshadow, on: act('foreshadow') })}
            ${row({ icon: 'clock', k: '可玩时段', v: '全天', on: A({ asheet: { title: '可玩时段', items: [{ t: '全天', toast: '可玩时段：全天' }, { t: '仅白天 08:00–18:00', toast: '可玩时段：仅白天' }, { t: '仅夜间 18:00–24:00', toast: '可玩时段：仅夜间' }] } }) })}
          </div>
          <div class="topic-template-fabu-sbox"><label>剧情详情</label><textarea class="topic-template-fabu-in" placeholder="写下这个主题的故事…" data-ttin="S.plot">${esc(S.plot)}</textarea></div>
          <div class="topic-template-fabu-sbox"><label>通关条件</label><div class="topic-template-fabu-segx">${[['all', '完成全部节点'], ['most', '完成大部分节点']].map(([k, l]) => `<button class="${S.passRule === k ? 'on' : ''}"${act('set', { k: 'passRule', v: k, resheet: 'detail' })}>${l}</button>`).join('')}</div></div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">
            ${row({ icon: 'share', k: '发布到创意广场', right: toggle(S.square, 'tog', { k: 'square', resheet: 'detail' }, '发布到创意广场'), chev: false, static: true })}
            ${row({ icon: 'people', k: '归属俱乐部', v: S.club || '未选择', set: !!S.club, on: A({ asheet: { title: '归属俱乐部', items: P.data.clubs.map((c) => ({ t: c.name, ttact: 'set', k: 'club', v: c.name, resheet: 'detail' })).concat([{ t: '去创建俱乐部', push: 'club-create' }]) } }) })}
            ${row({ icon: 'gift', k: '线索与物品', sub: S.saved ? '' : '保存为主题后，才能在这里添加线索与物品。', on: S.saved ? A({ toast: '线索与物品：已有 2 条线索' }) : act('save-draft') })}
          </div>
          <div class="topic-template-fabu-group">${row({ k: '<span style="color:var(--red)">清空本地草稿</span>', chev: false, on: A({ dialog: { title: '清空本地草稿？', msg: '当前未发布的章节和待编排素材都会从本机删除。', ok: '清空', danger: true, then: { ttact: 'clear-draft' } } }) })}</div>` };
      },
      covers: (ctx) => {
        const S = SS(ctx);
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own data-sheet="detail" data-full aria-label="返回">${P.icon('back', 18)}</button><b>选择竖版封面</b><span></span></div><div class="topic-template-fabu-presets" style="margin:0 16px">${COVERS.map((c) => `<button class="topic-template-fabu-cv v${S.coverV === c ? ' on' : ''}" style="width:auto;height:150px;background-image:url(${c})"${act('cover-v', { src: c })} aria-label="选用这张封面"></button>`).join('')}</div><div style="margin:14px 16px 0"><button class="btn secondary"${act('cover-v', { src: COVERS[Math.floor(Math.random() * COVERS.length)] })}>${I('camera', 16)}从相册选择</button></div>`;
      },
      mode: (ctx) => {
        const S = SS(ctx);
        const m = EDIT.mode;
        const opt = (v, icon, t, s) => `<div class="topic-template-fabu-opt${m === v ? ' on' : ''}"${act('mode-pick', { v })} role="button"><span class="ic">${I(icon, 20)}</span><div><b>${t}</b><span>${s}</span></div><span class="ck">${I('check', 18)}</span></div>`;
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${P.icon('xmark', 17)}</button><b>主题模式</b><span></span></div><div class="small muted" style="text-align:center;margin:-4px 16px 14px;font:700 20px var(--sysd);color:var(--ink)">这个主题怎么玩？</div>
          ${opt(1, 'flag', '城市定向', '按章节剧情一站站推进，适合重剧本路线')}${opt(2, 'compass', '自由探索', '先摆点，玩家自由决定顺序，商家可承接')}
          ${S.chapters.length && m !== S.mode ? '<div class="group-foot" style="margin:0 24px 10px">切换模式会保留章节与节点，剧情与玩法设置按新模式重新检查。</div>' : ''}
          <div style="margin:6px 16px 0"><button class="btn primary"${act('mode-use')} aria-label="确认创作模式">使用此模式</button></div>`;
      },
      cast: (ctx) => {
        const S = SS(ctx);
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own${act('close-re')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>角色</b><button class="tt-gc"${act('close-re')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">${row({ icon: 'pencil', k: '玩家起名', sub: '开局时玩家给自己起一个名字', right: toggle(S.castNamed, 'tog', { k: 'castNamed', resheet: 'cast' }, '玩家起名'), chev: false, static: true })}</div>
          <div class="topic-template-fabu-sbox"><label>玩家身份</label><div data-dnd="ident">${S.idents.map((d, i) => `<div class="tt5-ident${ins(S, d.k)}" data-dnd-slot="${i}" data-dnd-grab aria-label="第 ${i + 1} 个身份，长按拖动，拖到底部删除"><span class="gr" aria-hidden="true">${I('grip', 16)}</span><div class="f"><input class="topic-template-fabu-in" placeholder="身份，如：记者" data-ttin="ident.name" data-i="${i}" value="${esc(d.name)}" aria-label="第 ${i + 1} 个身份"><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="一句话：来做什么" data-ttin="ident.note" data-i="${i}" aria-label="第 ${i + 1} 个身份的说明">${esc(d.note)}</textarea></div></div>`).join('')}</div><button class="btn secondary" style="height:44px;font-size:15px;margin-top:4px"${act('ident-add')}>${I('plus', 14)}添加身份</button></div>
          <div class="topic-template-fabu-sbox"><label>角色 <span class="tiny faint">${S.cast.length} 位 · 长按拖动排序</span></label><div data-dnd="role">${S.cast.map((r, i) => `<div class="topic-template-fabu-role tt5-role${ins(S, r.id)}" data-dnd-slot="${i}" data-dnd-grab><span class="topic-template-fabu-face" style="background:${r.color};width:40px;height:40px;margin:0;font-size:15px">${esc((r.name || '?').slice(0, 1))}</span><div class="tx"${act('role-edit', { i })} role="button" aria-label="编辑${esc(r.name)}，长按拖动，拖到底部删除"><b>${esc(r.name || '未命名角色')}</b><span>${esc(r.identity || '还没有身份')}</span></div>${I('chev', 13)}</div>`).join('')}</div><button class="btn secondary" style="height:44px;font-size:15px;margin-top:10px"${act('role-new')}>${I('plus', 14)}添加角色</button></div>`;
      },
      role: () => {
        const r = EDIT.role && EDIT.role.data;
        if (!r) return '<h4>角色</h4>';
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own data-sheet="cast" aria-label="关闭">${P.icon('xmark', 17)}</button><b>${EDIT.role.i < 0 ? '添加角色' : '编辑角色'}</b><button class="tt-gc"${act('role-save')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div style="display:flex;justify-content:center;margin-bottom:12px"><button class="topic-template-fabu-face" style="background:${r.color};width:72px;height:72px;font-size:28px;border:0;margin:0;cursor:pointer"${act('role-color')} aria-label="上传头像">${esc((r.name || '?').slice(0, 1))}</button></div>
          <div class="topic-template-fabu-sbox"><label>名字</label><input class="topic-template-fabu-in" placeholder="苏禾" data-ttin="role.name" value="${esc(r.name)}" aria-label="名字"></div>
          <div class="topic-template-fabu-sbox"><label>一句话身份</label><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="主唱，三年前先走的人" data-ttin="role.identity"  aria-label="一句话身份">${esc(r.identity)}</textarea></div>
          <div class="topic-template-fabu-sbox"><label>声音</label><div class="row"><button class="btn secondary small" data-toast="正在试听：温柔女声">试听</button><button class="btn secondary small" data-toast="录音中，点一下停止">用自己的声音录</button></div></div>
          <div class="topic-template-fabu-sbox"><label>颜色</label><div class="topic-template-fabu-sw">${FACE.map((c, i) => `<button class="${r.color === c ? 'on' : ''}"${act('role-set-color', { c })} aria-label="颜色 ${i + 1}"><i style="background:${c}"></i></button>`).join('')}</div></div>
          <div class="topic-template-fabu-sbox"><label>结局台词</label><div class="topic-template-fabu-stack"><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="你走吧，别回头。" data-ttin="role.low"  aria-label="信任低时的结局台词">${esc(r.low)}</textarea><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="下次再一起唱吧。" data-ttin="role.mid"  aria-label="信任中等时的结局台词">${esc(r.mid)}</textarea><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="谢谢你今晚来了。" data-ttin="role.high"  aria-label="信任高时的结局台词">${esc(r.high)}</textarea></div><div class="tiny faint" style="margin-top:6px">依次为 信任低 / 信任中 / 信任高</div></div>
          ${EDIT.role.i >= 0 ? `<div style="margin:0 16px"><button class="btn danger"${A({ dialog: { title: '删除「' + (r.name || '未命名角色') + '」？', msg: '说过的 2 句对白会变成段落。删除后 5 秒内可以撤销。', ok: '删除', danger: true, then: { ttact: 'role-del', i: EDIT.role.i } } })}>删除角色</button></div>` : ''}`;
      },
      look: (ctx) => {
        const S = SS(ctx);
        const lk = S.look;
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${I('xmark', 17)}</button><b>画面风格</b><button class="tt-gc"${act('close-re')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-look" style="background:${STYLE_BG[lk.style]};color:${lk.style === 'PAPER' ? '#2a2418' : '#fff'};height:120px;cursor:default"><b>永嘉路改名之前叫什么？</b><i style="background:${PALETTES[lk.palette][1]}"></i></div>
          <div class="topic-template-fabu-sbox"><label>一键预设</label><div class="topic-template-fabu-presets">${PRESETS.map(([k, l, st, pi]) => `<button class="topic-template-fabu-preset${lk.preset === k ? ' on' : ''}" style="background:${STYLE_BG[st]};${st === 'PAPER' ? 'color:#2a2418;text-shadow:none' : ''}"${act('look-preset', { k })} aria-label="套用预设${l}"><span style="display:inline-block;width:10px;height:10px;border-radius:5px;background:${PALETTES[pi][1]};margin-right:5px"></span>${l}</button>`).join('')}</div></div>
          <div class="topic-template-fabu-sbox"><label>风格</label><div class="topic-template-fabu-segx">${STYLES.map(([k, l]) => `<button class="${lk.style === k ? 'on' : ''}"${act('look-style', { k })} aria-label="选择${l}风格">${l}</button>`).join('')}</div></div>
          <div class="topic-template-fabu-sbox"><label>配色</label><div class="topic-template-fabu-sw">${PALETTES.map(([l, c], i) => `<button class="${lk.palette === i ? 'on' : ''}"${act('look-pal', { i })} aria-label="配色：${l}"><i style="background:${c}"></i>${l}</button>`).join('')}</div></div>
          <div class="topic-template-fabu-group">${row({ icon: 'gear', k: '高级', sub: '字体、文字动效、转场、天气与时段', on: A({ toast: '高级外观设置：跟随风格' }) })}</div>`;
      },
      chapter: () => {
        const e = EDIT.ch;
        if (!e) return '<h4>章节</h4>';
        const c = e.data;
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${P.icon('xmark', 17)}</button><b>${e.i < 0 ? (c.opening ? '添加序章' : '添加章节') : '编辑章节'}</b><button class="tt-gc"${act('ch-save')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-sbox"><label>章节名称</label><input class="topic-template-fabu-in" placeholder="章节名称" maxlength="30" data-ttin="ch.title" value="${esc(c.title)}"></div>
          <div class="topic-template-fabu-sbox"><label>章节奖励 <span class="tiny faint">选填</span></label><textarea class="topic-template-fabu-in tt5-auto" rows="1" placeholder="选填" data-ttin="ch.reward"  aria-label="章节奖励">${esc(c.reward)}</textarea></div>
          <div class="topic-template-fabu-sbox"><label>章节剧情 <span class="tiny faint">选填</span></label><textarea class="topic-template-fabu-in" placeholder="这一章讲什么？（选填）" data-ttin="ch.story">${esc(c.story)}</textarea></div>
          <div class="topic-template-fabu-sbox"><label>完成要求</label><div class="topic-template-fabu-segx">${[['all', '全部完成'], ['min', '至少完成几站']].map(([k, l]) => `<button class="${c.need === k ? 'on' : ''}"${act('chf-set', { k: 'need', v: k })}>${l}</button>`).join('')}</div>${c.need === 'min' ? `<div class="between" style="margin-top:10px"><span class="small muted">至少完成的站数</span>${stepper(c.min, 'chf-min', {}, (v) => v + ' 站')}</div>` : ''}</div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">
            ${row({ icon: 'person', k: '由工作人员开幕', sub: c.hostUnlock ? '工作人员确认后，队伍才能开始本章' : '本章开始即可进行', right: toggle(c.hostUnlock, 'chf-tog', { k: 'hostUnlock' }, '由工作人员开幕'), chev: false, static: true })}
            ${row({ icon: 'flag', k: '设为结局', right: toggle(c.ending, 'chf-tog', { k: 'ending' }, '设为结局'), chev: false, static: true })}
            ${row({ icon: 'fabu-audio', k: '章节音频', v: c.audio ? '章节音频 · 48″' : '添加音频', set: !!c.audio, on: act('chf-tog', { k: 'audio' }) })}
          </div>
          ${e.i >= 0 ? `<div style="margin:0 16px"><button class="btn danger"${act('ch-del-ask', { ci: e.i })}>删除章节</button></div>` : ''}`;
      },
      node: (ctx) => {
        const e = EDIT.node;
        if (!e) return '<h4>节点</h4>';
        const n = e.data;
        const g = D.findGame(n.gameId);
        const S = SS(ctx);
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${P.icon('xmark', 17)}</button><b>${e.ni < 0 ? '新建节点' : '编辑节点'}</b><button class="tt-gc"${act('node-save')} aria-label="完成">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-sbox"><label>名称</label><input class="topic-template-fabu-in" placeholder="给这个节点起个名字" data-ttin="node.name" value="${esc(n.name)}" aria-label="名称"></div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">
            ${row({ icon: 'pin', k: '地点', v: n.addr || '选择地点', set: !!n.addr, on: A({ sheet: 'loc' }) })}
            ${row({ icon: 'sparkle', k: '玩法', v: n.gameId ? g.title : '选择玩法模板', set: !!n.gameId, on: A({ sheet: 'games' }) })}
          </div>
          ${n.gameId ? `<div class="topic-template-fabu-glist" style="margin:0 16px 12px;background:rgba(255,255,255,.06);border-radius:16px"><div class="g" data-sheet="games" role="button"><img src="${g.cover}" alt=""><div class="tx"><b>${esc(g.title)}</b><span>${esc(g.sub)}</span><span>${g.mins} 分钟 · ${esc(g.people)} · ${esc(g.diff)}</span></div>${I('chev', 13)}</div></div>` : ''}
          <div class="topic-template-fabu-sbox"><label>照片 <span class="tiny faint">${n.photos} / 9</span></label><div class="topic-template-fabu-covers">${Array.from({ length: n.photos }, (_, i) => `<button class="topic-template-fabu-cv" style="width:72px;height:72px;background-image:url(${COVERS[(i + 2) % COVERS.length]})"${act('node-photo-del', { i })} aria-label="删除节点照片 ${i + 1}"><span class="x">${I('xmark', 11)}</span></button>`).join('')}<button class="topic-template-fabu-cv" style="width:72px;height:72px"${act('node-photo-add')} aria-label="添加节点照片">${I('plus', 18)}</button></div></div>
          <div class="topic-template-fabu-sbox"><label>文字说明</label><textarea class="topic-template-fabu-in" placeholder="玩家到这里要观察、寻找或完成什么？" data-ttin="node.desc">${esc(n.desc)}</textarea></div>
          ${S.mode === 2 ? `<div class="topic-template-fabu-sbox"><label>到访方式</label><div class="topic-template-fabu-segx">${VISITS.map((l, i) => `<button class="${n.visit === i ? 'on' : ''}"${act('nodef-set', { k: 'visit', v: i })} aria-label="到访方式选${l}">${l}</button>`).join('')}</div>${n.visit === 0 ? `<div class="between" style="margin-top:10px"><span class="small muted">范围（米）</span>${stepper(n.radius, 'nodef-radius', {}, (v) => v + ' 米')}</div>` : ''}</div>` : ''}
          <div class="topic-template-fabu-group" style="margin-bottom:12px">${row({ icon: 'route', k: '到达与引导', v: '导航到地点', on: A({ toast: '到达后自动打开玩法' }) })}${row({ icon: 'flag', k: '下一站', v: '按顺序', on: A({ asheet: { title: '下一站', items: [{ t: '按顺序', toast: '下一站：按顺序' }, { t: '玩家自选', toast: '下一站：玩家自选' }] } }) })}</div>
          ${e.ni >= 0 ? `<div style="margin:0 16px;display:flex;flex-direction:column;gap:8px"><button class="btn secondary"${act('node-stage-ask', { ci: e.ci, ni: e.ni })}>移到待编排</button><button class="btn danger"${act('node-del-ask', { ci: e.ci, ni: e.ni })}>删除节点</button></div>` : ''}`;
      },
      games: () => {
        const e = EDIT.node;
        const q = EDIT.gameQ.trim();
        const list = D.games.filter((g) => (EDIT.gameTab === 0 || g.uses < 600) && (!q || g.title.includes(q) || g.cat.includes(q)));
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own data-sheet="node" aria-label="返回">${P.icon('back', 18)}</button><b>玩法模板</b><button class="btn secondary small" data-push="template-editor">自己建一个</button></div>
          <div class="topic-template-fabu-segx" style="margin:0 16px 10px">${['公共模板', '我的模板'].map((l, i) => `<button class="${EDIT.gameTab === i ? 'on' : ''}"${act('game-tab', { i })}>${l}</button>`).join('')}</div>
          <div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input placeholder="搜索公共模板" data-ttin="gameq" value="${esc(EDIT.gameQ)}" aria-label="搜索公共模板"></div>
          <div class="topic-template-fabu-glist" data-ttlive="games">${gameList(list, e)}</div>`;
      },
      loc: () => {
        const q = EDIT.locQ.trim();
        const list = PLACES.filter((p) => !q || p.name.includes(q) || p.addr.includes(q));
        const cur = EDIT.node && EDIT.node.data;
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx"${EDIT.node && EDIT.node.direct ? ' data-close' : ' data-sheet="node"'} aria-label="返回">${P.icon('back', 18)}</button><b>选择地点</b><span></span></div>
          <div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input placeholder="搜索地点" data-ttin="locq" value="${esc(EDIT.locQ)}" aria-label="搜索地点"></div>
          <div class="topic-template-fabu-glist" data-ttlive="locs">${locList(list, cur)}</div>`;
      },
      ticket: (ctx) => {
        const e = EDIT.tk;
        if (!e) return '<h4>票种</h4>';
        const t = e.data;
        const S = SS(ctx);
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${P.icon('xmark', 17)}</button><b>${e.i >= 0 ? '编辑票种' : '添加票种'}</b><span></span></div>
          <div class="topic-template-fabu-sbox"><label>票种名称</label><input class="topic-template-fabu-in" placeholder="例如：早鸟票、团体票" data-ttin="tk.name" value="${esc(t.name)}"></div>
          <div class="topic-template-fabu-sbox"><label>票单价格 (¥)</label><div class="between">${stepper(t.price, 'tkf-price', {}, money)}<div class="row" style="gap:6px">${[0, 19, 39, 59].map((v) => `<button class="btn secondary small" style="padding:0 10px"${act('tkf-set', { k: 'price', v })}>${v ? v : '免费'}</button>`).join('')}</div></div></div>
          <div class="topic-template-fabu-sbox"><label>发行数量 (张)</label><div class="between">${stepper(t.stock, 'tkf-stock', {}, (v) => v + ' 张')}<span class="small faint">每次 ±10</span></div><div class="topic-template-fabu-total"><span>满售预计收入</span><b>¥${(t.price * t.stock).toLocaleString('zh-CN')}</b></div></div>
          <div class="topic-template-fabu-group" style="margin-bottom:12px">
            ${row({ icon: 'calendar', k: '售票开始', v: fmtDate(t.saleStart), set: !!t.saleStart, on: act('date-open', { target: 'saleStart' }) })}
            ${row({ icon: 'calendar', k: '售票结束', v: fmtDate(t.saleEnd), set: !!t.saleEnd, on: act('date-open', { target: 'saleEnd' }) })}
            ${row({ icon: 'clock', k: S.mode === 1 ? '集合时间' : '探索有效期', v: S.dates.start ? fmtDate(S.dates.start) : '与主题日期保持一致', on: act('date-open', { target: 'start' }) })}
          </div>
          ${t.child ? `<div class="topic-template-fabu-sbox"><label>儿童年龄 (岁)</label><div class="between"><span class="small muted">最小 / 最大</span><span class="small">3 – 12 岁</span></div></div>` : ''}
          <div class="topic-template-fabu-sbox"><label>退款规则</label><div class="small muted">${S.mode === 2 ? '有效期开始前可全额退款；开始后或已核销不退' : '集合时间前可全额退款；错过集合或已核销不退'}</div></div>
          <div class="topic-template-fabu-sbox"><label>特别提示</label><textarea class="topic-template-fabu-in" placeholder="例如：建议穿着运动鞋，自备饮用水…" data-ttin="tk.note">${esc(t.note)}</textarea></div>
          <div style="margin:0 16px;display:flex;flex-direction:column;gap:10px"><button class="btn primary"${act('tk-save')}>保存票种</button>${e.i >= 0 ? `<button class="btn danger"${A({ dialog: { title: '删除这个票种？', msg: '删除后玩家将看不到这个票种。', ok: '删除', danger: true, then: { ttact: 'tk-del', i: e.i } } })} aria-label="删除这个票种">删除这个票种</button>` : ''}</div>`;
      },
      date: () => {
        const e = EDIT.date;
        if (!e) return '<h4>选择日期</h4>';
        const [y, m] = e.month;
        const first = new Date(y, m - 1, 1).getDay();
        const days = new Date(y, m, 0).getDate();
        const today = new Date(2026, 11, 11);
        const cells = [];
        for (let i = 0; i < first; i++) cells.push('<i></i>');
        for (let d = 1; d <= days; d++) {
          const dt = new Date(y, m - 1, d);
          const past = dt < today;
          const on = e.y === y && e.m === m && e.d === d;
          cells.push(`<button class="${on ? 'on' : ''}${+dt === +today ? ' today' : ''}"${past ? ' disabled' : act('date-day', { y, m, d })}>${d}</button>`);
        }
        const titles = { start: '选择开始时间', end: '选择结束时间', recruit: '招商截止日期', saleStart: '售票开始', saleEnd: '售票结束' };
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own${act('date-cancel')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>${titles[e.target] || '选择时间'}</b><button class="tt-gc"${act('date-ok')} aria-label="确定">${P.icon('check', 18)}</button></div>
          <div class="topic-template-fabu-sbox"><div class="between" style="margin-bottom:8px"><button class="topic-template-fabu-ib"${act('date-month', { d: -1 })} aria-label="上个月">${I('back', 14)}</button><b>${y}年${m}月</b><button class="topic-template-fabu-ib"${act('date-month', { d: 1 })} aria-label="下个月">${I('chev', 14)}</button></div>
          <div class="topic-template-fabu-cal">${(P.lang() === 'en' ? ['S', 'M', 'T', 'W', 'T', 'F', 'S'] : ['日', '一', '二', '三', '四', '五', '六']).map((w) => `<span>${w}</span>`).join('')}${cells.join('')}</div></div>
          ${e.target === 'recruit' ? '' : `<div class="topic-template-fabu-sbox"><label>时间 <span class="tiny faint">${String(e.hh).padStart(2, '0')}:${String(e.mm).padStart(2, '0')}</span></label><div class="topic-template-fabu-wheel">${Array.from({ length: 16 }, (_, i) => i + 7).map((h) => `<button class="${e.hh === h ? 'on' : ''}"${act('date-hh', { v: h })}>${String(h).padStart(2, '0')}时</button>`).join('')}</div><div class="topic-template-fabu-wheel" style="margin-top:8px">${[0, 15, 30, 45].map((mm) => `<button class="${e.mm === mm ? 'on' : ''}"${act('date-mm', { v: mm })}>${String(mm).padStart(2, '0')}分</button>`).join('')}</div></div>`}`;
      },
      preview: (ctx) => ({ cover: true, html: previewHtml(SS(ctx), mode) }), // E cover: player-view preview of the publish flow (12-19 audit; × is the cover's)
      story: (ctx) => ({ full: true, html: storyHtml(SS(ctx), Math.min(EDIT.story, SS(ctx).chapters.length - 1), false) }),
      imgpick: () => {
        const pk = EDIT.pick || { src: 'album', sel: null };
        const pics = COVERS.concat(COVERS.slice(0, 3));
        return { html: `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close aria-label="关闭">${I('xmark', 17)}</button><b>选择图片</b><button class="tt-gc"${act('img-ok')} aria-label="插入"${pk.sel == null ? ' aria-disabled="true"' : ''}>${I('check', 18)}</button></div>
          <div class="tt5-src" role="tablist">${PICK_SRC.map(([k, l]) => `<button role="tab" aria-selected="${pk.src === k}" class="${pk.src === k ? 'on' : ''}"${act('img-src', { v: k })}>${l}</button>`).join('')}</div>
          ${pk.sel != null ? `<div class="tt5-pv-img" style="background-image:url(${pics[pk.sel]})"><span>已选 1 张 · 点 ✓ 插入</span></div>` : '<p class="tt5-pick-note">选一张图片，插入到故事流末尾</p>'}
          <div class="tt5-grid">${pics.map((src, i) => `<button class="${pk.sel === i ? 'on' : ''}" style="background-image:url(${src})"${act('img-sel', { i })} aria-label="图片 ${i + 1}" aria-pressed="${pk.sel === i}"><i>${pk.sel === i ? I('check', 14) : ''}</i></button>`).join('')}</div>` };
      },
      read: (ctx) => {
        const S = SS(ctx);
        const ci = Math.min(EDIT.read, S.chapters.length - 1);
        const c = S.chapters[ci];
        if (!c) return '<h4>剧情</h4>';
        return `<div class="topic-template-fabu-sheethd"><button class="tt-gx" data-close-own data-sheet="preview" data-full aria-label="返回">${P.icon('back', 18)}</button><b>剧情</b><button class="btn secondary small"${act('story-open', { ci })}>去修改</button></div>
          <div class="topic-template-fabu-read"><h5>${esc(chTitle(c, ci))}</h5><p>${esc(c.story || '（这一章还没有开场白）')}</p>${c.blocks.filter((b) => b.type === 'text' && b.text && b.text !== c.story).map((b) => `<p>${esc(b.text)}</p>`).join('')}${c.nodes.map((n, i) => `<p class="small muted">第 ${i + 1} 站 · ${esc(n.name)} · ${esc(D.findGame(n.gameId).title)}</p>`).join('')}${c.outro ? `<p>${esc(c.outro)}</p>` : ''}</div>
          <div class="row" style="margin:10px 16px 0">${ci > 0 ? `<button class="btn secondary"${act('read', { ci: ci - 1 })}>上一章</button>` : ''}${ci < S.chapters.length - 1 ? `<button class="btn primary"${act('read', { ci: ci + 1 })}>下一章</button>` : '<button class="btn primary" data-sheet="preview" data-full>读完了</button>'}</div>`;
      },
    };
  }
  function gameList(list, e) {
    if (!list.length) return '<div class="state-box" style="margin:10px 16px"><b>暂无公共模板</b><p>换个关键词试试</p></div>';
    return list.map((g) => `<div class="g${e && e.data.gameId === g.id ? ' on' : ''}"${act('game-pick', { id: g.id })} role="button" aria-label="选用${esc(g.title)}"><img src="${g.cover}" alt=""><div class="tx"><b>${esc(g.title)}</b><span>${esc(g.sub)}</span><span>${esc(g.cat)} · ${g.mins} 分钟 · ${esc(g.people)}</span></div><span class="topic-template-fabu-mark">${EDIT.gameTab ? '我的' : '公共'}</span></div>`).join('');
  }
  function locList(list, cur) {
    if (!list.length) return '<div class="state-box" style="margin:10px 16px"><b>没有找到这个地点</b><p>换个关键词试试</p></div>';
    return list.map((p) => `<div class="g${cur && cur.addr === p.addr ? ' on' : ''}"${act('loc-pick', { name: p.name, addr: p.addr })} role="button"><span class="topic-template-fabu-thumb" style="width:40px;height:40px;border-radius:22px">${I('pin', 18)}</span><div class="tx"><b>${esc(p.name)}</b><span>${esc(p.addr)}</span></div></div>`).join('');
  }

  /* ---------------- live update / re-render ---------------- */
  const sheetEl = () => document.getElementById('sheet');
  function rerender(scrollTop) {
    const root = CUR.root;
    if (!root || !root.isConnected) return;
    const body = root.querySelector('[data-fabu-body]');
    if (!body) return;
    const st = root.scrollTop;
    const def = P.pages[CUR.mode === 'edit' ? 'project-edit' : 'publish-topic'];
    const tmp = document.createElement('div');
    tmp.innerHTML = def.render({ state: CUR.state, params: CUR.params, P, ui, data: P.data, icon: I, esc });
    const fresh = tmp.querySelector('[data-fabu-body]');
    if (fresh) body.innerHTML = fresh.innerHTML;
    root.scrollTop = scrollTop != null ? scrollTop : st;
    const S = curS();
    if (S.flash) setTimeout(() => { S.flash = ''; }, 50);
  }
  function resheet(name, full) {
    const el = sheetEl();
    const st = el.scrollTop;
    if (el.classList.contains('on')) { // replace in place: don't push a new layer and don't replay the slide-up
      el.style.transition = 'none'; el.classList.remove('on');
      P.openSheet(name, full);
      el.classList.add('on'); void el.offsetHeight; requestAnimationFrame(() => { el.style.transition = ''; });
    } else P.openSheet(name, full);
    el.scrollTop = st;
    const S = curS();
    if (S.flash) setTimeout(() => { S.flash = ''; }, 50);
  }
  function liveUpdate() {
    const S = curS();
    const dm = detailMissing(S);
    document.querySelectorAll('[data-ttlive]').forEach((el) => {
      const k = el.dataset.ttlive;
      if (k === 'name') el.textContent = S.name || '未命名主题';
      if (k === 'desc') el.textContent = S.desc || '主题描述会显示在这里';
      if (k === 'descN') el.textContent = S.desc.length + '/200';
      if (k === 'detailSum') { el.textContent = dm.length ? '* 还有 ' + dm.length + ' 项未填' : '已填完'; el.classList.toggle('topic-template-fabu-miss', !!dm.length); }
    });
  }
  function markDirty(S) { if (S.saved !== 'saved') S.saved = 'local'; }
  let undoTimer;
  function setUndo(S, label, snapshot) {
    S.undo = { label, snap: snapshot };
    clearTimeout(undoTimer);
    undoTimer = setTimeout(() => { S.undo = null; rerender(); }, 5000);
  }

  /* ---------------- delegated input ---------------- */
  document.addEventListener('input', (e) => {
    const el = e.target.closest && e.target.closest('[data-ttin]');
    if (!el || !mineActive(el)) return;
    const S = curS();
    const path = el.dataset.ttin;
    const v = el.value;
    const [head, key] = path.split('.');
    if (head === 'S') { S[key] = v; markDirty(S); if (key === 'name' || key === 'desc') document.querySelectorAll(`[data-ttin="S.${key}"]`).forEach((x) => { if (x !== el) x.value = v; }); }
    else if (head === 'node' && EDIT.node) EDIT.node.data[key] = v;
    else if (head === 'ch' && EDIT.ch) EDIT.ch.data[key] = v;
    else if (head === 'tk' && EDIT.tk) EDIT.tk.data[key] = v;
    else if (head === 'role' && EDIT.role) EDIT.role.data[key] = v;
    else if (head === 'ident') { const d = S.idents[+el.dataset.i]; if (d) d[key] = v; }
    else if (head === 'ch-live') { const c = S.chapters[+el.dataset.ci]; if (c) { c[key] = v; markDirty(S); } }
    else if (head === 'blk') { const c = S.chapters[+el.dataset.ci]; const b = c && c.blocks[+el.dataset.bi]; if (b) { b.text = v; if (+el.dataset.bi === 0 && !c.story) c.story = v; markDirty(S); } }
    else if (head === 'gameq') { EDIT.gameQ = v; const box = document.querySelector('[data-ttlive="games"]'); const q = v.trim(); if (box) box.innerHTML = gameList(D.games.filter((g) => (EDIT.gameTab === 0 || g.uses < 600) && (!q || g.title.includes(q) || g.cat.includes(q))), EDIT.node); return; }
    else if (head === 'locq') { EDIT.locQ = v; const box = document.querySelector('[data-ttlive="locs"]'); const q = v.trim(); if (box) box.innerHTML = locList(PLACES.filter((p) => !q || p.name.includes(q) || p.addr.includes(q)), EDIT.node && EDIT.node.data); return; }
    liveUpdate();
  });
  // Sync derived page content (story editor edits, sheet text) when a field is committed.
  document.addEventListener('change', (e) => {
    const el = e.target.closest && e.target.closest('[data-ttin]');
    if (!el || !mineActive(el)) return;
    if (/^(S|ch-live)\./.test(el.dataset.ttin) && !CUR.root.contains(el)) rerender();
  });

  /* ---------------- delegated actions ---------------- */
  const ACTIONS = {
    set(d, S) { const v = /^-?\d+$/.test(d.v) ? +d.v : d.v; S[d.k] = v; markDirty(S); rerender(); if (d.k === 'club') P.toast('已选择 ' + v); },
    'view-mode'(d, S) { if (!d.v || S.view === d.v) return; S.view = d.v; rerender(); },
    tog(d, S, el) { S[d.k] = !S[d.k]; markDirty(S); el.classList.toggle('on', S[d.k]); el.setAttribute('aria-pressed', String(S[d.k])); setTimeout(() => rerender(), 260); if (d.k === 'castOn') P.toast(S.castOn ? '角色已露面' : '角色已隐藏，角色都留着'); },
    scroll(d) { const t = CUR.root.querySelector('#' + d.to); if (t) CUR.root.scrollTo({ top: t.offsetTop - 110, behavior: 'smooth' }); },
    'mode-open'(d, S) { EDIT.mode = S.mode; P.openSheet('mode'); },
    'mode-pick'(d) { EDIT.mode = +d.v; resheet('mode'); },
    'mode-use'(d, S) {
      const was = S.mode;
      const next = EDIT.mode;
      if (was !== next && S.chapters.length && !d.copied) {
        P.closeOverlays();
        setTimeout(() => P.openDialog({ title: '复制为新草稿？', msg: '当前草稿会保留不变；将复制一份并切换主题模式。', ok: '复制并切换', cancel: '取消', then: { ttact: 'mode-use', copied: '1' } }), 300);
        return;
      }
      S.mode = next;
      P.closeOverlays();
      rerender();
      if (was !== S.mode) {
        if (d.copied) setTimeout(() => P.openDialog(PUB_POPS['copy-notice']), 320);
        else P.toast('已切换为' + (S.mode === 2 ? '自由探索' : '城市定向'));
      }
    },
    'close-re'() { P.closeOverlays(); rerender(); },
    cat(d, S) { const i = S.cats.indexOf(d.k); if (i >= 0) S.cats.splice(i, 1); else if (S.cats.length >= 3) { P.toast('最多选择 3 个类别'); return; } else S.cats.push(d.k); markDirty(S); resheet('detail', true); rerender(); },
    'cover-v'(d, S) { S.coverV = d.src; markDirty(S); resheet('detail', true); rerender(); P.toast('已上传竖版封面'); },
    'cover-v-del'(d, S) { S.coverV = ''; resheet('detail', true); rerender(); },
    'cover-h-add'(d, S) { S.coversH.push(COVERS[(S.coversH.length + 3) % COVERS.length]); resheet('detail', true); },
    'cover-h-del'(d, S) { S.coversH.splice(+d.i, 1); resheet('detail', true); },
    audio(d, S) { S.audio = S.audio ? '' : '老城厢钟声.mp3'; resheet('detail', true); P.toast(S.audio ? '已上传主题配乐' : '已移除'); },
    foreshadow(d, S) { S.foreshadow = S.foreshadow ? '' : '钟楼的第十三声'; resheet('detail', true); P.toast(S.foreshadow ? '已埋下伏笔「钟楼的第十三声」' : '已移除伏笔'); },
    'clear-draft'() { P.closeOverlays(); if (CUR.mode === 'edit') STORE.edit[CUR.params.id || D.projects[0].id] = null; else STORE.pub = blank(); rerender(0); P.toast('已清空本地草稿'); },
    'save-draft'(d, S, el) {
      if (el.classList.contains('btn')) el.classList.add('busy');
      setTimeout(() => { S.saved = 'saved'; if (!CUR.root || !CUR.root.isConnected) return; P.closeOverlays(); P.nav.setState('draft'); P.toast('已保存草稿'); }, 900);
    },
    'save-edit'() { P.openDialog({ title: '保存修改后需重新审核', msg: '主题与引用的玩法将一起审核。审核通过前，玩家看到的仍是上一版。', ok: '提交审核', then: { state: 'submitting' } }); },
    preview() { P.openSheet('preview', true); },
    publish(d, S) {
      const iss = issues(S);
      P.closeOverlays();
      if (iss.length) {
        setTimeout(() => P.openDialog({ title: '还有 ' + iss.length + ' 项未填', msg: iss.slice(0, 5).map((x) => x.label).join('、') + (iss.length > 5 ? ' 等' : '') + '。填完后才能发布。', ok: '去填写', then: { ttact: 'goissue', k: iss[0].k } }), 320);
        return;
      }
      const soft = S.chapters.some((c) => c.nodes[1] && !c.nodes[1].gameId);
      if (CUR.mode !== 'edit' && !d.force && S.mode === 2 && S.tickets.length) {
        setTimeout(() => P.openDialog(PUB_POPS.onsale), 320);
        return;
      }
      if (CUR.mode !== 'edit' && d.force !== 'go' && soft) {
        setTimeout(() => P.openDialog(PUB_POPS['publish-warn']), 320);
        return;
      }
      if (CUR.mode === 'edit') setTimeout(() => ACTIONS['save-edit'](), 320);
      else P.nav.setState('submitting');
    },
    retry(d, S, el) { el.classList.add('busy'); setTimeout(() => { if (CUR.root && CUR.root.isConnected) P.nav.setState('submitting'); }, 600); },
    goissue(d) {
      P.closeOverlays();
      const k = d.k;
      if (k === 'detail') { if (CUR.state !== 'normal') P.nav.setState('normal'); setTimeout(() => P.openSheet('detail', true), 340); return; }
      if (k === 'name' || k === 'chapters') {
        if (CUR.state !== 'normal') P.nav.setState('normal');
        setTimeout(() => { const t = CUR.root.querySelector(k === 'name' ? '#fabu-name textarea' : '[data-fabu-chapters]'); if (t) { CUR.root.scrollTo({ top: Math.max(0, t.offsetTop - 120), behavior: 'smooth' }); if (k === 'name') t.focus(); } }, 120);
        return;
      }
      P.nav.setState('step3');
      setTimeout(() => ACTIONS.scroll({ to: k === 'dates' ? 'fabu-dates' : k === 'tickets' ? 'fabu-tickets' : 'fabu-identity' }), 120);
    },
    undo(d, S) { if (!S.undo) return; S.chapters = S.undo.snap; if (S.undo.pending) S.pending = S.undo.pending; S.undo = null; clearTimeout(undoTimer); rerender(); P.toast('已撤销'); },

    /* chapters */
    'ch-new'(d, S) {
      if (d.opening) { const oi = S.chapters.findIndex((c) => c.opening); if (oi >= 0) { ACTIONS['ch-edit']({ ci: oi }, S); return; } }
      EDIT.ch = { i: -1, data: { id: nid('ch'), title: d.opening ? '序章' : '', story: '', outro: '', reward: '', hostUnlock: false, ending: false, need: 'all', min: 1, nodes: [], blocks: [], opening: !!d.opening, audio: false } };
      P.openSheet('chapter');
    },
    'ch-edit'(d, S) { EDIT.ch = { i: +d.ci, data: clone(S.chapters[+d.ci]) }; P.openSheet('chapter'); },
    'chf-set'(d) { EDIT.ch.data[d.k] = d.v; resheet('chapter'); },
    'chf-min'(d) { const c = EDIT.ch.data; c.min = Math.max(1, Math.min(Math.max(1, c.nodes.length || 9), c.min + +d.d)); resheet('chapter'); },
    'chf-tog'(d) { EDIT.ch.data[d.k] = !EDIT.ch.data[d.k]; resheet('chapter'); },
    'ch-save'(d, S) {
      const e = EDIT.ch;
      const c = e.data;
      if (!c.title.trim()) c.title = c.opening ? '序章' : '';
      if (!c.blocks.length) c.blocks = [{ k: nid('b'), type: 'text', text: c.story }];
      else if (c.blocks[0].type === 'text' && !c.blocks[0].text) c.blocks[0].text = c.story;
      if (e.i < 0) { if (c.opening) S.chapters.unshift(c); else S.chapters.push(c); S.flash = c.id; P.toast(c.opening ? '已添加序章' : '已添加章节'); } else { S.chapters[e.i] = c; P.toast('章节已保存'); }
      markDirty(S); P.closeOverlays(); rerender();
      if (e.i < 0) setTimeout(() => { const el = CUR.root && CUR.root.querySelector(`[data-fabu-ch="${c.id}"]`); if (el) CUR.root.scrollTo({ top: el.offsetTop - 140, behavior: 'smooth' }); }, 60);
    },
    'ch-move'(d, S) { const i = +d.ci; const j = i + +d.d; if (j < 0 || j >= S.chapters.length) return; const c = S.chapters.splice(i, 1)[0]; S.chapters.splice(j, 0, c); S.flash = c.id; markDirty(S); rerender(); },
    'ch-del-ask'(d, S) {
      const c = S.chapters[+d.ci];
      P.closeOverlays();
      setTimeout(() => P.openDialog({ title: '确认删除章节', msg: `「${chTitle(c, +d.ci)}」及其 ${c.nodes.length} 个节点会被删除。删除后 5 秒内可以撤销。`, ok: '删除', danger: true, then: { ttact: 'ch-del', id: c.id } }), 300);
    },
    'ch-del'(d, S) {
      P.closeOverlays();
      const i = S.chapters.findIndex((c) => c.id === d.id);
      if (i < 0) return;
      const wasEnding = !!S.chapters[i].ending;
      const snap = clone(S.chapters);
      const el = CUR.root.querySelector(`[data-fabu-ch="${d.id}"]`);
      if (el) el.classList.add('topic-template-out');
      setTimeout(() => {
        S.chapters.splice(i, 1);
        markDirty(S);
        setUndo(S, '已删除章节', snap);
        rerender();
        if (wasEnding) setTimeout(() => P.openDialog(PUB_POPS.remap), 360);
      }, 220);
    },
    'ch-cover'(d, S) { const c = S.chapters[+d.ci]; c.cover = c.cover == null ? 0 : c.cover + 1; markDirty(S); refreshStory(); },

    /* nodes */
    'node-new'(d, S) {
      const ci = +d.ci;
      const c = S.chapters[ci];
      if (S.mode === 1 && c && !(c.story || '').trim()) { P.closeOverlays(); P.toast('先写这一章的剧情，再创建节点'); setTimeout(() => ACTIONS['story-open']({ ci }, S), 360); return; }
      EDIT.node = { ci, ni: -1, data: { id: nid('n'), name: '', addr: '', gameId: '', desc: '', visit: 0, radius: 300, photos: 0 } };
      EDIT.gameQ = ''; EDIT.locQ = '';
      P.openSheet('node');
    },
    'node-edit'(d, S) { const ci = +d.ci; const ni = +d.ni; EDIT.node = { ci, ni, data: clone(S.chapters[ci].nodes[ni]) }; EDIT.gameQ = ''; EDIT.locQ = ''; P.openSheet('node'); },
    'nodef-set'(d) { EDIT.node.data[d.k] = +d.v; resheet('node'); },
    'nodef-radius'(d) { const n = EDIT.node.data; n.radius = Math.max(300, Math.min(500, n.radius + 50 * +d.d)); resheet('node'); },
    'node-photo-add'() { const n = EDIT.node.data; if (n.photos >= 9) { P.toast('每个节点最多9张'); return; } n.photos++; resheet('node'); },
    'node-photo-del'(d) { EDIT.node.data.photos = Math.max(0, EDIT.node.data.photos - 1); resheet('node'); },
    'node-save'(d, S) {
      const e = EDIT.node;
      const n = e.data;
      if (!n.name.trim()) { P.toast('请填写节点名称'); return; }
      if (!n.gameId) n.gameId = D.games[0].id;
      const c = S.chapters[e.ci];
      if (e.ni < 0) { c.nodes.push(n); c.blocks.push({ k: nid('b'), type: 'game', node: n.name }); S.flash = n.id; P.toast('已添加节点'); }
      else { const old = c.nodes[e.ni]; c.blocks.forEach((b) => { if (b.type === 'game' && b.node === old.name) b.node = n.name; }); c.nodes[e.ni] = n; P.toast('节点已保存'); }
      markDirty(S); P.closeOverlays(); rerender();
    },
    'node-move'(d, S) { const c = S.chapters[+d.ci]; const i = +d.ni; const j = i + +d.d; if (j < 0 || j >= c.nodes.length) return; const n = c.nodes.splice(i, 1)[0]; c.nodes.splice(j, 0, n); S.flash = n.id; markDirty(S); rerender(); },
    'node-del-ask'(d, S) {
      const n = S.chapters[+d.ci].nodes[+d.ni];
      P.closeOverlays();
      setTimeout(() => P.openDialog({ title: '确认删除节点', msg: `删除「${n.name}」。删除后 5 秒内可以撤销，过后不可恢复。`, ok: '删除', danger: true, then: { ttact: 'node-del', id: n.id, ci: d.ci } }), 300);
    },
    'node-stage-ask'(d) {
      P.closeOverlays();
      setTimeout(() => P.openDialog({ title: '确认删除', msg: '节点会移到待编排区，5 秒内可以撤销。', ok: '移到待编排', then: { ttact: 'node-stage', ci: d.ci, ni: d.ni } }), 300);
    },
    'node-stage'(d, S) {
      P.closeOverlays();
      const c = S.chapters[+d.ci];
      const n = c && c.nodes[+d.ni];
      if (!n) return;
      const snap = clone(S.chapters);
      const pendingSnap = clone(S.pending || []);
      c.nodes.splice(+d.ni, 1);
      c.blocks = c.blocks.filter((b) => !(b.type === 'game' && b.node === n.name));
      S.pending = (S.pending || []).concat([{ id: n.id, name: n.name || '未命名节点' }]);
      markDirty(S);
      setUndo(S, '已移到待编排', snap);
      S.undo.pending = pendingSnap;
      rerender();
    },
    'node-del'(d, S) {
      P.closeOverlays();
      const c = S.chapters[+d.ci];
      const i = c ? c.nodes.findIndex((n) => n.id === d.id) : -1;
      if (i < 0) return;
      const snap = clone(S.chapters);
      const el = CUR.root.querySelector(`[data-fabu-node="${d.id}"]`);
      if (el) el.classList.add('topic-template-out');
      setTimeout(() => { const n = c.nodes.splice(i, 1)[0]; c.blocks = c.blocks.filter((b) => !(b.type === 'game' && b.node === n.name)); markDirty(S); setUndo(S, '已删除节点', snap); rerender(); }, 220);
    },
    'loc-direct'(d, S) { const ci = +d.ci; const ni = +d.ni; EDIT.node = { ci, ni, direct: true, data: clone(S.chapters[ci].nodes[ni]) }; EDIT.locQ = ''; P.openSheet('loc'); },
    'loc-pick'(d, S) {
      const e = EDIT.node;
      if (!e) return;
      if (!e.data.name) e.data.name = d.name;
      e.data.addr = d.addr;
      if (e.direct) { e.data.name = d.name; S.chapters[e.ci].nodes[e.ni] = e.data; S.flash = e.data.id; markDirty(S); P.closeOverlays(); rerender(); P.toast('地点已更新'); return; }
      P.openSheet('node');
    },
    'game-tab'(d) { EDIT.gameTab = +d.i; resheet('games'); },
    'game-pick'(d, S) { if (!EDIT.node) return; EDIT.node.data.gameId = d.id; S.needsResave = true; P.openSheet('node'); P.toast('已选用「' + D.findGame(d.id).title + '」'); },

    /* story editor */
    'story-open'(d, S) { EDIT.story = +d.ci; P.closeOverlays(); setTimeout(() => P.openSheet('story', true), 320); },
    'story-done'() { P.closeOverlays(); rerender(); P.toast('故事流已保存'); },
    'blk-add'(d, S) {
      const c = S.chapters[+d.ci];
      const b = { k: nid('b'), type: d.type, text: d.type === 'branch' ? '往哪边走？' : d.type === 'audio' ? '钟声采样.m4a' : '' };
      if (d.type === 'game') { if (!c.nodes.length) { ACTIONS['node-new']({ ci: d.ci }, Object.assign({}, S, { mode: 2 })); return; } b.node = c.nodes[0].name; }
      if (d.type === 'image') b.img = c.blocks.length;
      c.blocks.push(b); S.flash = b.k; markDirty(S); refreshStory(true);
    },
    'blk-move'(d, S) { const c = S.chapters[+d.ci]; const i = +d.bi; const j = i + +d.d; if (j < 0 || j >= c.blocks.length) return; const b = c.blocks.splice(i, 1)[0]; c.blocks.splice(j, 0, b); S.flash = b.k; refreshStory(); },
    'blk-del'(d, S) { const c = S.chapters[+d.ci]; c.blocks.splice(+d.bi, 1); markDirty(S); refreshStory(); P.toast('已删除，可在 5 秒内撤销'); },
    'text-del'(d, S) {
      const c = S.chapters[+d.ci];
      const b = c && c.blocks[+d.bi];
      if (!b) return;
      if (!(b.text || '').trim()) { ACTIONS['blk-del'](d, S); return; }
      P.openDialog({ title: '删除这段文字？', msg: '前后的文字块会保持原样，不会自动合并。', ok: '删除', danger: true, then: { ttact: 'text-del-do', ci: d.ci, bi: d.bi } });
    },
    'text-del-do'(d, S) {
      const c = S.chapters[+d.ci];
      if (!c || !c.blocks[+d.bi]) return;
      const snap = clone(S.chapters);
      c.blocks.splice(+d.bi, 1);
      markDirty(S);
      setUndo(S, '已删除段落', snap);
      refreshStory();
    },
    'mat-del'(d) {
      P.openDialog({ title: '删除这个素材？', msg: '素材尚未进入正式章节，删除后无法恢复。', ok: '删除', danger: true, then: { ttact: 'mat-del-do', id: d.id } });
    },
    'mat-del-do'(d, S) {
      P.closeOverlays();
      S.pending = (S.pending || []).filter((m) => m.id !== d.id);
      rerender();
      P.toast('已删除素材');
    },
    'blk-img'(d, S) { const b = S.chapters[+d.ci].blocks[+d.bi]; b.img = (b.img || 0) + 1; refreshStory(); },
    'blk-audio'(d, S) { const b = S.chapters[+d.ci].blocks[+d.bi]; b.playing = !b.playing; refreshStory(); P.toast(b.playing ? '正在预听' : '已暂停'); },
    read(d) { EDIT.read = +d.ci; P.openSheet('read'); },

    /* cast */
    'ident-add'(d, S) { const k = nid('i'); S.idents.push({ k, name: '', note: '' }); S.flash = k; resheet('cast'); },
    'ident-del'(d, S) { S.idents.splice(+d.i, 1); resheet('cast'); },
    'role-new'() { EDIT.role = { i: -1, data: { id: nid('r'), name: '', identity: '', color: FACE[Math.floor(Math.random() * FACE.length)], low: '', mid: '', high: '' } }; P.openSheet('role'); },
    'role-edit'(d, S) { EDIT.role = { i: +d.i, data: clone(S.cast[+d.i]) }; P.openSheet('role'); },
    'role-color'() { const r = EDIT.role.data; r.color = FACE[(FACE.indexOf(r.color) + 1) % FACE.length]; resheet('role'); },
    'role-set-color'(d) { EDIT.role.data.color = d.c; resheet('role'); },
    'role-save'(d, S) { const e = EDIT.role; if (!e.data.name.trim()) { P.toast('请填写名字'); return; } if (e.i < 0) { S.cast.push(e.data); S.flash = e.data.id; } else S.cast[e.i] = e.data; markDirty(S); P.openSheet('cast'); rerender(); },
    'role-del'(d, S) { P.closeOverlays(); S.cast.splice(+d.i, 1); rerender(); P.toast('已删除角色'); setTimeout(() => P.openSheet('cast'), 340); },
    'role-move'(d, S) { const i = +d.i; const j = i + +d.d; if (j < 0 || j >= S.cast.length) return; const r = S.cast.splice(i, 1)[0]; S.cast.splice(j, 0, r); S.flash = r.id; resheet('cast'); rerender(); },
    'role-more'(d, S) { const i = +d.i; const r = S.cast[i]; P.openActionSheet({ title: r.name, items: [{ t: '编辑', ttact: 'role-edit', i }, { t: '下移', ttact: 'role-move', i, d: 1 }, { t: '删除角色', destructive: true, dialog: { title: '删除「' + (r.name || '未命名角色') + '」？', msg: '说过的 2 句对白会变成段落。删除后 5 秒内可以撤销。', ok: '删除', danger: true, then: { ttact: 'role-del', i } } }] }); },

    /* look */
    'look-preset'(d, S) { const p = PRESETS.find((x) => x[0] === d.k); S.look = { preset: p[0], style: p[2], palette: p[3] }; resheet('look'); rerender(); P.toast('已套用「' + p[1] + '」'); },
    'look-style'(d, S) { S.look.style = d.k; S.look.preset = ''; resheet('look'); },
    'look-pal'(d, S) { S.look.palette = +d.i; S.look.preset = ''; resheet('look'); },

    /* tickets */
    'tk-new'(d, S) { EDIT.tk = { i: -1, data: { id: nid('k'), name: d.child ? '亲子票' : '', price: d.child ? 59 : 39, stock: 50, child: !!d.child, saleStart: '', saleEnd: '', note: '' } }; P.openSheet('ticket'); },
    'tk-edit'(d, S) { EDIT.tk = { i: +d.i, data: clone(S.tickets[+d.i]) }; P.openSheet('ticket'); },
    'tkf-price'(d) { const t = EDIT.tk.data; t.price = Math.max(0, Math.min(9999, t.price + +d.d)); resheet('ticket'); },
    'tkf-stock'(d) { const t = EDIT.tk.data; t.stock = Math.max(1, Math.min(9999, t.stock + 10 * +d.d)); resheet('ticket'); },
    'tkf-set'(d) { EDIT.tk.data[d.k] = +d.v; resheet('ticket'); },
    'tk-price-row'(d, S) { const t = S.tickets[+d.i]; t.price = Math.max(0, t.price + +d.d); markDirty(S); rerender(); },
    'tk-save'(d, S) {
      const e = EDIT.tk;
      if (!e.data.name.trim()) e.data.name = e.data.child ? '亲子票' : '标准票';
      if (e.i < 0) { S.tickets.push(e.data); S.flash = e.data.id; P.toast('已添加票种'); } else { S.tickets[e.i] = e.data; P.toast('票种已保存'); }
      markDirty(S); P.closeOverlays(); rerender();
    },
    'tk-del'(d, S) {
      P.closeOverlays();
      const t = S.tickets[+d.i];
      if (!t) return;
      const el = CUR.root.querySelector(`[data-fabu-tk="${t.id}"]`);
      if (el) el.classList.add('topic-template-out');
      setTimeout(() => { S.tickets.splice(+d.i, 1); rerender(); P.toast('已删除票种'); }, 220);
    },
    'team-max'(d, S) { S.teamMax = Math.max(2, Math.min(12, S.teamMax + +d.d)); rerender(); },

    /* dates */
    'date-open'(d, S) {
      const inTicket = ['saleStart', 'saleEnd'].includes(d.target);
      const cur = inTicket ? EDIT.tk.data[d.target] : S.dates[d.target];
      const m = (cur || '').match(/^(\d+)-(\d+)-(\d+)(?: (\d+):(\d+))?/);
      const base = m ? { y: +m[1], m: +m[2], d: +m[3], hh: +(m[4] || 9), mm: +(m[5] || 0) } : { y: 0, m: 0, d: 0, hh: d.target === 'end' || d.target === 'saleEnd' ? 21 : 9, mm: 0 };
      const fromTicket = inTicket || (!!EDIT.tk && sheetEl().classList.contains('on') && !!sheetEl().querySelector('[data-ttin="tk.name"]'));
      EDIT.date = Object.assign(base, { target: d.target, back: fromTicket ? 'ticket' : '', month: m ? [+m[1], +m[2]] : [2026, 12] });
      P.openSheet('date');
    },
    'date-month'(d) { const e = EDIT.date; let [y, m] = e.month; m += +d.d; if (m < 1) { m = 12; y--; } if (m > 12) { m = 1; y++; } if (y < 2026 || (y === 2026 && m < 12)) { P.toast('不能早于本月'); return; } e.month = [y, m]; resheet('date'); },
    'date-day'(d) { Object.assign(EDIT.date, { y: +d.y, m: +d.m, d: +d.d }); resheet('date'); },
    'date-hh'(d) { EDIT.date.hh = +d.v; resheet('date'); },
    'date-mm'(d) { EDIT.date.mm = +d.v; resheet('date'); },
    'date-cancel'() { if (EDIT.date && EDIT.date.back) P.openSheet('ticket'); else P.closeOverlays(); },
    'date-ok'(d, S) {
      const e = EDIT.date;
      if (!e.d) { P.toast('请选择日期'); return; }
      const p2 = (n) => String(n).padStart(2, '0');
      const val = `${e.y}-${p2(e.m)}-${p2(e.d)}` + (e.target === 'recruit' ? '' : ` ${p2(e.hh)}:${p2(e.mm)}`);
      if (e.back) {
        const t = EDIT.tk.data;
        if (e.target === 'saleEnd' && t.saleStart && val <= t.saleStart) { P.toast('结束时间必须晚于开始时间'); return; }
        if (e.target === 'start') S.dates.start = val; else t[e.target] = val;
        P.openSheet('ticket');
      } else {
        if (e.target === 'end' && S.dates.start && val <= S.dates.start) { P.toast('结束时间必须晚于开始时间'); return; }
        if (e.target === 'start' && S.dates.end && val >= S.dates.end) { P.toast('结束时间必须晚于开始时间'); return; }
        if (e.target === 'recruit' && S.dates.start && val > S.dates.start.slice(0, 10)) { P.toast('招商截止要早于开始日期'); return; }
        S.dates[e.target] = val;
        P.closeOverlays();
      }
      markDirty(S); rerender();
    },
  };
  /* ---------------- review 5: picture picker, drag to reorder / delete, full-screen map ---------------- */
  const PICK_SRC = [['album', '相册'], ['camera', '拍照'], ['library', '图库']];
  Object.assign(ACTIONS, {
    'img-pick'(d) { EDIT.pick = { ci: +d.ci, src: 'album', sel: null }; P.openSheet('imgpick'); },
    'img-src'(d) { EDIT.pick.src = d.v; if (d.v === 'camera') { P.toast('相机已打开（原型）'); EDIT.pick.sel = (EDIT.pick.sel == null ? 0 : EDIT.pick.sel); } resheet('imgpick'); },
    'img-sel'(d) { EDIT.pick.sel = EDIT.pick.sel === +d.i ? null : +d.i; resheet('imgpick'); },
    'img-ok'(d, S) {
      const pk = EDIT.pick; if (!pk || pk.sel == null) { P.toast('先选一张图片'); return; }
      const c = S.chapters[pk.ci]; const b = { k: nid('b'), type: 'image', img: pk.sel, text: '' };
      P.closeTop();
      setTimeout(() => { c.blocks.push(b); S.flash = b.k; markDirty(S); refreshStory(true); P.toast('已插入图片'); }, 300);
    },
    'map-open'() { P.nav.push('publish-map', { mode: CUR.mode }); },
  });
  const moveIn = (arr, from, to) => { const x = arr.splice(from, 1)[0]; arr.splice(to, 0, x); return x; };
  const dnd = tt.dnd;
  if (dnd) {
    dnd.on('blk:', (ev) => {
      const S = curS(); const ci = +ev.group.split(':')[1]; const c = S.chapters[ci]; if (!c) return;
      if (ev.del) { const snap = clone(c.blocks); c.blocks.splice(ev.from, 1); markDirty(S); refreshStory(); return () => { c.blocks = snap; refreshStory(); }; }
      const b = moveIn(c.blocks, ev.from, ev.to); S.flash = b.k; markDirty(S); refreshStory();
    });
    dnd.on('node:', (ev) => {
      const S = curS(); const ci = +ev.group.split(':')[1]; const c = S.chapters[ci]; if (!c) return;
      const snap = clone(S.chapters);
      if (ev.del) { c.nodes.splice(ev.from, 1); markDirty(S); rerender(); return () => { S.chapters = snap; rerender(); }; }
      const n = moveIn(c.nodes, ev.from, ev.to); S.flash = n.id; markDirty(S); rerender();
    });
    dnd.on('ch', (ev) => {
      const S = curS(); const snap = clone(S.chapters);
      if (ev.del) { S.chapters.splice(ev.from, 1); markDirty(S); rerender(); return () => { S.chapters = snap; rerender(); }; }
      const c = moveIn(S.chapters, ev.from, ev.to); S.flash = c.id; markDirty(S); rerender();
    });
    dnd.on('role', (ev) => {
      const S = curS(); const snap = S.cast.slice();
      if (ev.del) { S.cast.splice(ev.from, 1); resheet('cast'); rerender(); return () => { S.cast = snap; resheet('cast'); rerender(); }; }
      const r = moveIn(S.cast, ev.from, ev.to); S.flash = r.id; resheet('cast'); rerender();
    });
    dnd.on('ident', (ev) => {
      const S = curS(); const snap = S.idents.slice();
      if (ev.del) { S.idents.splice(ev.from, 1); resheet('cast'); return () => { S.idents = snap; resheet('cast'); }; }
      moveIn(S.idents, ev.from, ev.to); resheet('cast');
    });
  }
  // an empty paragraph disappears when you leave it (text has no delete button, it simply goes away when empty)
  document.addEventListener('focusout', (e) => {
    const t = e.target; if (!t || t.dataset.ttin !== 'blk.text' || !t.closest('.tt5-tx')) return;
    if (t.value.trim()) return;
    const S = curS(); const c = S.chapters[+t.dataset.ci]; const bi = +t.dataset.bi;
    if (!c || !c.blocks[bi] || c.blocks[bi].type !== 'text' || c.blocks.filter((b) => b.type === 'text').length < 2) return;
    setTimeout(() => { if (document.activeElement && document.activeElement.closest && document.activeElement.closest('.tt5-story')) return; c.blocks.splice(bi, 1); refreshStory(); }, 120);
  });
  tt.fabuState = () => curS();
  tt.fabuMapNodes = mapNodes;

  function refreshStory(scrollEnd) {
    const sh = sheetEl();
    if (sh.classList.contains('on') && sh.querySelector('.topic-template-fabu-storyw')) {
      resheet('story', true);
      if (scrollEnd) setTimeout(() => { sh.scrollTo({ top: sh.scrollHeight, behavior: 'smooth' }); }, 30);
    } else {
      rerender();
      if (scrollEnd && CUR.root) setTimeout(() => CUR.root.scrollTo({ top: CUR.root.scrollHeight, behavior: 'smooth' }), 30);
    }
  }
  function mineActive(el) {
    if (!CUR.root || !CUR.root.isConnected) return false;
    const screens = Array.prototype.filter.call(document.querySelectorAll('#stack .screen'), (x) => !x.classList.contains('leave'));
    if (screens[screens.length - 1] !== CUR.root) return false;
    return CUR.root.contains(el) || !!el.closest('#sheet,#asheet,#dialog');
  }
  document.addEventListener('click', (e) => {
    const el = e.target.closest && e.target.closest('[data-ttact]');
    if (!el || !mineActive(el)) return;
    const fn = ACTIONS[el.dataset.ttact];
    if (!fn) return;
    e.preventDefault();
    const d = Object.assign({}, el.dataset);
    const inAsheet = el.closest('.asheet');
    if (inAsheet) P.closeOverlays();
    fn(d, curS(), el);
    if (d.resheet) {
      const full = d.resheet === 'detail' || d.resheet === 'preview';
      if (inAsheet) setTimeout(() => P.openSheet(d.resheet, full), 320); else resheet(d.resheet, full);
    }
  });

  /* ---------------- bind ---------------- */
  function bindFor(mode) {
    return (root, ctx) => {
      CUR = { mode, params: ctx.params || {}, state: ctx.state, root };
      const S = getS(mode, ctx.params);
      if (S.flash) setTimeout(() => { S.flash = ''; }, 50);
      root.querySelectorAll('.topic-template-fabu-title textarea').forEach((t) => t.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') ev.preventDefault(); }));
      if (ctx.state === 'submitting') {
        setTimeout(() => {
          if (!root.isConnected || root.classList.contains('under') || CUR.root !== root) return;
          S.saved = 'saved';
          P.nav.setState('review');
          P.toast(mode === 'edit' ? '修改已提交审核' : '已提交审核');
        }, 1600);
      }
      const pop = PUB_POPS[ctx.state];
      if (pop) setTimeout(() => { if (root.isConnected && CUR.root === root) P.openDialog(pop); }, 400);
      if (ctx.state === 'staging') setTimeout(() => { if (root.isConnected && CUR.root === root) P.openDialog({ title: '删除这个素材？', msg: '素材尚未进入正式章节，删除后无法恢复。', ok: '删除', danger: true, then: { ttact: 'mat-del-do', id: 'm1' } }); }, 400);
    };
  }

  /* ---------------- pages ---------------- */
  const nav = (mode) => (ctx) => {
    if (['signed-out', 'no-permission', 'loading', 'error'].includes(ctx.state)) return { title: '' };
    if (ctx.state === 'step2') return { title: '故事流' };
    if (ctx.state === 'normal' || ctx.state === 'draft') return { title: '', clear: true, right: [] };
    const right = [{ icon: 'eye', label: '预览', on: { sheet: 'preview', full: '' } }];
    if (mode === 'edit') {
      const pj = D.findProject(ctx.params.id);
      right.push({ icon: 'ellipsis', label: '更多', on: { asheet: { title: pj.title, items: [
        { t: '预览玩家视角', sheet: 'preview', full: '' },
        { t: '分享', sheet: 'share' },
        { t: '查看项目详情', push: 'project-detail', params: JSON.stringify({ id: pj.id }) },
        { t: '取消发布', destructive: true, dialog: { title: '取消发布？', msg: '主题会撤回为草稿，已提交的审核一并撤回。', ok: '取消发布', cancel: '再想想', danger: true, then: { state: 'draft' } } },
        { t: '下架', destructive: true, dialog: { title: '确认下架？', msg: '下架后玩家将无法购买，已售出的票需要先处理退款。', ok: '下架', danger: true, then: { state: 'off-shelf' } } },
      ] } } });
    } else {
      right.push({ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
        { t: '预览', sheet: 'preview', full: '' },
        { t: '保存草稿', ttact: 'save-draft' },
        { t: '从模板开始', push: 'template' },
        { t: '清空本地草稿', destructive: true, dialog: { title: '清空本地草稿？', msg: '当前未发布的章节和待编排素材都会从本机删除。', ok: '清空', danger: true, then: { ttact: 'clear-draft' } } },
      ] } } });
    }
    return { title: ctx.state === 'step3' ? '' : '', right };
  };

  P.page({
    id: 'publish-topic', title: '发布主题', area: '发布', route: '/pages/publish/fabu/index',
    states: ['normal', 'step2', 'step3', 'loading', 'draft', 'submitting', 'review', 'rejected', 'failed', 'signed-out', 'published-ok', 'published-fe', 'merchant-ok', 'publish-unknown', 'save-unknown', 'save-kept', 'draft-recheck', 'draft-fail', 'rejected-unsaved', 'saved-cloud', 'draft-conflict', 'resume-unknown', 'exit-blocked', 'resave', 'remap', 'onsale', 'publish-warn', 'copy-notice', 'staging'],
    refs: { normal: 'B48-fabu-step1', draft: 'B48-fabu-step1', step2: 'B49-fabu-step2', step3: 'B50-fabu-step3', failed: 'B50-fabu-step3' },
    nav: nav('pub'),
    sheets: makeSheets('pub'),
    render: (ctx) => renderEditor(ctx, 'pub'),
    bind: bindFor('pub'),
  });

  P.page({
    id: 'project-edit', title: '编辑主题', area: '发布', route: '/pages/publish/fabu/index?id=<projectId>',
    states: ['normal', 'step3', 'loading', 'error', 'no-permission', 'submitting', 'review', 'rejected', 'published', 'off-shelf', 'draft', 'edit-published', 'edit-local', 'merchant-ok', 'publish-unknown', 'save-unknown', 'save-kept', 'rejected-unsaved', 'draft-conflict', 'resume-unknown', 'exit-blocked', 'resave', 'remap', 'copy-notice', 'staging'],
    refs: { normal: 'B48-fabu-step1', step3: 'B50-fabu-step3', published: 'B48-fabu-step1' },
    nav: nav('edit'),
    sheets: makeSheets('edit'),
    render: (ctx) => renderEditor(ctx, 'edit'),
    bind: bindFor('edit'),
  });

  /* ---------------- 地图模式: a separate full-screen page (owner review 5) ---------------- */
  P.page({
    id: 'publish-map', title: '地图', area: '发布', route: '/pages/publish/fabu/index?view=map', large: false,
    states: ['normal', 'empty', 'no-permission'],
    nav: { clear: true, title: '' },
    render: ({ state }) => {
      const note = state === 'no-permission' ? `<div class="topic-template-fabu-mapnote">${I('pin', 16)}<span>定位未开启，地图停在市中心</span></div>` : '';
      return `<div class="topic-template-fabu-mapblank is-map fabu-hero" role="img" aria-label="地图">${note}</div><div class="topic-template-fabu-bar"><div class="tabs"><button class="topic-template-fabu-tab" data-back aria-label="内容">${I('fabu-list', 22)}<i></i></button><button class="topic-template-fabu-tab on" aria-label="地图">${I('map', 20)}<i></i></button></div><button class="btn secondary" data-back>保存草稿</button><button class="btn primary" data-back>下一步 ${I('chev', 14)}</button></div>`;
    },
  });
})(window.Proto);
