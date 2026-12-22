/* ui-1 · lane st-data-copy (design/ui1-1222 · ui1-settings phones A2 + A3) — 我的资料副本, page id `my-data-copy`.
   WIP. App-only page (the mini-program has none). Opened from 隐私与定位 → 你的数据 → 我的资料副本; that row belongs to
   lane st-privacy, so this file only registers the page (parent: privacy) and does not touch the privacy page.
   Server contract (backend draft #476, not live, not on TEST):
   - switch `personalDataCopy` in /api/config/features. Off → no entry anywhere (the deep link says so plainly, no error).
   - POST /api/privacy/data-copy/status (no body) → latest request or null:
     requestNo, state READY | EXPIRED | USED_UP, requestedAt, expiresAt, maxDownloads, downloadCount, downloadsLeft.
   - POST /api/privacy/data-copy/request {requestId (8-64 of A-Z a-z 0-9 _ -), smscode | wxcode | identityToken+rawNonce}.
     Proof = the same as deleting the account (same methods, same order, availableMethods when the server sends it).
     A member with a phone number must use SMS. Same requestId again → same answer (used after a lost answer).
     At most 3 requests in 30 days. The copy is ready at once: there is NO waiting step, so none is drawn.
   - POST /api/privacy/data-copy/download {requestNo} streams JSON. A failure is a JSON answer with code + errorCode; the
     file has `format` at the top level instead. `complete: false` means the file is cut off and the page says so.
     Native: stream to a protected temp file → system share sheet → delete when the sheet closes, at sign-out and at
     the next launch. Never cached, never logged. The prototype cannot hold a file: it only shows the flow.
   Times and counts are always the server's; nothing is invented. Red only for errors.
   data-native notes: page = push (system back), list = native list skinned as the design's card, 申请副本 / 下载 =
   bottom button, 确认是你 = system sheet (medium detent, grabber, Close leading), share = UIActivityViewController. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const en = () => (P.lang && P.lang() === 'en');
  const L = (zh, e) => (en() ? e : zh);
  const IMG = { map: 'assets/member/st-data-copy/bwmap.jpg', ch: 'assets/gameplay/ch-9914612.jpg', night: 'assets/fe-night.jpg' };

  /* ---------------- sample status (prototype only; the app reads /status) ---------------- */
  const sampleReady = (left) => ({ requestNo: 'DC20261222001', state: left > 0 ? 'READY' : 'USED_UP', requestedAt: new Date(2026, 11, 22, 14, 20), expiresAt: new Date(2026, 11, 29, 14, 20), maxDownloads: 3, downloadCount: 3 - left, downloadsLeft: left });
  const statusFor = (state) => {
    if (state === 'ready' || state === 'incomplete' || state === 'download-limit' || state === 'too-large') return sampleReady(3);
    if (state === 'used-up') return sampleReady(0);
    if (state === 'expired') return Object.assign(sampleReady(2), { state: 'EXPIRED' });
    return null; // normal, request-limit, wechat, sms-failed, … : no request yet
  };

  /* ---------------- pure helpers (same rules as the native MyDataCopyModel) ---------------- */
  function dt(d) {
    if (!d) return '';
    const M = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const hm = String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
    return en() ? `${M[d.getMonth()]} ${d.getDate()}, ${hm}` : `${d.getMonth() + 1}月${d.getDate()}日 ${hm}`;
  }
  // one short line and the action that helps, per server errorCode
  const ERR = {
    DATA_COPY_FEATURE_OFF: () => ({ t: L('暂时不能申请资料副本', "Data copies aren't available right now"), a: null }),
    DATA_COPY_LOGIN_REQUIRED: () => ({ t: L('请重新登录', 'Please sign in again'), a: { t: L('登录', 'Sign in'), push: 'login' } }),
    DATA_COPY_REQUEST_ID_INVALID: () => ({ t: L('申请没有提交，请再试一次', "The request didn't go through. Try again."), a: { t: L('重试', 'Try again'), act: 'apply' } }),
    DATA_COPY_PROOF_SMS_FAILED: () => ({ t: L('验证码不对或已过期', 'Wrong or expired code'), a: { t: L('重新获取', 'Get a new code'), act: 'apply' } }),
    DATA_COPY_PROOF_WECHAT_FAILED: () => ({ t: L('微信确认没有成功', "WeChat couldn't confirm it's you"), a: { t: L('再试一次', 'Try again'), act: 'apply' } }),
    DATA_COPY_REQUEST_LIMIT: () => ({ t: L('30 天内最多申请 3 次', 'Up to 3 requests in 30 days'), a: null }),
    DATA_COPY_NOT_FOUND: () => ({ t: L('没有找到这份副本，请重新申请', "This copy wasn't found. Request a new one."), a: { t: L('重新申请', 'Request again'), act: 'apply' } }),
    DATA_COPY_EXPIRED: () => ({ t: L('这份副本已过期', 'This copy has expired'), a: { t: L('重新申请', 'Request again'), act: 'apply' } }),
    DATA_COPY_DOWNLOAD_LIMIT: () => ({ t: L('下载次数用完了', 'No downloads left'), a: { t: L('重新申请', 'Request again'), act: 'apply' } }),
    DATA_COPY_TOO_LARGE: () => ({ t: L('资料太多，没法直接下载，请联系客服', 'Too much data to download here. Please contact support.'), a: { t: L('联系客服', 'Contact support'), push: 'complaint' } }),
  };

  /* ---------------- CSS (from ui1-settings/index.html · A2/A3; scoped to this page) ---------------- */
  const S = '#phone .screen[data-page="my-data-copy"]';
  const SH = '#sheet[data-sheet-name="dcVerify"]';
  const css = `
${S}{background:#000!important;color:#fff;--ink:#fff;--ink2:#98989d;--accent:#fff;--bg:#000}
${S}>.amb{display:none}
${S} .dc-fan{height:176px;position:relative;margin-top:8px}
${S} .dc-fan i{position:absolute;left:50%;top:14px;width:112px;height:146px;margin-left:-56px;border-radius:16px;background-size:cover;background-position:center;box-shadow:0 14px 34px rgba(0,0,0,.65),0 0 0 1px #2c2c2e;transition:transform .5s cubic-bezier(.2,.9,.25,1.05)}
${S} .dc-fan i:nth-child(1){transform:translateX(-76px) rotate(-9deg);background-size:520px;background-position:-150px -120px}
${S} .dc-fan i:nth-child(2){transform:translateX(76px) rotate(9deg)}
${S} .dc-fan i:nth-child(3){transform:translateY(-4px)}
${S} .dc-fan.done i:nth-child(1){transform:translate(-9px,5px) rotate(-3deg)}
${S} .dc-fan.done i:nth-child(2){transform:translate(9px,5px) rotate(3deg)}
${S} .dc-mid{text-align:center;padding:14px 28px 0}
${S} .dc-mid b{font:700 25px/1.2 var(--sysd);letter-spacing:-.01em;display:block}
${S} .dc-mid span{display:block;color:#98989d;font-size:14.5px;margin-top:5px}
${S} .dc-gl{margin:22px 16px 0;background:#1c1c1e;border-radius:18px;overflow:hidden}
${S} .dc-r{display:flex;align-items:center;gap:12px;padding:11px 14px;border-top:1px solid #2c2c2e;font-size:15.5px;min-height:52px}
${S} .dc-r:first-child{border:0}
${S} .dc-r .v{margin-left:auto;color:#98989d;font-variant-numeric:tabular-nums;text-align:right}
${S} .dc-line{margin:14px 16px 0;padding:12px 14px;border-radius:14px;background:#1c1c1e;color:#d1d1d6;font-size:14px;line-height:1.4;display:flex;align-items:center;gap:8px;flex-wrap:wrap}
${S} .dc-line.err{color:#FF453A}
${S} .dc-line button{all:unset;cursor:pointer;color:#fff;font-weight:600;margin-left:auto;min-height:44px;display:inline-flex;align-items:center}
${S} .dc-foot{padding:28px 16px 30px;display:flex;flex-direction:column;gap:10px}
${S} .dc-btn{all:unset;box-sizing:border-box;width:100%;min-height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;gap:6px;cursor:pointer;text-align:center;padding:0 16px}
${S} .dc-btn.g{background:#1c1c1e;color:#fff}
${S} .dc-btn:active{transform:scale(.96)}
${S} .dc-btn[aria-busy="true"]{opacity:.55}
${S} .dc-mid2{min-height:420px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;text-align:center;padding:0 28px;color:#98989d}
${S} .dc-mid2 b{color:#fff;font:700 20px var(--sysd)}
${S} .dc-mid2 button{all:unset;cursor:pointer;min-height:44px;padding:0 26px;border-radius:22px;background:#fff;color:#000;font-weight:600;display:flex;align-items:center}
${S} .dc-sk{background:#1c1c1e;border-radius:18px;margin:22px 16px 0;height:208px}
${S} .dc-sk.fan{height:146px;width:112px;margin:22px auto 0;border-radius:16px}
${SH} .dc-shh{margin:0 6px;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;text-align:center}
${SH} .dc-shh b{font-size:17px;font-weight:600}
${SH} .dc-x{all:unset;width:44px;height:44px;display:flex;align-items:center;justify-content:center;cursor:pointer}
${SH} .dc-x span{width:34px;height:34px;border-radius:50%;background:#2c2c2e;display:flex;align-items:center;justify-content:center}
${SH} .dc-otp{display:flex;gap:8px;justify-content:center;margin:26px 0 14px;cursor:pointer;position:relative}
${SH} .dc-otp i{width:42px;height:54px;border-radius:13px;background:#2c2c2e;font-style:normal;font-size:25px;font-weight:600;display:flex;align-items:center;justify-content:center;color:#fff}
${SH} .dc-otp i.at{box-shadow:inset 0 0 0 2px #fff}
${SH} .dc-otp input{position:absolute;inset:0;opacity:0;font-size:16px}
${SH} .dc-on1{text-align:center;color:#98989d;font-size:14px;min-height:20px}
${SH} .dc-on1.err{color:#FF453A}
${SH} .dc-alt{all:unset;box-sizing:border-box;width:100%;min-height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;cursor:pointer;margin-top:22px}
${SH} .dc-alt[aria-busy="true"]{opacity:.55}
@media (prefers-reduced-motion:reduce){${S} .dc-fan i{transition:none}}
`;
  if (!document.getElementById('dc1-css')) { const st = document.createElement('style'); st.id = 'dc1-css'; st.textContent = css; document.head.appendChild(st); }

  Object.assign(window.__EN = window.__EN || {}, { '我的资料副本': 'My data copy', '可以下载了': 'Ready to download', '确认是你': "Confirm it's you" });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    ready: '可以下载（A3）', 'used-up': '次数用完了', expired: '副本已过期', incomplete: '文件不完整', 'too-large': '资料太多',
    'download-limit': '下载次数已满（服务端）', 'request-limit': '30 天内已申请 3 次', wechat: '没有手机号：用微信确认',
    'sms-failed': '验证码不对', 'lost-answer': '回答丢了，同一 requestId 重试', unavailable: '服务端没有这个功能',
  });

  /* ---------------- page ---------------- */
  let copy = null; let lastState = null; let line = null;
  const fan = (done) => `<div class="dc-fan${done ? ' done' : ''}" aria-hidden="true" data-native="decoration"><i style="background-image:url(${IMG.map})"></i><i style="background-image:url(${IMG.ch})"></i><i style="background-image:url(${IMG.night})"></i></div>`;
  const lineHtml = () => {
    if (!line) return '';
    const a = line.a ? `<button type="button" ${line.a.push ? `data-push="${esc(line.a.push)}"` : `data-dc="${esc(line.a.act)}"`}>${esc(line.a.t)}</button>` : '';
    return `<div class="dc-line${line.err ? ' err' : ''}" role="${line.err ? 'alert' : 'status'}"><span>${esc(line.t)}</span>${a}</div>`;
  };
  const errLine = (code) => Object.assign({ err: true }, ERR[code]());

  P.page({
    id: 'my-data-copy', title: '我的资料副本', area: '我的', route: null, parent: 'privacy',
    states: ['normal', 'ready', 'loading', 'error', 'signed-out', 'used-up', 'expired', 'incomplete', 'too-large', 'download-limit', 'request-limit', 'wechat', 'sms-failed', 'lost-answer', 'unavailable'],
    nav: { title: '' },
    sheets: {
      dcVerify: () => {
        const wx = lastState === 'wechat';
        const head = `<div class="dc-shh"><button class="dc-x" type="button" data-close aria-label="${esc(L('关闭', 'Close'))}"><span>${P.icon('xmark', 16)}</span></button><b>${esc(L('确认是你', "Confirm it's you"))}</b><span></span></div>`;
        if (wx) return { html: `${head}<div class="dc-on1" style="margin-top:26px">${esc(L('这个账号没有手机号，用微信确认是你本人。', "This account has no phone number. Confirm with WeChat."))}</div><button class="dc-alt" type="button" data-dc="wx" data-native="WeChat app sign-in (same as the login page) → wxcode">${esc(L('用微信确认', 'Confirm with WeChat'))}</button><div class="dc-on1" id="dc-ots" style="margin-top:12px"></div>` };
        const boxes = Array.from({ length: 6 }, (_, i) => `<i${i === 0 ? ' class="at"' : ''}></i>`).join('');
        return { html: `${head}<div class="dc-otp" id="dc-otp" data-native="one-time-code field, six boxes"><input id="dc-in" inputmode="numeric" autocomplete="one-time-code" maxlength="6" aria-label="${esc(L('短信验证码', 'SMS code'))}">${boxes}</div><div class="dc-on1" id="dc-ots" role="status">${esc(L('验证码已发到尾号 0000', 'Code sent to the number ending 0000'))}</div>` };
      },
    },
    render: ({ state }) => {
      if (state !== lastState) { copy = statusFor(state); lastState = state; line = null; }
      if (state === 'request-limit' && !line) line = errLine('DATA_COPY_REQUEST_LIMIT');
      if (state === 'loading') return `<div aria-busy="true"><div class="sk dc-sk fan"></div><div class="sk dc-sk"></div></div>`;
      if (state === 'signed-out') return `<div class="dc-mid2"><b>${esc(L('登录后申请资料副本', 'Sign in to request a copy'))}</b><button data-push="login">${esc(L('登录', 'Sign in'))}</button></div>`;
      if (state === 'error') return `<div class="dc-mid2"><b>${esc(L('暂未加载', "Couldn't load"))}</b><button data-dc="retry">${esc(L('重试', 'Retry'))}</button></div>`;
      // switch off: the privacy row is hidden; a deep link lands here and says so plainly (not an error)
      if (state === 'unavailable') return `<div class="dc-mid2"><b>${esc(L('暂时不能申请资料副本', "Data copies aren't available right now"))}</b></div>`;

      if (!copy) { // A2 · nothing requested yet. The list is what the first server version holds (no recorded walks).
        const rows = [L('账号和登录方式', 'Account and sign-in methods'), L('订单和票', 'Orders and tickets'), L('印章和去过的地方', 'Stamps and places visited'), L('帖文、评论和私信', 'Posts, comments and messages')]
          .map((t) => `<div class="dc-r">${esc(t)}</div>`).join('');
        const blocked = state === 'request-limit';
        return `${fan(false)}<div class="dc-mid"><b role="heading" aria-level="1">${esc(L('我的资料副本', 'My data copy'))}</b></div><div class="dc-gl" data-native="list (skinned), static" aria-label="${esc(L('副本里有', 'The copy holds'))}">${rows}</div>${lineHtml()}
          <div class="dc-foot">${blocked ? '' : `<button class="dc-btn" type="button" data-dc="apply" data-native="button → sheet 确认是你">${esc(L('申请副本', 'Request a copy'))}</button>`}</div>`;
      }
      // A3 · ready / used up / expired — every value comes from /status
      const used = copy.state === 'USED_UP' || copy.downloadsLeft === 0;
      const expired = copy.state === 'EXPIRED';
      const title = expired ? L('副本已过期', 'This copy has expired') : used ? L('次数用完了', 'No downloads left') : L('可以下载了', 'Ready to download');
      const kv = [
        copy.requestedAt ? [L('申请时间', 'Requested'), dt(copy.requestedAt)] : null,
        copy.expiresAt ? [L('下载到', 'Download until'), dt(copy.expiresAt)] : null,
        !expired && copy.downloadsLeft != null ? [L('还能下载', 'Downloads left'), L(`${copy.downloadsLeft} 次`, String(copy.downloadsLeft))] : null,
        [L('格式', 'Format'), L('JSON 文本', 'JSON text')],
      ].filter(Boolean).map(([k, v]) => `<div class="dc-r" role="group" aria-label="${esc(k + '，' + v)}"><span aria-hidden="true">${esc(k)}</span><span class="v" aria-hidden="true">${esc(v)}</span></div>`).join('');
      const btn = used || expired
        ? `<button class="dc-btn" type="button" data-dc="apply">${esc(L('重新申请', 'Request again'))}</button>`
        : `<button class="dc-btn" type="button" data-dc="download" data-native="button → stream to protected temp file → share sheet">${esc(L('下载', 'Download'))}</button>`;
      return `${fan(true)}<div class="dc-mid"><b role="heading" aria-level="1" id="dc-t">${esc(title)}</b></div><div class="dc-gl" data-native="list (skinned)">${kv}</div>${lineHtml()}<div class="dc-foot">${btn}</div>`;
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      const rerender = () => P.nav.setState(state);
      const done = () => { copy = sampleReady(3); line = null; if (P.haptic) P.haptic('success'); P.closeOverlays(); setTimeout(rerender, 260); };
      const bindSheet = () => {
        const sh = document.getElementById('sheet'); if (!sh) return;
        const ots = sh.querySelector('#dc-ots');
        const wx = sh.querySelector('[data-dc="wx"]');
        if (wx) {
          wx.addEventListener('click', () => {
            wx.setAttribute('aria-busy', 'true'); ots.textContent = L('正在确认', 'Confirming');
            setTimeout(() => { wx.removeAttribute('aria-busy'); done(); }, 700);
          });
          return;
        }
        const inp = sh.querySelector('#dc-in'); const bx = [...sh.querySelectorAll('#dc-otp i')];
        const demo = '204618'; let sent = false;
        const paint = () => { const v = inp.value; bx.forEach((b, i) => { b.textContent = v[i] || ''; b.classList.toggle('at', i === v.length); }); };
        const submit = () => {
          if (sent) return; sent = true; ots.classList.remove('err'); ots.textContent = L('正在确认', 'Confirming'); inp.blur();
          setTimeout(() => {
            if (state === 'sms-failed') { sent = false; inp.value = ''; paint(); ots.classList.add('err'); ots.textContent = ERR.DATA_COPY_PROOF_SMS_FAILED().t; if (P.haptic) P.haptic('error'); return; }
            if (state === 'lost-answer') { ots.textContent = L('网络断了，用同一个申请号再问一次…', 'Lost the answer. Asking again with the same request id…'); setTimeout(done, 900); return; }
            done();
          }, 500);
        };
        inp.addEventListener('input', () => { inp.value = inp.value.replace(/\D/g, '').slice(0, 6); paint(); if (inp.value.length === 6) submit(); });
        // the design's demo: each tap on the boxes types the next digit (the app autofills the SMS code instead)
        sh.querySelector('#dc-otp').addEventListener('click', (e) => { if (inp.value.length < 6) { inp.value += demo[inp.value.length]; paint(); if (inp.value.length === 6) submit(); } });
      };
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-dc]'); if (!b) return;
        const act = b.dataset.dc;
        if (act === 'retry') { P.nav.setState('loading'); setTimeout(() => P.nav.setState('normal'), 700); return; }
        if (act === 'apply') {
          if (state === 'request-limit') { line = errLine('DATA_COPY_REQUEST_LIMIT'); rerender(); return; }
          copy = null; line = null;
          P.openSheet('dcVerify'); setTimeout(bindSheet, 0); return;
        }
        if (act === 'download') {
          b.setAttribute('aria-busy', 'true');
          setTimeout(() => {
            b.removeAttribute('aria-busy');
            if (state === 'too-large') { line = errLine('DATA_COPY_TOO_LARGE'); if (P.haptic) P.haptic('error'); rerender(); return; }
            if (state === 'download-limit') { copy = Object.assign({}, copy, { downloadsLeft: 0, downloadCount: copy.maxDownloads, state: 'USED_UP' }); line = errLine('DATA_COPY_DOWNLOAD_LIMIT'); rerender(); return; }
            // the server counts the download; the page shows what /status says next
            copy = Object.assign({}, copy, { downloadsLeft: copy.downloadsLeft - 1, downloadCount: copy.downloadCount + 1 });
            if (copy.downloadsLeft <= 0) copy.state = 'USED_UP';
            line = state === 'incomplete'
              ? { err: true, t: L('文件不完整，只有一部分资料。可以再下载一次。', 'The file is incomplete. You can download it again.'), a: null }
              : null;
            P.toast(L('已打开系统分享面板', 'Share sheet opened'));
            rerender();
          }, 700);
        }
      });
    },
  });
})(window.Proto);
