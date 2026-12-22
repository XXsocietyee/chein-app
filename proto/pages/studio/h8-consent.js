/* studio · H8 · studio-consent — 分享与记录的同意.
   Three consents, one layout:
     区域分享 (App/StudioCompanionView.swift: both seats agree, then each hand-picks a ≈ 500 m area; 2 minutes; never
       reads device location; either side can stop at any time),
     本局记忆 (App/StudioPersonalMemoryPanel.swift: only team-reached categories 合作题 / 分支选择 / 地点题; 仅本人可见,
       not sent to the team or AI; 24 h; "我同意覆盖本人原有记忆"; clear any time),
     相机对照 (App/StudioDirectorObservation.swift: public signs only, live view on this device, no photos kept, nothing
       uploaded, not used for judging; 手动观察 instead).
   States cover both-must-consent: mine pending / partner pending / both / expired / declined / revoked. */
(function (P) {
  'use strict';
  const H = P.studioH8; const esc = P.esc; const I = P.icon;

  const KINDS = {
    share: {
      seg: '区域分享', ic: 'h8area', title: '和小满临时分享区域', both: true,
      yes: ['各自在地图上手动点选一个区域', '只显示约 500 米范围', '2 分钟后自动清除', '任何一方可随时停止'],
      no: ['不读取设备定位', '不保存行走轨迹', '不加好友、不自动开局'],
      ok: '同意分享', sw: '我已知道不要选住址等私密地点',
    },
    record: {
      seg: '本局记忆', ic: 'h8rec', title: '保存本局记忆', both: false,
      yes: ['只记全队达成的类别：合作题 · 分支选择 · 地点题', '仅本人可见', '保存 24 小时，可随时清除'],
      no: ['不代表你到访过或作过哪种选择', '不发给队伍或 AI', '不影响主线'],
      ok: '同意并保存', sw: '我同意覆盖本人原有记忆',
    },
    camera: {
      seg: '相机对照', ic: 'h8cam', title: '用相机对照公共标牌', both: false,
      yes: ['仅本机实时取景', '只对照公共标牌文字', '可随时关闭，改为手动观察'],
      no: ['不存照片', '不上传识别结果', '不用于判题'],
      ok: '继续', sw: '我会在安全处停稳，避开人脸、车牌和私人信息',
    },
  };
  const STATES = ['normal', 'record', 'camera', 'pending', 'granted', 'consent-expired', 'declined', 'revoked', 'partner-offline', 'permission-denied', 'loading', 'error', 'offline'];
  const kindOf = (st, S) => (st === 'record' ? 'record' : st === 'camera' ? 'camera' : S.kind);

  P.page({
    id: 'studio-consent', title: '同意', area: '主题工作室', route: null, parent: 'studio-crew',
    states: STATES,
    nav: { title: '分享与记录的同意' },
    render: ({ state, params }) => {
      const S = H.store('studio-consent', state, (st) => ({ kind: st === 'record' ? 'record' : st === 'camera' ? 'camera' : 'share', sw: st === 'pending' || st === 'granted', left: 104 }));
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '同意状态未确认', detail: '请刷新后再操作', label: '重新核对' });
      if (state === 'permission-denied') return `${P.ui.noPermission({ title: '相机权限未开启', detail: '可在 设置 › 城瘾 中打开，或改为手动观察', action: { label: '手动观察', on: { back: '' } } })}<div class="h8-cta" style="padding-top:0"><button type="button" class="btn secondary" data-toast="已打开系统设置">打开设置</button></div>`;
      const k = kindOf(state, S); const K = KINDS[k];
      const seg = `<div style="margin:0 0 14px">${P.ui.seg(Object.keys(KINDS).map((x) => KINDS[x].seg), Object.keys(KINDS).indexOf(k), null, 'segmented')}</div>`;
      const ban = state === 'offline' ? H.banner('offline') : state === 'partner-offline' ? H.banner('partner-offline') : '';
      const mine = state === 'pending' || state === 'granted' ? 'y' : state === 'declined' ? 'n' : 'w';
      const mate = state === 'granted' || state === 'pending' ? (state === 'granted' ? 'y' : 'w') : state === 'partner-offline' ? '' : 'y';
      const lab = { y: '已同意', w: '待同意', n: '已拒绝', '': '离线' };
      const both = K.both ? `<div class="h8-tick-card" style="margin-top:14px"><div class="between"><span class="small muted">双方都同意才会开启</span>${state === 'consent-expired' ? H.pill('已过期', 'red', 'clock') : state === 'granted' || state === 'revoked' ? '' : H.pill(`${Math.floor(S.left / 60)}:${String(S.left % 60).padStart(2, '0')} 后失效`, 'gold', 'clock')}</div>
          <div class="h8-row2" style="margin-top:10px"><div class="row">${H.av(H.ME, 30)}<span class="small"><b>你</b><br><span class="h8-who2"><span><i class="${mine}"></i>${lab[mine]}</span></span></span></div>
          <div class="row">${H.av(H.MATE, 30, state === 'partner-offline' ? { off: true } : {})}<span class="small"><b>小满</b><br><span class="h8-who2"><span><i class="${mate}"></i>${state === 'pending' ? '待同意' : lab[mate]}</span></span></span></div></div></div>` : '';
      const list = `<div class="h8-gt">会</div><div class="h8-card">${K.yes.map((t) => `<div class="h8-li"><span class="k y">${I('check', 14)}</span><span>${esc(t)}</span></div>`).join('')}</div>
        <div class="h8-gt">不会</div><div class="h8-card">${K.no.map((t) => `<div class="h8-li"><span class="k n">${I('xmark', 12)}</span><span>${esc(t)}</span></div>`).join('')}</div>`;
      const sw = `<div class="h8-card" style="margin-top:14px">${H.ci({ t: K.sw, tg: S.sw, cb: H.cb('conSw') })}</div>`;
      let acts;
      if (state === 'granted') acts = `<div class="h8-cta">${H.pill(K.both ? '双方已同意' : '已同意', 'jade', 'check')}<button type="button" class="btn danger"${H.cb('conRevoke', k)}>${k === 'record' ? '清除并撤回' : '撤回同意'}</button></div>`;
      else if (state === 'pending') acts = `<div class="h8-cta"><button type="button" class="btn secondary busy" disabled aria-label="等待小满"></button><button type="button" class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '撤回同意？', msg: '本局不能再发起区域分享', ok: '撤回', danger: true, then: { state: 'revoked' } }))}'>撤回</button></div>`;
      else if (state === 'consent-expired') acts = `<div class="h8-cta"><button type="button" class="btn secondary" disabled>邀请已过期</button><button type="button" class="btn secondary" data-back>返回</button></div>`;
      else if (state === 'declined') acts = `<div class="h8-cta"><button type="button" class="btn secondary" disabled>已拒绝 · 本局已关闭</button><button type="button" class="btn secondary" data-back>返回</button></div>`;
      else if (state === 'revoked') acts = `<div class="h8-cta">${H.pill(k === 'record' ? '已撤回 · 记忆已清除' : '已撤回 · 选区已清除', 'mute', 'check')}<button type="button" class="btn secondary" data-back>返回</button></div>`;
      else {
        const dis = !S.sw || state === 'offline' || state === 'partner-offline';
        acts = `<div class="h8-cta"><button type="button" class="btn primary" data-h8-ok${dis ? ' disabled' : H.cb('conOk', [k, params && params.from ? params.from : ''])}>${esc(K.ok)}</button>
          <button type="button" class="btn secondary"${H.cb('conNo', k)}>${k === 'camera' ? '手动观察' : '不同意'}</button></div>`;
      }
      return `${ban}${seg}<div class="h8-cons"><span class="big">${I(K.ic, 38)}</span><h2>${esc(K.title)}</h2></div>${both}${list}${['normal', 'record', 'camera', 'offline', 'partner-offline'].indexOf(state) >= 0 ? sw : ''}${acts}<div class="spacer"></div>`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-consent', state, () => ({ kind: 'share', sw: false, left: 104 }));
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => {
        const k = Object.keys(KINDS)[Number(b.dataset.p) || 0]; if (k === kindOf(state, S)) return;
        S.kind = k; S.sw = false; setTimeout(() => H.go(k === 'record' ? 'record' : k === 'camera' ? 'camera' : 'normal'), 220);
      }));
      if (KINDS[kindOf(state, S)].both && ['normal', 'pending', 'partner-offline'].indexOf(state) >= 0) {
        const t = setInterval(() => {
          if (!H.live(root)) { clearInterval(t); return; }
          S.left -= 1;
          if (S.left <= 0) { clearInterval(t); S.left = 0; H.hap('warning'); H.go('consent-expired'); }
        }, 1000);
      }
      if (state === 'pending' && S.auto) setTimeout(() => { S.auto = false; if (H.live(root)) { H.hap('success'); const from = H.top().params && H.top().params.from; if (from === 'companion' && H.companionAgree) { P.toast('双方已同意 · 去点选区域'); H.companionAgree(); } else H.go('granted'); } }, 2200);
    },
  });
  H.fn.conSw = () => { const S = H.store('studio-consent', H.top().state, () => ({})); S.sw = !S.sw; H.hap('selection'); H.go(); };
  H.fn.conOk = (a) => {
    const k = a[0];
    if (k === 'share') { H.store('studio-consent', H.top().state, () => ({})).auto = true; H.go('pending'); return; }
    if (k === 'camera') { H.go('granted'); P.toast('相机已打开 · 仅本机取景'); return; }
    H.go('granted'); P.toast('已保存 · 24 小时');
  };
  H.fn.conNo = (k) => {
    if (k === 'camera') { P.nav.pop(); P.toast('已改为手动观察'); return; }
    H.confirm({ title: k === 'share' ? '不同意区域分享？' : '不保存本局记忆？', msg: k === 'share' ? '本局不能再发起这一项' : '之后仍可在本局结束前保存', ok: '不同意', danger: k === 'share', fn: 'conDecline' });
  };
  H.fn.conDecline = () => H.go('declined');
  H.fn.conRevoke = (k) => H.confirm({ title: k === 'record' ? '清除本局记忆并撤回？' : '撤回同意？', msg: k === 'record' ? '清除后不能恢复' : '立即停止，本局不能再开启', ok: k === 'record' ? '清除' : '撤回', danger: true, fn: 'conRevoked' });
  H.fn.conRevoked = () => H.go('revoked');
})(window.Proto);
