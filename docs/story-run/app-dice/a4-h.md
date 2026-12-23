> **总规则没变**：先读 `00-共同规则.md`。云端不许用任何办法装 Swift；规则用 node 按同一份考题验，标「Swift 未跑」。
> 做完就停，不许建任何定时任务。8 分钟内先推第一版，以后每 8～10 分钟推一次。只开草稿 PR 到 `dice/app-dice-integ`。

# A4-h 宠物模式里的立体东西和地面，用网页渲染好的图 · 分支 dice/a4-h · 测试目录 `PetArt` · 前缀 `SRPetArt`
只能写：新目录 `Pet/Art/`、`Checks/dice/Tests/PetArt/`、`vectors/PetArt.json`、`node/PetArt.mjs`。接到 `Pet/Mode/` 的那几行由组长改（a4-f 正在改那里），你在 PR 里写清接在哪、怎么接。

**为什么**：网页里树、灯、门、钟、水桶、球、饼干都是立体的，有自己的光；App 现在是平面手绘的，不一样。小程序已经换成从网页渲染好的图（320 张，已经上传），App 用同一批。

**看哪里**：
- 小程序怎么用：`XXsocietyee/chengyin` 的 `dice/pet-integ`（没有就 `dice/pets5-integ`），`chengyinhub-xcx/pages/playrun/components/run-pet-mode/{art,things,parts,sprites,scene,cam}.js`、`HOOK.md`，和 `skins/assets-manifest.js` 的 `PROP_BASE`；尺寸、脚底、会动的层、排前排后都在这些文件里。
- 网页：`proto/run/site/{play3d,props,legs,hands}.js`。

**做**：
1. `Pet/Art/Logic/SRPetArtSource.swift`：地址常量只写一处；`paper/ snow/ night/` 跟着地面走，`pic/` 给按钮和角落头顶那张；代号到文件名的规则和小程序一样。换图换新前缀，不覆盖。
2. `Pet/Art/Logic/SRPetArtTable.swift`：每样东西的大小、脚底在哪、有几层、哪一层怎么动（钟摆、门、摇把、水桶……），从小程序的表逐项抄，node 对一遍，一项不漏。
3. `Pet/Art/SRPetArtLoader.swift`：下载、解码到要画的大小、限内存、没网先不画，流程照走；写法照 `Pet/Body/SRPetPlayer.swift`。离开就放掉。
4. `Pet/Art/SRPetArtLayer.swift`：给镜头（`DGCamera`）和一组东西（代号、站的地方、离地高度、转角、进度、是否做完），画出来。远的在后、近的在前，宠物夹在中间要能分前后两层。地上的影子是软的：中间深、外面淡（网页 `soft()`：0 → 1，0.35 → 0.55，1 → 0），颜色和深浅跟主题走。
5. 地面：对着网页 `play3d.js` 的四种地（纸、石板、雪、星）逐项核对现有 `Pet/Ground/` 有没有这些纹理、折痕、远处的雾和亮带，列一张「网页 / App 现有 / 差什么」的表。`Pet/Ground/` 不改，只列表。
6. 宠物头顶那张纸：位置跟着身高走，五只不同（`SRPetShape.tall`）；网页是 0.985 个身高、随毛被按下去的量乘 0.3 上下、随摆动反着转 0.3。给一个算位置和角度的函数，写测试。
7. 预览：四套主题 ×（树、灯、门、钟、水桶、邮筒，做完和没做完），五只宠物头顶都有纸。
