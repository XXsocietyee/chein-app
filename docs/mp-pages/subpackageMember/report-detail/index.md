# subpackageMember/report-detail/index

Title: 举报进度

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openAppeal`
- `goMine`: opens navigateBack /subpackageMember/report-mine/index, navigateTo /subpackageMember/report-mine/index, navigateBack
- `toConfirm`
- `backToForm`
- `submitAppeal`: calls /api/community-trust/reports/appeal
- `closeSheet`

## State branches
- state === 'loading'
- report.createText
- report.etaText
- report.privacyText
- report.decisionSummary
- report.description
- nodes.length
- report.appealable
- sheet === 'form'
- receiptText

## List fields
- (none)

## Visible copy
- 举报进度
- 暂时不能查看这条举报
- 举报进度加载失败
- 处理结论
- 你的举报说明
- 处理进度
- 暂时还没有进度记录
- 提交申诉
- 申诉已受理，复核结果会更新在这里
- 查看我的全部举报
- 下一步
- 提交后举报会进入「申诉中」，申诉说明提交后不能修改。
- 返回修改
- 确认提交
- 正在提交申诉…
- 提交中
- 平台会重新调查，结果会更新在举报进度里。
- 知道了
- 网络异常，暂时没读到申诉记录。再试一次不会重复提交。
- 稍后再看
- 再试一次

## Navigation
- redirectTo /subpackageMember/report-mine/index
- navigateTo /subpackageMember/report-mine/index

## API
- /api/community-trust/reports/taxonomy
- /api/community-trust/reports/appeal
