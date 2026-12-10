# Lane content-gaps (cloud-1209)
Close the topic / template / editor gaps found on 12-05 (see docs/mp-contract-coverage/player-pages-20261205.md on the base branch), matching the mini-program (`chengyinhub-xcx`: pages/topic/*, pages/publish/fabu, pages/publish/temp) in structure and design system v3 in style. All strings zh-Hans + en.

1. Topic route progress is hard-coded 0 of 0 → compute from the session/route data the screen already has (find where the mini-program computes it).
2. 用这个模板 shown only with the player-write grant → show it as the mini-program does; keep the grant check on the action.
3. Topic shelves on the 发布 tab: grid → 3-row horizontal rails; tag opens the category page.
4. Topic detail: 参与商家 cards instead of a merchant count (hidden while merchant center is off — keep `PlayerLaunch.merchantCenterEnabled` gating); remove the three app-only leftovers (dead 出发方式 popover, points card promising 「路线票可抵扣减免」 while sales are off, venue card removed 10-29).
5. Editor (ProjectEdit*): chapter rewards, 章末配给/章末消耗 rations, 互斥选项, 背包, 途中彩蛋 fields; and when a node uses a shared template, ask 仅为本站另存副本 / 修改原模板 before saving. Preserve unknown fields on save; add a unit test (Tests/…) that round-trips a draft JSON with the new fields — copy an existing test's structure.
6. Strings in the files you own: zero hard-coded Chinese per check_l10n; fix the `unit` locale-format hit in TopicDetailView.

Files you own: App/TopicDetailView.swift, App/TopicXcxSections.swift, App/TopicLocationTodosSection.swift, App/ProjectEditChapterRulesSection.swift, App/ProjectEditView.swift, plus publish-tab shelf / template / topic files and new files you need (list them).
