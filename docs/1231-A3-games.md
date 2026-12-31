# 1231 A3 全屏玩法对表

小程序只读基准为 `feature/dice-gemini-1227-sync` 的 `746b1ab4`。核对了 `chengyinhub-xcx/pages/play`、`pages/playrun`、`pages/playkit`、`subpackagePass` 和相关文档。分发和参数以 `pages/play/utils/playkit-view.js`、`playkit-r5-segments.js` 及实际组件事件为准。

App 从 `origin/dice/app-test` 的 `950fecef9` 开分支。比较两边后把本线提交放在目标分支的 `e7cbacf49` 上，避免带入掷骰分支的其他改动。这个版本已含 #1659、#1622、#1625 的工作。按 `parity/g1-briefs` 中的设计与动效规范保留每个游戏的舞台、主题、图像和配色。

## 41 个组件逐项对应

小程序有 37 个优先级键。另 4 个目录是问答和拍照的特化视图、旧计步组件和独立检定。App 已有对应实现。下表的宿主均沿用原实现，补齐入口、确认或回执，未另建游戏引擎。全屏入口使用原生封面，顶部一只静态宠物，结果在页面内展示，玩家可主动打开详情。

| 小程序目录 | App 对应入口或视图 | 本次处理或沿用的行为 |
|---|---|---|
| playkit-qa | qa · nativeQA | 选择、输入、字池均经确认，错项只读服务端记录 |
| playkit-accusation | qa · NativeGameAccusationKit | 指认后再确认，单选和带槽位保留各自请求，结局共用卡 |
| playkit-hangman | PlayKitHangmanView | 字池、逐字和整词用确认，键盘完成只收起键盘 |
| playkit-branch | branch · ChoiceBranchKit | 每个选项先确认，R5 只在服务端开放的当前步可选 |
| playkit-predict | predict · nativePredict | 选择预测项或截止后跳过均确认，空白键不算已选 |
| playkit-random | random · ChanceRandomKit | 抽取前确认，已开卡可读，旧配置也由单一入口打开全屏卡组 |
| playkit-estimate | estimate · nativeEstimate | 保留数值轮，服务器回执决定档位 |
| playkit-pricepair | pricePair · nativePricePair | 保留双海报，服务端判错后清理旧选择 |
| playkit-sort | sort · nativeReasoning | 拖动只改草稿，确认后提交顺序 |
| playkit-match | match · nativeReasoning | 确认成对关系，保留服务端重试状态 |
| playkit-classify | classify · nativeReasoning | 确认归类结果，保留分组与原配色 |
| playkit-barter | barter · NativeGameBarterKit | 确认交换顺序，按 finished 收尾 |
| playkit-compare | compare · NativeGameKitsC | 保留标记回看和版本校验 |
| playkit-mixer | mixer · NativeGameMixerKit | 保留音轨和试听，确认提交轨道与开关 |
| playkit-casebook | DeductionCasebookView | 填词只改草稿，确认后交卷 |
| playkit-testimony | DeductionTestimonyView | 追问沿用无判定读取，举证先确认 |
| playkit-streetseq | DeductionStreetView | 收齐后停方向读取，手动检查再确认，按配置允许点选 |
| playkit-hidden | hiddenObject · nativeHiddenObjectB | 点击和辅助操作进入同一确认流程，隐藏原始位置值 |
| playkit-scan | scan · CameraScanInput | 相机或图片读到码不自动交，离开取消任务 |
| playkit-profile | profile · nativeProfile | 沿用分步填写和草稿，提交前确认 |
| playkit-photocheck | photoCheck · CameraPhotoInput | 保留拍照、相册、授权和服务端允许的文本路径，判定前确认 |
| playkit-objectcard | photoCheck · CameraObjectCardRevealView | 只展示回执，后台和离开停止倾斜读取 |
| playkit-album | CameraAlbumView / PlayKitAlbumView | R5 作者预览与完成凭证分开，翻页按钮，上传后确认，旧只读相册不伪造提交 |
| playkit-note | note · nativeNote | 保留本机草稿，确认后发送 |
| playkit-typein | typeIn · NativeGameTimedKit | 保留首字起表，输入时不比前缀、不自动交卷 |
| playkit-coinflip | coinFlip · ChanceCoinFlipKit | 点按和摇动都先确认，币面取回执 |
| playkit-diceroll | diceRoll · ChanceDiceRollKit | 沿用 d6、d20 各自的回执字段和舞台，投掷前确认 |
| playkit-reaction | reaction · NativeGameTimedKit | 最后一轮只生成待确认读数 |
| playkit-ballshake | ballShake · NativeGameSensorKit | 提前结束即停流，提交和重新确认复用本轮 attemptId |
| playkit-quiethold | quietHold · NativeGameSensorKit | 保留麦克风校准，测完停录再确认 |
| playkit-compass | compass · NativeGameSensorKit | 手动预览不交方向证据，失败可重试，按服务端许可跳过 |
| playkit-shout | shout · NativeGameSensorKit | 保留持续时间单位，测完停录再确认 |
| playkit-countdown | countdown · NativeGameTimedKit | 锁屏按原有时钟继续，到点在页内等确认 |
| playkit-stopwatch | stopwatch · NativeGameTimedKit | 停表只记读数，判定与触感等回执 |
| playkit-blindtaste | blindTaste · ChoiceBlindTasteKit | 沿用分步品尝，提交选择前确认 |
| playkit-steps | steps · NativeStepsHostView | 沿用原生计步和服务端授权，拒权可到设置，读数、获准跳过均等确认 |
| playkit-walk | steps 对应 walk，兼容 nativeWalk | 保留进度与已跳过状态，原生凭证路径不模拟微信运动 |
| playkit-dailysign | dailySign · ChoiceDailySignKit | 保留签纸和揭示，领取先确认 |
| playkit-timewindow | timeWindow · NativeTimeWindowHostView | 保留时间窗和系统本地提醒，不提交微信订阅凭证 |
| playkit-bingo | bingo · nativeBingo | 按服务端点亮进度展示，只读不造作答 |
| playkit-journey-check | ChanceJourneyCheckView | 站内手动打开全屏，沿用掷骰、重掷和结算的独立确认及恢复流程 |

App 另有 `trueFalse`、`imageGuess`、`jigsaw`、`scratchCard`、`silentOrder`、`musicCorner`、`slowTask`、`diyName`。沿用路由，后四项保持原半屏工具形态。小程序显式要求 inline 的章节保留原嵌入方式。

## 验证和边界

- 在仓库根目录运行 `bash scripts/playkit-a3/compare.sh ../chengyin/chengyinhub-xcx`。Linux 先按 `Tests/LinuxShims/README.md` 准备依赖。脚本从只读小程序生成输入和期望结果，在内存中比对 Swift 的排序、写入参数、完成与反馈状态，不拷贝路线素材。
- 开始计时、追问和读数失败上报不作答。确认使用冻结请求、版本与当前会话。结果不明走原有恢复路径，客户端不扣心。一次至多一心还需在联调时核对服务端账本、重复点击和断网恢复。
- 只改游戏与对应测试。在 NativeMotionReminderViews 只改计步界面，在 PlayJourneyContentViews 只改旅途检定确认页。共用站卡、回看、七类题的主题入口及全局心数由相应线路联调。未修改《圣诞颂歌》内容、商家功能、付费入口或其他路线。未从本线触发 Mac 任务。
- Linux 不编译 SwiftUI。待 A0 在模拟器核对小屏和大字、深浅主题、宠物与提示按钮间距、VoiceOver 焦点、减弱动态、取消重进、倒计时锁屏和多人版本切换。真机检查相机、相册、录音、方向、摇动、计步、通知拒权和退出后硬件释放。外设与服务端实际回执未在云端验证。

## 云端核对记录

- 小程序 playkit 单测 61 个文件，605 项通过。独立运行 App 的 PlayKit 与 PlayAdvancedPackRules 共 207 项 XCTest，全部通过。
- 跨端比对通过，覆盖 41 个目录、37 个键、53 组写入映射、76 组完成状态和 24 组反馈分支状态。它校验本地逻辑，不代表真实联网、传感器或画面验收。
- 全屏玩法专项契约 172 项通过。关联契约共 370 项，360 项通过、4 项失败、1 项报错、5 项由测试框架因缺少外部 Flutter 源码跳过。对目标提交运行相同文件集，368 项中有 7 项失败、2 项报错和相同的 5 项跳过。保留下来的失败和报错都在原基线，涉及社区、全局页面主题与设计规范。未改这些模块。
- 按小程序现行组件路径、后端判定类和锁屏继续计时规则更新检查。打字用例改为禁止自动作答，计时类用例同时验证能读服务端跳过状态、不能发起客户端跳过。未调整次数、容量或权限上限。
- Swift 语法检查和 git diff --check 通过。SwiftUI 未做 iOS SDK 类型检查、编译或运行。
