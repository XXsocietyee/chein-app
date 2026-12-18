# Player functional QA — 2026-12-18

Debug build of `qa/player-functional` at `3fb22b9c1`, installed on Questify-iPhone17-Lane2 (`2337B386-AC5F-4417-B8B8-012A8DB888BD`). Every flow launched with `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech`. Player phone `13900000004`, SMS from the TEST Redis bridge. Merchant flow was not run. No crash in the functional suite. Evidence screenshots are in `docs/release/qa-1217/`.

The full `run_all.sh` at 06:40 local passed 17 of 18. Login and the pass flow were re-run after the last flow fix and both passed. The account flow signs out at the end, so that pair is the signed-in check for the pass page.

| Function | Flow | Result |
|---|---|---|
| Launch, consent, privacy, notifications | `permissions.yaml` | pass |
| Guest browse: home, search, topics, clubs, roam | `guest-browse.yaml` | pass. Search back is `nav.back`. The topic row is not required to be centered (`44a3787af`, `fa6029f9e`). |
| SMS login | `login.yaml` | pass. The code comes from Redis. After sign-in the flow opens the home tab, where 我的票夹 lives (`fa6029f9e`, `af59dd7fd`). |
| Search and filters | `search-filters.yaml` | pass. The sheet button is `search.apply`, not the home search icon (`fa6029f9e`). |
| Official activity list and sign-up | `discover-activity-signup.yaml` | knowingly off. The page opens and shows 活动列表没能打开 with 重试. `GET api/official/events` is `notConfigured` because no public official-event source is selected. Sign-up was not completed. |
| Topic detail and play entry | `play-session.yaml` | pass |
| City game | `city-game.yaml` | pass |
| Templates and external game | `external-game.yaml` | pass |
| Roam start, passport, history | `roam.yaml` | pass, with `roam_shanghai_walk.gpx` |
| Clubs browse, detail, join or apply | `club.yaml` | pass |
| Channels and message list | `im-dm-preview.yaml` | pass |
| Post compose, like, report entry | `community-post.yaml` | pass. The composer keyboard has no dismiss key; 发布 stays above it (`3d33ffdfa`). The live feed itself is knowingly off (below). |
| Appeals and reports | `creator-publish-review-appeal.yaml` | pass. Back from a settings subpage returns to the list (`355ae3aad`). |
| Pass market, purchases off | `rewards-store.yaml` | pass, with a known gap. The posts row shows 通行证暂未开放 and no price. The membership detail shows 加载失败 and does not offer 开通通行证 (`75175b551`, `3fb22b9c1`). |
| My projects | `workshop-purchased-install.yaml` | pass |
| Orders, tickets, coupons | `wallet.yaml` | pass |
| Offline banner | `offline-banner.yaml` | pass. Online, then `--e2e-force-offline`. |
| Settings, export entry, deletion entry, logout | `account-export-deletion.yaml` | pass. Language switches to English and back. Export and deletion are opened and cancelled. The shared account was not deleted (`8c87ed9b3`). |
| Merchant payout | `merchant-ops-payout.yaml` | not run |

## Knowingly off

- Official activity list. `OfficialPublicEventReadSelection` is never selected in production, and a unit test requires that nil source. The list stays on the error card until a public source is selected.
- Community feed. `GET api/v1/community/feeds/LATEST` is `notConfigured` without a community-read approval. The posts page shows 帖文加载失败. The pass row stays visible so the purchases check still runs.
- Membership detail. `makePlatformPassReader()` did not produce a reader, so there is no `GET /api/platform-pass`. The detail page is the load error. The feed row is the purchases-off proof.
- Payments. No purchase was attempted. Release keeps payments off.

## App fixes

- Search back chevron carries `nav.back`.
- A page opened from Settings pops one account page instead of leaving Settings.
- The filter sheet search button is `search.apply`.
- The pass row remains when the post list fails or is empty.

## Owner

- Choose a public official-event source if that list should load.
- Grant a community-read approval if the posts feed should load.
- Make the platform-pass reader available if the membership detail should load.
- Leave payments off. The closed row is not a checkout.
- Do not delete `13900000004`. The deletion flow only opens the entry and cancels.

## Fixture smoke

`maestro test` on Lane2 with `--include-tags zh-Hans` passed 1023/1023 flows in 4h 16m. Failures 0, errors 0. Each flow asserts no crash, no “示例”, no “Unknown design fixture”, and no visible localization key. No placeholder text showed up.
