/* topic-template lane · owner review 5: story cards flip and zoom.
   Tapping a chapter card (the fanned deck or the 章节 list on topic-detail's 剧情 tab) lifts it, flips it 180° in 3D
   while it grows to a near-full-screen card; the back shows the chapter (cover, title, synopsis, stations, characters,
   开始这一章). ✕, the scrim or Esc flips it back down into the spot it came from. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const esc = P.esc;
  const I = P.icon;

  tt.css('flip', `
body .tt5f-scrim{position:absolute;inset:0;z-index:72;background:rgba(0,0,0,.5);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);opacity:0;transition:opacity .45s}
body .tt5f-scrim.on{opacity:1}
body .tt5f{position:absolute;z-index:73;perspective:1400px;transition:left .62s cubic-bezier(.3,1.18,.4,1),top .62s cubic-bezier(.3,1.18,.4,1),width .62s cubic-bezier(.3,1.18,.4,1),height .62s cubic-bezier(.3,1.18,.4,1)}
body .tt5f .in{position:absolute;inset:0;transform-style:preserve-3d;transition:transform .7s cubic-bezier(.3,1.25,.45,1)}
body .tt5f.open .in{transform:rotateY(180deg)}
body .tt5f .fc{position:absolute;inset:0;border-radius:22px;overflow:hidden;backface-visibility:hidden;-webkit-backface-visibility:hidden;box-shadow:0 30px 70px rgba(0,0,0,.6)}
body .tt5f .fr{background:center/cover #222;display:flex;align-items:flex-end;padding:14px}
body .tt5f .fr::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,transparent 45%,rgba(0,0,0,.8))}
body .tt5f .fr b{position:relative;z-index:1;font:600 15px var(--sysd)}
body .tt5f .bk{transform:rotateY(180deg);background:rgba(24,24,28,.9);backdrop-filter:blur(30px) saturate(160%);-webkit-backdrop-filter:blur(30px) saturate(160%);border:.5px solid rgba(255,255,255,.14);display:flex;flex-direction:column}
body .tt5f .bk .cv{height:200px;flex:0 0 auto;background:center/cover;position:relative}
body .tt5f .bk .cv::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.1),rgba(24,24,28,.95))}
body .tt5f .bk .x{position:absolute;right:12px;top:12px;z-index:2;width:36px;height:36px;border-radius:50%;border:.5px solid rgba(255,255,255,.2);background:rgba(0,0,0,.35);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;display:grid;place-items:center;cursor:pointer}
body .tt5f .bk .hd{position:absolute;left:18px;right:18px;bottom:14px;z-index:1}
body .tt5f .bk .hd small{display:block;font:600 12px var(--sys);letter-spacing:1px;color:#FFB340}
body .tt5f .bk .hd b{display:block;font:700 24px/1.25 var(--sysd);margin-top:4px}
body .tt5f .bk .sc{flex:1;overflow-y:auto;padding:14px 18px 18px;scrollbar-width:none}
body .tt5f .bk .meta{font-size:13px;color:var(--ink3);margin-bottom:10px}
body .tt5f .bk p{margin:0 0 18px;font-size:15px;line-height:1.7;color:var(--ink2)}
body .tt5f .bk h5{margin:0 0 10px;font:600 13px var(--sys);color:var(--ink3);letter-spacing:.5px}
body .tt5f .bk .st{display:flex;gap:10px;align-items:center;padding:10px 0;border-top:.5px solid rgba(255,255,255,.08)}
body .tt5f .bk .st i{width:24px;height:24px;border-radius:50%;background:#FF8A3D;color:#111;font:800 12px var(--sysd);font-style:normal;display:grid;place-items:center;flex:0 0 auto}
body .tt5f .bk .st b{display:block;font:600 15px var(--sysd)}
body .tt5f .bk .st span{display:block;font-size:12.5px;color:var(--ink3)}
body .tt5f .bk .cast{display:flex;gap:14px;margin:6px 0 18px;overflow-x:auto;scrollbar-width:none}
body .tt5f .bk .cast div{flex:0 0 auto;text-align:center;font-size:12px;color:var(--ink2);width:64px}
body .tt5f .bk .cast img{width:52px;height:52px;border-radius:50%;object-fit:cover;display:block;margin:0 auto 4px}
body .tt5f .bk .go{flex:0 0 auto;margin:0 18px 18px;height:52px;border-radius:26px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 16px var(--sys);cursor:pointer}
body .tt5f.open .bk .sc>*{animation:tt5fIn .5s .35s both cubic-bezier(.3,1.2,.5,1)}
@keyframes tt5fIn{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}
body .tt5f-src-hide{visibility:hidden}
@media (prefers-reduced-motion: reduce){body .tt5f,body .tt5f .in{transition-duration:.01ms}}
`);

  let cur = null;
  function back(ch, i, img, D, TD) {
    const [k, t] = ch.title.split(' · ');
    const mins = ch.nodes.reduce((a, n) => a + n.mins, 0);
    const cast = (TD.cast || []).map((c) => `<div><img src="${c.face}" alt="">${esc(c.name)}</div>`).join('');
    const stations = ch.nodes.map((n, j) => `<div class="st"><i>${j + 1}</i><div><b>${esc(n.name)}</b><span>${esc(n.addr || '')} · 约 ${n.mins} 分钟 · ${esc(n.game || '')}</span></div></div>`).join('');
    return `<div class="cv" style="background-image:url(${img})"><button class="x" data-tt5f-close aria-label="收起章节卡">${I('xmark', 16)}</button><div class="hd"><small>${esc(k || '第 ' + (i + 1) + ' 章')}</small><b>${esc(t || ch.title)}</b></div></div>
      <div class="sc"><div class="meta">${ch.nodes.length} 个节点 · 约 ${mins} 分钟</div><p>${esc(ch.story || '')}</p>
        <h5>人物</h5><div class="cast">${cast}</div><h5>站点</h5>${stations}</div>
      <button class="go" data-tt5f-go>开始这一章</button>`;
  }
  tt.flip = function (src, i) {
    if (cur) return;
    const phone = document.getElementById('phone'); if (!phone || !src) return;
    const D = P.data.tt; const TD = D && D.topicDetail; const ch = D && D.chapters && D.chapters[i]; if (!ch) return;
    const img = (TD && TD.chapterImgs && TD.chapterImgs[i]) || '';
    const pr = phone.getBoundingClientRect(); const r = src.getBoundingClientRect();
    const scale = pr.width / phone.offsetWidth || 1;
    const from = { left: (r.left - pr.left) / scale, top: (r.top - pr.top) / scale, width: r.width / scale, height: r.height / scale };
    const W = phone.offsetWidth; const H = phone.offsetHeight;
    const to = { left: 14, top: 64, width: W - 28, height: H - 64 - 40 };
    const scrim = document.createElement('div'); scrim.className = 'tt5f-scrim';
    const card = document.createElement('div'); card.className = 'tt5f'; card.setAttribute('role', 'dialog'); card.setAttribute('aria-label', ch.title);
    const [k] = ch.title.split(' · ');
    card.innerHTML = `<div class="in"><div class="fc fr" style="background-image:url(${img})"><b>${esc(k)}</b></div><div class="fc bk">${back(ch, i, img, D, TD)}</div></div>`;
    Object.entries(from).forEach(([p, v]) => { card.style[p] = v + 'px'; });
    phone.appendChild(scrim); phone.appendChild(card);
    src.classList.add('tt5f-src-hide');
    cur = { card, scrim, src, from };
    requestAnimationFrame(() => requestAnimationFrame(() => {
      scrim.classList.add('on'); card.classList.add('open');
      Object.entries(to).forEach(([p, v]) => { card.style[p] = v + 'px'; });
    }));
    const close = () => {
      if (!cur) return; const c = cur; cur = null;
      c.scrim.classList.remove('on'); c.card.classList.remove('open');
      Object.entries(c.from).forEach(([p, v]) => { c.card.style[p] = v + 'px'; });
      setTimeout(() => { c.card.remove(); c.scrim.remove(); c.src.classList.remove('tt5f-src-hide'); }, 680);
    };
    scrim.addEventListener('click', close);
    card.addEventListener('click', (e) => {
      if (e.target.closest('[data-tt5f-close]')) { close(); return; }
      if (e.target.closest('[data-tt5f-go]')) { close(); setTimeout(() => P.nav.push('play-session'), 500); }
    });
    const esc2 = (e) => { if (e.key === 'Escape') { close(); document.removeEventListener('keydown', esc2); } };
    document.addEventListener('keydown', esc2);
  };
})(window.Proto);
