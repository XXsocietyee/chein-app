// wave-1224 O5 proposal (owner review): play-session recovery screens — a game never loses progress or traps the player.
// Native: SwiftUI L19PlayRecoveryView (CheinUI/Sources/L19Games/L19PlayResilience.swift) on branch qa/fix-o5-1224.
// Every screen: what happened · one safe way on · 保存并退出. Player side, dark. No sample progress on any screen.
(function (P) {
  const S = {
    'recover-pending': { icon: '⟳', tone: 'var(--warning, #FF9F0A)', t: '上次提交还没确认', d: '已经向服务器核对过。可以再核对一次，或重新发送同一个答案，不会重复计分。', b: [['再核对一次', 'primary', '{"state":"normal"}'], ['重新发送同一个答案', 'secondary', '{"state":"normal"}'], ['先看站点', 'secondary', '{"state":"normal"}']] },
    'recover-resumed': { icon: 'Ⅱ', tone: 'var(--text, #fff)', t: '欢迎回来', d: '进度已从服务器读取。计时和现场任务暂停中，准备好再继续。', b: [['继续这一局', 'primary', '{"state":"normal"}']] },
    'recover-account': { icon: '!', tone: 'var(--warning, #FF9F0A)', t: '已切换账号', d: '上一个账号的进度不会显示，也不会用这个账号提交。', b: [['重新读取', 'primary', '{"state":"normal"}'], ['退出', 'secondary', '{"back":""}']], noSave: true },
    'recover-version': { icon: '↻', tone: 'var(--warning, #FF9F0A)', t: '这一局更新了版本', d: '已完成的站点保留在服务器上。新旧版本不会混在一起。', b: [['用新版本继续', 'primary', '{"state":"normal"}']] },
    'recover-permission': { icon: '⌖', tone: 'var(--warning, #FF9F0A)', t: '没有拿到权限', d: '可以去设置打开，或改用现场编号继续。', b: [['改用现场编号', 'primary', '{"state":"normal"}'], ['去设置打开', 'secondary', '{"toast":"打开系统设置"}']] },
    'recover-model': { icon: '✦', tone: 'var(--warning, #FF9F0A)', t: '识别暂时用不了', d: '这一站可以改用现场编号或手动答题完成。', b: [['不用它继续', 'primary', '{"state":"normal"}']] },
    'recover-web': { icon: '⚠', tone: 'var(--danger, #FF453A)', t: '游戏没有正常打开', d: '进度已保存在本机。可以重新载入，或保存后退出。', b: [['重新载入游戏', 'primary', '{"state":"normal"}']] },
    'station-closed': { icon: '⛔', tone: 'var(--danger, #FF453A)', t: '这一站现在去不了', d: '场地已打烊或暂不安全。不要进入，换一站或保存后退出。', b: [['安全跳过这一站', 'primary', '{"state":"normal"}'], ['换一站', 'secondary', '{"state":"normal"}']] },
    'sharing-off': { icon: '⌀', tone: 'var(--text, #fff)', t: '已停止共享位置', d: '队友不会再收到你的新位置。', b: [['自己继续', 'primary', '{"state":"normal"}']] },
  };
  const states = ['normal'].concat(Object.keys(S));
  P.page({
    id: 'review-o5-play-recovery',
    title: '恢复与安全退出',
    area: '评审 · O5',
    route: null,
    states,
    tabbar: false,
    nav: { title: '城市定向', clear: true },
    render: ({ state, esc }) => {
      if (state === 'normal' || !S[state]) {
        return `<div style="padding:16px"><div class="card" style="padding:16px"><b>O5 提案：游戏恢复页</b><div class="small" style="margin-top:8px">在评审面板切换状态查看每个恢复页。每页：发生了什么 · 一个安全的继续方式 · 保存并退出（Close 在左上，原生 data-native="cover.full"）。</div></div></div>`;
      }
      const s = S[state];
      const btn = ([t, k, then]) => `<button class="btn ${k}" data-native="button" style="margin-top:12px" data-busy data-busy-then='${then}'>${esc(t)}</button>`;
      const save = s.noSave ? '' : `<button class="btn secondary" data-native="button" style="margin-top:12px" data-toast="已保存，进度在服务器上，下次从这里继续" data-back>保存并退出</button>`;
      return `<div data-native="cover.full" style="min-height:100%;display:grid;place-items:center;padding:16px;background:var(--bg,#000)">
        <div class="card" style="width:100%;padding:20px 16px;text-align:center">
          <div aria-hidden="true" style="font:700 28px var(--sysd);color:${s.tone}">${s.icon}</div>
          <div style="font:700 20px var(--sysd);margin-top:8px">${esc(s.t)}</div>
          <div class="small" style="margin-top:8px;opacity:.7">${esc(s.d)}</div>
          ${s.b.map(btn).join('')}${save}
        </div></div>`;
    },
  });
})(window.Proto);
