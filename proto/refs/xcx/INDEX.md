# xcx screenshots

One row per file. `__sim` was rendered with `setData` and did not call the write.

| File | Route | State | How reached | Prototype page |
| --- | --- | --- | --- | --- |
| `roam__map__event__sim.jpg` | `pages/roam/index` | event-overlay | setData eventOverlay from _buildEventOverlay. 验证到达 not tapped. | roam-session |
| `roam__map__footprint__sim.jpg` | `pages/roam/index` | footprint | setData footprintHint.show | roam-session |
| `roam__map__idle__sim.jpg` | `pages/roam/index` | idle | setData roamIdle true, screen still map | roam-session |
| `roam__map__nearby__sim.jpg` | `pages/roam/index` | nearby-banner | setData nearbyBanner.show and one nearbyPois row. Arrow not tapped. | roam-session |
| `roam__map__pace-sources__sim.jpg` | `pages/roam/index` | pace-sources | setData paceCard.sourcesOpen true | roam-session |
| `roam__map__pace__sim.jpg` | `pages/roam/index` | pace-card | setData paceCard from _paceCardFor fields. 确认到点 not tapped. | roam-session |
| `roam__map__prompt__sim.jpg` | `pages/roam/index` | roam-prompt | setData roamPrompt.show | roam-session |
| `roam__map__sim.jpg` | `pages/roam/index` | map | setData screen map, paused true. goStart not called. | roam-session |
| `roam__map__slow__sim.jpg` | `pages/roam/index` | map-slow | setData mapLoad slow | roam-session |
| `roam__map__visit__sim.jpg` | `pages/roam/index` | visit | setData visit.active with poi.name. Check-in not tapped. | roam-session |
| `roam__passport.jpg` | `pages/roam/index` | passport | evaluate switchIntroTab key=passport, waited for _loadIntroPassport | roam-passport |
| `roam__passport__error__sim.jpg` | `pages/roam/index` | passport-error | setData passportError true | roam-passport |
| `roam__passport__loading__sim.jpg` | `pages/roam/index` | passport-loading | setData passportLoading true | roam-passport |
| `roam__passport__scroll1.jpg` | `pages/roam/index` | passport-scroll | scroll-view .intro-passport node.scrollTo top 520 | roam-passport |
| `roam__passport__tile__sim.jpg` | `pages/roam/index` | passport-tile | setData ppOpen shaped like _ppExpand end state. Did not call onPassportTileTap (that navigates). | roam-passport |
| `roam__scene-more.jpg` | `pages/roam/index` | more | evaluate openRoamMore (read-only scene) | roam-start |
| `roam__scene-rules.jpg` | `pages/roam/index` | rules | evaluate openRoamRules (read-only scene) | roam-start |
| `roam__scene-settings.jpg` | `pages/roam/index` | settings | evaluate openRoamSettings (read-only scene) | roam-start |
| `roam__scene-tasks.jpg` | `pages/roam/index` | tasks | evaluate openRoamTasks (read-only scene) | roam-start |
| `roam__start.jpg` | `pages/roam/index` | start | switchTab pages/roam/index, introTab start, card 0, retryEntryRead | roam-start |
| `roam__start__activity-registered__sim.jpg` | `pages/roam/index` | activity-registered | setData entryActivity.registered true (发起组队). Not tapped. | roam-start |
| `roam__start__activity__sim.jpg` | `pages/roam/index` | activity-sheet | setData entrySheet activity, registered false (去报名). Not tapped. | roam-start |
| `roam__start__card-map.jpg` | `pages/roam/index` | card-map | setData introCardIdx 1 | roam-start |
| `roam__start__card-teams.jpg` | `pages/roam/index` | card-teams | setData introCardIdx 2 | roam-start |
| `roam__start__city.jpg` | `pages/roam/index` | city-strip | evaluate switchEntryStrip dataset.tab=city | roam-start |
| `roam__start__empty__sim.jpg` | `pages/roam/index` | empty | setData entryStrip [] entryLoading false | roam-start |
| `roam__start__error__sim.jpg` | `pages/roam/index` | error | setData entryLoadError true | roam-start |
| `roam__start__loading__sim.jpg` | `pages/roam/index` | loading | setData entryLoading true, entryStrip [] | roam-start |
| `roam__start__loc-error__sim.jpg` | `pages/roam/index` | loc-error | setData introError (same field goStart fail path uses) | roam-start |
| `roam__start__no-permission__sim.jpg` | `pages/roam/index` | no-permission | setData entryReadAccess denied | roam-start |
| `roam__start__peek-fold.jpg` | `pages/roam/index` | peek-folded | evaluate foldEntryPeek | roam-start |
| `roam__start__place__sim.jpg` | `pages/roam/index` | place-sheet | setData entryPlace from the on-screen city-strip item. Detail GET did not open the sheet. 导航 hidden. | roam-start |
| `roam__start__team__sim.jpg` | `pages/roam/index` | team-sheet | setData entrySheetView team. Button not tapped. | roam-start |
| `subpackageP3-badge-wall__empty__sim.jpg` | `subpackageP3/pages/badge-wall/index/index` | empty | setData loaded true badges [] | p3-badge-wall |
| `subpackageP3-badge-wall__error__sim.jpg` | `subpackageP3/pages/badge-wall/index/index` | error | setData loadFail true | p3-badge-wall |
| `subpackageP3-badge-wall__normal.jpg` | `subpackageP3/pages/badge-wall/index/index` | normal | navigateTo badge-wall | p3-badge-wall |
| `subpackageP3-badge-wall__sheet.jpg` | `subpackageP3/pages/badge-wall/index/index` | sheet | evaluate page open method for first badge. No claim/redeem. | p3-badge-wall |
| `subpackageP3-stamp-album__empty__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | empty | setData loaded true total 0 | p3-stamp-album |
| `subpackageP3-stamp-album__error__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | error | setData error true items [] | p3-stamp-album |
| `subpackageP3-stamp-album__loading__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | loading | setData loading true items [] | p3-stamp-album |
| `subpackageP3-stamp-album__no-permission__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | no-permission | setData readAccess login. Login button not tapped. | p3-stamp-album |
| `subpackageP3-stamp-album__normal.jpg` | `subpackageP3/pages/stamp-album/index/index` | normal | navigateTo stamp-album (list read) | p3-stamp-album |
| `subpackageRoam-citynode-code__loading__sim.jpg` | `subpackageRoam/citynode-code/index` | loading | setData page state ready with empty poiId so the voucher component stays on its initial loading state. issue() not called. | citynode-code |
| `subpackageRoam-citynode-code__missing.jpg` | `subpackageRoam/citynode-code/index` | missing | navigateTo citynode-code with no poiId (no issue POST) | citynode-code |
| `subpackageRoam-citystamp__cam.jpg` | `subpackageRoam/citystamp/index` | cam | navigateTo citystamp kind=sign. Camera only, no shutter submit. | city-stamp |
| `subpackageRoam-citystamp__print-empty__sim.jpg` | `subpackageRoam/citystamp/index` | print-empty | setData step print got=false | city-stamp |
| `subpackageRoam-citystamp__print__sim.jpg` | `subpackageRoam/citystamp/index` | print | setData step print got=true. exchange POST not called. | city-stamp |
| `subpackageRoam-citystamp__write__sim.jpg` | `subpackageRoam/citystamp/index` | write | setData step write. 投进信箱 not called. | city-stamp |
| `subpackageRoam-history__error__sim.jpg` | `subpackageRoam/history/index` | error | component #roamHistory setData state error | roam-history |
| `subpackageRoam-history__normal.jpg` | `subpackageRoam/history/index` | normal | navigateTo history (logged-in read) | roam-history |
| `subpackageRoam-history__scroll1.jpg` | `subpackageRoam/history/index` | scroll1 | pageScrollTo 700 | roam-history |
| `subpackageRoam-my-teams__error__sim.jpg` | `subpackageRoam/my-teams/index` | error | setData mineError true | my-teams |
| `subpackageRoam-my-teams__guest__sim.jpg` | `subpackageRoam/my-teams/index` | guest | setData guest true on mine tab | my-teams |
| `subpackageRoam-my-teams__normal.jpg` | `subpackageRoam/my-teams/index` | mine | navigateTo my-teams, tab mine. Rows not tapped. | my-teams |
| `subpackageRoam-my-teams__open.jpg` | `subpackageRoam/my-teams/index` | open | evaluate page.switchTab tab=open (loadOpen GET). Join not tapped. | my-teams |
| `subpackageRoam-nearby__error__sim.jpg` | `subpackageRoam/nearby/index` | error | setData loadError true | roam-nearby |
| `subpackageRoam-nearby__list.jpg` | `subpackageRoam/nearby/index` | list | evaluate setViewMode mode=list | roam-nearby |
| `subpackageRoam-nearby__no-permission__sim.jpg` | `subpackageRoam/nearby/index` | no-permission | setData nearbyReadAccess denied | roam-nearby |
| `subpackageRoam-nearby__normal.jpg` | `subpackageRoam/nearby/index` | map | navigateTo nearby, default map | roam-nearby |
| `subpackageRoam-nearby__range.jpg` | `subpackageRoam/nearby/index` | range-sheet | evaluate openRange | roam-nearby |
| `subpackageRoam-official-route__error__sim.jpg` | `subpackageRoam/official-route/index` | error | setData state error | official-route |
| `subpackageRoam-official-route__loading__sim.jpg` | `subpackageRoam/official-route/index` | loading | setData state loading | official-route |
| `subpackageRoam-official-route__normal.jpg` | `subpackageRoam/official-route/index` | ready | navigateTo official-route?id=1 load GET | official-route |
| `subpackageRoam-official-route__notfound__sim.jpg` | `subpackageRoam/official-route/index` | notfound | setData state notfound | official-route |
| `subpackageRoam-official-routes__empty__sim.jpg` | `subpackageRoam/official-routes/index` | empty | setData state empty | official-routes |
| `subpackageRoam-official-routes__error__sim.jpg` | `subpackageRoam/official-routes/index` | error | setData state error | official-routes |
| `subpackageRoam-official-routes__loading__sim.jpg` | `subpackageRoam/official-routes/index` | loading | setData state loading | official-routes |
| `subpackageRoam-official-routes__normal.jpg` | `subpackageRoam/official-routes/index` | normal | navigateTo official-routes, page load() GET | official-routes |
| `subpackageRoam-official-routes__scroll1.jpg` | `subpackageRoam/official-routes/index` | scroll1 | pageScrollTo 900 | official-routes |
| `subpackageRoam-poi-detail__error.jpg` | `subpackageRoam/poi-detail/index` | error | navigateTo poi-detail?poiId=sh-shanyin-road. Server rejected the seed string (id must be a Long). No numeric poi id was on the official-route nodes. | poi-detail |
| `subpackageRoam-session__notfound.jpg` | `subpackageRoam/session/index` | notfound | navigateTo session?ts=1 local miss | roam-record |
| `subpackageTools-exploration-goals__create.jpg` | `subpackageTools/exploration-goals/index` | create-form | evaluate toggleCreate. Form not submitted. | tools-goals |
| `subpackageTools-exploration-goals__error__sim.jpg` | `subpackageTools/exploration-goals/index` | error | setData error string | tools-goals |
| `subpackageTools-exploration-goals__normal.jpg` | `subpackageTools/exploration-goals/index` | normal | navigateTo exploration-goals | tools-goals |
| `subpackageTools-monthly-recap__empty__sim.jpg` | `subpackageTools/monthly-recap/index` | empty | setData items [] weeks [] counts null (empty copy branch) | tools-monthly-recap |
| `subpackageTools-monthly-recap__error__sim.jpg` | `subpackageTools/monthly-recap/index` | error | setData status error | tools-monthly-recap |
| `subpackageTools-monthly-recap__no-permission__sim.jpg` | `subpackageTools/monthly-recap/index` | no-permission | setData status no-permission | tools-monthly-recap |
| `subpackageTools-monthly-recap__normal.jpg` | `subpackageTools/monthly-recap/index` | normal | navigateTo monthly-recap | tools-monthly-recap |
