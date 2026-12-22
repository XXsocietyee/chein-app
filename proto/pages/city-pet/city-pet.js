/* city-pet · 宠物 (City Orienteering, the right of the three screens; ui-1 12-22, phones B1 B2 B3 in
   design/ui1-1222 ui1-citygame). The pet is the running story's own character, drawn as the owner drew it (stills
   rendered from the owner's page, assets/city-pet). Everything it says comes from the story (opening, questions,
   replies, in the owner's own order: replies[n % count]); nothing is generated, so it gives no clue and no answer.
   Shelf = what this account really found (object cards, story endings, district stamps). 它记得 = answers the player
   tapped, only on this phone. 收工 = a letter of fixed sentences with real numbers.
   The bar (Close, 消息 / 故事 / 宠物, channel) belongs to the container (#723, lane city-messages mounts this page by id);
   this page draws a stand-in bar only when it is opened on its own.
   Native: L19CityPetScreen (CheinUI/Sources/L19Games/L19CityPet*.swift). */
(function (P) {
  'use strict';
  const esc = P.esc; const I = P.icon;
  const t = (zh) => (P.t ? P.t(zh) : zh);

  /* ---- the owner's characters (read from proto/games/world EXTRA, read only) ---- */
  const FIG = { '9914601': 'cat', '9913301': 'postman', '9913601': 'clock', '9914001': 'grandpa', '9914301': 'meter' };
  const STORY = { // sample visit, the way the shell reads it from the owner's page (CheinCityStory)
    themeID: '9914601', themeName: '白袜团长的三条街', chapter: '第二章', stopsDone: 6, stopsTotal: 8, nextStop: '嘉澜庭',
    character: '白袜团长',
    opening: '喵。你也是来找我的？先说好，下午三点我要去永嘉路墙根晒太阳。',
    questions: ['你到底有几个主人？', '这条街以前什么样？', '你最喜欢哪个弄堂？'],
    replies: ['喵……这个问题要用小鱼干来换。', '三条街，三个饭碗，一只猫。很合理吧？', '你往前走就知道了，我在下一个路口等你。', '红砖墙晒过太阳是暖的，你摸摸看。'],
  };
  const XMAS = { themeID: 'xmas-sh-1', themeName: '圣诞寻树', chapter: '第一章', stopsDone: 2, stopsTotal: 6, nextStop: '新天地',
    character: '讲故事的人', opening: '准备好了吗？在这座热闹的城市里，我们一起走进一个狄更斯的故事。',
    questions: ['小提姆后来怎么样了？'], replies: ['慢慢看，不着急。冷了就买杯热的。', '冷了就进商场暖一暖，故事等你。'] };

  /* ---- 它记得: fixed questions about taste only (never health, home, money, work or other people) ---- */
  const ASK = [
    { id: 'quiet', q: '刚才那段路，你喜欢安静点还是热闹点？', a: [['安静的路', '喜欢安静的路'], ['热闹的街', '喜欢热闹的街']] },
    { id: 'stairs', q: '要是路上有楼梯呢？', a: [['爬就爬', '楼梯不在话下'], ['能不爬就不爬', '不爬楼梯']] },
    { id: 'coffee', q: '路过咖啡馆，你会进去吗？', a: [['多坐会儿', '咖啡馆可以多坐会儿'], ['带一杯走', '咖啡带走就好'], ['不喝咖啡', '不喝咖啡']] },
    { id: 'old', q: '老房子和新店，你多看哪个？', a: [['老房子', '爱看老房子'], ['新店', '爱逛新店']] },
  ];
  const M = { // this phone, this account (sample)
    mem: [{ k: 'quiet', b: '喜欢安静的路', at: '永嘉路' }, { k: 'stairs', b: '不爬楼梯', at: '慎成里' }, { k: 'coffee', b: '咖啡馆可以多坐会儿', at: '嘉澜庭' }],
    letters: [{ day: '12.21', km: null, done: 3, total: 8, by: '白袜团长' }],
    found: [{ img: 'assets/city-pet/c1.jpg', label: '物件卡 · 老邮筒' }, { img: 'assets/city-pet/c3.jpg', label: '街区印章 · 永嘉路' }],
    k: 0, // replies shown so far (the owner's order)
  };
  const CN = ['零', '一', '两', '三', '四', '五', '六', '七', '八', '九', '十'];
  const cn = (n) => (n <= 10 ? CN[n] : n < 20 ? '十' + (n % 10 ? CN[n % 10] : '') : String(n));
  const today = () => { const d = new Date(); return `${d.getMonth() + 1}.${d.getDate()}`; };

  /* letter: fixed sentences, real numbers only; the distance line only when the app recorded this walk */
  function letterLines(s, km) {
    const en = P.lang && P.lang() === 'en';
    const left = s.stopsTotal - s.stopsDone;
    const a = [];
    if (km != null) a.push(en ? `You walked ${km.toFixed(2)} km,` : `走了 ${km.toFixed(2)} 公里，`);
    a.push(en ? `${s.stopsDone} of ${s.stopsTotal} stops done.` : left === 0 ? `${cn(s.stopsTotal)}站都走完了。` : `${cn(s.stopsTotal)}站去了${cn(s.stopsDone)}站。`);
    const b = left === 0 ? (en ? ['Every stop is done.', 'See you next time.'] : ['一站都没落下。', '下次再一起走。'])
      : (en ? [`The other ${left} will still be here.`, 'Come back any time.'] : [`剩下${cn(left)}站不会跑。`, '哪天想来，再来。']);
    return { a, b };
  }

  const CSS = `
.cpet{position:relative;min-height:100%;color:#fff;background:radial-gradient(ellipse 72% 34% at 50% 44%,#3a3a3e 0,#1a1a1c 58%,#070708 100%);display:flex;flex-direction:column;padding:0 0 calc(30px + env(safe-area-inset-bottom))}
.cpet:before{content:"";position:absolute;left:0;right:0;top:0;height:150px;background:linear-gradient(180deg,#000,rgba(0,0,0,0));pointer-events:none}
.cpet-bar{position:relative;z-index:5;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:54px 12px 0}
.cpet-x{width:44px;height:44px;border-radius:50%;border:0;background:#1c1c1e;color:#fff;display:grid;place-items:center;cursor:pointer}
.cpet-sg{justify-self:center;display:flex;position:relative;width:min(240px,100%);height:36px;border-radius:18px;background:rgba(118,118,128,.26);padding:3px;font:600 14px/1 var(--sys)}
.cpet-sg i{position:absolute;right:3px;top:3px;width:calc((100% - 6px)/3);height:30px;border-radius:15px;background:#5b5b60}
.cpet-sg button{flex:1;z-index:1;border:0;background:none;color:#fff;font:inherit;cursor:pointer;min-height:30px}
.cpet-top{position:relative;z-index:4;display:flex;justify-content:flex-end;padding:6px 12px 0;min-height:44px}
.cpet-more{width:44px;height:44px;border-radius:50%;border:0;background:rgba(118,118,128,.24);color:#fff;display:grid;place-items:center;cursor:pointer}
.cpet-bub{position:relative;z-index:3;align-self:center;width:min(310px,calc(100% - 64px));margin-top:8px;background:#fff;color:#000;border-radius:20px;padding:12px 16px;font-size:17px;line-height:1.42;text-align:center}
.cpet-bub:after{content:"";position:absolute;left:50%;bottom:-8px;margin-left:-9px;border:9px solid transparent;border-top-color:#fff;border-bottom:0}
.cpet-bub small{display:block;font-size:13px;color:#6b6b70;margin-bottom:2px}
.cpet-fig{position:relative;z-index:2;align-self:center;width:236px;height:280px;max-height:34vh;margin-top:14px;border:0;padding:0;background:center bottom/contain no-repeat;cursor:pointer;transform-origin:50% 100%;animation:cpbr 3.4s ease-in-out infinite}
.cpet-fig.nofig{height:24px;animation:none;cursor:default}
@keyframes cpbr{0%,100%{transform:scale(1,1)}50%{transform:scale(1.012,.985)}}
.cpet-fig.hop{animation:cphop .62s cubic-bezier(.3,.7,.3,1)}
@keyframes cphop{0%{transform:scale(1,1)}18%{transform:scale(1.07,.9)}48%{transform:translateY(-26px) scale(.97,1.05)}78%{transform:scale(1.05,.94)}100%{transform:none}}
.reduce-motion .cpet-fig,.reduce-motion .cpet-fig.hop{animation:none}
@media(prefers-reduced-motion:reduce){.cpet-fig,.cpet-fig.hop{animation:none}}
.cpet-shf{position:relative;z-index:1;height:9px;margin:0 18px;border-radius:3px;background:linear-gradient(180deg,#77777c,#39393c 45%,#1f1f21);box-shadow:0 14px 22px rgba(0,0,0,.75),0 1px 0 rgba(255,255,255,.1) inset;flex:0 0 auto}
.cpet-obj{position:relative;z-index:2;display:flex;align-items:flex-end;gap:14px;padding:14px 34px 0;min-height:116px;overflow:hidden}
.cpet-obj .ph{flex:0 0 auto;width:92px;height:102px;border-radius:6px;border:4px solid #f4f4f4;background:center/cover no-repeat #333;box-shadow:0 8px 16px rgba(0,0,0,.6);transform-origin:50% 100%;cursor:pointer;padding:0}
.cpet-obj .ph:nth-child(1){transform:rotate(-2.5deg)}.cpet-obj .ph:nth-child(2){transform:rotate(1.5deg)}
.cpet-obj .all{flex:0 0 auto;width:92px;min-height:102px;border-radius:6px;border:0;background:#2c2c2e;color:#fff;font:600 15px var(--sys);cursor:pointer}
.cpet-obj .e{flex:0 0 auto;width:92px;height:102px;border-radius:6px;border:1.5px dashed #6a6a6e}
.cpet-obj .sk{flex:0 0 auto;width:92px;height:102px;border-radius:6px;background:#2a2a2d;animation:cpsk 1.4s ease-in-out infinite}
@keyframes cpsk{0%,100%{background:#2a2a2d}50%{background:#3a3a3c}}
.reduce-motion .cpet-obj .sk{animation:none}
.cpet-objmsg{flex:1;align-self:stretch;min-height:102px;display:flex;align-items:center;justify-content:space-between;gap:10px;color:#98989d;font-size:15px}
.cpet-objmsg button{flex:0 0 auto;border:0;background:#2c2c2e;color:#fff;border-radius:22px;height:44px;padding:0 18px;transform:none;box-shadow:none;font:600 15px var(--sys);cursor:pointer}
.cpet-ask{position:relative;z-index:3;display:flex;flex-wrap:wrap;gap:8px;padding:26px 16px 0}
.cpet-ask button{flex:0 0 auto;min-height:44px;border-radius:22px;border:0;background:#2c2c2e;color:#fff;padding:0 15px;font:500 15px var(--sys);cursor:pointer}
.cpet-ask button.skip{background:none;color:#98989d;box-shadow:inset 0 0 0 1px #3a3a3c}
.cpet-ask button.go{background:#fff;color:#000;font-weight:600}
.cpet-two{position:relative;z-index:3;display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:14px 16px 0}
.cpet-two button{min-height:54px;border-radius:18px;border:0;background:#1c1c1e;color:#fff;display:flex;align-items:center;gap:9px;padding:0 14px;font:600 15px var(--sys);cursor:pointer;text-align:left}
.cpet-two em{margin-left:auto;font-style:normal;color:#98989d;font-weight:500}
.cpet-rem{margin:6px 16px 0;background:#232326;border-radius:20px;overflow:hidden}
.cpet-rem .r{display:flex;align-items:center;padding:13px 16px;gap:10px;border-top:1px solid #323236;transition:opacity .25s,max-height .35s,padding .35s;max-height:120px;overflow:hidden}
.cpet-rem .r:first-child{border:0}.cpet-rem .r.go{opacity:0;max-height:0;padding:0 16px}
.cpet-rem b{font-size:16px;font-weight:600;display:block;color:#fff}.cpet-rem small{font-size:13px;color:#98989d}
.cpet-rem .r button{margin-left:auto;flex:0 0 auto;border:0;min-height:44px;font:600 15px var(--sys);color:#fff;background:#3a3a3c;border-radius:22px;padding:0 14px;cursor:pointer}
.cpet-shh{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:4px 14px 0;text-align:center}.cpet-shh b{font-size:17px;font-weight:600}
.cpet-shh button{width:44px;height:44px;border-radius:50%;border:0;background:#2c2c2e;color:#fff;display:grid;place-items:center;cursor:pointer}
.cpet-nt{font-size:13px;color:#98989d;padding:12px 20px 0}
.cpet-lt-wrap{position:relative;z-index:3;padding:0 20px}
.cpet-lt{position:relative;background:#f7f7f5;color:#111;border-radius:6px;padding:26px 24px 22px;transform:rotate(-1.2deg);box-shadow:0 30px 60px rgba(0,0,0,.7);font-family:"Songti SC","STSong",serif;animation:cplt .7s cubic-bezier(.2,.9,.3,1) both}
@keyframes cplt{0%{transform:translateY(60px) rotate(2deg);opacity:0}100%{transform:rotate(-1.2deg);opacity:1}}
.reduce-motion .cpet-lt{animation:none}
@media(prefers-reduced-motion:reduce){.cpet-lt{animation:none}}
.cpet-lt h5{font-size:15px;font-weight:600;margin:0 0 12px}.cpet-lt p{font-size:20px;line-height:1.7;margin:0}.cpet-lt .sg2{text-align:right;font-size:17px;margin-top:12px}
.cpet-pm{position:absolute;right:16px;top:14px;width:66px;height:66px;border-radius:50%;border:2px solid #333;color:#333;transform:rotate(-14deg);opacity:.8;display:flex;align-items:center;justify-content:center;font:700 13px/1.25 var(--sys)}
.cpet-pm:before{content:"";position:absolute;inset:3px;border-radius:50%;border:1px solid #333}
.cpet-btm{position:relative;z-index:4;padding:22px 16px 0;display:flex;flex-direction:column;gap:8px}
.cpet-btm .btn{width:100%}
.cpet-lts .cell{min-height:60px;cursor:pointer}
.cpet-grid{display:flex;flex-wrap:wrap;gap:14px;padding:14px 24px 8px}.cpet-grid .ph{width:92px;height:102px;border-radius:6px;border:4px solid #f4f4f4;background:center/cover no-repeat #333}
.cpet-fill{flex:1}
`;
  if (!document.getElementById('cpet-css')) { const st = document.createElement('style'); st.id = 'cpet-css'; st.textContent = CSS; document.head.appendChild(st); }

  const figURL = (s, pose) => { const f = s && FIG[s.themeID]; if (!f) return null; return f === 'cat' ? `assets/city-pet/cat${pose || 0}.png` : `assets/city-pet/${f}0.png`; };

  /* the body, without a bar, so city-screens can mount it between its own bar and the home indicator */
  function body(state, opts) {
    const own = !opts || !opts.embedded;
    const s = state === 'no-story' ? null : state === 'unknown-theme' ? XMAS : STORY;
    const story = s || { character: '白袜团长', themeID: '9914601' };
    const signedIn = state !== 'signed-out';
    const last = state === 'last-stop';
    const shown = last ? Object.assign({}, STORY, { stopsDone: STORY.stopsTotal, nextStop: null }) : s;
    const pose = state === 'no-story' ? 1 : state === 'letter' || last ? 2 : 0;
    const fig = figURL(s || { themeID: '9914601' }, pose);
    const line = !s ? '故事还没开始。去故事那边，我们出发吧。' : state === 'ask' ? ASK[3].q : last ? '最后一站也走完了。收工吧？' : s.opening;
    const bar = own ? `<div class="cpet-bar"><button class="cpet-x" data-back aria-label="${esc(t('关闭'))}">${I('xmark', 16)}</button>
      <div class="cpet-sg" role="tablist"><i></i><button role="tab" data-push="city-screens">${esc(t('消息'))}</button><button role="tab" data-back>${esc(t('故事'))}</button><button role="tab" aria-selected="true">${esc(t('宠物'))}</button></div><span></span></div>` : '';
    const menu = { title: '', items: [{ t: '收工', state: last ? 'last-stop' : 'letter' }].concat(signedIn && M.mem.length ? [{ t: '全部忘掉', destructive: true, dialog: { title: '全部忘掉？', msg: '它会忘掉你说过的每一句。', ok: '全部忘掉', danger: true, then: { toast: '已全部忘掉' } } }] : []) };
    const more = `<div class="cpet-top">${s && state !== 'letter' && state !== 'last-stop' ? `<button class="cpet-more" aria-label="${esc(t('更多'))}" data-asheet='${esc(JSON.stringify(menu))}'>${I('ellipsis', 20)}</button>` : ''}</div>`;
    const bub = `<div class="cpet-bub" aria-live="polite" data-line>${esc(t(line))}</div>`;
    const figure = fig ? `<button class="cpet-fig" style="background-image:url(${fig})" data-poke aria-label="${esc(t(story.character + '，戳一下'))}"></button>`
      : `<div class="cpet-fig nofig" aria-hidden="true"></div>`;
    const name = !fig ? `<div style="position:relative;z-index:2;text-align:center;font:700 20px var(--sys);margin-top:-6px">${esc(story.character)}</div>` : '';

    if (state === 'letter' || last) {
      const L = letterLines(shown, state === 'letter' ? 1.24 : null);
      return `<div class="cpet">${bar}${more}
        <div style="display:flex;justify-content:flex-start;padding:0 0 0 40px"><div class="cpet-fig" style="background-image:url(${figURL(STORY, 2)});width:180px;height:212px;margin:0;animation:none" aria-hidden="true"></div></div>
        <div class="cpet-lt-wrap" style="margin-top:-40px"><div class="cpet-lt" role="article" aria-label="${esc(t('收工信'))}"><div class="cpet-pm" aria-hidden="true">${today()}</div><h5>${esc(t('今天的你'))}</h5>
          <p>${L.a.map(esc).join('<br>')}</p><p style="margin-top:10px">${L.b.map(esc).join('<br>')}</p><div class="sg2">${esc(STORY.character)}</div></div></div>
        <div class="cpet-btm"><button class="btn primary" data-keep>${esc(t('收进柜子'))}</button>${last ? `<button class="btn primary" style="background:#2c2c2e;color:#fff" data-state="normal">${esc(t('先不收工'))}</button>` : ''}</div>
        <div class="cpet-fill"></div></div>`;
    }

    let shelf;
    if (!signedIn) shelf = `<div class="cpet-objmsg"><span>${esc(t('登录后，找到的东西会摆在这里'))}</span><button data-push="login">${esc(t('登录'))}</button></div>`;
    else if (state === 'loading') shelf = '<div class="sk"></div><div class="sk"></div><div class="sk"></div>';
    else if (state === 'error') shelf = `<div class="cpet-objmsg"><span>${esc(t('柜子没打开'))}</span><button data-state="normal">${esc(t('重试'))}</button></div>`;
    else if (state === 'nothing-found') shelf = `<div class="e" role="img" aria-label="${esc(t('柜子还空着'))}"></div>`;
    else shelf = shelfHTML(state === 'many-found' ? MANY : M.found, 3);

    let ask = '';
    if (state === 'ask') ask = ASK[3].a.map((a, i) => `<button data-ans="${i}">${esc(t(a[0]))}</button>`).join('') + `<button class="skip" data-skip>${esc(t('不说'))}</button>`;
    else if (!s) ask = `<button class="go" data-back>${esc(t('去看故事'))}</button>`;
    else ask = s.questions.map((q) => `<button data-q>${esc(q)}</button>`).join('');

    const two = signedIn && s ? `<div class="cpet-two"><button data-sheet="remember">${I('bookmark', 18)}${esc(t('它记得'))}${M.mem.length ? `<em>${M.mem.length}</em>` : ''}</button><button data-sheet="letters">${I('envelope', 18)}${esc(t('信'))}${M.letters.length ? `<em>${M.letters.length}</em>` : ''}</button></div>` : '';
    return `<div class="cpet">${bar}${more}${bub}${figure}${name}<div class="cpet-shf" style="margin-top:${fig ? -2 : 14}px"></div>
      <div class="cpet-obj" aria-label="${esc(t('收藏柜'))}">${shelf}</div><div class="cpet-shf"></div>
      <div class="cpet-ask">${ask}</div>${two}<div class="cpet-fill"></div></div>`;
  }

  /* no row scrolls sideways (the pet screen swipes back to Story): the newest that fit, then the dashed place or 全部 N */
  const MANY = Array.from({ length: 12 }, (_, i) => ({ img: `assets/city-pet/c${i % 2 ? 3 : 1}.jpg`, label: i % 2 ? '街区印章 · 永嘉路' : '物件卡 · 老邮筒' }));
  function shelfHTML(list, slots) {
    const room = Math.max(1, slots - 1); const more = list.length > room; const shown = more ? list.slice(0, room) : list;
    return shown.map((f) => `<button class="ph" style="background-image:url(${f.img})" aria-label="${esc(t(f.label))}" data-toast="${esc(t(f.label))}"></button>`).join('')
      + (more ? `<button class="all" data-sheet="shelf">${esc(t('全部'))} ${list.length}</button>` : `<div class="e"${list.length ? ' aria-hidden="true"' : ` role="img" aria-label="${esc(t('柜子还空着'))}"`}></div>`);
  }
  function bind(root, ctx) {
    const obj = root.querySelector('.cpet-obj');
    if (obj && obj.querySelector('.ph, .e, .all')) {
      // measured once laid out (bind runs before the page is on screen)
      const fit = () => { if (!obj.clientWidth) return; const slots = Math.max(2, Math.floor((obj.clientWidth - 68 + 14) / 106));
        obj.innerHTML = shelfHTML(ctx.state === 'many-found' ? MANY : ctx.state === 'nothing-found' ? [] : M.found, slots); };
      requestAnimationFrame(() => requestAnimationFrame(fit));
    }
    const s = ctx.state === 'unknown-theme' ? XMAS : STORY;
    const lineEl = root.querySelector('[data-line]'); const fig = root.querySelector('[data-poke]');
    const say = (text) => {
      if (lineEl) lineEl.textContent = t(text);
      if (fig) { fig.classList.remove('hop'); void fig.offsetWidth; fig.classList.add('hop'); }
      P.haptic && P.haptic('light');
    };
    if (fig) fig.addEventListener('animationend', () => fig.classList.remove('hop'));
    const next = () => { const r = s.replies; if (r.length) say(r[M.k++ % r.length]); };
    if (fig && ctx.state !== 'no-story') fig.addEventListener('click', next);
    else if (fig) fig.addEventListener('click', () => say('故事还没开始。去故事那边，我们出发吧。'));
    root.querySelectorAll('[data-q]').forEach((b) => b.addEventListener('click', next));
    root.querySelectorAll('[data-ans]').forEach((b) => b.addEventListener('click', () => {
      const a = ASK[3].a[+b.dataset.ans]; M.mem = M.mem.filter((m) => m.k !== ASK[3].id).concat([{ k: ASK[3].id, b: a[1], at: '慎成里' }]);
      say('记住了。'); P.nav.setState('normal'); P.toast(t('它记住了'));
    }));
    root.querySelectorAll('[data-skip]').forEach((b) => b.addEventListener('click', () => P.nav.setState('normal')));
    root.querySelectorAll('[data-keep]').forEach((b) => b.addEventListener('click', () => {
      const d = today(); const km = ctx.state === 'letter' ? 1.24 : null;
      const done = ctx.state === 'letter' ? STORY.stopsDone : STORY.stopsTotal;
      const had = M.letters.findIndex((l) => l.day === d);
      const L = { day: d, km, done, total: STORY.stopsTotal, by: STORY.character };
      if (had >= 0) M.letters[had] = L; else M.letters.unshift(L);
      P.haptic && P.haptic('success'); P.toast(t(had >= 0 ? '今天的信已更新' : '收进柜子了')); P.nav.setState('normal');
    }));
  }

  const head = (title) => `<div class="cpet-shh"><button data-close aria-label="${esc(t('关闭'))}">${I('xmark', 16)}</button><b>${esc(t(title))}</b><span></span></div>`;
  const remember = () => ({ html: `${head('它记得')}<div class="cpet-rem" style="margin-top:14px">${M.mem.length ? M.mem.map((m, i) => `<div class="r"><div><b>${esc(t(m.b))}</b><small>${esc(t(m.at + '那次你说的'))}</small></div><button data-forget="${i}" aria-label="${esc(t('忘掉：' + m.b))}">${esc(t('忘掉'))}</button></div>`).join('')
    : `<div class="r"><div><small>${esc(t('还没记住什么。走完一站，它偶尔会问一句。'))}</small></div></div>`}</div><p class="cpet-nt">${esc(t('只存在这台手机里'))}</p>` });
  const letters = () => ({ html: head('信') + (M.letters.length ? `<div class="group cpet-lts">${M.letters.map((l, i) => `<div class="cell" role="button" data-letter="${i}" data-sheet="letter"><div class="tx"><b>${esc(l.day)} · ${esc(l.by)}</b><span>${esc(letterLines({ stopsDone: l.done, stopsTotal: l.total }, l.km).a.join(' '))}</span></div></div>`).join('')}</div><p class="cpet-nt">${esc(t('只存在这台手机里'))}</p>`
    : `<p class="cpet-nt">${esc(t('还没有信。走完一段，点「收工」。'))}</p>`) });

  const letterSheet = () => { const l = M.letters[M.sel || 0] || M.letters[0]; if (!l) return { html: head('信') };
    const L = letterLines({ stopsDone: l.done, stopsTotal: l.total }, l.km);
    return { html: `${head(l.day)}<div class="cpet-lt-wrap" style="padding:18px 20px 24px"><div class="cpet-lt" style="animation:none"><div class="cpet-pm" aria-hidden="true">${esc(l.day)}</div><h5>${esc(t('今天的你'))}</h5><p>${L.a.map(esc).join('<br>')}</p><p style="margin-top:10px">${L.b.map(esc).join('<br>')}</p><div class="sg2">${esc(l.by)}</div></div></div>` }; };
  const shelfSheet = () => ({ html: `${head('找到的东西')}<div class="cpet-grid">${MANY.map((f) => `<div class="ph" role="img" aria-label="${esc(t(f.label))}" style="background-image:url(${f.img})"></div>`).join('')}</div>` });
  document.addEventListener('click', (e) => { const c = e.target.closest && e.target.closest('[data-letter]'); if (c) M.sel = +c.dataset.letter; }, true);

  P.page({
    id: 'city-pet', title: '宠物', area: '玩法', route: null,
    states: ['normal', 'ask', 'letter', 'last-stop', 'no-story', 'unknown-theme', 'nothing-found', 'many-found', 'loading', 'error', 'signed-out'],
    nav: false, large: false, dockHide: true,
    sheets: { remember, letters, letter: letterSheet, shelf: shelfSheet },
    render: ({ state }) => body(state),
    bind: (root, ctx) => {
      bind(root, ctx);
      // 忘掉 inside the sheet: delegated, the sheet lives outside the page
      if (!P.__cpetForget) {
        P.__cpetForget = true;
        document.addEventListener('click', (e) => {
          const b = e.target.closest && e.target.closest('[data-forget]'); if (!b) return;
          const r = b.closest('.r'); const i = +b.dataset.forget; const m = M.mem[i];
          if (m) M.mem = M.mem.filter((x) => x !== m);
          if (r) r.classList.add('go'); P.haptic && P.haptic('light');
        });
      }
    },
  });
  P.cityPet = { body: (state) => body(state || 'normal', { embedded: true }), bind };
  if (P.parents) P.parents['city-pet'] = 'orienteering';
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { ask: P.stateNames.ask || '问一句', letter: P.stateNames.letter || '收工信', 'last-stop': P.stateNames['last-stop'] || '最后一站', 'no-story': P.stateNames['no-story'] || '故事没开始', 'unknown-theme': P.stateNames['unknown-theme'] || '没有角色图', 'nothing-found': P.stateNames['nothing-found'] || '柜子空着', 'many-found': P.stateNames['many-found'] || '找到很多' });
  if (!P.icons.bookmark) P.icons.bookmark = '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M6 4h12v16l-6-4-6 4z"/>';
  if (!P.icons.envelope) P.icons.envelope = '<rect x="3" y="6" width="18" height="13" rx="2" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M4 8l8 6 8-6"/>';

  Object.assign(window.__EN = window.__EN || {}, {
    '宠物': 'Pet', '消息': 'Messages', '故事': 'Story', '关闭': 'Close', '更多': 'More', '收工': 'Call it a day', '全部忘掉': 'Forget all',
    '全部忘掉？': 'Forget everything?', '它会忘掉你说过的每一句。': 'It forgets every answer you gave.', '已全部忘掉': 'All forgotten',
    '故事还没开始。去故事那边，我们出发吧。': "The story hasn't started. Go to Story and let's set off.", '最后一站也走完了。收工吧？': 'That was the last stop. Call it a day?',
    '去看故事': 'Go to Story', '收藏柜': 'Cabinet', '柜子还空着': 'The cabinet is empty', '柜子没打开': "The cabinet didn't open", '重试': 'Try again',
    '登录后，找到的东西会摆在这里': 'Sign in and what you find goes here', '登录': 'Sign in', '它记得': 'It remembers', '信': 'Letters', '不说': 'Skip',
    '记住了。': 'Got it.', '它记住了': 'Remembered', '收工信': "Day's letter", '今天的你': 'You today', '收进柜子': 'Keep in the cabinet', '先不收工': 'Not yet',
    '今天的信已更新': "Today's letter updated", '收进柜子了': 'Kept', '只存在这台手机里': 'Only on this phone', '忘掉': 'Forget',
    '还没记住什么。走完一站，它偶尔会问一句。': 'Nothing yet. After a stop it sometimes asks.', '还没有信。走完一段，点「收工」。': 'No letters yet. Tap “Call it a day” after a walk.',
    '白袜团长，戳一下': 'White Socks, poke', '讲故事的人，戳一下': 'Storyteller, poke',
    '刚才那段路，你喜欢安静点还是热闹点？': 'That last stretch: quiet or lively?', '要是路上有楼梯呢？': 'And if there are stairs?',
    '路过咖啡馆，你会进去吗？': 'Passing a café, do you go in?', '老房子和新店，你多看哪个？': 'Old houses or new shops: which do you look at?',
    '安静的路': 'Quiet streets', '热闹的街': 'Lively streets', '喜欢安静的路': 'Likes quiet streets', '喜欢热闹的街': 'Likes lively streets',
    '爬就爬': "Stairs are fine", '能不爬就不爬': 'Rather not', '楼梯不在话下': "Doesn't mind stairs", '不爬楼梯': 'No stairs',
    '多坐会儿': 'Stay a while', '带一杯走': 'Take one to go', '不喝咖啡': 'No coffee', '咖啡馆可以多坐会儿': 'Happy to sit in cafés', '咖啡带走就好': 'Coffee to go',
    '老房子': 'Old houses', '新店': 'New shops', '爱看老房子': 'Loves old houses', '爱逛新店': 'Likes new shops',
    '永嘉路那次你说的': 'You said it at Yongjia Road', '慎成里那次你说的': 'You said it at Shenchengli', '嘉澜庭那次你说的': 'You said it at Jialan Court',
    '物件卡 · 老邮筒': 'Object card · Old postbox', '全部': 'All', '找到的东西': 'Found', '街区印章 · 永嘉路': 'District stamp · Yongjia Road',
  });
})(window.Proto);
