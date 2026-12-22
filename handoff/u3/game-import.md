# 导入游戏 (game-import)
Old: `proto/pages/topic-template/game-import.js`. Native: `L18Publish/GameImportScreen.swift`. The owner approved the flow on 12-17: 选来源 → 读取 → 检查 → 确认 → 我的游戏. Keep the flow, its rules and its sheets; change the order of the questions and the look.
**Idea:** first ask only where the game is. Everything else is read from it and shown for a check.
1. **选来源:** two game covers float towards the 城瘾 tile along a dashed arrow; 把你做的游戏搬进来, 网页小游戏就可以; three rows 粘贴链接, 扫二维码, 选择文件; 只能导入你有权发布的游戏. Native: the first row holds the system `PasteButton` or a text field in a small sheet, so there is no paste prompt.
2. **读取:** the cover (grey tile until one is found) with a light passing over it, dark parts turn clear behind the light; steps 打开链接, 找到封面和名字, 检查能不能玩 tick off as they really finish. 取消. File upload: percent and 重试.
3. **看看对不对:** large cover with the name and a pen; 类型, 简介, 截图 already filled in; what could not be read is an empty row with 添加, and 导入 stays grey until name, type, cover and link are there. 试玩 left, 导入 right; 审核通过前只有你能看到.
4. **Confirm, done, failed:** keep the old dialogs and the 我的游戏 result. The failure sheet offers 换一个.
- Tiles must be the app's own covers. No technical words, formats or sizes on the page.
**Motion:** tiles drift ±6 pt; the scan is 2.8 s per pass and ends early when reading ends; each tick draws itself; step 2 → 3 the cover grows into the header (matched geometry). **Haptic:** light per tick, success when ready, error on failure.
**States:** normal, link, reading, checking, ready, incomplete, uploading, upload-failed, confirm, failed, done, signed-out.
