# Brief: plain words, second pass (回执 / 回读 / 原结果 / UNKNOWN / 只读 / 服务端)

You are a cloud agent on `XXsocietyee/chein-app` (public repo). Linux, no Mac build. Work on the branch `ui/copy-second-pass-1222`, created from the head of `ui/copy-unconfirmed-1222` (PR #844). You may push only to `ui/copy-second-pass-1222`. Commit and push about every 10 minutes; every commit message ends its first line with `[skip ci]` and has the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Goal
Every text in `copy-second-pass-list.md` (branch `design/ui1-1222`) reads like a normal product: professional, short, no developer words. It lists catalogue, key, zh now, en now; the keys are all used in code.

## Rules
1. Change **values only** (zh-Hans and en). Never a key, a placeholder (`%@`, `%lld`, `\(…)`), code, or a server value.
2. Words: 结果 or 记录 for 回执 (keep 已读回执; a payment's 凭证 stays 凭证) · 查询结果 / 刷新 for 回读 · 结果待确认 for UNKNOWN / 未知 · 重新提交 for retrying the same request · 不会重复提交 for "not replayed" · 编号 for a request ID or idempotency number · 仅供查看 or nothing for 只读 · 已保存 / 平台 for 服务端. English: result, record, check result, not confirmed yet, submit again, reference number. "canceled" with one l.
3. Keep facts: money, points, refunds, rights, what is and is not submitted, deadlines. If a text says two facts, both stay.
4. No explaining notes: an empty or error text is one short title plus at most one line. Shorten long texts, but don't remove a warning about money, privacy or a decision that can't be undone.
5. The approved prototype is final. Before you change a text, search it in branch `proto/studio-1221`: `proto/proto.js` and `proto/pages` (without `proto/pages/zzzzzz-u3*`). If it stands there word for word, leave it and list it under "Kept, stands in the approved HTML". A hit only in `proto/i18n.js` is no proof.
6. Leave alone: keys `team.recovery.*`, `teamReform.*`, `playTeam.*` (games' lead), everything under `proto/games`, legal texts and consent texts.
7. The same words often stand in Swift files as fallback texts. If a changed key has its old zh or en text as a literal in `App`, `Core` or `CheinUI/Sources`, change the literal to match. If the literal **is** the key (Chinese text used as key), leave the literal and change only the value.
8. Search `Tests` and `CheinUI/Tests` for every old text you changed and update the expectation. Don't weaken a test.
9. On one screen, the note and the button must fit: don't write 不要重新提交 above a button 重新提交.

## Checks before each push
Each edited `.xcstrings` loads as JSON, has the same keys and the same placeholders as before; `Tests/ContractChecks/check_english_copy.py`, `check_native_rules.py` and `check_default_styling.py` (arguments as in the CI workflow) give the same result as before your change.

## PR
Draft, title `[WIP] Plain words, second pass`, base `ui/copy-unconfirmed-1222`. Text: what was done, "Not compiled or run", a before → after table (zh / en, catalogue and key), the kept list, and `## Shared entries` with one fenced json block `{}`. End with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. No project.pbxproj, no server addresses, no personal data.

## Added by review (not in the list, also yours)

These texts of #844's base still speak about the old request instead of the state. Same rules.

- `App/CityParticipationFormView.swift` lines 85, 88, 90, 101, 107–110, 137–145
- `App/CityParticipationRuntimeHostView.swift` line 40
- `App/CreatorApplicationView.swift` line 86

Also look once through the literals written directly in `App/*.swift` (`Text("…")`, `LocalizedStringKey("…")`, `zh ? "…" : "…"`) for 原请求, 原结果, 原记录, 刚读取的: these are not in the string catalogue, so the first pass missed some.
