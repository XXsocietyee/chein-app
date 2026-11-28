# pages/play/circle/index

Title: 自由探索

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `retryReceiptReadback`
- `openOfferAction`
- `recordOffer`
- `chooseShanghaiKeyword`
- `submitShanghaiKeywords`
- `chooseAnswer`
- `submitAnswer`

## State branches
- loading  and  not card
- receiptText
- receipt === 'unknown'
- refreshing  and  card
- card
- not readOnly
- readOnlyText
- item.optionalBenefit
- item.benefitRules
- not readOnly  and  not item.recorded
- interaction.input === 'text'
- not interaction.perRecordedOffer
- card.completed
- not card.memoryLines.length
- card.records  and  card.records.length
- record.candidateName  and  record.supplyName
- record.note

## List fields
- `candidateCode`, `candidateName`, `supplyName`, `roleLabel`, `priceText`, `minPeople`, `maxPeople`, `availableHours`, `durationMinutes`, `bookingText`, `reviewText`, `optionalBenefit`, `benefitRules`, `actionLabel`, `offerId`, `actionButtonText`

## Visible copy
- 自由探索
- 再确认一次
- 正在确认探索状态…
- 邀请同行加入
- 这次可探索的商家
- 自助记录这家
- 主题轻互动
- 保存城市关键词
- 保存
- 本次探索已完成，记录卡已生成。
- 我的探索记录
- 本卡仅记录玩家自己的选择

## Navigation
- redirectTo /pages/play/index
- reLaunch /pages/index/index

## API
- /api/circle-theme/session/{id}/card
- /api/circle-theme/instance/{id}/offers
- /api/circle-theme/session/join
- /api/circle-theme/session
- /api/circle-theme/session/record
- /api/circle-theme/session/answer
