# pages/merchant/decor/ai-npc/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- qx-u2 / ref 1：顶栏 = 圆形返回 · 分段进度 · 跳过；舞台左右滑动翻页。
- M-28:麦克风权限被拒后,直达设置页打开「麦克风」(scope.record)

## Actions
- `choosePhoto`
- `openPresets`
- `toggleEditing`
- `save`
- `prevIntro`
- `dismissIntro`
- `nextIntro`
- `pickPreset`
- `confirmPreset`
- `saveField`
- `pickPersona`
- `discardChanges`
- `keepEditing`
- `refreshVoice`: calls /api/merchant/npc/voice/status
- `playVoice`
- `resetVoiceRecording`
- `clearVoice`: says 清除角色声音？ / 清除后店铺角色不再用这段声音说话，需要重新录音生成才能恢复。
- `confirmVoiceSentence`
- `uploadVoice`
- `confirmNewVoiceRequest`
- `readVoiceHistory`: calls /api/merchant/npc/voice/status
- `openRecordSetting`

## State branches
- loading
- view === 'home'
- source === 'photo'  and  uploadedUrl
- hasProfile
- auditStatus === 2  and  auditReason
- reviewText
- photoError  or  previewError
- saveError
- field.multiline
- personaPick === item.key
- voiceStatus not == 1
- voiceStatus === 1
- voiceSample
- voiceStatus === 3
- not voiceFile
- voiceFinalizing
- voiceFile
- voiceUnknown
- voiceHistoryResult
- voiceError
- voiceNeedSetting

## List fields
- `a`, `b`, `key`, `label`, `requestId`

## Visible copy
- {{view === 'home' ? '' : '上传角色形象'}}
- 角色资料没能打开
- 暂未完成
- 角色形象
- 角色声音
- 名字
- 招呼语
- 性格设定
- 店铺知识
- 漫游落点
- 选现成的
- 还没有保存
- AI 店铺角色
- 跳过
- 使用这个形象
- 保存
- 离开后，本次修改不会保留。
- 放弃修改
- 继续编辑
- 让店铺角色用你的声音说话
- 声音正在生成，可以先返回继续装修店铺。
- 刷新状态
- 角色的声音已准备好。
- 重新录音
- 清除声音
- 声音生成失败，请重新录一段清晰的声音。
- 录制声音
- 正在保存…
- 确认这句
- 三句已录好
- 原结果未知，仍可能完成并占用额度。不会自动重发。
- 查询原请求
- 确认后另起独立请求
- 查看原结果
- 去设置开启麦克风
- 查询生成状态

## Navigation
- redirectTo /pages/merchant/decor/index

## API
- /api/merchant/npc/profile
- /api/merchant/npc/review
- /api/merchant/coop-profile
- /api/merchant/decor/save
- /api/merchant/npc/save
- /api/merchant/npc/voice/status
- /api/merchant/npc/voice/enroll
- /api/merchant/npc/voice/reset
