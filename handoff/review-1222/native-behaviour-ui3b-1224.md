# Native behaviour, audit B: passes, orders, wallet, themes (L12, L13, L14, L17)

Read-only audit of `origin/ui/batch-1222-b27` at `356f2834ea3a555a927ef6168d81fb2393792f72`. Work in progress: filled module by module.

## L14Wallet (done)

All eight pages: `CheinRoutedPage` › `L14Screen` (`CheinUI/Sources/CheinApp/CheinAppRoot.swift:99`) › `L14SystemStack` › `L14Host(systemBack: true)` › `L14PageSwitch` (`CheinUI/Sources/L14Wallet/L14Sheets.swift:685-700`).

Faults found: no pull to refresh on six server pages (`L14Chrome.swift:51`, read only in `.task` at `L14Sheets.swift:443`); `L14KV` and `L14Row` never stack at accessibility sizes (`L14Chrome.swift:784`, `L14Rows.swift:174`); withdraw-history 对提现有疑问 opens a sheet on a sheet (`L14Sheets.swift:220`, `L14Model.swift:431-440`); invoice-title-edit keyboard cannot be dragged away (`L14Invoices.swift:733`). The full tables follow when all modules are done.
