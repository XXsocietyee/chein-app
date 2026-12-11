/* Audit-2 fixes for the clubs-a lane (ada/AUDIT-2.md §4).
   - P1 #12 club 帖文 cards: 编辑 / 置顶 / 历史 / 删除 / 举报 move from a row of small text buttons into the post's ⋯ menu.
   - P1 #6 club-detail tabs: underline aligns with the tab labels (no double inset).
   - #32 club-ai-plan: the 项目工具 → AI 策划 item now opens a real page instead of a dead link.
   - Hit areas ≥ 44 pt for the remaining small text buttons in the club header. */
(function (P) {
  'use strict';
  const I = P.icon; const esc = P.esc;
  const st = document.createElement('style');
  st.textContent = `
.clubs-a-post .clubs-a-mod{display:none}
.clubs-a-tabs .seg{margin:0}
.clubs-a-quit,.cz-chan{min-height:44px}
.cz-ai .hero{margin:4px 16px 16px;padding:18px;border-radius:20px;background:linear-gradient(135deg,rgba(94,92,230,.35),rgba(10,132,255,.18));border:.5px solid rgba(255,255,255,.12)}
.cz-ai .hero b{display:block;font:700 20px var(--sysd);margin-bottom:6px}
.cz-ai .hero p{margin:0;color:var(--ink2);font-size:14px;line-height:1.5}
.cz-ai .plan{margin:0 16px 12px;padding:14px 16px;border-radius:18px;background:var(--elev)}
.cz-ai .plan b{display:block;font:700 17px var(--sysd)}
.cz-ai .plan .meta{display:flex;flex-wrap:wrap;gap:6px 14px;margin:8px 0 10px;color:var(--ink2);font-size:13px}
.cz-ai .plan ol{margin:0;padding-left:20px;color:var(--ink2);font-size:14px;line-height:1.6}
.cz-ai .think{display:flex;flex-direction:column;align-items:center;gap:14px;padding:60px 24px;text-align:center;color:var(--ink2)}
.cz-ai .think i{width:44px;height:44px;border-radius:50%;border:3px solid rgba(255,255,255,.15);border-top-color:#0A84FF;animation:spin 1s linear infinite}
`;
  document.head.appendChild(st);

  // ⋯ on a club post → its moderation actions
  document.addEventListener('click', (e) => {
    const more = e.target.closest('.clubs-a-post [data-t2="more"]');
    if (!more) return;
    const post = more.closest('.clubs-a-post'); const mod = post && post.querySelector('.clubs-a-mod');
    if (!mod || !mod.children.length) return;
    e.stopPropagation(); e.preventDefault();
    const id = post.dataset.post || post.dataset.tid || '';
    const items = [...mod.children].map((b, i) => ({ t: b.textContent.trim(), destructive: /删除|举报/.test(b.textContent), czmod: id + '|' + i }));
    P.openActionSheet({ title: '帖文', items });
  }, true);
  document.addEventListener('click', (e) => {
    const it = e.target.closest('[data-czmod]'); if (!it) return;
    const [id, i] = it.dataset.czmod.split('|');
    P.closeOverlays();
    const scr = document.querySelector('#stack > .screen:last-child');
    const post = scr && [...scr.querySelectorAll('.clubs-a-post')].find((p) => (p.dataset.post || p.dataset.tid || '') === id);
    const b = post && post.querySelector('.clubs-a-mod').children[+i];
    if (b) setTimeout(() => b.click(), 260);
  });

  // club-ai-plan: an organiser's AI event planner (was a dead link)
  const PLANS = [
    { t: '周五夜行 · 外滩到北外滩', meta: ['周五 19:30', '2.5 小时', '12–20 人', '¥0 起'], steps: ['老码头集合，发每人一张线索卡', '沿中山东二路三站解谜，组队计分', '外白渡桥拍合照，盖俱乐部印章', '北外滩收尾，最快小队得限定邮票'] },
    { t: '周末胶片散步 · 苏州河', meta: ['周六 14:00', '3 小时', '8–12 人', '¥39 含胶卷'], steps: ['四行仓库集合，领一卷胶片', '沿河四个机位，每站拍 6 张', '在合作咖啡店冲扫', '帖文里发作品，评出本周封面'] },
  ];
  P.page({
    id: 'club-ai-plan', title: 'AI 策划', area: '俱乐部', route: null, large: false,
    states: ['normal', 'generating', 'result', 'error'],
    render: ({ state }) => {
      const form = `<div class="hero"><b>让 AI 帮你策划一场活动</b><p>说说想办什么样的活动，几个人、什么时候、什么氛围。会给你两份可以直接发布的方案。</p></div>
        <div class="field"><label for="cz-ai-q">活动想法</label><textarea id="cz-ai-q" placeholder="例如：周五晚上带新人走一次外滩，轻松一点，结束能拍合照">周五晚上带新人走一次外滩，轻松一点，结束能拍合照</textarea><div class="hint"><span>越具体，方案越贴合</span></div></div>
        <div class="field"><label for="cz-ai-n">预计人数</label><input id="cz-ai-n" inputmode="numeric" value="15"></div>`;
      if (state === 'generating') return `<div class="cz-ai"><div class="think"><i aria-hidden="true"></i><b>正在策划…</b><span>参考俱乐部过去 6 场活动和附近的主题路线</span></div></div>`;
      if (state === 'error') return `<div class="cz-ai">${P.ui.error({ title: '策划没有完成', detail: '网络不稳定，你的想法已保留，点重试再来一次', on: { state: 'generating' } })}</div>`;
      if (state === 'result') return `<div class="cz-ai"><div class="group-title">两份方案</div>${PLANS.map((p) => `<div class="plan"><b>${esc(p.t)}</b><div class="meta">${p.meta.map((m) => `<span>${esc(m)}</span>`).join('')}</div><ol>${p.steps.map((s) => `<li>${esc(s)}</li>`).join('')}</ol><div class="row" style="margin-top:12px;gap:8px"><button class="btn secondary small" data-toast="已存为草稿">存草稿</button><button class="btn primary small" style="width:auto;padding:0 16px" data-sheet="publish">用这份发布</button></div></div>`).join('')}<div class="pad"><button class="btn secondary" data-state="normal">换个想法</button></div></div>`;
      return `<div class="cz-ai">${form}<div class="cta"><button class="btn primary" data-busy data-busy-then='{"state":"result"}'>${I('sparkle', 18)}生成方案</button></div></div>`;
    },
  });
})(window.Proto);
