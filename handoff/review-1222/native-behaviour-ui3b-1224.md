# Native behaviour, audit B: passes, orders, wallet, themes (L12, L13, L14, L17)

Read-only audit of `origin/ui/batch-1222-b27` at `356f2834ea3a555a927ef6168d81fb2393792f72`. Work in progress: filled module by module.

## L14Wallet (done)

All eight pages: `CheinRoutedPage` › `L14Screen` (`CheinUI/Sources/CheinApp/CheinAppRoot.swift:99`) › `L14SystemStack` › `L14Host(systemBack: true)` › `L14PageSwitch` (`CheinUI/Sources/L14Wallet/L14Sheets.swift:685-700`).

Faults found: no pull to refresh on six server pages (`L14Chrome.swift:51`, read only in `.task` at `L14Sheets.swift:443`); `L14KV` and `L14Row` never stack at accessibility sizes (`L14Chrome.swift:784`, `L14Rows.swift:174`); withdraw-history 对提现有疑问 opens a sheet on a sheet (`L14Sheets.swift:220`, `L14Model.swift:431-440`); invoice-title-edit keyboard cannot be dragged away (`L14Invoices.swift:733`). The full tables follow when all modules are done.

## L12Passes (done)

All nine pages draw through `L12Nav` (`CheinUI/Sources/L12Passes/Chrome.swift:33-89`) inside `CheinLaneStack`, so the system bar and system back stay. Faults found: the segmented filter cuts at AX sizes (`Chrome.swift:242`); the tinted state button is one line (`L12Paper.swift:443`); the stat tiles, record rows, plan row and library grid never stack; five server pages have no pull to refresh. Full tables follow.

## L13Orders (done)

All eight pages: `L13OrdersRoot` (`CheinUI/Sources/L13Orders/Screen.swift:5`) › `L13Page` (`Screen.swift:96-137`); pushed pages keep the system back. Faults found: no pull to refresh on five server pages, and four pages swap their content for a skeleton on every return; rows, detail rows and filter tabs do not stack or cut at AX sizes; 投诉建议 / 在线客服 push under the open support sheet (`Screen.swift:624-641`); the refund order card is a drag gesture, not a button; two banner symbols are read by VoiceOver. Full tables follow.
