# G6-craft: visual craft and native feel (Apple Design Award bar)

Branch `parity/g6-craft`, based on `origin/parity/g1-integration`. Quality bar: `docs/parity-g6/ADA-BAR.md` on `parity/g1-briefs`.

## How this was done, and its limits

- Every in-scope screen file was swept for the bar's patterns (sheets and detents, tap gestures, animations without a
  Reduce Motion fallback, loading and error states, raw `AsyncImage`, hard-coded white/black, literal radii, UIKit share
  wrappers, pull to refresh, swipe and context actions, haptics) and each hit was read in context.
- The main player screens were then read end to end, view body by view body (about 230 files, plus all 99 files in
  the player subfolders). The "Coverage" section says which files got which depth.
- There is no Swift toolchain here. **Nothing was compiled, run in a simulator or seen on a device.** Every edit is
  small and local and uses symbols whose declarations were checked. Layout judgements (clipping, safe areas) come from
  reading code, not from screenshots.
- Checks run: `tools/check_design_lint.py`, `tools/check_scaffold.py`, `tools/check_a11y.py`, and the Python contract
  checks under `Tests/ContractChecks` compared against a baseline run on the base commit (see "Verification").
- Literal spacings that equal a token were converted only in the wallet / orders / tickets group. Elsewhere they were
  left: many contract checks quote exact source lines, and the change has no visual effect.

Bar items: 1 native not ported, 2 delight with restraint, 4 visual craft, 5 states (skeleton / retry).

## Fixed

| screen | issue | bar item | fix | commit |
|---|---|---|---|---|
| **Home, discover, search, map, nearby** | | | | |
| Home feed topics / activities segment; nearby teams segments | no selection haptic (the template shelf's segment has one) | 2 | selection haptic | 146d78297 |
| Home Today card cover, meeting-point map, map public layers panel, template detail medal | rounded shapes without the continuous corner style | 4 | `style: .continuous` | 146d78297 |
| Search results template cover; template shelf featured rail and hero rows; template detail node gallery; discovery home hero and banner | square image beside rounded siblings on the same screen | 4 | continuous `CYRadius` clip. This is a visible change: owner to confirm | 146d78297 |
| Unified search results | no pull to refresh | 1 | `.refreshable` | 146d78297 |
| Template node preview sheet | "Done" with no answer showed the hint silently | 2 | warning haptic | 146d78297 |
| Home return sections | unlabelled spinner | 5 | VoiceOver label from the phase text | 146d78297 |
| Home, discover, search, map, nearby (21 files) | literal spacings equal to tokens | 4 | `CYSpacing` tokens (79 sites, no visual change) | 146d78297 |
| **Roam** | | | | |
| Live session, stat tile | number rolled with `.animation(.snappy)` and no Reduce Motion fallback | 2 | no animation under Reduce Motion | 3cac07d85 |
| Live session, check-in sheet | wrapper forced `.large` on a three-row half sheet | 1 | `.medium` | 3cac07d85 |
| First-discovery sheet, shop topic sheet, tools sheet | detents without a drag indicator | 1 | `.presentationDragIndicator(.visible)` | 3cac07d85, 1e293ea86 |
| Territory | remote list had no pull to refresh; its error banner had no retry | 1, 5 | `.refreshable` | 3cac07d85 |
| Exploration pillar card | `.onTapGesture` card (no press state, no button trait) | 1 | plain-style `Button`, same identifiers | 3cac07d85 |
| Time capsule, opened photo | no reserved frame (row jumped); a failed photo shimmered forever | 4, 5 | reserved frame; error phase shows the existing "image unavailable" line | 3cac07d85, 96864f33f |
| City-stamp slip, passport route sketch, stamp fallback art | rounded shapes without the continuous corner style | 4 | `style: .continuous`, radii unchanged | 3cac07d85 |
| Live session, nearby place rows | two default-style buttons plus a link in one list row all fired on one row tap | 1 | `.buttonStyle(.borderless)`, as the shop rows already do | 96864f33f |
| Time capsule seal | sealing succeeded silently (the sibling goals form has a haptic) | 2 | success haptic | 96864f33f |
| Time capsule locked row, goal row, session-detail medal rows | plain buttons were tappable only on the drawn text | 1 | full-row hit area | 96864f33f |
| Stamp collage tile | a failed photo left a blank cell | 5 | falls back to the generated cover art | 96864f33f |
| Territory | three fixed rows of two pill buttons cut their labels at accessibility sizes | 4 | the page's existing stacking layout | d92b2a196 |
| Territory (accepted claim / check-in, tab change), POI favourite, POI place extras (four copy actions, accepted review) | silent; one copy action had no feedback of any kind | 2 | haptics | d92b2a196 |
| Medal share | render-failed line was primary-coloured, unlike the sibling status lines | 4 | secondary | d92b2a196 |
| **City / map (subfolders)** | | | | |
| Play lead bar, roam map home camera, city map cluster zoom, city claim sheet, city hold button, topic template deck flip | animations with no Reduce Motion fallback | 2 | `CYMotion.resolve` / nil animation | d39a936dd, 7c78ee2f0 |
| AI guide toolbar sparkle, read-aloud button | symbol effects looped or bounced under Reduce Motion | 2 | gated on Reduce Motion | 7c78ee2f0 |
| Play NPC nav bubble | one-line 20-character text truncated at larger type; the capsule could touch the screen edges | 4 | `minimumScaleFactor`, side inset | d39a936dd |
| City "my places" | no pull to refresh | 1 | `.refreshable` | d39a936dd |
| City rent ledger | showed the "nobody has checked in" sentence while loading and after a failed read; three totals could clip | 5, 4 | row skeleton until the first read, the kit's retry line on failure; totals stay on one line and scale | d39a936dd |
| Official route detail (map-home sheet and standalone) | no pull to refresh | 1 | `.refreshable` that keeps the content on screen | 7c78ee2f0, 8925b195d |
| Free-explore arrival sheet | rows scrolled visibly behind the bottom action; a refused arrival was silent | 4, 2 | `.bar` background on the inset; warning haptic | 7c78ee2f0 |
| City orientation team lobby, roam map home sheet | segmented switches without a selection haptic | 2 | selection haptic | 7c78ee2f0 |
| Roam place note | copy link had no confirmation haptic | 2 | success haptic | 7c78ee2f0 |
| Topic template deck | fixed 280 pt deck clipped the step list at larger type; flip had no haptic | 4, 2 | `@ScaledMetric` height; light impact | 7c78ee2f0 |
| Search map explorer gap view | 28 pt marker button with no VoiceOver label | 4 | 44 pt target, label | 7c78ee2f0 |
| Review composer stars, finish offer card, object card pile, POI favourite | glyph-only hit area, price could wrap, toggles without haptics | 2, 4 | 44 pt hit area, `fixedSize` price, haptics | 7c78ee2f0 |
| **Route and activity detail, registration** | | | | |
| Topic editor place to-dos, stop picker | short picker forced to `.large` | 1 | `[.medium, .large]` | 8925b195d |
| Liked topics (unlike), template "use this template", self-supply perk sheet, activity detail blocked sign-up | outcome was only text | 2 | success / error / warning haptics | 8925b195d |
| Activity detail host-cancel sheet; registration ticket and participant pickers; topic club-transfer picker, contact sheet, share poster sheet | detents without a drag indicator | 1 | drag indicator; registration pickers use the shared `.cySheet` presenter | 8925b195d, e5fa66c9a |
| Registration submit | a free sign-up reaching success and an unknown-outcome create were both silent | 2 | success / warning haptic on the submit result (paid creates stay silent here: the pay rows already play) | e5fa66c9a |
| Topic detail, club transfer picker rows | names rendered in the accent tint; no selected trait | 4 | ink colours, selected trait, checkmark hidden from VoiceOver | e5fa66c9a |
| Topic detail, owner "transfer to club" | dead tap while clubs load | 5 | disabled while busy | e5fa66c9a |
| Topic detail, chapter rows | lock glyph sat in two different columns | 4 | always trailing | e5fa66c9a |
| Topic detail, bottom bar price | could wrap digit by digit beside a long call to action | 4 | one line, slight scale | e5fa66c9a |
| Activity detail, people avatars | placeholder glyph was half the avatar size and changed size on load | 4 | resizable placeholder | e5fa66c9a |
| Activity list | two loading indicators when paging | 5 | the second one stays only for the failed-page retry | e5fa66c9a |
| **Clubs** | | | | |
| Community feed, deep-link scroll | animated with no Reduce Motion fallback | 2 | jumps under Reduce Motion | 865b8de2e |
| Director team sheet, members chooser sheet, topic director ops sheet | no drag indicator / plain `.sheet` | 1 | drag indicator; shared `.cySheet` presenter | 865b8de2e, be848ee9f |
| Lead progress, settlement detail, terminal sessions | remote lists with only a manual refresh row | 1 | `.refreshable` with the same guards | 865b8de2e, be848ee9f |
| Event calendar, selected day | white number on the brand disc, which is near-white in dark mode: the selected date was invisible | 4 | `CYColor.textOnAccent` | be848ee9f |
| Chat voice and file cards (own message) | white disc on a near-white bubble in dark mode | 4 | `CYChat.onSent` | be848ee9f |
| Club tab, inline join / apply | finished silently (the detail panel has a haptic) | 2 | success haptic | be848ee9f |
| Admission recovery bar, managed projects row, profile media editor | unlabelled spinner | 5 | VoiceOver label (existing key) | be848ee9f |
| Feed post card, follow pill | no success haptic | 2 | success haptic | 6ef30ffc6 |
| Channel chat transcript | opened at the oldest message and did not follow your own send; keyboard could not be dragged away | 1 | opens at and follows the newest message (no glide under Reduce Motion); `.scrollDismissesKeyboard(.interactively)` | 6ef30ffc6 |
| Check-in detail status | system green / red / orange as text (about 2:1 on a light row) | 4 | `CYColor` success / danger / warning text | 6ef30ffc6 |
| Enrollment roster, check-in chip | about 20 pt hit area | 4 | 44 pt | 6ef30ffc6 |
| Club manage, scan to redeem; club tab inline join refused | result was only an alert or a footnote | 2 | success / error / warning haptics | 7e3e23cfd |
| Post image preview | previous / next, double-tap zoom and reset snapped | 2 | eased (instant under Reduce Motion) | 7e3e23cfd |
| Next-activity card, date tile | `.background.secondary` equals the grouped row colour in dark mode, so the tile vanished (reasoned from system colours, not seen on a device) | 4 | `.fill.tertiary`, the fill the club list thumbnail uses | 7e3e23cfd |
| Club calendar sessions | no pull to refresh; month header was plain body text | 1, 4 | `.refreshable`; headline with monospaced digits like the sibling calendar | 7e3e23cfd |
| Merchant discovery rows | full-size tinted chevron | 4 | footnote tertiary chevron, as on other club rows | 7e3e23cfd |
| **Ticket wallet, orders, wallet, coupons, invoices** | | | | |
| Ticket pass "present" | the venue scan flipped the pass to verified with no haptic | 2 | success haptic | 77bebf88d |
| Ticket detail, present-cover fallback | hard black surface flashed in light mode | 4 | page background | 77bebf88d |
| Wallet income ledger amount, coupon state glyph | raw green / red | 4 | `CYColor.successText` / `dangerText` (the income amount is a visible colour change) | 77bebf88d |
| Invoice apply; mall product, checkout preview, points tasks | no pull to refresh | 1 | `.refreshable` | 77bebf88d, 278451f1c |
| Orders, tickets, coupons, invoices, wallet (17 files) | literal spacings and 44 pt targets | 4 | `CYSpacing` tokens where the value is identical (no visual change) | 77bebf88d |
| Order detail, copy order number | no haptic | 2 | success / warning haptic | 77bebf88d |
| Order lifecycle (cancel / refund) | acknowledged and unknown outcomes were silent | 2 | success / warning haptic after this screen's own submit | 278451f1c |
| Coupon code | sharp-cornered white QR card on the dark list | 4 | continuous rounded card (still white) | 278451f1c |
| Coupon management, invoice apply / history / titles / title editor, club follow in order detail, meeting point | results and selections were silent | 2 | haptics | 278451f1c |
| Ticket team roster | the tapped team showed no selected state | 1, 2 | system checkmark, selected trait, selection haptic | 278451f1c |
| **我的 / passport / settings** | | | | |
| Official signup recovery card, "copy request id" | copied with no confirmation at all | 2 | toast (existing key) and success haptic | 36084fbfc |
| Team invite, join-code copy | wrote to the general pasteboard (syncs to other devices, never expires) | 1 | `LocalPasteboard.copy`; success haptic. This also fixes a contract check that failed on the base commit | 36084fbfc |
| Favourites (places), settings about (copy phone), complaint submit, post-governance appeal, privacy and location, account compliance sheet | results were silent | 2 | success / warning haptics | 36084fbfc |
| Collection album | two selection haptics per segment change | 2 | one | 7efe779fa |
| Profile editor | save failure had no haptic (success had) | 2 | error haptic | 7efe779fa |
| Lead member ticket scan, orienteering alternatives save, circle role picker | results and picks were silent | 2 | haptics | 7efe779fa |
| My participation rows, completed rows, records stamp tile, badge row | plain buttons tappable only on drawn content | 1 | full hit area | 7efe779fa |
| Self profile, orders preview | titles drew in the accent tint, unlike the projects rows beside them | 4 | primary ink | 7efe779fa |
| Self orders / projects after an account change | a bare line of text as a whole page | 5 | `ContentUnavailableView`, same key | 7efe779fa |
| Post governance | meta line wrapped column by column; failed appeal was silent | 4, 2 | one text line; warning haptic | c14142af0 |
| My pending media | only a toolbar refresh | 1 | `.refreshable` | c14142af0 |
| Team invite QR | a small spinner, then a 180 pt code (rows below jumped) | 4 | reserved 180 pt placeholder | c14142af0 |
| Club lead arrive / broadcast, favourite places (confirmed removal), merchant node favourite star, participant delete | silent results | 2 | haptics on the server-confirmed result | c14142af0 |
| Invite latest-earn card | the time could truncate beside a wrapping nickname | 4 | `layoutPriority` | c14142af0 |
| Favourites route card | 64 pt thumbnail was square with a glyph floating on nothing | 4 | fill and continuous rounded clip (visible change: owner to confirm) | c14142af0 |
| Lead member ticket scan | haptic used an untyped `.sensoryFeedback` closure (failed the design-consistency check) | 2 | typed `cyHaptic` | e07dc4dd5 |
| **Messages, square, public profile** | | | | |
| Public profile image pager | loading / unavailable labels were dark on the always-black stage in light mode; the "full-screen" image was capped at 240 pt | 4 | dark colour scheme on the stage; `SquareImage(maxHeight:)` | f345a8d69 |
| Square report, post / comment deletion (new and legacy paths), workspace failure alert | no haptics | 2 | success / error haptics | f345a8d69, c3cd35365 |
| IM photo composer | unlabelled spinner | 5 | VoiceOver label | f345a8d69 |
| IM conversation controls, location / route / file / video / voice compose | a confirmed or refused send was silent | 2 | haptic only after this screen's own submit | c3cd35365 |
| Social action review sheet | no detents, grabber or theming; silent result | 1, 2 | `.cySheet(detents: [.large])`; haptics | c3cd35365 |
| Square detail deletion sheet, feed report sheet, workspace picker and drafts sheets | no drag indicator | 1 | drag indicator | c3cd35365 |
| Square detail, comment time | could wrap or be squeezed by a long name | 4 | one fixed line | c3cd35365 |
| IM flow status line | raw red / green text | 4 | `CYColor` text tokens | c3cd35365 |

| Square governance | a failed load had no retry; cancel landed on the trailing side; confirmed action was silent | 5, 1, 2 | retry row; `.cancellationAction`; success haptic | c14142af0 |
| Square post actions sheet, report reason sheet, UGC report and support sheets | no drag indicator | 1 | drag indicator | c14142af0 |
| Square route map, cleared-activity picker, post video poster | loaded map square while its placeholder is rounded; picker loaded with a spinner and an empty hole for the cover | 4, 5 | matching continuous clips; row skeleton; surface placeholder | c14142af0 |
| Square report (refused), UGC report and block / unblock (the review-footer block had no feedback at all), IM safety review, blacklist, friend removal, friend notes, friend picker | silent results and picks | 2 | haptics; UGC report form dismisses the keyboard on scroll | c14142af0 |

## Recorded, not fixed

Each row has the proposed fix. "Owner" means the change alters content, an approved visual or a flow; "compiler" means
it is too risky to make blind.

| screen | issue | bar item | proposed fix | why not done |
|---|---|---|---|---|
| Search map explorer and filter sheet | two sheets have detents but no drag indicator; pin selection and a refused filter apply are silent; literal spacings | 1, 2, 4 | drag indicators, selection / warning haptics | `SearchMapExplorerView.swift` and `SearchMapFilterSheet.swift` are sha256-pinned by `test_global_search_category_recovery.py` (and `test_category_roam_registration.py`); the pins need their owner |
| Map story-node, city-node and merchant detail | no pull to refresh | 1 | `.refreshable` on a keep-content reload | `load()` clears the detail and shows the skeleton mid-pull; compiler |
| Nearby team review sheet | presenter sets `[.large]` and a hidden indicator, the body sets `[.medium, .large]` | 1 | apply the large / hidden trio only in the apply branch | precedence needs a device |
| Template shelf, featured game eyebrow | raw orange / blue / green caption text, likely under 4.5:1 in light mode | 4 | `CYColor` text tokens | approved prototype colours; owner |
| Discovery loader | pull to refresh flashes the skeleton (`value = nil`) | 5 | keep the old value while reloading | shared loader behaviour; compiler |
| Play guide (list, article, docs sheet) | no pull to refresh, docs sheet without a drag indicator, literal radii | 1, 4 | `.refreshable`, drag indicator, tokens | `SocialGuideViews.swift` is pinned by `test_social_guide_templates.py` (base sha256 plus byte-offset hunks). An early token edit there was reverted in `c14142af0`; the pin needs its owner |
| Territory | failed claim / check-in / roll and a successful roll are silent; the claim form is an inline card with no transition; the distance chip is `"\(Int(dist))m"` (not locale-formatted, and `Int(dist)` traps on NaN or infinity) | 2, 1, 4 | counters plus `.cyHaptic`; a real sheet; `Measurement` formatting behind an `isFinite` guard | compiler; the sheet changes the hierarchy UI tests use; the chip changes copy. The trap is also a stability item for the perf lane |
| Club calendar month grid | the selected-day circle grows to 49–59 pt in about 41 pt columns at xL–xxxL text and bleeds into neighbours | 4 | size from the column width or cap the grid's Dynamic Type | changes approved sizing; needs a device |
| Feed post images | loading placeholder is a small spinner, then the row jumps to image height | 4 | reserve an aspect box | the post model carries no image dimensions |
| Club members chooser, notification delivery log filter | hand-built two-option list in a sheet; text field plus a separate search button | 1 | `confirmationDialog`; `.searchable` | UI test identifiers; removes a visible control |
| Square governance rows | raw server codes (`type`, `status`, "UNKNOWN", `#id`) | 4 | map through the existing `mpd.postGov.*` keys | owner (changes what is shown) |
| Account deletion flow | application accepted and withdraw confirmed have no haptic | 2 | outcome ticks on the view model | the step also becomes pending on a plain load; compiler |
| Roam share revoke, club follow in order detail | a failed action shows nothing | 5 | failure line with retry / toast | needs new strings |
| Server passport history | a permanent "Retry" button duplicates pull to refresh | 1 | show it only on a page error | UI test anchor |
| Whole app, sheets | Owner rule of 11-26 ("all pop-ups must have this animation"): `python3 tools/codemod_cy_sheet.py --check` still reports 50 `.sheet(` and 3 `.fullScreenCover(` call sites in 35 files | 1 | run the codemod per lane | It touches files owned by running lanes and out-of-scope files. Map screens with an always-on sheet (roam live session, free-explore map, city orientation run) need a device check first: the backdrop blur would sit on the map (`cySheetBackdropExempt` exists) |
| Square workspace | Reads as an engineering form: boundary note, lane picker, raw storage key, "type #id" rows, `#id` mention chips, city-code text field, three stacked text buttons per draft; discard is immediate with no undo | 1, 4 | product redesign: hide wire facts, swipe actions for resume / discard, toolbar primary action | owner (changes what the screen contains) |
| Square feed filters | nearby / topic / community modes ask for a raw city code, topic code or community ID in text fields | 1 | pickers fed by real lists | owner |
| Social action editor / review | raw member, post, comment and account IDs shown as rows | 4 | names and excerpts only | owner |
| IM location compose | typed latitude / longitude fields and a "GPS coordinates" toggle beside the map picker | 1 | map picker only | owner |
| Channel chat | "Load earlier messages" does no load (it only hides itself); the "N new messages" pill can never appear, and would not scroll if it did | 1, 5 | wire a real older-page read; move the `ScrollViewReader` outside the `ZStack` | functional change, compiler |
| Channel chat, friends home, square publish, pay section outcomes, topic contact save, replay failure, roam check-in confirm | no haptic on the result | 2 | `.cyHaptic` keyed on a verified success / failure signal | no verified signal from the view; compiler |
| Order lifecycle | the normal cancel path (`responseReceived`) has no haptic | 2 | choose a haptic | Core says there is no Boolean success for this response; owner |
| Roam live session | a `NavigationLink` inside a list-row stack with buttons makes the whole row a navigation target; four trailing toolbar items crowd a 375 pt bar | 1, 4 | button plus `navigationDestination(item:)`; move two items into the "more" sheet | compiler (body near the type-checker limit); owner |
| Activity detail | `.contentMargins(.bottom, 148)` stacked on a `safeAreaInset` footer probably leaves about 100 pt of dead space; the "more info" row probably renders in the tint | 4 | drop the margin; `.tint(.primary)` | needs a device (a comment cites an E2E run where the list did not inset) |
| Activity list, topic list | pull to refresh blanks the list to the skeleton | 5 | keep rows while refreshing | model change, compiler |
| Registration participant picker | shows the full phone number while the form row masks it | 4 | mask in the picker | owner (the mini-program popup shows the stored value) |
| City board home | a failed layer read with no cache shows the map and "—" with no error or retry | 5 | add the kit's retry line | the Figma N01–N03 set does not define the state; owner |
| City roam layer chips | the selection haptic sits on each chip, so one tap fires two | 2 | one `.sensoryFeedback` on the row | needs a device to confirm |
| Roam POI detail, social guide list and article, invitation feedback, project launch, quick-start session, roam merged history, outbox | remote lists without pull to refresh | 1 | `.refreshable` on an awaitable read | reads are permit- or trigger-gated; compiler |
| Thumbnails: order cover, club topic / managed project / host cert / enrollment / check-in covers, favourites topic | square corners where siblings use continuous rounded corners | 4 | `clipShape` with `CYRadius.inner` / `.sm` | approved visual (the order tile was squared on purpose in `da7f2c201`); owner |
| Ticket pass QR tile | sharp-cornered white tile | 4 | continuous rounded card, as done for the coupon code | approved ticket visual; owner |
| Raw `AsyncImage` with a fixed frame and placeholder: activity people, order cover, journal cover, stamp album tile, note photo | no cache or retry | 4, 5 | `CYCachedAsyncImage` | it forces the role's aspect ratio; compiler |
| Unlabelled spinners: topic self-supply toolbar, topic contact sheet, merchant location search | no label | 5 | labelled `ProgressView` | needs new strings |
| Chinese literals used as string keys in gap views; hard-coded Chinese in four views; `"\(age) 岁"` | English may show Chinese | 4 | catalog keys | needs new strings / catalog check |
| Share wrappers: exploration export, history / medal share, profile identity share | `UIActivityViewController` instead of `ShareLink` | 1 | none | kept on purpose: they need the completion callback (delete the temp file, revoke the lease, finish the handoff). `ShareLink` would weaken a fail-closed check |
| Club post body, settings about voucher | `.onTapGesture` | 1 | none | the post text is selectable; the voucher is tappable only in its error state. Both already expose a button trait and action |
| Club group code | `UIScreen.main.brightness` is deprecated | 1 | read the screen from the window scene | needs a helper type; compiler |
| Self profile growth and orders sections, growth centre toolbar | manual refresh controls duplicate pull to refresh | 1 | remove them | removes content and test identifiers; owner |
| Wallet income analysis, funds stages, create-club count | `.contentTransition(.numericText())` with no animation attached (inert) | 2 | attach a Reduce-Motion-aware animation or remove | motion change; owner |
| Monthly recap hero | `showsDebugLabel: true` stamps "DEBUG ART" in DEBUG builds, so in design screenshots | 4 | `false` | looks deliberate; not a Release defect |
| Token literals outside the wallet group | literal 4 / 8 / 12 / 16 spacings equal to tokens | 4 | `CYSpacing` | contract checks quote exact source lines; no visual change |
| Deliberate white / black / grey | QR quiet zones, stamp paper, scratch coating, photo and camera stages, map player dot | 4 | none | listed so nobody "fixes" them |

## For owners of the running lanes

No craft defect was found inside `App/PlayExperienceView*`, `App/PlayHUD*`, `App/PlayInPlayTools*`, `App/PlayKit*` or
`App/Journey*`: those files were not audited by this lane. One mechanical item:

- `python3 tools/codemod_cy_sheet.py` would rewrite `.sheet(` in `PlayExperienceView.swift` (2), `PlayKitQuestoViews.swift`
  (2) and `JourneyReportViews.swift` (2) to the shared `.cySheet` presenter (same signatures).

## Proposals (not built; need owner approval)

- None beyond the "owner" rows above. No new surfaces were added.

## Coverage

Read end to end (every view body):

- Home / discover / search / map / nearby: all 48 files, with reduced depth on the logic-only half of
  `HomeSearchTabParityViews`, the tail of `DiscoveryTemplateDetailView` and five section-view files.
- Route and activity detail, registration, official events: the 15 main files (`TopicDetailView`, `TopicXcxSections`,
  `ActivityDetailView`, `RegistrationSheetView`, `OfficialEventDetailView`, browsers, reviews, people, pay section).
- Roam: 34 files (live session, home tabs, browser, stamps, passport tools, history, item detail, territory, finish
  report, official tasks, city guide, POI actions, shares, extras).
- Clubs: 34 player-facing files (detail, community feed, channel chat, enrollment, roster, check-in, action panel,
  directory, tab home, members, calendar, wizards, welcome sheet, shared components).
- Ticket wallet, orders, wallet, coupons, invoices: 22 files (ticket pass, wallet list and detail, order list / detail /
  lifecycle, coupon code and management, invoices, wallet commerce and analysis, ticket team).
- 我的 / passport / growth / account / settings, and messages / square / public profile: 81 files (member home, profile
  editor, settings, account compliance, badges, favourites, invites; inbox, conversation history, IM compose and
  safety, friends, blacklist; square feed, detail, composer, workspace, report, governance; UGC safety).
- Player subfolders (`App/MPGap/PlayRoam`, `PlayerContent`, `Member`, `Club`; `App/NativeR2/MapHome`, `Search`,
  `Explore`, `Social`, `FreeExplore`, `CityOrientation`, `Components`; `App/CityKit`, `App/ClubKit`, `App/AIGuide`,
  `App/NativeGallery`): all 99 files.

Pattern sweep with every hit read in context, but not read end to end: the remaining files matched by the in-scope
prefixes, mainly club owner / operations / governance forms (about 95 `Club*` files, including `ClubGovernanceViews`
and `ClubOperationsViews`), registration and topic host helpers, and small model or composition files. Layout issues
that leave no grep signature could remain there.

Not audited: `App/PlayExperienceView*`, `App/PlayHUD*`, `App/PlayInPlayTools*`, `App/PlayKit*`, `App/Journey*`
(owned by running lanes), merchant, project-editor, workshop and template-authoring screens (outside this lane's scope),
and `App/DesignSystem` / `App/Theme` themselves.

Untouched because their bytes are pinned by a contract check: `SearchMapExplorerView.swift`, `SearchMapFilterSheet.swift`,
`SocialGuideViews.swift`, `RoamHistoryShareView.swift`, `RoamExperienceComponents.swift`. Their wanted fixes are in
"Recorded".

## Verification

Run on the final tree. None of this compiles Swift.

| check | result |
|---|---|
| `python3 tools/check_scaffold.py` (includes design lint, typography lint, design consistency) | PASS |
| `python3 tools/check_design_lint.py`, `tools/check_design_consistency.py` | PASS |
| `python3 tools/check_a11y.py` | PASS |
| `python3 tools/current_ci.py check` | PASS after `refresh --base 6014efdb9` (ledger committed) |
| `Tests/ContractChecks` (`python3 -m unittest discover`, 6231 tests) | base commit: 30 failures, 30 errors. Head: same set, except one base failure now passes (`FPM5Pasteboard.test_no_plain_pasteboard_string_assignment_in_app`). Two `test_c07_fulfillment_projections` git-history tests moved from error to failure only because this clone fetched the commits they diff against; they do not depend on this branch's files |
| standalone `tools/check_*.py` and `Tests/ContractChecks/check_*.py`, exit codes head vs base | 95 scripts: identical exit codes on head and base (37 pass on both; the other 58 already exit non-zero on the base commit) |
| brace / paren / bracket balance of all 153 changed App files vs base | unchanged |

Caught and fixed by these checks during the lane: an untyped haptic closure (design consistency), a `.cySheet` on
`ClubActionPanel` that a contract forbids (restored to `.sheet`), and a token edit in the pinned `SocialGuideViews.swift`
(restored). A repo-wide run of `tools/codemod_cy_sheet.py` by one sub-pass was rolled back in 34 files before commit.

## Owner decisions needed

1. Confirm the visible changes: rounded image covers (search template cover, template shelf heroes, template node
   gallery, favourites route card, square picker / poster), wallet income amount in `CYColor.successText`, club
   next-activity date tile fill.
2. Sheets: run the `.cySheet` codemod on the remaining 50 call sites, and decide the map screens with always-on sheets.
3. Square workspace, square feed filters, social action review, IM location compose: remove raw IDs and codes.
4. Re-pin `SearchMapExplorerView`, `SearchMapFilterSheet` and `SocialGuideViews` so their recorded fixes can land.
5. Thumbnail corner style (square vs continuous rounded) for order, club and ticket QR tiles.
6. Which haptic, if any, for the order cancel response; remove duplicate refresh controls.
7. A build on Xcode plus a device pass in light and dark at default and AX sizes: nothing in this lane was compiled.

STATUS: PARTIAL - every in-scope screen group audited (about 230 files read in full, the rest pattern-swept) and about 230 craft fixes landed in 153 files with all repo checks at baseline, but nothing was compiled or seen on a device, club owner/ops forms got the pattern sweep only, and the recorded items (pinned files, sheet codemod, owner-visual and content decisions) remain open.
