# Apple-feel findings 1–5 (L03–L05, L08–L16, L19–L20)

Build: `xb.sh` on this checkout, `BUILD SUCCEEDED`. Press haptics are `.selection` or `.light`. `.success` / `.warning` / `.error` stay on the result channel (toast, report, chime, say, or a tick that increments after the work). Settling drags decide with `predictedEndTranslation` and seed the release spring from the finger velocity. Button-driven motion stays on `CheinMotion`. One snap tick per zone entry. Rows and cards dim on press-down. A new drag cancels an in-flight settle and takes the current offset.

| Lane | File | Change |
| --- | --- | --- |
| L03 | L03Chrome.swift | `L03Feel` spring + resist. Sheet and edge swipe use predicted end, velocity, one `.selection` on zone entry, and a cancellable settle task. Dialog, danger, and round-button press haptics `.success`/`.warning` → `.light`. |
| L03 | L03Map.swift | Sheet and edge back take predicted end + velocity, resist past the ends, tick `.selection` once on the zone. Confirm press `.warning`/`.success` → `.light`. |
| L03 | RoamNearbyView.swift | Dock release seeds the sheet spring. Detent `.light` fires once on entering the other stop. Grabber toggle stays `CheinMotion.sheet`. |
| L03 | RoamSessionView.swift | Challenge, reward, share, and arrived button haptics `.success` → `.light`. Result toasts unchanged. |
| L03 | RoamWalkLiveView.swift | Start button haptic `.success` → `.light`. Stamp `.heavy` unchanged. |
| L04 | L04Motion.swift | `L04Feel` spring + resist. |
| L04 | L04Chrome.swift | Panel and edge swipe resist, tick once on the zone, seed the release spring, and cancel the dismiss task on a new drag. Banner and destructive `L04Hit` `.warning` → `.light`. Result ticks unchanged. |
| L04 | HistoryPage.swift | Partial-history `L04Hit` `.warning` → `.light`. |
| L04 | ToolsPages.swift | Two warning presses → `.light`. Motion sheet and swipe-back use predicted end, velocity, one zone tick, and a cancellable dismiss. |
| L04 | CityStampPage.swift | Note drop uses predicted end. Snap-back seeds the push spring. Mailbox haptic ticks once on entering the drop zone. Scratch paint unchanged. |
| L04 | RecordPage.swift | Busy text control uses `L04Press` instead of `.plain`. |
| L05 | Chrome.swift | `L05Feel`. Destructive press `.warning` → `.light`. Fill tabs use `L05PressStyle`. Drag sheet resists, ticks once, seeds velocity, and drops the closing gate. |
| L05 | Collection.swift | Sheet rubber-band, predicted end, velocity, zone ticks, and a cancellable close. Height grabber is a press button. Scrim tap unchanged. |
| L05 | AlbumObjects.swift | Same sheet treatment as Collection. `closing` no longer blocks a new drag. |
| L05 | Flow.swift | Back swipe resists, decides with predicted end, seeds finish/cancel, ticks `.selection` once, and cancels the pop task when a new drag starts. |
| L05 | AlbumBadges.swift | Medal snaps to a face from the projected end, so a flick can skip. Spring uses angular velocity. One `.medium` when the live angle crosses a face. Tap uses `L05AlbPress`. |
| L05 | XmasKit.swift | Ribbon control uses `L05XmsPress` instead of `.plain`. |
| L08 | Chrome.swift | `L08Feel`. Danger and dialog presses → `.light`. Swipe-back and sheet resist, tick once, seed velocity, and a new drag invalidates the pop. |
| L08 | ClubDetail.swift | Save, leave, scan, and join presses → `.light`. `joinSuccess` unchanged. |
| L08 | ClubForms.swift | Ready, confirm, and state-box presses → `.light`. Result ticks unchanged. Drag sheet uses predicted end, moves the dismiss tick to the zone, and cancels close on a new drag. |
| L08 | ClubRest.swift | Create and approve presses → `.light`. `created` success unchanged. |
| L08 | L08DtKit.swift | Busy-pill default → `.light`. Pushed-page edge resists, ticks once, seeds finish/cancel, and cancels the pop. |
| L08 | L08OpKit.swift | Pill, danger, and disabled-chip presses → `.light` or `.selection`. |
| L08 | L08OpPages.swift | Revoke press `.warning` → `.light`. Save/success ticks unchanged. |
| L08 | L08RsKit.swift | Wide button, action card, and sheet head presses → `.light`. Action-card pull resists, ticks on the zone, and seeds the sheet spring. |
| L09 | DirectorScreen.swift | Confirm and Allow presses `.success` → `.light`. Outcome reports unchanged. |
| L09 | EventOpsScreen.swift | Roster chips use `ClubPressStyle` instead of `.plain`. |
| L09 | GovernanceParts.swift | Form sheet can be grabbed mid-hide. Dismiss tick moves to the zone. Release spring is seeded. |
| L09 | OfficeChrome.swift | `L09Feel`. Danger and empty-state presses → `.light`. Edge and sheet resist, drop the leaving gate, tick once, and seed velocity. Button back stays `CheinMotion.push`. |
| L09 | SettlementScreen.swift | Withdraw press `.warning` → `.light`. Sheet and swipe-back resist, tick once, seed velocity, and cancel the hide task on a new drag. |
| L10 | Catalog.swift | Edge swipe drops the `popping` gate, resists below 0, uses predicted end, ticks once, seeds the spring, and cancels the pop task. |
| L10 | MyTeamsView.swift | Start-a-team press → `.light`. Team and nearby cards are one `L10Press` button, with the trailing control in an overlay. |
| L10 | Support.swift | `L10Feel`. Sheet drag now carries predicted end and velocity. Resist, one zone tick, seeded spring, cancellable dismiss. Copy-chip `.success` on taps → `.light`. Other press `.warning`/`.medium` → `.light`. Share `feel(.success)` and danger `doneTick` stay. |
| L10 | TeamDetailView.swift | Share link uses `L10Press` instead of `.plain`. |
| L10 | TopicDetailView.swift | Danger confirm → `.light`. Action card, deck, and swipe-back resist, use predicted end, tick once, seed velocity, and cancel the settle task. Submit `settling` lock stays. |
| L10 | TopicStoryView.swift | Story action card matches the topic sheet: resist, predicted end, seeded spring, one selection tick. |
| L11 | Motion.swift | `L11Feel` spring + resist. |
| L11 | ActivityDetailView.swift | Owner-cancel pill presses `.warning` → `.light`. Waitlist toast stays `.warning`. |
| L11 | Sheets.swift | Destructive pill presses → `.light`. Menu drag uses predicted end and velocity. `.light` moves to zone entry. A new drag retakes the sheet. Result toasts unchanged. |
| L11 | Chrome.swift | Danger presses → `.light`. Swipe-back, sheet, and prompt drag seed velocity and cancel the settle so a new drag takes over. `content` receives `{ requestDismiss() }` so the velocity parameter does not change the dismiss closure type. |
| L12 | Chrome.swift | `L12Feel`. Edge and drag sheet seed the release spring and ignore a stale pop. Tabs and segments use `L12TabDimStyle`. Gate and danger presses `.warning` → `.light`. |
| L12 | LibraryScreen.swift | Edge and library sheet seed velocity, track from the current offset, and cancel the dismiss task on a new drag. |
| L12 | ParticipationDetailScreen.swift | Danger-row and cancel-confirm presses `.warning` → `.light`. Outcome reports unchanged. |
| L13 | Components.swift | `L13Feel`. Swipe-to-delete ticks `.rigid` only on entering the zone and seeds open/close/delete springs. Hold gesture unchanged. |
| L13 | Screen.swift | Sheet resists above rest, uses predicted end, seeds velocity, ticks once, and cancels remove on a new drag. Service, team, invite, wallet, and seat rows use a press style. |
| L13 | OrderDetailView.swift | Consent row uses `L13RowPressStyle`. |
| L13 | TicketViews.swift | Deck, edge, and cover drags use predicted end, rubber-band, one zone tick, and a seeded spring. Claim and refund presses → `.light`. Result toasts unchanged. |
| L14 | L14Motion.swift | `L14Feel` spring + resist. |
| L14 | L14Chrome.swift | Primary warn and danger presses `.warning` → `.light`. |
| L14 | L14Sheets.swift | Header release passes velocity into the sheet or pop spring. Edge swipe seeds finish and cancel. Result ticks unchanged. |
| L15 | AccountSupport.swift | `L15Feel`. Sheet and edge swipe resist, tick once, seed velocity, and a new drag invalidates the close. Destructive/disabled primary press → `.light`. Toggle row uses `AccountPressStyle` and flips from the projected end. |
| L15 | AddressScreens.swift | Lane back swipe and sheet panel resist, tick once, seed velocity, and retake a closing sheet. Scrim stays a tap. |
| L15 | CropScreen.swift | Pan rubber-bands past the limit, springs to the clamped predicted point with per-axis velocity, and ticks `.rigid` once on entering the limit. Zoom pulses unchanged. |
| L15 | PrivacyScreen.swift | Agreement label is a press button instead of `onTapGesture`. |
| L16 | L16Chrome.swift | `L16Feel`. Tabs and segments use `L16Press`. Dialog confirm → `.light`. Sheet and edge swipe resist, tick once, seed velocity, and a new drag cancels the pop. |
| L16 | ReportPages.swift | Sheet and edge back store predicted end and velocity, tick once on the zone, and a new drag reopens a closing sheet. Destructive confirm → `.light`. Tabs use `L16Press`. Result ticks unchanged. |
| L16 | BadgesPage.swift | Coin settles to the nearest face from the projected end and springs with angular velocity. `faceTicks` is the only snap haptic. Idle spin unchanged. |
| L16 | VideoBountyPage.swift | Tabs use `L16Press`. Danger pill → `.light`. `submitted` success unchanged. |
| L16 | L16BadgeWallKit.swift | Tabs use `L16BadgeWallPress` instead of `.plain`. |
| L16 | L16ComplKit.swift | Tabs use `L16ComplRowPress` instead of `.plain`. |
| L16 | GrowthPages.swift | Period control uses `L16Press` instead of `.plain`. |
| L19 | L19Chrome.swift | `L19Feel`. Dialog, continue, and resume presses → `.light`. Outcome reports unchanged. Hold timer unchanged. |
| L19 | L19AuditOverlay.swift | Continue press → `.light`. |
| L19 | L19TurnNav.swift | Start-this-stop press → `.light`. Pause report stays `.warning`. |
| L19 | L19ThemeEditor.swift | Confirm press `.warning` → `.light`. |
| L19 | L19PlaySession.swift | Route, chapter, and score presses → `.light`. Reload and open-chapter reports stay `.success`. |
| L19 | L19Sheets.swift | Commit presses → `.light`. Swipe-back and motion sheet resist, use predicted end, tick once, and seed velocity. Sent-to-WeChat report stays `.success`. |
| L19 | L19Xmas.swift | Route choice → `.selection`. Other commits → `.light`. Knit card and route row are press buttons. Seal hold unchanged. Outcome reports unchanged. |
| L19 | L19ThemePicker.swift | Theme choice haptic `.success` → `.selection`. Hero header is a press button. |
| L19 | L19Root.swift | Sheet and edge swipe resist, tick once per zone, and seed velocity from the gesture. |
| L20 | Chrome.swift | `L20Feel`. `report` can carry an outcome haptic; the router plays it. Danger button uses `PlayPressStyle` and `.light`. Sheet and edge swipe resist, tick once, seed velocity, and retake a closing sheet. Share and save presses are `.light`; the report is `.success`. |
| L20 | Explore.swift | Card flip settles from the projected end with angular velocity and one `.medium` per face. Hero close can be caught. Reward and done presses → `.light`. Save and wallet presses are `.light` plus a success report. Lane sheet and swipe-back seed velocity. |
| L20 | Merchant.swift | Withdraw taps → `.light`. Submit-review press → `.light`. `finished` success unchanged. |
| L20 | Team.swift | Redeem and broadcast presses → `.light`. The redeemed and broadcast reports are `.success`. Compass dial and quiet hold unchanged. |
| L20 | Arrive.swift | Submit presses → `.light`. Appeal-sent reports are `.success`. |
| L20 | Kits.swift | Next and retry → `.light`. Phrase, reaction, dice, and coin use `PlayPressStyle`. |
| L20 | FidDReplay.swift | Save-image press → `.light`, with a success report. |

Not touched: CheinDesign, L01, L02, L06, L07, L17, L18. Seal holds, scratch paint, scrim dismiss, and field-focus taps stay as they were.
