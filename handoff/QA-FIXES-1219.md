# QA fixes 12-19 (lane qa-fixes)

Branch `qa/fixes-1219` from `origin/fix/debug-default-test-host`. Source: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` §2.
Compile check: `cheinui-compile.yml` on this branch (no local xcodebuild).

| Issue | Commit | What changed | How to verify on the simulator |
|---|---|---|---|
| QA-009 | (see `git log --grep QA-009`) | `L01ShellBody` clears `session.outcome` `CheinUndo.window` (4 s) after it appears; a newer toast restarts the timer. Covers every L01 toast. | 登录 → 获取验证码: 验证码已发送 shows, then disappears within ~4 s; it is gone on 主页 / 搜索 / 筛选. |
