# G8-pages · home-search: 首页 / 搜索 / 搜索结果 + root tab bar

MP = `chengyinhub-xcx` @ `origin/feature/wave2-integrated-1130` (read-only). App = this repo, branch `parity/g8-pages`.
Target (owner 2026-12-01): same content, copy, order, rules, flows, states and theme colours as the MP, built natively.
Prior flow/API parity reused and re-verified: `docs/parity-g2/pages-player.md` rows 21-28 (home read params, search2
placeholder, result failure copy) still hold in the current tree.

Abbreviations: `idx` = `pages/index/index`, `tb` = `components/tabBar/index`, `s2` = `pages/search2/index`,
`s2r` = `pages/search2/result/index`, `HFV` = `App/HomeFeedView.swift`, `HSP` = `App/HomeSearchTabParityViews.swift`,
`GSV` = `App/GlobalSearchView.swift`, `GSS` = `App/NativeR2/Search/GlobalSearchSession.swift`,
`SFS` = `App/SearchMapFilterSheet.swift`, `QA` = `App/QuestifyApp.swift`, `TB` = `App/DesignSystem/CYDomainTabBar.swift`.

## 首页 / discover (pages/index/index → App/HomeFeedView.swift, HomeSearchTabParityViews.swift, SessionHomeFeedView.swift)

Look/theme: no route look; platform `theme-dark` (`idx.wxml:4` `class="index theme-dark v3"`, tokens `style/tokens.wxss:1344+`). App: `.cyDomainScreen(.player)` (`HFV:150`) under the player role root (`QA` `.roleTheme(.player)`), dark scheme forced.

| MP | App | verdict |
|---|---|---|
| Custom nav (`idx.json` `navigationStyle: custom`), logo mark `cy_logo_mark.png` floating over the banner (`idx.wxml:34`) | Large title 首页 `homeFeed.title` (`HFV:146-147`) | NATIVE-EQUIVALENT: NavigationStack large title is the iOS tab-root header (owner rule 2, 11-27); the logo mark is chrome the system bar replaces |
| Hero swiper of 3 action banners 和朋友报名活动 / 成为俱乐部 / 成为商家, MP order (`idx.wxml:19-32`, `utils/index/home-action-banner.js:14-37`) | Paging shelf of the same 3 banners, same order and copy (`HSP:43`, `Core/HomeSearchTabParity.swift:148-152`) | SAME |
| Banner autoplay 5.5 s, off under reduced motion (`idx.wxml:21`) | `.task` 5500 ms, paused for Reduce Motion / VoiceOver (`HSP:107-116`) | SAME |
| Banner slide = poster (aspectFit on black) + title only (`idx.wxml:26-30`; R11 F-12 "横幅标题就是动作,不再配一行说明") | Poster on black + title (`HSP:312-330`) | FIX fixed: dropped the extra 去报名/去申请 action capsule |
| Page dots under the banner, current = text-primary (`idx.wxml:67-70`, `idx.wxss:214-217`) | Capsule dots, current `.primary` (`HSP:132-143`) | SAME |
| Avatar (default `d_profile.png`) → 我的 (`idx.wxml:37-39` `goUser`) | `HomeHeroAvatar` with `MPAsset.AvatarDefault.dProfile`, taps `rootTabSwitch(.mine)` (`HSP:145-156`, `:305`) | SAME |
| Greeting `你好` / `你好，{昵称}` (`idx.wxml:43`, `utils/index/home-greeting.js:10-13`) | `greetingText` (`HSP:160`, `Core/HomeSearchTabParity.swift:423-433`) | FIX fixed: was 今天去哪？ / {昵称}，今天去哪？; now MP verbatim (CoreTests updated) |
| Member row: badge + 玩家 · {city} (`idx.wxml:44-58`) | `Label("homeFeed.player")` 玩家 + city (`HSP:166-181`) | SAME |
| Merchant viewer: MP row always says 玩家 (`idx.wxml:48`) | 商家 label when `isMerchantViewer` (`HSP:170-173`) | NATIVE-EQUIVALENT: MP redirects merchant identities off the player 首页 (`_needsRedirect`, `idx.wxml:4`); the app keeps the page and names the role instead of mislabelling it |
| City `cy-dropdown` of `manualCityOptions` (20 cities), 选择城市 when empty, tap city = relocate (`idx.wxml:49-57`, `onTapHomeCity`) | System `Menu` with 使用当前位置 + the same 20 cities, 选择城市 fallback (`HSP:186-232`, `HomeHeroCityNames.manualOptions`) | NATIVE-EQUIVALENT: one `Menu` holds both MP gestures (tap = locate, dropdown = pick) |
| Guest (no nickname) still sees/switches city (`idx.wxml:60-64`) | `if hasCity { cityControl }` outside the nickname branch (`HSP:181`) | SAME |
| — (no MP element) | 更多玩法 menu row under the greeting (`HSP:53-69`) | FIX blocked: owner verify-r1 2.5 / Q9 moved the former header ⋯ items here; removing it orphans those entries |
| Location consent card 首页城市定位 / 同意定位 / 暂不定位 (`idx.js:1576-1580`, `idx.wxml:74-81`) | `HomeCityLocationConsentCard` title/agree/decline same copy (`HFV:104-106`, `App/HomeCityLocationConsentCard.swift:13-50`) | SAME |
| Consent body 精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。 (`idx.js:1578`) | 用一次当前位置确定首页城市…不用于附近排序。 + 位置只在本机匹配城市，不会上传。 (`homeCityConsent.body/.privacy`) | FIX blocked: the app matches the city on device and never uploads; MP copy would be false, and `test_home_city_location_consent.py:55-64` forbids "发送给" |
| Permission denied modal 需要定位权限 / 去设置 / 暂不 (`idx.js:1716-1721`) | `SessionHomeFeedView.locateHomeCityAfterSettings` (`App/SessionHomeFeedView.swift:381`) | NATIVE-EQUIVALENT: iOS Settings deep link replaces `wx.openSetting` |
| — | AI showcase card at the head of 编辑精选 (`HFV:122-124`) | FIX blocked: owner 11-28 (fix/1128c-ai-showcase) asked for it; app-only |
| 编辑精选 title (`idx.wxml:85-87`) | Section header `homeFeed.editorsPicks` 编辑精选 (`HFV:206`) | SAME |
| (no footnote under 编辑精选) | 参加条件以详情为准 footnote | FIX fixed: removed (`HFV:207-209`) |
| 编辑精选 loading skeleton / 编辑精选加载失败 + 重试 / 正在更新编辑精选… (`idx.wxml:88-96`) | `HomeFeedRailSkeleton`, `mpfresh.home.sectionFailed.recommended` + `homeFeed.retry`, `homeFeed.updating.recommended` (`HFV:175-215`) | SAME |
| Reco swiper, ≤5 cards, cover + club + tags (Beta 试玩 · category · status) + title + metaLine (`idx.wxml:97-128`) | Horizontal shelf `prefix(5)`, `HomeFeedFeaturedFacts` (club line, Beta 试玩 · tag · status) above title, rail meta `N 人已报名 · time` (`HFV:329`, `:376`, `:650-690`) | NATIVE-EQUIVALENT: App Store shelf (scroll-target paging) replaces the 3D-scaled swiper; same facts and order |
| — | 我的地盘 city rail under 编辑精选 (`HFV:126-128`) | FIX blocked: City Monopoly round-1 Q1 (other lane, owner-approved app feature) |
| 附近活动 rail: skeleton / 附近活动加载失败 / 正在更新附近活动… (`idx.wxml:132-145`) | Same three states (`HFV:175-200`) | SAME |
| Nearby card: cover, title, 进行中 or time, distance (`idx.wxml:148-163`) | Shelf lockup + `HomeFeedLiveChip` 进行中 + `railMeta` time · distance (`HFV:338`, `:380-388`) | SAME |
| 即将上线 rail: skeleton / 即将上线加载失败 / 正在更新即将上线… (`idx.wxml:169-182`) | Same (`HFV:175-200`) | SAME |
| Upcoming card: place‖time, star + rating‖remainingTime‖即将开始 (`idx.wxml:185-199`) | `railMeta` place‖date, countdown 还剩N天/还剩N小时/已开始 or 即将开始 (`HFV:339-352`, `:396-404`) | SAME |
| Rail loaded empty → whole section hidden (`idx.wxml:132,169` wx:if) | `hidesEmpty` (`HFV:170-171`) | SAME |
| `v3-disc` search 搜索路线、地标或氛围 (≤32) + × clear, ABOVE the 主题/活动 tabs, always shown (`idx.wxml:206-217`, `idx.js:1094-1104`) | `CYFormSearchRow` `homeFeed.localSearch.prompt` + chips, then the picker (`HFV:238-260`) | FIX fixed: moved above the picker and made unconditional (was under the picker, topics-only, hidden until rows loaded) |
| Chips 全部 / ★轻松漫游 / ★★电影剧情 / ★★★深度推理 / 单人首选 / 上海 (`idx.js:295-302`) | `HomeTopicChip.allCases`, `homeFeed.chip.*` same copy/order (`HFV:246-250`) | SAME |
| `cy-tabs` 主题 / 活动 (`idx.wxml:218-221`) | Segmented `Picker` 主题 / 活动 (`HFV:253-261`) | NATIVE-EQUIVALENT: segmented control is the iOS two-way switch |
| Stream card: cover with eyebrow (城市定向/自由探索) + title + stats + tags on the gradient (`idx.wxml:226-235`) | `QuestifyImageEntityCard` eyebrow/title/tags, stats line (`HFV:705-735`) | SAME |
| `v2-status` 价格 ¥x 起 / 时间 (长期开放) / 地点 (tap → map) (`idx.wxml:237-250`) | `LabeledContent` 价格/时间/地点; 地点 is its own maps link row (`HFV:437`, `:748-770`) | NATIVE-EQUIVALENT: `LabeledContent` rows + a separate tap target (a button inside the card button cannot take the tap) |
| Stream skeleton until first page (`idx.wxml:257`) | `HomeFeedStreamSkeleton` (`HFV:274`) | SAME |
| 主题列表加载失败 / 更多主题加载失败 + 重试 (`idx.wxml:252-255`, activities `:289-292`) | `mpfresh.home.streamFailed.*` + retry (`HFV:270`) | SAME |
| 正在加载更多 (`idx.wxml:256`) | `ProgressView("homeFeed.loadingMore")` 正在加载更多 (`HFV:291`, `:298`) | SAME |
| Empty 暂时没有主题 / 暂时没有活动, title only (`idx.wxml:258,295`) | `ContentUnavailableView` same titles (`HFV:276-285`) | FIX fixed: removed the extra 看看活动 / 看看主题 action |
| Filter matches nothing → 没有匹配的路线 (`idx.wxml:258`) | `homeFeed.noMatchingRoutes` (`HFV:267`) | SAME |
| `· 没有更多了 ·` footer (`idx.wxml:259`) + 没有更多了 toast on reach-bottom (`idx.js:1499`) | `noMoreFooterCopy` `· 没有更多了 ·` (`HFV:304`) | NATIVE-EQUIVALENT: the footer already says it; iOS does not toast on scroll end |
| `refresher-enabled` pull to refresh (`idx.wxml:13-15`) | `.refreshable` (`HFV:141`) | NATIVE-EQUIVALENT: system pull to refresh |
| Starfield background `cy-starfield` (`idx.wxml:8`) | Plain dark page background | NATIVE-EQUIVALENT: owner native r2 (11-26) drops decorative canvases; theme colour kept |
| All rails + feed failed → per-section errors only | One `ContentUnavailableView` 首页加载失败 / 网络好像断开了 + 重试 (`HFV:108-117`, `:498-518`) | NATIVE-EQUIVALENT: one state instead of four stacked errors; MP copy 网络好像断开了 for offline |
| Privacy gate `cy-privacy-gate` (`idx.wxml:308`) | App-level consent flow (`AppSessionRoamConsent`) | NATIVE-EQUIVALENT: iOS asks location through the system prompt after the in-feed card |

## 底部导航 / root tab bar (components/tabBar + app.json tabBar → App/QuestifyApp.swift, App/DesignSystem/CYDomainTabBar.swift)

Look/theme: no route look; MP `tabBar dark monochrome` on 首页 (`idx.wxml:304`). App: system `TabView` in the player role root.

| MP | App | verdict |
|---|---|---|
| `app.json:398-437` `tabBar.custom: true` → the native bar (and its `color #A6A8B0` / `selectedColor #7A5CFF` / `backgroundColor #0A0A0B`) never renders; `components/tabBar` draws it | App draws the system bar (`QA:442-463`) | SAME: both treat app.json colours as unused fallback |
| Order 首页 · 漫游 · 发布 · 俱乐部 · 我的 (`tb.js:39-45`) | `Tab("tabBar.home")…("tabBar.mine")` same order (`QA:446-450`, `Core/RootTab.swift:33`) | SAME |
| Labels (aria only) 首页/漫游/发布/俱乐部/我的 (`tb.wxml:7`) | `tabBar.*` = 首页/漫游/发布/俱乐部/我的 | SAME |
| Icon-only items, no visible text (`tb.wxml:8-12`) | Icon + label | NATIVE-EQUIVALENT: HIG tab items carry a title; MP keeps the same words as aria labels |
| Icons `icon_tab_*` outline / `_on` filled (`tb.js:40-44`) | SF Symbols house / map / plus.circle / person.2 / person.crop.circle, filled when selected (`TB:168-176`) | NATIVE-EQUIVALENT: owner native r2 (11-26) system symbols, same outline→fill rule |
| Selected icon violet `#7A5CFF` (`tb.wxss:75-83`, `:131-133`, UI-03) | `UITabBar.tintColor = palette.tabSelectedTint` = system accent (`App/DesignSystem/CYScreenStyle.swift:373`, `CYDomainPalette.swift:324`) | FIX blocked: owner native-r2 ruling; `Tests/AppUnitTests/DesignSystemTokenMappingTests.swift:336-337` and `DesignR1FoundationTests.swift:70` pin system accent and "not purple". Needs an owner/lead call (one-line change to `tabSelectedTint` → `Theme.MiniProgramChrome.tabSelectedHex`) |
| Unselected icon white at opacity .6 (`tb.wxss:66-73`, `:128-130`) | System unselected grey | NATIVE-EQUIVALENT: system unselected tint, same "dimmed" role |
| Bar background: transparent → page black gradient, no border (`tb.wxss:153-156`) | System tab bar material | NATIVE-EQUIVALENT: owner native r2 "everything native" (`TB:155-163`) |
| 首页: bar hidden on first screen, rises after scroll > 120 (`idx.js:1077-1080`, `tb.wxss:89-93`) | Always visible | NATIVE-EQUIVALENT: an iOS tab bar never hides at a tab root (HIG) |
| Tap current tab = no-op (`tb.js:174`) | System: re-tap pops to root / scrolls to top | NATIVE-EQUIVALENT: standard iOS behaviour |
| Floating 发布 button only on pages/template (`tb.js:47-48`, `tb.wxml:20-21`) | `PublishTabFloatingButton` on the 发布 tab (`HSP:1591`) | SAME (owned by the template lane) |
| Merchant mode 工作台/营销/模板/发现/我的 (`tb.js:30-36`) | `SessionMerchantRootContainerView` merchant tabs (`HSP:1372`) | SAME (merchant lane) |

## 搜索 (pages/search2/index → App/GlobalSearchView.swift, App/NativeR2/Search/GlobalSearchSession.swift, App/SearchMapFilterSheet.swift)

Look/theme: no route look; platform `theme-dark` (`s2.wxml:2`, `theme-merchant` for merchant viewers). App: player domain via the pushing root; merchant viewers keep `themeDomain` (`GSV:5`).

| MP | App | verdict |
|---|---|---|
| Page title 搜索 (`cy-page-title`, `s2.wxml:9`) | Inline nav title `searchMap.title` 搜索 (`GSV:674`) | NATIVE-EQUIVALENT: inline title over a `.searchable` drawer field is the iOS search page |
| Search field placeholder 搜索主题、活动、俱乐部、商家 (`s2.wxml:13`) | `.searchable` prompt `searchMap.placeholder.player` 搜索主题、活动、俱乐部、商家 (`GSS:66-67`) | SAME |
| 筛选 ghost button with icon beside the field (`s2.wxml:14-17`) | 筛选 first row with filter symbol (`GSV:88-92`) | NATIVE-EQUIVALENT: filter row under the system field (Mail / Files) |
| Confirm key searches (`s2.js:114-116`) | `.onSubmit(of: .search)` (`GSS:82`) | SAME |
| Empty submit toast 请输入关键词或选择类别 (`s2.js:129-131`) | Inline notice + `cyToast` `searchMap.emptySubmit` 请输入关键词或选择类别 (`GSV:94-98`, `:625`, `:638`) | SAME |
| — | Prominent 搜索 button when a query can search (`GSV:105-114`) | NATIVE-EQUIVALENT: category/filter-only queries have no keyboard Search key on iOS |
| 搜索历史 + 清空 (local, last 10) (`s2.wxml:21-37`, `search-history.js:3`) | Section 搜索历史 with 清空 in the header (`GSV:262-287`) | SAME |
| History items as chips (`s2.wxml:27-35`) | Rows with clock icon, trailing swipe 删除 (`GSV:264-276`) | NATIVE-EQUIVALENT: recents list + `swipeActions` (App Store "Recent") |
| 推荐搜索 8 fixed words 骑行/城市/外滩/书店/美术馆/摄影/苏州河/菜场 (`s2.wxml:43-57`, `utils/hot-words.js:18-27`) | `GlobalSearchRecommendedKeywords.china` same 8 words, capsule buttons (`GSV:288-304`, `Core/GlobalSearchRecommendedKeywords.swift:6`) | SAME |
| 类别: hidden when empty; skeleton while loading; 类别加载失败 + retry (`s2.wxml:61-65`) | Same three states (`GSV:306-317`) | SAME |
| Category tile: icon + name, tap searches (`s2.wxml:67-83`, `s2.js:190-203`) | Capsule `Label` icon + name, tap applies + searches (`GSV:318-347`) | SAME |
| Tap selected category again = clear (`s2.js:193-202`) | Results replace the suggestions after the first tap, so the second tap is unreachable | NATIVE-EQUIVALENT: in-place results (no second page) |
| 在地图上找 (`s2.wxml:87-92`) | `searchMap.citySearch` 在地图上找 (`GSV:361-369`) | SAME |
| — | 更多查找方式 menu (附近 / 发现商家) (`GSV:371-392`) | FIX blocked: native entries to searchmap nearby and merchant discover (other lanes); no MP block to map them to |
| 筛选 sheet title 筛选 (`s2.wxml:97`) | Sheet nav title `searchMap.filters` 筛选 (`SFS:139`) | SAME |
| Sheet has no category section (category is on the page) (`s2.wxml:98-174`) | `SearchMapFilterSheet` starts with a 类别 picker (`SFS:37-70`) | FIX blocked: the sheet is shared with searchmap and its category recovery is pinned by `test_global_search_category_recovery.py` |
| 日期: 今天 / 明天 / 选择日期 with check (`s2.wxml:100-115`) | 今天 / 明天 buttons with checkmark (`SFS:71-81`) | SAME |
| 选择日期 → 开始日期 - 结束日期 pickers (`s2.wxml:116-127`) | Toggles 开始日期 / 结束日期 revealing `DatePicker` (`SFS:91-102`) | FIX fixed: labels were 开始日期（YYYY-MM-DD）/ 结束日期（YYYY-MM-DD）; now MP 开始日期 / 结束日期 (Toggle + DatePicker is NATIVE) |
| — | Date disclosure footnote (`SFS:85-88`) | FIX blocked: pinned by `test_search_map_date_presets.py:24`, honesty note on local filtering |
| 价格: 最低区间 / 最高区间 inputs + dual slider + 价格区间：x - y (`s2.wxml:132-159`) | Decimal text fields 最低区间（0–1000）/ 最高区间（0–1000） (`SFS:104-115`) | NATIVE-EQUIVALENT: numeric fields with the range in the label replace the custom dual slider |
| 排序: 最近 only (`s2.wxml:165-173`) | Picker 排序 / 最近 (`SFS:123-131`) | SAME |
| 重置 (ghost) + 搜索 (primary) (`s2.wxml:176-179`) | 重置 row + toolbar 取消 / confirm (`SFS:134-144`) | FIX fixed: confirm read 应用; now 搜索 (`searchMap.apply`). Toolbar placement is NATIVE |
| Price order toast 最低价格不能大于等于最高价格 / date order toast 开始日期不能晚于结束日期 (`s2.js:321`, `:415-419`) | Inline `searchMap.invalidInput` 请检查分类、日期和价格范围 (`SFS:133`) | NATIVE-EQUIVALENT: inline form validation instead of toasts |
| Date sheet 年/月/日 wheel (`s2.wxml:182-195`) | System `DatePicker` | NATIVE-EQUIVALENT |

## 搜索结果 (pages/search2/result/index → GlobalSearchView result states, GlobalSearchLinksAndTemplates.swift, SocialRoamMounts.swift UnifiedSearchEntry)

Look/theme: no route look; platform `theme-dark` (`s2r.wxml:1`). App: results replace the suggestions in place in the same `GlobalSearchView`.

| MP | App | verdict |
|---|---|---|
| Separate page, nav title empty (`s2r.wxml:6`, `cy-nav-bar` no title) | Same page, inline title 搜索 (`GSV:674`) | NATIVE-EQUIVALENT: in-place results under `.searchable` (no push), owner P-021/P-026 |
| Field placeholder 搜索主题、活动、帖文、俱乐部、商家 (`s2r.wxml:9`) | Same field keeps 搜索主题、活动、俱乐部、商家 (`GSS:67`) | FIX blocked: the placeholder lives in `App/NativeR2/Search/GlobalSearchSession.swift` (NativeR2 is outside this lane); needs a `showsResults` flag there |
| Field spinner while searching (`s2r.wxml:10` `loading`) | Skeleton rows only | NATIVE-EQUIVALENT: `.searchable` has no spinner slot; the skeleton carries the state |
| Tabs 全部 + kinds with counts, chip style (`s2r.wxml:15-16`, `s2r.js:11`, `:186`) | `.searchScopes` while the field is active and `CYFilterChip` row otherwise, 全部 + counts (`GSV:435-442`, `:572-588`, `GSS:75-81`) | NATIVE-EQUIVALENT: system scope bar + chips |
| 当前身份不能搜索俱乐部 inline (`s2r.wxml:18`, `s2r.js:220`) | `globalSearch.clubDenied` 当前身份不能搜索俱乐部 (`GSV:460-465`) | SAME |
| Skeleton 3 feed cards after 400 ms (`s2r.wxml:20-22`, `s2r.js:158-164`) | `GlobalSearchLoadingSkeleton` 3 redacted rows (`GSV:118-124`, `:699-720`) | SAME |
| Error 没能完成搜索 + sub + retry (`s2r.wxml:23`) | `SearchMapIssue` `globalSearch.failed` 没能完成搜索 + retry (`GSV:126`) | SAME |
| All lanes failed → 搜索服务暂不可用，请重试 (`s2r.js:179-181`) | `searchMap.allFailed` 搜索服务暂不可用，请重试 (`GSV:466-493`) | SAME |
| Some failed, no rows → 部分搜索没有完成，请重试后再确认结果 (`s2r.js:180`) | `failureKey` → `searchMap.partialFailureNoResults` (`GSV:589-594`) | FIX fixed: the app said 部分搜索没有完成，结果可能不全 here too |
| Some failed beside rows → toast 部分搜索没有完成，结果可能不全 (`s2r.js:184`) | Inline banner `searchMap.partialFailure` + 重试本页 (`GSV:466-493`) | NATIVE-EQUIVALENT: persistent inline banner instead of a transient toast |
| Empty 没有找到, `sub=""` (`s2r.wxml:24`) | `ContentUnavailableView` 没有找到, no description, 重新搜索 action (`GSV:505-520`) | FIX fixed: removed the quoted-query + 换个关键词… tip the MP does not show |
| Content error 内容搜索暂未开放，可稍后重试 / 当前身份不能查看这些内容 / 内容搜索未完成，重试本页 + 重试本页 (`s2r.wxml:25`, `s2r.js:321-322`) | Unified failure row now 内容搜索未完成，重试本页 + 重试本页 (`App/SocialRoamMounts.swift:316-323`) | FIX fixed: was 结果未能加载. 503/404 fall back silently in both (`s2r.js:305-314`) |
| 403 content copy 当前身份不能查看这些内容 (`s2r.js:322`) | Generic failure row | FIX blocked: `UnifiedSearchEntry` does not surface the status code; first-page failures stay silent there (`SocialRoamMounts.swift:366-368`) — owner of SocialRoamMounts to add |
| Topic card: cover (fallback route icon), 主题 badge, title, detail, tags (`s2r.wxml:29-43`) | `SearchMapCard` cover card: kind line, title, detail, ≤3 tags (`App/SearchMapComponents.swift:109-175`) | NATIVE-EQUIVALENT: List row with kind caption instead of the overlay badge |
| Merchant card `cy-merchant-card` (`s2r.wxml:44-48`) | `SearchMapCard` row (`App/SearchMapComponents.swift:140-150`) | NATIVE-EQUIVALENT |
| Club card with 查看 (`s2r.wxml:49-50`) | `SearchMapCard` row + List chevron | NATIVE-EQUIVALENT: disclosure chevron = 查看 |
| Template big card: cover/art, type tag, title, detail, 查看 (`s2r.wxml:52-65`) | `GlobalTemplateResultRow` cover layout, 主题 / 玩法 kind (`App/SearchMapComponents.swift:12-40`, `GSV:528-550`) | NATIVE-EQUIVALENT |
| Generic card: cover, typeLabel, title, detail, tags, arrow (`s2r.wxml:66-80`) | `SearchMapCard` row (`App/SearchMapComponents.swift`) | NATIVE-EQUIVALENT |
| Fly-in animation per card (`s2r.wxml:28`) | System List insertion | NATIVE-EQUIVALENT |
| Unified rows 主题/活动/帖文 merged (`s2r.js:95-100`, `:340-345`) | `UnifiedSearchEntry` section 主题、活动与帖文 (`GSV:551-554`) | SAME |
| 加载更多 (`s2r.wxml:84`) | `CYLoadMoreRow("context.picker.more")` 加载更多 (`App/SocialRoamMounts.swift:313`) | SAME |
| 没有更多了 (`s2r.wxml:85`) | `searchMap.endOfResults` 没有更多了 (`GSV:556-569`) | SAME |
| 重新搜索 ghost button (`s2r.wxml:86`) | `searchMap.refreshResults` 重新搜索 (`GSV:563-565`) | SAME |
| Unopenable result toast 这条结果暂不可打开 (`s2r.js:379`) | Rows always carry a destination | NATIVE-EQUIVALENT: no dead row is listed |
| — | 正在更新… / 部分结果可能不是最新 retention lines (`GSV:443-454`) | NATIVE-EQUIVALENT: retained results during refresh (MP `preserveExisting`, `s2r.js:151-153`) |

## For other lanes

- Design system / owner: selected tab tint is system accent; MP is `#7A5CFF` (`components/tabBar/index.wxss:75-83`). One-line change in `CYDomainPalette.tabSelectedTint` + the two unit tests that pin "not purple" (`DesignSystemTokenMappingTests.swift:336-337`, `DesignR1FoundationTests.swift:70`). Needs an owner call against the native-r2 ruling.
- NativeR2 (`App/NativeR2/Search/GlobalSearchSession.swift:67`): on results, MP placeholder is 搜索主题、活动、帖文、俱乐部、商家 (`pages/search2/result/index.wxml:9`). Add a `showsResults` flag set by `GlobalSearchView.search()` / `invalidate()`.
- SocialRoamMounts `UnifiedSearchEntry`: show the MP content errors on a first-page failure (内容搜索未完成，重试本页) and 403 当前身份不能查看这些内容.
- searchmap lane: `SearchMapFilterSheet` shows a 类别 picker that MP search2 does not have (shared sheet, pinned by `test_global_search_category_recovery.py`).
- Pre-existing contract failures (not caused here, left as is): `test_global_search_category_recovery.py` sha pins of `GlobalSearchView.swift` / `SearchMapExplorerView.swift` were already stale at the base; `test_native_design_motion.py` (`homeFeed.localSearch` identifier), `test_accessibility_hardening_wave.py` (PlayerGapViews pasteboard), `test_square_journey_chat_integration.py`, `test_merchant_discovery_redemption_contracts.py` / `test_template_authoring_repair.py` (missing helper modules).
- `docs/search-map-localizations.json` was re-synced to the shipped catalog (it had drifted on `searchMap.allFailed`, `searchMap.partialFailure`, `searchMap.placeholder.player`, `searchMap.w208.sheet.*`), so `test_search_map_contracts.py` passes again.

SUMMARY | 首页 | SAME=20 | NATIVE=12 | FIXED=5 | BLOCKED=4
SUMMARY | 底部导航 | SAME=5 | NATIVE=6 | FIXED=0 | BLOCKED=1
SUMMARY | 搜索 | SAME=11 | NATIVE=8 | FIXED=2 | BLOCKED=3
SUMMARY | 搜索结果 | SAME=8 | NATIVE=12 | FIXED=3 | BLOCKED=2
