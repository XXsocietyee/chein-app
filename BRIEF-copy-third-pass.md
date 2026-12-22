# Brief: plain words, third pass (技术词: 哈希 / 快照 / 冻结 / 占位 / 接口 / 原生 / 契约 / 服务端 …)

You are a cloud agent on `XXsocietyee/chein-app` (public repo). Linux, no Mac build. The base is the head of `ui/copy-second-pass-1222` (PR #860). There are two agents, split by catalogue:

| Agent | List (branch `design/ui1-1222`) | Your branch, the only one you may push to |
|---|---|---|
| A | `copy-third-pass-a.md`: `Localizable` only | `ui/copy-third-pass-a-1222` |
| B | `copy-third-pass-b.md`: all other catalogues | `ui/copy-third-pass-b-1222` |

Commit and push about every 10 minutes. The first line of every commit message ends with `[skip ci]`; trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Goal
A player, club leader or merchant reads these texts. They must sound like a finished product: professional, short, no words from the code. The list has catalogue, key, zh now, en now. `Use` = `check` means: find out first whether the code shows the text (keys are often built from a prefix and a raw value). If nothing can show it, leave it and only count it. If the list caught a normal word (for example 占位 for a taken seat, 客户端 in a legal sense, 冻结 for money on hold), leave it.

## Rules
Rules 1 to 9 of `BRIEF-copy-second-pass.md` (same branch) apply. In addition:

1. Say what it means for the reader, not how it is built:
   - 快照 → 记录 / 版本 / 当时的内容 · 冻结 (content, terms) → 已确定的 / 已锁定的 / 购买时的 · 冻结 (money) stays
   - 哈希 → 校验码 when a person must compare it; otherwise 版本编号 · 占位 → 待选择 / 待填写 · 持久许可证 → 长期授权 · 持久保存 → 保存
   - 原生 → drop it, or 应用内 · 接口 / 后端 / 服务端 → 平台, or drop it · 尚未接通 / 尚未开放接口 → 暂不可用 / 暂不支持 · 契约 / 合同 (code) → 格式 / 规则 · 权威 → drop it
   - enum values such as WAITING_SOURCE, BLOCK_PAID, ACTIVE, READ_ONLY, W02 → the state in words · English the same way: no native, backend, endpoint, snapshot, hash, contract, client, persisted, provider, durable, frozen (content)
2. A text that explains the code and tells the reader nothing (such as what another service does internally) becomes one short state line. Keep every fact about money, points, rights, licences, privacy, deadlines and decisions that cannot be undone.
3. Names of real things stay: Apple, AR, GPS, OBS, HTML, JavaScript, file names a creator must create (`manifest.json`), a token a developer copies.
4. Titles and buttons: at most about 8 Chinese characters. Empty and error states: one short title and at most one line.
5. If a button text changes, read what the button does. 查看结果 only if it only reads; 重新提交 if it can send again.
6. Legal and consent texts stay as they are (`UsageConsentEvidence`: only labels, never the text of a document).

## Checks before each push
Each edited `.xcstrings` loads as JSON, has the same keys and the same placeholders; `check_english_copy.py`, `check_native_rules.py`, `check_default_styling.py` (arguments as in the CI workflow) and all `Tests/ContractChecks/test_*.py` give the same result as before.

## PR
Draft, base `ui/copy-second-pass-1222`, title `[WIP] Plain words, third pass A` or `B`. Text: what was done, "Not compiled or run", a before → after table (zh / en, catalogue and key), the texts left alone with the reason (grouped), and `## Shared entries` with one fenced json block `{}`. First line of the PR text: `**Status: in progress**`, at the end `**Status: finished**`. End with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. No project.pbxproj, no server addresses, no personal data.
