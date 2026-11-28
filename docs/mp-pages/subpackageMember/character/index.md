# subpackageMember/character/index

Title: 我的角色卡

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第十二轮 k9(p1 N-8):主题没有可见属性时这张卡没有内容可看,链接直达给「链接已失效 · 返回」,不叠四行解释

## Actions
- `loadCharacter`: calls /api/play/character

## State branches
- (state === 'ready'  or  state === 'template')  and  not card.attributes.length  and  not card.rpg
- item.icon
- item.displayType === 'bar'
- item.stars.length
- item.levelLabel
- card.rpg
- card.rpg.momentum
- item.desc

## List fields
- `icon`, `label`, `value`, `stars`, `scopeText`, `min`, `max`, `levelLabel`, `desc`

## Visible copy
- 我的角色卡
- 链接已失效
- 动量
- 侧面
- 本局特质
- 刷新角色卡

## Navigation
- redirectTo /subpackageMember/mycanyu/mycanyu

## API
- /api/play/character
