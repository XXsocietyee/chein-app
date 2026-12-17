# AUDIT-G5: profile and settings

Lane G5, branch `cloud/audit-g5` (from `swift/cheinui-only`), 2026-12-17. This was a cloud run.

- **Mini-program source:** `XXsocietyee/chengyin@master`, path `chengyinhub-xcx/`.
- **Edits:** only under `proto/`: `pages/member/account.js`, `pages/member/settings.js`, `pages/clubs-b/team.js`, `pages/home-search/social.js`, `pages/core/zz-flow.js` (freeze fix, below) and `i18n.js` (121 new English strings).
- **Manifest:** `build_manifest.py` was re-run. There are no new page files, so the manifest did not change.
- **Checks:** the `vm.Script` syntax check passes for every edited JS file. There was no simulator, so I ran a headless Chromium smoke pass instead. It loaded all 53 new `#/<page>?state=<state>` links and got 0 page or console errors. It also clicked through three flows: participant delete (confirm → 没能完成 → 重试 → result card, row removed), the empty governance appeal (请写下申诉理由), and the 首页城市定位 consent dialog. All three worked.

Every G5 mini-program page already had a prototype page with the same `route`. No new pages were needed.

## Pre-existing bug fixed: the page froze when a sheet with a header ✓ opened

`pages/core/zz-flow.js` `syncOk` keeps a sheet's header ✓ in step with its main button. It wrote `aria-disabled` on every call. The same MutationObserver watches that attribute, and `setAttribute` always queues a new mutation record, so the callback re-triggered itself forever and blocked the main thread.

The freeze was reproduced on the untouched `swift/cheinui-only` branch: open 个人资料 → 个人介绍 and the page stops responding. The `profile-edit?state=editing` deep link froze the same way. The fix writes the class and attribute only when the value changes.

## Shared addition: three-step danger confirm

The mini-program runs its destructive actions through `cy-danger-confirm` (`components/cy/danger-confirm`), with copy from `utils/danger-actions.js`. It has three steps:
1. A confirm card: question title, one line of text, a list of consequences, then 取消 and a red confirm pill.
2. The pill spins in place while the request runs.
3. On success, a result card slides up from the bottom (green tick, title, one line) and closes itself. On failure, a 「没能完成」 card offers 重试 / 先不弄了.

The prototype used one-line dialogs for these actions instead. `P.member.danger(key, { run, fail })` in `pages/member/account.js` now reproduces the three steps with `P.openDialog` / `P.openActionSheet`, Revolut style. Its copy is verbatim for `address.delete`, `account.logout`, `account.deregister.cancel` and `ai.npc.chatData.delete`.

Team actions (`team.disband / kick / reject / quit`) already had their own consequence sheets in `clubs-b/team.js` with matching copy, so I left them alone.

## Coverage

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| pages/address/address | address-list | loading skeleton, list, empty 还没有参与人信息, load error, refreshing 正在更新参与人信息…, signed-out gate, 新增参与人信息 | covered | covered |
| pages/address/address | address-list | delete: `address.delete` three-step (删除这条参与人信息？ + 2 consequences → 参与人信息已删除 / 历史报名记录不受影响。) | partial (one-line dialog) | covered (`M.danger`) |
| pages/address/address | address-list `delete-failed` | delete failure 没能完成 · 网络错误，请重试 · 重试 / 先不弄了 | missing | covered |
| pages/address/address | address-list (`params.pick`) | participant mode (`?mode=participant`): tap a row → hand it back to 报名 and close | partial (toast only) | covered (row selects, page pops, toast) |
| pages/addressinfo/addressinfo | address-edit | new / edit, field errors, saving 正在保存参与人信息 · 请勿离开本页, saved | covered | covered |
| pages/addressinfo/addressinfo | address-edit `invalid` | field errors 请输入姓名 / 请输入正确的手机号 | partial (different copy) | covered (verbatim) |
| pages/addressinfo/addressinfo | address-edit `error` / `offline` | bootstrap error 参与人信息暂时不可用 · 返回内容不完整，请重新加载; network 网络没连上; both 重新加载 | partial | covered |
| pages/addressinfo/addressinfo | address-edit `failed` | save error 参与人信息没有保存 · 网络没连上，请检查后重试 · 重试保存 | partial (no sub line) | covered |
| pages/addressinfo/addressinfo | address-edit `bound-phone` | phone locked to the bound WeChat phone (read-only), no manual entry | missing | covered |
| pages/shezhi/shezhi | settings | list rows, signed-out 登录后查看账号信息, no-permission, club workspace row (`club`), 成为俱乐部主理人 / 成为商家, 城瘾玩法, 我的收藏, 邀请与收益, 营销消息与优惠券, 投诉建议, 我的申诉, 发票, 用户服务协议, 账号注销, 关于 | covered | covered |
| pages/shezhi/shezhi | settings | 退出账号 → `account.logout` three-step (退出当前账号？ → 已退出) | partial (one-line dialog) | covered |
| pages/shezhi/shezhi | settings `logout-failed` | 没能完成 · 退出没有完成，请重试 | missing | covered |
| pages/shezhi/shezhi | settings `club-load-error` | 成为俱乐部主理人 loads `/api/club/my` (加载中), and failure toasts 俱乐部信息加载失败 | missing | covered (row shows busy, then push or toast) |
| pages/shezhi/shezhi | settings sheet `privacy` | 隐私与定位 is a half sheet (privacy-sheet), not a push: body copy, 查看《用户隐私保护指引》, 城市定位与更多隐私设置 → privacy page, 关闭附近的人位置分享, 撤回漫游定位同意 | missing (row pushed the page) | covered |
| pages/shezhi/shezhi | settings `privacy-error` | 附近的人位置分享未能关闭，请重试; 重试撤回漫游定位同意 + 系统停止定位及撤回记录尚未确认，请重试 | missing | covered |
| pages/shezhi/shezhi | settings sheet `ai` | AI 对话记录: 导出对话记录 (copies) / 清除对话记录 → `ai.npc.chatData.delete` three-step | partial (清空 dialog, no export) | covered (record list kept) |
| pages/shezhi/shezhi | settings sheet `governance` | post-governance: 复核前的处置不是最终结论; records with 处置生效中 / 申诉处理中 / 维持处置 / 已撤销处置 / 处置已到期; 复核说明; inline 提交申诉 form (reason, 请写下申诉理由, 提交中… → 申诉已提交) | partial (2 static rows) | covered |
| pages/shezhi/shezhi | settings `gov-loading` / `gov-error` / `gov-empty` / `gov-signed-out` | 正在加载… / 处置记录暂未取回 + 重试 / 暂无处置记录。 / 登录后查看处置记录 (open with `?sheet=governance`) | missing | covered |
| pages/shezhi/shezhi | settings | 用户服务协议 opens a full-screen agreement sheet in the mini-program | partial | partial: still pushes `legal` (same text, same back result) |
| pages/shezhi/shezhi | settings | 账号注销 opens the deregister scene sheet | partial | partial: still pushes `deregister` (same flow) |
| pages/shezhi/shezhi | — | scene discard confirm 放弃本轮修改 / 确认放弃 / 继续编辑 | missing | not added: settings now hosts only the deregister scene, which never marks itself dirty, and the old feedback scene became the complaint page |
| pages/shezhi/shezhi | — | merchant view (`isMerchantView`): light theme, profile row → 店铺装修, invite row hidden | missing | not added: merchant tools are G6, owner's call |
| pages/shezhi/shezhi | — | 发票 row only when the `userInvoice` feature flag is on | partial | noted: prototype always shows it |
| pages/shezhi/about/index | about | logo, version, filing number, 用户服务协议, 隐私保护指引, 联系我们, attribution, copy-source buttons | covered | covered |
| pages/shezhi/marketing/index | marketing | loading 正在加载…, error 营销同意状态加载失败, empty 还没有商家消息, per-merchant 站内活动消息 / 商家优惠券 switches, 营销同意状态未更新 | covered | covered |
| pages/gerenziliao/gerenziliao | profile-edit | hero, avatar, 更换背景, nickname / intro / phone / works / contact QR / route prefs sheets, saving, saved | covered | covered |
| pages/gerenziliao/gerenziliao | profile-edit `error` / `offline` | 资料暂时不可用 · 请稍后重新加载; 网络没连上 · 检查网络连接后重试 | partial (different copy) | covered |
| pages/gerenziliao/gerenziliao | profile-edit `refreshing` | 正在确认个人资料… | missing | covered |
| pages/gerenziliao/gerenziliao | profile-edit `failed` | 资料没有保存 · 网络没连上，请检查后重试 · 重试保存 | partial | covered |
| pages/gerenziliao/gerenziliao | profile-edit `save-taken` | not retryable: 资料没有保存 · 昵称已被占用，请换一个 | missing | covered (with 改昵称) |
| pages/gerenziliao/gerenziliao | profile-edit `avatar-rejected` | avatar review text: pending 头像已更新，图片安全复核中；未通过会被撤下 / rejected 头像未通过图片安全复核，正在撤下，请换一张 | partial (own copy) | covered |
| pages/gerenziliao/gerenziliao | profile-edit name sheet | live check 这个昵称可以用 / 这个昵称已被占用，换一个试试 / 昵称只能用文字、数字和 _ # - . · 空格, suggestions + 换一批 | partial (own copy) | covered (verbatim) |
| pages/gerenziliao/gerenziliao | profile-edit `nick-checking` / `nick-error` | 正在检查昵称是否可用… ; 暂时没查到昵称是否可用，可以重试或直接保存 + 重新检查 | missing | covered |
| pages/gerenziliao/gerenziliao | profile-edit | phone: WeChat `getPhoneNumber`, with 获取中… / 您已取消授权 / 获取手机号失败 | partial | partial: the app has no WeChat phone button; the existing action sheet (bind / change / unbind) stays |
| pages/gerenziliao/gerenziliao | profile-edit | avatar sync failure toast 头像同步失败，请点击保存重试 | missing | not added: it only fires after a background upload race |
| pages/userinfo/userinfo | user-profile (and friend-profile) | other / self preview, tabs, follow, message, report, block, missing user 链接已失效, loading, error | covered | covered |
| pages/userinfo/userinfo | — | in-page privacy gate (`cy-privacy-gate`) | covered elsewhere | covered by G1 (`home` privacy consent card) |
| pages/mylike/mylike | my-likes | 帖文 / 主题 / 据点 tabs, loading, empty per tab, error 收藏加载失败, signed-out 登录后查看收藏, refreshing, refresh error (`partial`), 推荐说明, 帖文操作 sheet 取消收藏, 已加载全部… | covered | covered |
| pages/mylike/mylike | my-likes | un-favourite asks first: topic 提示 / 确定要取消点赞吗？ → 取消点赞成功; place 提示 / 确定要取消收藏吗？ → 已取消收藏 | missing (removed at once) | covered |
| pages/mylike/mylike | my-likes | unconfirmed result 取消结果未确认… / 取消没成功，可以再试一次 | missing | not added: a network race with no visible state of its own |
| pages/crop/index | crop | no source 没有可裁剪的图片 + 返回上一页, waiting 正在准备图片, stage, 取消 / 还原 / 选取, 处理中, 重试裁剪, 使用原图 | covered | covered |
| pages/crop/index | crop `queue` | multi-photo title 裁剪 2/3 | missing | covered |
| pages/crop/index | crop `error` / `failed` | 图片没能打开 · 这张图片暂时无法读取，请重试或使用原图 · 重试; 裁剪没有完成 · 裁剪结果没有生成，请重试或使用原图 | partial | covered |
| pages/privacy/index | privacy | pending gate (checkbox, 暂不同意 / 同意并继续, no close), submitting, revoked settings, media list (本人预览 / 查询状态 / 重新提审 / 复制已审链接 / 加载更早媒体), media empty, signed-out | covered | covered |
| pages/privacy/index | privacy `agree-error` | 同意记录失败，请检查网络后重试 · 保存失败，请重试 · 重试 | partial (`error` banner sat on the settings view) | covered (on the pending gate) |
| pages/privacy/index | privacy | turning on 首页城市自动定位 first asks: 首页城市定位 / 精确位置会发送给城瘾… / 同意定位 / 暂不定位 | missing | covered |
| pages/privacy/index | privacy `home-city-error` / `presence-error` / `roam-error` | 首页城市定位设置未保存，请重试 / 附近的人位置分享未能关闭，请重试 / 系统停止定位及撤回记录尚未确认，请重试 | missing | covered |
| pages/privacy/index | privacy `media-error` / `media-denied` | 媒体列表加载失败，请重试 + 刷新; 当前账号暂不能读取本人媒体，请刷新重试 | missing | covered |
| pages/privacy/index | privacy | media labels 待审核 / 审核暂不可用 (UNAVAILABLE → 重新提审), 3D 模型 type | partial (审核中, no 3D) | covered |
| pages/agreement/index | legal | service / deregister notice by `type`, sections, version and effective date, loading, error | covered | covered |
| pages/deregister/index | deregister | eligible form, SMS code + countdown, WeChat confirm, submitting, pending (cooling-off), cooling-ended, blocked + 我已处理，重新检查, loading 正在核验注销条件, error, signed-out, no-permission | covered | covered |
| pages/deregister/index | deregister | 撤销注销申请 → `account.deregister.cancel` three-step (→ 已撤销注销申请 / 账号已恢复正常使用。) | partial | covered |
| pages/deregister/index | deregister `cancel-error` / `sms-error` / `apply-error` | 撤销没有完成 · 网络异常，撤销申请没有完成; 验证码没有发送 · 网络异常，验证码没有发送; 注销申请没有提交 · 网络异常，验证码和确认状态已保留，请重试 (each with 重试) | missing | covered |
| pages/deregister/index | deregister `verify-unavailable` / `unknown` | 身份验证暂不可用，请重新核验注销条件。 (submit disabled); 账号状态待确认 + 重试 | missing | covered |
| pages/deregister/index | deregister `error` | sub line 网络异常，注销条件没有核验成功 | partial | covered |
| pages/team/detail/index | team-detail | leader / member / visitor, full, running, ended, invite pill, 公开招募 switch, applicants + 拒绝 / 同意, remove member, quit / transfer / disband sheets, progress board, team ranking, report, loading, error, no-permission, missing-param, removed, disbanded, applicants-error, board-error | covered | covered |
| pages/team/detail/index | team-detail `stale` | failed refresh keeps the snapshot: 队伍状态暂未更新 · 已保留上次确认的队伍信息 · 重试 | missing | covered |
| pages/team/detail/index | team-detail `board-empty` | 暂无节点 / 暂无队伍排名 | missing | covered |
| pages/team/join/index | team-join | invite card, seats, join mode, expiry, 接受邀请并加入 → 加入中… → joined, code entry / code error, ticket required, rejected, full, ended, loading, network error, 邀请已失效, missing link | covered | covered |
| pages/team/join/index | team-join `invite-expired` / `legacy-link` / `denied` | 邀请已过期 · 请让队长重新分享; 邀请链接已升级; 当前邀请无法查看 | missing | covered |
| pages/team/join/index | team-join `stale` | 邀请状态暂未更新 · 已保留上次确认的邀请信息 | missing | covered |
| pages/team/join/index | team-join `under-review` / `not-public` / `applied` | blocker codes 队伍审核中 / 队伍不公开招募 / 申请审核中 disable the join pill | missing | covered |

## Deep links for review

- `index.html?phone#/address-list?state=delete-failed`: tap × to see confirm → 没能完成 → 重试 → result card
- `index.html?phone#/settings?state=logout-failed`: tap 退出账号
- `index.html?phone&sheet=governance#/settings?state=normal` (also `gov-error`, `gov-empty`, `gov-loading`, `gov-signed-out`)
- `index.html?phone&sheet=privacy#/settings?state=privacy-error`
- `index.html?phone#/profile-edit?state=nick-error`, `…?state=save-taken`, `…?state=avatar-rejected`
- `index.html?phone#/privacy?state=normal`: switch on 首页城市自动定位
- `index.html?phone#/deregister?state=cancel-error`, `…?state=verify-unavailable`
- `index.html?phone#/team-join?state=under-review`, `…?state=stale`
- `index.html?phone#/crop?state=queue`

## Not done, and why

- **Merchant theme of settings, about, marketing, favourites and crop:** the owner decides whether merchant tools belong in the player app (see G6).
- **Settings scene discard confirm (放弃本轮修改):** no scene left in settings can become dirty.
- **WeChat-only operations:** `getPhoneNumber`, `chooseAvatar`, `open-type="contact"` and `open-type="share"` have native replacements already in the prototype.
- **Network-race toasts:** examples are 取消结果未确认, 头像同步失败 and 原请求结果待确认 (the organizer command recovery in `team/detail`, which belongs to the organizer tools). None of them has a screen state of its own.
- **Not verified in a simulator:** checks were the node syntax check plus a headless Chromium pass only.
