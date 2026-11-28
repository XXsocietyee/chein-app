# pages/templatedetail/templatedetail

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 全屏模糊背景
- 有封面时才使用沉浸式圆形返回钮；加载/错误态回到统一的纯箭头热区。
- 固定顶栏(cy-nav-bar 是 fixed,不占文档流)的等高占位:让紧凑头从顶栏下方开始排
- Tab:切换「详情/能力」两段正文。
- ===== 详情 Tab =====
- F-W5-06:规则按编辑器「一行一步」拆开,每步一个序号;收起态整组限高,「更多」看全部。
- §4.3 tab1 ⑤ 所需物料(Loquiz props checklist):要不要备道具是采用前的硬判断
- ===== 能力 Tab =====
- V-11:能力 tab 恒在;一行能力都没有时给「—」,不出空白页
- P-42(2026-10-28 业主确认「删」):页面末尾那行举报一并删掉

## Actions
- `goPrimary`: opens switchTab /pages/template/index, navigateTo /pages/publish/temp/index
- `previewGallery`
- `toggleDescMore`
- `toggleRuleMore`
- `tapCapChip`
- `toggleCapRow`
- `completePreview`
- `onSelectOption`

## State branches
-  coverUrl
-  loading
-  loadError  and  not loading
- refusal
-  not loading  and  not loadError
-  isOfficialPublisher
-  activeTab === 'details'
-  gallery.length > 1
-  info.description
-  descNeedMore  or  descExpanded
- isMyScope  and  info.reason
-  detailStats.length
-  ruleSteps.length
-  ruleNeedMore  or  ruleExpanded
-  info.validationMethodStr  or  info.questionName
-  info.validationMethodStr
-  info.questionName
-  info.difficulty  or  info.duration  or  info.players
-  info.difficulty
-  info.durationValue
-  info.players
-  sceneChips.length
-  info.requiredMaterials
-  materialChips.length
-  isTopicTemplate  and  gallery.length
-  info.validationMethodStr  or  info.publisher
-  info.storyText  or  info.storyImg
-  info.storyImg
-  info.rating
-  activeTab === 'capabilities'

## List fields
- (none)

## Visible copy
- 玩法没能打开
- 节点交互预览
- 官方
- 规则
- 怎么验证
- 核验方式
- 节点题面
- 分类与适用场景
- 所需物料
- 创作者说
- 评价
- 这是玩法模板，不能直接开团
- 完成预览

## Navigation
- redirectTo /subpackageA/pages/myproject/index
- switchTab /pages/template/index
- navigateTo /pages/publish/temp/index

## API
- /api/template/myinfo
- /api/template/info
