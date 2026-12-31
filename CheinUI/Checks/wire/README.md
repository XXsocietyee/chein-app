# A8 正式游玩入口对照

基准为只读的 chengyin 仓库 feature/dice-gemini-1227-sync 分支 3beb18a5。正式游玩入口为「游玩 → 主题或活动 → 进入故事」。普通故事与掷骰故事共用站卡和题页。只有服务端明确关闭掷骰才切到普通故事。自由探索和《圣诞颂歌》保留原入口。下表的「已接」表示正式源码的入口与传值已核对，画面、定位、回执和手感仍需设备验证。

| 小程序功能 | App 入口 | A8 正式分支 |
|---|---|---|
| 章首目的地、地图和站卡 | 故事 → 当前站 → 查看位置或到站 | 已接。使用服务端地址可见性、定位要求和开局模式 |
| 章节顺序、回看、已完成站 | 故事 → 顶栏章表或展开已完成站 | 已接。保留段落键与完成站，截断未解锁内容 |
| q-choice、q-dot、q-table | 当前站 → 选择题 → 确认 | 已接。多选及表格保留有效配置，沿用回执 |
| q-image | 当前站 → 选图 → 确认 | 已接 |
| q-spell | 当前站 → 带字池的选字 → 确认 | 已接 |
| q-order | 当前站 → 排序 → 确认 | 已接 |
| q-match | 当前站 → 连线 → 确认 | 已接 |
| q-sorting | 当前站 → 分类 → 确认 | 已接 |
| q-story | 当前站 → 剧情选择 | 已接。沿用题壳的写入与恢复 |
| playkit | 当前站 → 站点详情 → 玩法 | 已接。下表列出 41 个组件 |
| 开局掷骰、分点、途中和末掷 | 掷骰主题 → 开局或正文骰子 | 基础流程已接。多次重掷、补点和依赖题名的回忆见交接报告 |
| 归零恢复与宠物 | 掷骰主题 → 归零或答题 | 部分。新弹球与按可用空间摆放宠物见交接报告 |
| 背包、任务、证据、线索、照片 | 顶栏背包或游玩菜单 | 已接。特殊来源的物品操作见交接报告 |
| 角色、分章线索和记录 | 菜单 → 人物表，背包 → 角色 | 角色数据和局号已接。正文自动投递待接 |
| 作者九宫格、梦境和对白 | 正文原块位置，章表 → 回看 | 只接到授权段落投影。L22 可见行与只读相册待接 |
| 路上和故事拾取 | 故事 → 入袋提示 | 回包增量已接。roadPickup 和 storyPickup 标记触发未接 |
| 沿途语音、静音字幕 | 走站 → 定位命中，菜单 → 设置 → 音频 | 已接沿途和账号旁白偏好。旧播放器及其他音效未全部联动 |
| 结局、路线图、纪念、护照 | 完成 → 收下 → 纪念卡 → 护照 → 盖章 | 已接普通和掷骰故事。没有有效站点位置时跳过地图 |
| 提示、跳过、到站次序 | 护照 → 记录和统计 | 已接。缺失记录保持未知，显式空数组单独保留，跳过的站不盖章 |
| 回到票夹 | 合上护照 → ticket-wallet → L13Orders | 已接真实路由。沿用站内导航栈，需设备核对返回行为 |
| 创作、预览和发布 | 发布 → 主题编辑 → 章节／角色／沿途语音 → 预览 | 已合入 A7 的编辑、保存和发布。预览支持普通题及本地骰子和抛币，其他高级试玩和生成配音未齐 |

## 站内玩法

按 [A3 逐项目录](../../../docs/1231-A3-games.md) 核对。七题命中条件时优先走上表的题页，其余进入站点玩法。服务端要求内嵌时沿用内嵌。原生设备能力与实际服务端版本需联调。

| 小程序目录 | App 从站点进入的组件 | 入口 |
|---|---|---|
| playkit-qa | qa · nativeQA | 已接 |
| playkit-accusation | qa · NativeGameAccusationKit | 已接 |
| playkit-hangman | PlayKitHangmanView | 已接 |
| playkit-branch | branch · ChoiceBranchKit | 已接 |
| playkit-predict | predict · nativePredict | 已接 |
| playkit-random | random · ChanceRandomKit | 已接 |
| playkit-estimate | estimate · nativeEstimate | 已接 |
| playkit-pricepair | pricePair · nativePricePair | 已接 |
| playkit-sort | sort · nativeReasoning | 已接 |
| playkit-match | match · nativeReasoning | 已接 |
| playkit-classify | classify · nativeReasoning | 已接 |
| playkit-barter | barter · NativeGameBarterKit | 已接 |
| playkit-compare | compare · NativeGameKitsC | 已接 |
| playkit-mixer | mixer · NativeGameMixerKit | 已接 |
| playkit-casebook | DeductionCasebookView | 已接 |
| playkit-testimony | DeductionTestimonyView | 已接 |
| playkit-streetseq | DeductionStreetView | 已接 |
| playkit-hidden | hiddenObject · nativeHiddenObjectB | 已接 |
| playkit-scan | scan · CameraScanInput | 已接 |
| playkit-profile | profile · nativeProfile | 已接 |
| playkit-photocheck | photoCheck · CameraPhotoInput | 已接 |
| playkit-objectcard | photoCheck · CameraObjectCardRevealView | 已接 |
| playkit-album | CameraAlbumView / PlayKitAlbumView | 已接 |
| playkit-note | note · nativeNote | 已接 |
| playkit-typein | typeIn · NativeGameTimedKit | 已接 |
| playkit-coinflip | coinFlip · ChanceCoinFlipKit | 已接 |
| playkit-diceroll | diceRoll · ChanceDiceRollKit | 已接 |
| playkit-reaction | reaction · NativeGameTimedKit | 已接 |
| playkit-ballshake | ballShake · NativeGameSensorKit | 已接 |
| playkit-quiethold | quietHold · NativeGameSensorKit | 已接 |
| playkit-compass | compass · NativeGameSensorKit | 已接 |
| playkit-shout | shout · NativeGameSensorKit | 已接 |
| playkit-countdown | countdown · NativeGameTimedKit | 已接 |
| playkit-stopwatch | stopwatch · NativeGameTimedKit | 已接 |
| playkit-blindtaste | blindTaste · ChoiceBlindTasteKit | 已接 |
| playkit-steps | steps · NativeStepsHostView | 已接 |
| playkit-walk | steps 对应 walk，兼容 nativeWalk | 已接 |
| playkit-dailysign | dailySign · ChoiceDailySignKit | 已接 |
| playkit-timewindow | timeWindow · NativeTimeWindowHostView | 已接 |
| playkit-bingo | bingo · nativeBingo | 已接 |
| playkit-journey-check | ChanceJourneyCheckView | 已接 |

## Linux 复核

在仓库根目录按 Tests/LinuxShims/README.md 准备 Swift 6.3 与依赖，执行以下命令。小程序位于相邻目录。接线测试先校验正式源码调用点，再提取真实宿主声明与 App 投影，链接 SR 模块及 QuestifyCore。它覆盖路由、章节与站点顺序、七种题型、会话隔离、提示数组、语音队列和护照阶段。小程序原函数提供站卡、章节、开局模式、时间和结算的对照值。

```sh
export MP=../chengyin/chengyinhub-xcx
python3 CheinUI/Checks/wire/linux.py "$MP" --core
swift test --package-path CheinUI/Sources/L22StoryRun/StoryRunLogic -j 2
node CheinUI/Sources/L22StoryRun/checks/a6-bag.cjs "$MP"
node CheinUI/Checks/questions/node/AcceptState/check.mjs --chengyin ../chengyin
node CheinUI/Checks/questions/node/Step/check.mjs --chengyin ../chengyin
bash scripts/playkit-a3/compare.sh "$MP"
node CheinUI/Checks/dice/node/a4.cjs ../chengyin | cmp - CheinUI/Checks/dice/ref/a4.json
node Tests/StoryEditorParity/compare.cjs "$MP"
git apply --check CheinUI/Checks/wire/Handoff.md
```

[跨线文件及可应用差异](Handoff.md) 单独在副本验证。正式分支没有应用这份差异。Linux 检查不覆盖 SwiftUI 类型检查或真实触控。请 A0 在设备核对普通及掷骰两条完整流程、小屏与大字、VoiceOver、减弱动态、单只宠物避让、静音和后台、弱网重试与单次扣心、盖章记忆和票夹落点。
