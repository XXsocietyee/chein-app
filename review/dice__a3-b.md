分支：dice/a3-b　提交：961725df7bf0c9a9480bb909ab98ebee486fad4c　PR：#970
结论：改完再合。文件和 dice/app-integ 逐字相同，合进去等于没改；第 1 条直接在底座修。
跑过：`Duel.mjs` → 7 组过，带原型目录 11 组全过，和 PR 写的一样；自写模拟（服务器用合同 rules.js，状态机用 Run.mjs 里那份，RunStore、StoryHostDuel、SRDuelDirector 的收发照 Swift 翻成脚本）→ 平常重掷走得完，下面四种情况都卡住。没跑：Swift 编译、XCTest、真机。
检查脚本会不会真失败：把 `SRDuelLayout.swift` 一个数改错，仍然全过，它不读 Swift。

### 1. [严重] 重掷碰上冲突或弱网，骰子永远「正在滚」，出不去
- 位置：CheinUI/Sources/L22StoryRun/Host/StoryHostDuel.swift:63-71（不看 `send` 的返回值，也不看回执是不是重掷过的）；CheinUI/Sources/L22StoryRun/StoryRunLogic/Sources/SRCore/Net/RunStore.swift:29、36；CheinUI/Sources/L22StoryRun/Dice/Duel/SRDuelDirector.swift:291；CheinUI/Sources/L22StoryRun/Dice/Duel/Logic/SRDuelMachine.swift:182-187
- 触发，四种都行：
  - 点「再掷」扔出去，服务器回 `DR_CONFLICT`。
  - 重掷 6 秒没回，骰子退回手里，马上再扔，而第一次的请求后来断了。
  - 「认了」没回音，按钮恢复后改点「再掷」。
  - 另一台手机先认了，这台再扔两次。
- 看到：骰子滚完飞回来，摸不动，点屏幕没反应；这一屏没有返回按钮，切后台再回来也解不开，只能杀掉。服务器上的数没坏，没有多扣，也没有拿旧点数当新结果演。
- 应该：合同第 4 节，冲突就重新读再决定；断网让玩家再扔。
- 证据：冲突时 `RunStore` 自己重读并把 `failure` 清成 nil，`reroll()` 就把重掷以前那份当成功交回；导演收到回话，把 6 秒的保险取消；状态机见它不是重掷过的，丢掉不理，`isWaitingForServer` 一直是真。模拟里 90 秒后仍是 rolling。
- 改法提示：两头都要改。总入口：没发出去，或重掷后 `rerolled` 仍是 false，就抛错。状态机：滚动中收到不算数的回执，还能重掷就退回手里，已经定了就直接交回那份结果（不然第四种会反复请人扔）。
- 为什么没查到：假服务器的冲突是直接抛错，接上真的 `StoryHostDuelServer` 才不抛。请给 Run.mjs 和 Swift 测试加「重掷回来的是旧回执」这一种。
- 把握：脚本跑出来的（照 Swift 翻的，不是真机），链条已逐行核对

### 记后补
- [一般] 点「认了」时另一台手机已经重掷过：台上还是旧点数就退下，新结果没有演（SRDuelMachine.swift:137-141）。
- [一般] 开局赢了，看线索纸条之前杀掉，重进直接分点，纸条不再出现（SRDuelMachine.swift:86）。线索在工具里还能看。

### 看过没有问题的
掷、认了、分点的断网、超时、丢回执、连点；杀掉重进接着问、接着分；`onFinish` 只叫一次；点数输赢都用服务器的。
