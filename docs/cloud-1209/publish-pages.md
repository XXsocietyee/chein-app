# Lane publish-pages (cloud-1209)
Finish the publish pages that were PARTIAL on 12-05: `publish/fabu` (large) and `publish/temp` (medium) — see docs/mp-contract-coverage/player-pages-20261205.csv for the gap list — matching mini-program master (`chengyinhub-xcx` pages/publish/fabu, pages/publish/temp) in structure, design system v3 in style.
fabu: 分支任务 (branch tasks), 图片组 (image groups), 已移到/撤销 bar (moved-to / undo), 待归章 materials, 录入地点 (enter location), ticket time pickers. temp: 添加卡片 (add card), scene-image target placement.
All strings zh-Hans + en. Purchase stays off in v1 (`ReleaseCommerce.v1NoPurchase`): ticket pickers save but no paid sale.
Files you own: the activity/topic publish files behind those pages (find them via the page route table, `tools/check_scaffold.py` prints it) and new files. NOT ProjectEdit* (lane content-gaps), NOT Publishing*Views.swift strings (lane strings-play) — hook lines only there, listed under "Outside my files".
