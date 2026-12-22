# Link your phone, keep one account: storyboard (12-22)

**Approved by the owner on 12-22.** Words only; the HTML follows on `proto/account-link-1222`, and the owner sees it before anything is built natively.

- **Frames:** 11, on screens that already exist.
- **New full pages:** 0. **New sheets or alert styles:** 0.
- **Owner decisions:** 4, all answered on 12-22 (section 6).

Path prefixes: `MP:` = `chengyinhub-xcx/` in the `chengyin` repo (master). `APP:` = this repo (`ui/preview-1220`).
"Server" = `chengyin` pull request #455 (branch `feature/account-link-1222`, off by default, not merged). The owner chose it on 12-22 over the version in `fix/sales-batch-1222`, which has since been removed there. Its rules are in `docs/api/account-link.md` on that branch.

**Changed since the first draft (12-22):** in the mini-program, joining two accounts now needs an SMS code. WeChat confirms which number a person has used, not that they still hold it, and numbers get reassigned. The code goes into the existing dialog, so there is still no new page.

## What happens today

| Where | Today | Evidence |
|---|---|---|
| Mini-program checkout | Number on another account: "该手机号已被绑定，请联系客服处理". The purchase stops. | `MP:pages/topic/index/index.js` (`onCheckoutPhone`), `MP:pages/topic/utils/wx-phone-bind.js` |
| App profile, signed in | Tapping 手机号 only says "暂不支持在这里修改，请稍后再试". | `APP:CheinUI/Sources/L15Account/ProfileEditScreen.swift` (`phoneSheet`) |
| App ticket checkout | 绑定手机号 sends the person to that same profile row, or says "手机号需先绑定到账号，这里不能手填". | `APP:CheinUI/Sources/L17Topics/Topics.swift` (`bindPhone`), `APP:App/TopicPurchaseCheckoutView.swift` (`bindPhone`) |

So the app has no working way to link a phone. The mini-program has one, but it stops at the case this journey is about.

Buying in the app is still off in Release (`APP:handoff/OWNER-DECISIONS-1219.md` #2, #38). The app journey can ship from the profile first; the paying start uses the same frames when sales open.

---

## 1. The journey

```mermaid
flowchart LR
  F1["1 MP checkout"] --> F2["2 WeChat step"]
  F2 -->|"free"| F3["3 MP checkout, linked"]
  F2 -->|"on another account, one of the two is empty"| F4["4 Join? + SMS code"]
  F2 -->|"both have content"| F5["5 Support joins them"]
  F4 --> F3
  F5 --> F3
  F6["6 App profile or checkout"] --> F7["7 Number"] --> F8["8 Code"]
  F8 -->|"free"| F9["9 Back where they were"]
  F8 -->|"on another account, one of the two is empty"| F10["10 Join?"]
  F8 -->|"both have content"| F11["11 Support joins them"]
  F10 --> F9
  F11 --> F9
```

### Mini-program

#### Frame 1 · Checkout, phone missing
- **Wants:** to pay for a ticket.
- **Carried by:** `MP:pages/topic/components/cy/self-play-checkout/index.wxml`, opened by `MP:pages/topic/index/index.js`.
- **Change:** none to the look.
- **Text:** 确认订单 / Confirm order · 手机号 / Phone · 绑定手机号 / Link phone number
- **Main action:** 绑定手机号 / Link phone number. If they tap 支付 first, the row turns red, as now.
- **Leads to:** frame 2.
- **Same row, other start:** 我的 → 设置 → 个人资料 → 手机号 in `MP:pages/gerenziliao/gerenziliao.wxml`.

#### Frame 2 · WeChat step
- **Wants:** to confirm their number.
- **Carried by:** WeChat's own phone-number panel. Not redrawn.
- **Change:** none.
- **Main action:** WeChat's own.
- **Leads to:** 3, 4 or 5. Refusing returns to frame 1 with 您已取消授权 / Permission declined.

#### Frame 3 · Checkout, phone linked
- **Wants:** to finish the same purchase.
- **Carried by:** same screen as frame 1.
- **Change:** if the person stays in this account, the checkout simply continues. After a switch to the other account (frame 4) it should **reopen by itself** with the same ticket, name and promo code. The first build reopens the topic page with the checkout closed.
- **Text:** 手机号 138\*\*\*\*8001 / Phone 138\*\*\*\*8001 · 支付 ¥39 / Pay ¥39
- **Main action:** 支付 / Pay.
- **Leads to:** WeChat step (payment), then the ticket as now.
- **After a switch:** price and promo code are checked again. The consent box needs a new tick, because consent belongs to an account. If the other account already owns this ticket, the existing 已购买本主题 / Already purchased state shows with 继续游玩 / Keep playing, so nobody pays twice.

#### Frame 4 · Join into one account?
- **Wants:** to use one account that has their tickets.
- **Carried by:** the existing dialog, `MP:utils/modal.js` + `MP:components/cy/modal-host/index.wxml`, over the checkout. Two steps in the same dialog.
- **Change:** text, and a number keyboard for the code. No nickname and no "注销".
- **Text, step 1:**
  - 合并到一个账号？ / Join into one account?
  - 138\*\*\*\*8001 已有一个城瘾账号。验证短信后，两个账号合并成一个：有内容的账号保留，空账号停用。 / 138\*\*\*\*8001 already has an account. After an SMS code, the two become one: the account with content is kept, the empty one is closed.
  - 获取验证码 / Get code · 取消 / Cancel
- **Text, step 2:**
  - 输入验证码 / Enter the code · 验证码已发送到 138\*\*\*\*8001 / Code sent to 138\*\*\*\*8001
  - 合并账号 / Join accounts · 取消 / Cancel
- **Main action:** 获取验证码, then 合并账号. The person agrees once, in step 1.
- **Leads to:** frame 3. 取消 at either step returns to frame 1; both accounts stay as they were.

#### Frame 5 · Both accounts have content
- **Wants:** to pay now and not lose either side.
- **Carried by:** the same dialog with its existing 联系客服 button (`contact: true`, already used by `MP:utils/withdraw-cs.js`).
- **Change:** new text; the order may use the verified number as its contact while the accounts stay separate.
- **Text:**
  - 这个号码需要客服处理 / Support needs to look at this number
  - 先付款，合并交给客服，两边都会保留。 / Pay now; support will join the accounts. Both are kept.
  - The frozen-account case in section 2 uses the same title and message, so the screen never reveals which case it is.
  - 继续支付 / Continue to pay · 联系客服 / Contact support · 取消 / Cancel
- **Main action:** 继续支付 / Continue to pay. From the profile it is 知道了 / Got it, with no Cancel.
- **First build:** 知道了 and 联系客服 only, in both places. The owner said yes to 继续支付 (decision 4); it waits for the server change in `chengyin`, branch `feature/account-link-support-1222`.
- **Leads to:** frame 3. 联系客服 is a WeChat step (support chat); coming back returns to the same checkout.
- **Afterwards:** once they contact support, the profile phone row reads 合并处理中 / Joining accounts until it is done. If they only pay, the row stays 未绑定 / Not linked; tapping it brings them back to this choice.

### App

#### Frame 6 · Start: profile or checkout
- **Wants:** to link a phone, or to pay.
- **Carried by:**
  - Settings: `APP:CheinUI/Sources/L15Account/SettingsScreen.swift`, header card → `APP:CheinUI/Sources/L15Account/ProfileEditScreen.swift`, 手机号 row.
  - Paying: 手机号 row in `APP:App/TopicPurchaseCheckoutView.swift` (live) and `L17CheckoutSheet` in `APP:CheinUI/Sources/L17Topics/Topics.swift` (prototype).
- **Change:** the row opens frame 7. The menu item 使用微信绑定的手机号 goes: the app can't read that number.
- **Text:** 手机号 · 未绑定 / Phone number · Not linked. At checkout: 绑定手机号 / Link a phone number.
- **Main action:** tap the phone row.
- **Leads to:** frame 7. With a number already linked, the existing menu shows 更换手机号 / Change phone number, which also leads to 7.

#### Frame 7 · Enter the number
- **Wants:** to get a code.
- **Carried by:** the sign-in form's phone step, `L01SignInForm` in `APP:CheinUI/Sources/L01Frame/L01Login.swift`, hosted by `APP:App/LoginView.swift`.
- **Change:** a "link" use of the same form. Title and subtitle change; Apple button and agreement line are hidden, because the person is already signed in.
- **Presentation:** from the profile, a standard sheet with 取消 / Cancel leading. From checkout, which is already a sheet, pushed inside it with the system Back. Never a sheet on a sheet.
- **Text:** 绑定手机号 / Link your phone · 用于支付和找回账号 / For payment and account recovery · 获取验证码 / Get code. Existing confirm card: 把验证码发到这个号码？ / Send the code to this number?
- **Main action:** 获取验证码 / Get code.
- **Leads to:** frame 8. Cancel or Back returns to frame 6.

#### Frame 8 · Enter the code
- **Wants:** to prove the number is theirs.
- **Carried by:** the same form's code step (reference picture: `APP:handoff/parity-ref-1220/u10-login-code.png`).
- **Change:** the button says 绑定 instead of 登录.
- **Text:** 输入验证码 / Enter the code · 已发送到 +86 138 0000 8001 / Sent to +86 138 0000 8001 · 绑定 / Link · 更换手机号 / Change number · 重新发送 / Resend
- **Main action:** 绑定 / Link (runs by itself at the sixth digit, as sign-in does).
- **Leads to:** 9, 10 or 11. Error lines are in section 2.

#### Frame 9 · Back where they were
- **Wants:** to carry on.
- **Carried by:** the screen from frame 6.
- **Change:** the checkout keeps ticket, name and promo code. Today `APP:App/SessionTopicSelfPlayView.swift` is rebuilt whenever the session changes, which would clear them.
- **Text:** existing toast 已绑定手机号 / Phone number linked · row 138\*\*\*\*8001
- **Main action:** checkout: the existing pay button. Profile: none; the task is done.
- **Leads to:** Apple step or the existing payment step; or stays on the profile. After a switch, the frame 3 rules apply (price, consent, already owned).

#### Frame 10 · Join into one account?
- **Wants:** the same as frame 4.
- **Carried by:** the existing alert over the form: `hub.ask` in `APP:CheinUI/Sources/L15Account/AccountSupport.swift`; system `.alert` at checkout.
- **Change:** text only.
- **Text:** same title as frame 4. 138\*\*\*\*8001 已有一个城瘾账号。两个账号会合并成一个：有内容的账号保留，空账号停用。 / 138\*\*\*\*8001 already has an account. The two become one: the account with content is kept, the empty one is closed. 合并账号 / Join accounts · 取消 / Cancel. No second code: frame 8 already checked it.
- **Main action:** 合并账号 / Join accounts.
- **Leads to:** frame 9, signed in to the account that was kept. Cancel returns to frame 6 with nothing changed.

#### Frame 11 · Both accounts have content
- **Wants:** the same as frame 5.
- **Carried by:** the same alert as frame 10. Support opens the existing 联系我们 menu (`contact()` in `APP:CheinUI/Sources/L15Account/AboutScreen.swift`).
- **Change:** text; the menu can also be opened from here.
- **Text:** same title and message as frame 5; from the profile the message is 合并交给客服，两边都会保留。 / Support will join the accounts. Both are kept.
  - From checkout: 继续支付 / Continue to pay · 联系客服 / Contact support · 取消 / Cancel
  - From the profile: 联系客服 / Contact support · 取消 / Cancel
- **Main action:** checkout: 继续支付. Profile: 联系客服.
- **Leads to:** frame 9. The profile phone row then follows the same rule as frame 5.

---

## 2. Branches inside the same frames

| Case | Where | What the person sees | What is kept |
|---|---|---|---|
| Wrong or expired code | 8; 4 (the dialog opens again with the reason) | Red line under the boxes: 验证码错误或已过期 / The code is wrong or has expired. 重新发送 / Resend after 60 seconds. | Number, form, checkout |
| Too many tries (5) | 8 | 试了太多次，请 5 分钟后再试 / Too many tries. Try again in 5 minutes. 绑定 and 重新发送 are off until then. | Same; Cancel still works |
| Too many codes today (10) | 4, 7, 8 | Existing: 今日验证码发送次数已达上限，请明天再试。 / You've reached today's limit for verification codes. Try again tomorrow. | Same |
| No connection | 2→3, 4, 8 | 网络错误，请重试 / Network error. Try again. Nothing is linked until the server confirms. | Same |
| Number is free | 3, 9 | Masked number in the row | Everything |
| Number on an empty account | 4, 10 | The same question. The person stays in this account. | Everything |
| This account empty, other has content | 4, 10 | One question, then the other account | Purchase; the other account untouched |
| Both have content | 5, 11 | 这个号码需要客服处理 / Support needs to look at this number. Pay now, support joins later. | Both accounts untouched until support acts |
| Join waited over 10 minutes | 4, 10 | 确认已过期，请重新验证手机号 / This took too long. Confirm your number again. Back to 1 or 6. | Purchase |
| Other account frozen, or both already have their own WeChat or Apple sign-in | 5, 11 | 这个号码需要客服处理 / Support needs to look at this number. Same message and buttons as the row above. No reason shown. | Everything |
| Cancel at any point | all | Back one step, no warning | Ticket, name, promo code |

**Privacy rule for every frame:** show only the masked number. Never what the other account holds, a nickname, photo, count, city, date or order. Phone numbers get reassigned, so the other account may belong to a stranger.

**If the number is not their account:** 取消, then link a different number. Accounts are never joined without the tap and the SMS code.

---

## 3. Two companion moments

### A · Said no to the privacy agreement
- **Wants:** to look around without being asked at every launch.
- **Carried by:** the existing half sheet: `MP:components/cy/privacy-gate/index.wxml`; `APP:App/UsageConsentGateView.swift`.
- **Today:** a "no" is forgotten when the app closes (`_usageDeclined` in `MP:app.js`; `declinedThisLaunch` in the app), so it asks again at each launch.
- **Change:** remember the "no" on the device, for that version of the documents. No visual change.
- **Text:** unchanged. 同意并继续 / Agree and continue · 暂不同意 / Not now
- **Main action:** 同意并继续. 暂不同意 leads to the home page as a guest, with no toast.
- **Asked again only when:** they tap sign in or something that needs it, or the documents change. WeChat may also ask when a WeChat privacy feature is used; that is a WeChat step.
- **Way back in:** 设置 → 隐私与定位, as now.

### B · Sign-in expired while doing something
- **Wants:** to sign in and carry on typing.
- **Carried by:**
  - Mini-program: it first signs in again silently, as now. Only if that fails, the existing sign-in dialog opens over the page (`MP:utils/auth/require-login.js`). Today there is only a toast, 登录已过期，请重新进入.
  - App: the existing expiry dialog, then the sign-in sheet over the page (`APP:App/SessionExpiryNoticeModifier.swift`).
- **Change:** one new reason line in each, and the page underneath keeps what was typed.
- **Text:**
  - Mini-program: 登录后继续 / Sign in to continue · 登录已过期，填写的内容还在 / Your sign-in expired. What you typed is still here. · 微信登录 / Sign in with WeChat · 暂不登录 / Not now
  - App: 登录已过期 / Session expired · 填写的内容还在 / What you typed is still here. · 重新登录 / Sign in again · 先逛一逛 / Browse first
- **Main action:** sign in again. It leads to the same page, same text; the person taps Send or Pay themselves.
- **Limit:** typed content comes back only for the same account. If a different account signs in, it is not shown.

---

## 4. Every screen touched

| Screen | File | Verdict |
|---|---|---|
| Ticket checkout | `MP:pages/topic/components/cy/self-play-checkout/index.wxml`, `MP:pages/topic/index/index.js` | Small change: reopens after a switch; can pay in frame 5 |
| Activity checkout | `MP:pages/activity/baoming/baoming.wxml` | Reuse as is: it uses the saved participant's number |
| Dialog with optional support button | `MP:components/cy/modal-host/index.wxml` | Reuse as is |
| 个人资料 | `MP:pages/gerenziliao/gerenziliao.wxml` | Small change: 合并处理中 in the phone row |
| 设置 | `MP:pages/shezhi/shezhi.wxml` | Reuse as is |
| Privacy half sheet | `MP:components/cy/privacy-gate/index.wxml`, `MP:utils/compliance/usage-consent.js` | Small change: remembers "no" (no visual change) |
| Sign-in dialog | `MP:utils/auth/require-login.js` | Small change: one more reason line |
| 设置 | `APP:CheinUI/Sources/L15Account/SettingsScreen.swift` | Reuse as is |
| 个人资料 | `APP:CheinUI/Sources/L15Account/ProfileEditScreen.swift` | Small change: phone row opens the form; 合并处理中 |
| Sign-in form (number and code steps) | `APP:CheinUI/Sources/L01Frame/L01Login.swift`, `APP:App/LoginView.swift` | Small change: "link" use |
| Ticket checkout | `APP:App/TopicPurchaseCheckoutView.swift`, `APP:App/SessionTopicSelfPlayView.swift`, `L17CheckoutSheet` in `APP:CheinUI/Sources/L17Topics/Topics.swift` | Small change: phone row opens the form; keeps its state |
| Alert | `APP:CheinUI/Sources/L15Account/AccountSupport.swift` | Reuse as is |
| 联系我们 menu | `APP:CheinUI/Sources/L15Account/AboutScreen.swift` | Small change: can be opened from the alert |
| Privacy half sheet | `APP:App/UsageConsentGateView.swift`, `APP:Core/UsageConsentPolicy.swift` | Small change: remembers "no" (no visual change) |
| Expiry dialog | `APP:App/SessionExpiryNoticeModifier.swift` | Small change: one line of text |
| Activity checkout | `APP:CheinUI/Sources/L11Checkout/CheckoutView.swift`, `APP:CheinUI/Sources/L11Checkout/ParticipantPickView.swift` | Reuse as is: each participant carries their own number |
| First launch | `APP:CheinUI/Sources/L01Frame/Onboarding.swift` | Reuse as is: no phone request added |

**New:** none, so no justification or fallback version is needed.

### What the server still needs before every frame is true
1. When both hold content, let this order use the verified number as its contact (decision 4, approved; being built on `feature/account-link-support-1222`).
2. Report "too many tries" separately from "wrong code". Today both give the same message. After 5 misses, even a freshly sent, correct code is refused until the 5 minutes pass (`chengyinhub-framework/src/main/java/com/chengyinhub/framework/web/service/SmsVerificationService.java`), which is why frame 8 turns Resend off.
3. Decide which records count as content. #455 counts almost any record on purpose, so a saved participant or an unpaid order sends someone to support. That is safe, but it means more support cases.
4. Open a support case when 联系客服 is tapped, so nobody has to explain it twice. There is no tool to move tickets or stamps between two accounts yet; its server side is being built on the same branch, and the feature stays off until it exists.

---

## 5. Left out on purpose

- A "manage accounts" or "linked accounts" page. The phone row is enough.
- A merge progress page, a side-by-side comparison, or a "choose which to keep" screen.
- A success page. The toast and the masked number are enough.
- A separate SMS page in the mini-program. The code goes into the existing dialog.
- 投诉建议 as the support route. It needs a past activity to be chosen first, so it doesn't fit here (`APP:CheinUI/Sources/L16Growth/ComplaintPage.swift`, `MP:subpackageMember/complaint/index.wxml`).
- A phone request at first launch or on the home page.
- WeChat sign-in inside the app, and numbers from outside mainland China.
- Changes to 解除绑定 (unlink), and joining merchant or club-owner accounts. Support handles those.
- Sounds, new icons, new brand elements.

---

## 6. Owner decisions (answered 12-22)

The owner accepted all four recommendations. Decision 1 is the normal case; support may choose the other account when there is a reason.

**1. Both accounts hold content: which one wins?**
- **Decided:** the account that already has the phone number. Tickets, stamps and clubs from the other move into it.
- **Consequence:** one rule, easy to explain. The person may see their older name and photo afterwards. Support needs the moving tool (section 4, server item 4).
- **Otherwise:** keeping the account in use now feels smoother today, but the phone number has to move too, and phone sign-in changes meaning.

**2. Both hold content: does support decide, or the person?**
- **Decided:** support, for version one. The person only asks.
- **Consequence:** safer when a number was reassigned to someone new, and no new screens. It takes staff time, and the person waits. Give support a reply time before launch.
- **Otherwise:** self-service is faster, but needs at least one new screen, and a wrong merge is hard to undo.

**3. When do we ask for a phone?**
- **Decided:** only at payment. The profile row is there for anyone who wants it earlier.
- **Consequence:** no extra prompts. Some people will keep two accounts until they first pay.
- **Otherwise:** asking after the first stamp catches duplicates sooner, but interrupts play and asks for personal data before it is needed.

**4. Can someone pay while support is still joining the accounts?**
- **Decided:** yes. The order goes to the account in use, with the verified number as contact.
- **Consequence:** the sale isn't lost, and support has one more ticket to move.
- **Otherwise:** blocking payment is simpler for support, but it is the dead end people hit today.
