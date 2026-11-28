# pages/club/topic-story/index

Title: 剧情与玩法

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第十二轮 k9(p3 未覆盖·游客扫页):缺主题的链接原来落 load-failure 空白,只剩两个页签
- J1-A 路线:按章节分组的站点时间轴
- 站点卡 / Stop card(Figma 组件 264:163)
- J1-B 玩法:章节 chip → 本章剧情 → 本章玩法
- J1-C 查看答案(T1 底部弹窗)
- CU-C-152:完整玩法名是副信息,可换行,不再挤进 nowrap 的弹层标题里被截断。

## Actions
- `onAddressTap`
- `onChapterChip`
- `toggleStory`
- `onViewTemplate`: opens navigateTo /pages/templatedetail/templatedetail
- `onViewAnswer`: calls /api/club/topic-node-answer, /api/topic/host-node-answer

## State branches
- not missingParam
- aiGenerated  and  loaded  and  not loadError
- missingParam
- item.stops.length
- stop.walkText
- stop.cover
- stop.address
- not chapters.length
- activeChapter
- activeChapter.story
- item.cover
- item.hasAnswer
- not activeChapter.plays.length
- answerNodeName
- answerLoading
- answer.question
- answer.hints.length
- answer.feedbackText

## List fields
- `title`, `meta`, `stops`, `chipLabel`, `cover`, `badge`, `templateId`, `hasAnswer`, `nodeId`

## Visible copy
- 剧情与玩法
- 链接已失效
- 剧情与玩法无法打开
- 这一章还没有节点
- 暂无路线
- 这一章还没有玩法
- 答案没取到
- AI 生成
- 未填写地址
- 本章剧情
- 这一章还没有写剧情。
- 本章玩法
- 看看模板
- 查看答案
- 正在取答案…
- 题面
- 答案
- 提示
- 玩家答错时的反馈
- 答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家端看不到这一段。

## Navigation
- switchTab /pages/talent/list/index
- navigateTo /pages/templatedetail/templatedetail
- switchTab /pages/index/index

## API
- /api/topic/info-to-user
- /api/club/topic-node-answer
- /api/topic/host-node-answer
