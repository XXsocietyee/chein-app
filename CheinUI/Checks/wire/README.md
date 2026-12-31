# A9 正式游玩入口对照

基准为只读的 chengyin 仓库 feature/dice-gemini-1227-sync 分支 d2db1a29。正式游玩入口为「游玩 → 主题或活动 → 进入故事」。普通故事与掷骰故事共用站卡和题页。只有服务端明确关闭掷骰才切到普通故事。自由探索和《圣诞颂歌》保留原入口。下表的 ✅ 表示正式源码的入口与传值已核对，画面、定位、回执和手感仍需设备验证。

| 小程序功能 | App 入口 | A9 接线结果 |
|---|---|---|
| 章首目的地、地图和站卡 | 故事 → 当前站 → 查看位置或到站 | ✅ 使用服务端地址可见性、定位要求和开局模式 |
| 章节顺序、回看、已完成站 | 故事 → 顶栏章表或展开已完成站 | ✅ 保留段落键与完成站，截断未解锁内容 |
| q-choice、q-dot、q-table | 当前站 → 选择题 → 确认 | ✅ 多选及表格保留有效配置，沿用回执 |
| q-image | 当前站 → 选图 → 确认 | ✅ |
| q-spell | 当前站 → 带字池的选字 → 确认 | ✅ |
| q-order | 当前站 → 排序 → 确认 | ✅ |
| q-match | 当前站 → 连线 → 确认 | ✅ |
| q-sorting | 当前站 → 分类 → 确认 | ✅ |
| q-story | 当前站 → 剧情选择 | ✅ 沿用题壳的写入与恢复 |
| playkit | 当前站 → 站点详情 → 玩法 | ✅ 下表列出 41 个组件 |
| 开局掷骰、分点、途中和末掷 | 掷骰主题 → 开局或正文骰子 | ✅ 根据当前回执决定能否重掷或补点。重掷带 seq，补点带 seq 和 rerolls，收下带 rerolls。末掷只回忆已完成的题 |
| 归零恢复 | 掷骰主题 → 归零 | ✅ 使用回包中的新弹球，旧局保留原恢复流程 |
| 宠物站位 | 正文、题页、宠物页 | ✅ 正文留出底部空间。题页按实测文字下沿和按钮上沿决定是否显示，空间不足或辅助大字时隐藏。弹层和宠物页遮住正文时收起角落宠物 |
| 背包、任务、证据、线索、照片 | 顶栏背包或游玩菜单 | ✅ 站号与来源共同标识物品，保留领取、使用、丢弃和容量限制 |
| 角色、分章线索和记录 | 正文 → 背包 → 角色 | ✅ 读过锚定段落或滑到底后依次投递，按账号和局去重。遮挡、后台及回看不投递 |
| 作者九宫格、梦境和对白 | 正文原块位置，章表 → 回看 | ✅ 仅投影已授权内容。相册可查看大图和翻页，回看只读 |
| 故事拾取 | 正文 → 入袋提示 | ✅ 标记跟随上一段，已读且本局回包确认入袋才提示。过滤待领取、保留赠品及重复编号 |
| 路上拾取 | 掷骰主题 → 走向当前站 | ✅ 首次有效定位记全程，半程后可点取。roadPickup / pickupItem 只在本局本地展示，不发放服务端物品。宠物零件优先，正文和宠物页共用 run/take，丢回执先重读 |
| 沿途语音、静音字幕 | 菜单 → 设置 → 音频 | ✅ 一个开关联动沿途语音、旧章节播放器、本地朗读和故事站内播放器。静音保留沿途字幕 |
| 结局、路线图、纪念、护照 | 完成 → 收下 → 纪念卡 → 护照 → 盖章 | ✅ 普通和掷骰故事。没有有效站点位置时跳过地图 |
| 提示、跳过、到站次序 | 护照 → 记录和统计 | ✅ 缺失记录保持未知，显式空数组单独保留，跳过的站不盖章 |
| 回到票夹 | 合上护照 → ticket-wallet → L13Orders | ✅ 真实路由。沿用站内导航栈，需设备核对返回行为 |
| 创作与发布 | 发布 → 主题编辑 → 章节／角色／沿途语音 | ✅ 沿用保存、上传录音和发布流程 |
| 高级玩法预览 | 主题编辑 → 章节预览 → 站点 | ✅ 按小程序的 36 个优先键选择玩法，问答、排序、连线和分类按序试玩。照片、计步和传感器采用本地预览，不提交玩家数据或发放奖励 |
| 生成沿途配音 | 已保存主题 → 已选角色的语音 | 缺 App 正式可用的按 beatId 生成接口。小程序使用 `GET /api/topic/cast/voice?topicId=…&beatId=…`，成功时读取 `data.url`，设置 `audioUrl` 和 `aiVoice=true`。现有章节配音使用 chapterId 和 blockKey，预设试听使用 preset，均无法替代。未提供模拟生成入口 |

## 站内玩法

按 [A3 逐项目录](../../../docs/1231-A3-games.md) 核对。七题命中条件时优先走上表的题页，其余进入站点玩法。服务端要求内嵌时沿用内嵌。原生设备能力与实际服务端版本需联调。

| 小程序目录 | App 从站点进入的组件 | 入口 |
|---|---|---|
| playkit-qa | qa · nativeQA | ✅ |
| playkit-accusation | qa · NativeGameAccusationKit | ✅ |
| playkit-hangman | PlayKitHangmanView | ✅ |
| playkit-branch | branch · ChoiceBranchKit | ✅ |
| playkit-predict | predict · nativePredict | ✅ |
| playkit-random | random · ChanceRandomKit | ✅ |
| playkit-estimate | estimate · nativeEstimate | ✅ |
| playkit-pricepair | pricePair · nativePricePair | ✅ |
| playkit-sort | sort · nativeReasoning | ✅ |
| playkit-match | match · nativeReasoning | ✅ |
| playkit-classify | classify · nativeReasoning | ✅ |
| playkit-barter | barter · NativeGameBarterKit | ✅ |
| playkit-compare | compare · NativeGameKitsC | ✅ |
| playkit-mixer | mixer · NativeGameMixerKit | ✅ |
| playkit-casebook | DeductionCasebookView | ✅ |
| playkit-testimony | DeductionTestimonyView | ✅ |
| playkit-streetseq | DeductionStreetView | ✅ |
| playkit-hidden | hiddenObject · nativeHiddenObjectB | ✅ |
| playkit-scan | scan · CameraScanInput | ✅ |
| playkit-profile | profile · nativeProfile | ✅ |
| playkit-photocheck | photoCheck · CameraPhotoInput | ✅ |
| playkit-objectcard | photoCheck · CameraObjectCardRevealView | ✅ |
| playkit-album | CameraAlbumView / PlayKitAlbumView | ✅ |
| playkit-note | note · nativeNote | ✅ |
| playkit-typein | typeIn · NativeGameTimedKit | ✅ |
| playkit-coinflip | coinFlip · ChanceCoinFlipKit | ✅ |
| playkit-diceroll | diceRoll · ChanceDiceRollKit | ✅ |
| playkit-reaction | reaction · NativeGameTimedKit | ✅ |
| playkit-ballshake | ballShake · NativeGameSensorKit | ✅ |
| playkit-quiethold | quietHold · NativeGameSensorKit | ✅ |
| playkit-compass | compass · NativeGameSensorKit | ✅ |
| playkit-shout | shout · NativeGameSensorKit | ✅ |
| playkit-countdown | countdown · NativeGameTimedKit | ✅ |
| playkit-stopwatch | stopwatch · NativeGameTimedKit | ✅ |
| playkit-blindtaste | blindTaste · ChoiceBlindTasteKit | ✅ |
| playkit-steps | steps · NativeStepsHostView | ✅ |
| playkit-walk | steps 对应 walk，兼容 nativeWalk | ✅ |
| playkit-dailysign | dailySign · ChoiceDailySignKit | ✅ |
| playkit-timewindow | timeWindow · NativeTimeWindowHostView | ✅ |
| playkit-bingo | bingo · nativeBingo | ✅ |
| playkit-journey-check | ChanceJourneyCheckView | ✅ |

## Linux 复核

A9 使用 Swift 6.3.3。在小程序端执行实际构造器和动作函数，与 Swift 对照 42 组模板、字池、排序、隐藏字段、计时默认值、三档检定、半程距离与领取请求。StoryRunLogic 971 项和骰子 340 项通过。Core 用仓库 Linux runner 运行 21,719 项，15 项失败全部命中既有清单，无新增失败、无跳过。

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
bash CheinUI/Checks/questions/model-linux.sh
bash CheinUI/Checks/dice/check.sh
git diff --name-only origin/app/1231-A8-wire -- '*.swift' | xargs -n1 swiftc -parse
git diff --name-only origin/app/1231-A8-wire -- '*.swift' | xargs -n1 swiftc -parse -D DEBUG
```

A8 的 [22 文件差异](Handoff.md) 已在 `74b68c60a` 应用。A0 直接合入 A9 分支头，不要重复应用 A4 或 A8 补丁。

Linux 检查不覆盖 iOS SDK 编译或真实触控。A0 需在模拟器或手机检查两种主题的完整流程，重点看小屏与大字、VoiceOver、减弱动态、单只宠物避让、前后台静音与字幕、半程定位、弱网重试与单次扣心、相册回看、盖章记忆和票夹落点。
