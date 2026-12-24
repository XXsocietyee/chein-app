# Age policy (per market) — wave-1224 A1

Owner decision 2026-12-22 (approved): age policy is configured **per market** (`RegionalMarket` CN / US), gated by
**age band and feature**, not one global switch.

- **Phase 1 (launch):** 18+ only in both markets, exactly as shipped. `teenAccessEnabled == false`.
- **Phase 2:** teen access (CN 14–17 with a guardian, US 13–17) behind `teenAccessEnabled`, which stays **off** in this
  PR. Only reviewed deployment configuration or a server flag may turn it on, never user input.

## Where it lives

| Piece | File | Role |
|---|---|---|
| Policy (logic) | `Core/AgePolicy.swift` | Pure `Sendable` value type resolved from `RegionalMarket`. Bands, admission, per-band feature gates, CN time policy, storage record. |
| Tests | `Tests/CoreTests/AgePolicyTests.swift` | Swift Testing (`swift test`). |
| UI mirror (data only) | `CheinUI/Sources/CheinRoute/CheinAgeGate.swift` | CheinUI can't import Core, so the app installs the resolved policy as data. Default `adultsOnly` = phase 1. |
| System age range (one call site) | `CheinUI/Sources/CheinRoute/CheinAgeRangeBridge.swift` | US storefront: asked once per app start (`CheinAgeRangeLive`), decided by Core `SystemAgeCheck`, kept in memory only (`CheinAgeSession`). |
| Install | `App/CheinAgeGateLive.swift` | `AgePolicy(market: storefrontMarket)` → `CheinAgeGate.current`, at launch (`QuestifyApp.init`) and at every live-session registration. |
| Backend mirror | chengyin `AgeGatePolicy` + `@AgeGated` + `AgeGateAspect`; `ums_member.age_band`, `ums_member.adult_from` | Server enforcement on gated endpoints. |

Wire values are shared by app, CheinUI and backend:

- `age_band`: `UNKNOWN`, `UNDER_MINIMUM`, `TEEN_EARLY`, `TEEN_LATE`, `ADULT`
- features: `CLUB_JOIN`, `EVENT_REGISTRATION`, `DM_NON_CONNECTION`, `PUBLIC_LOCATION`, `PAID_ORDER`, `MERCHANT_SIDE`, `STUDIO_PUBLISH`

## Bands

| Market | Blocked | TEEN_EARLY | TEEN_LATE | ADULT | minimumAge (teen off / on) |
|---|---|---|---|---|---|
| CN | < 14 | 14–15 | 16–17 | 18+ | 18 / 14 |
| US | < 13 | 13–15 | 16–17 | 18+ | 18 / 13 |

The US bands match the Texas SB 2420 categories and the Declared Age Range categories (under 13, 13–15, 16–17, 18+).
An unknown age (no birth date, or the person declined to share) is `UNKNOWN`. It is treated as a minor: never admitted,
every gate denied, and the strictest CN time limit.

## Feature gates (phase 2, teen access on; with teen access off every minor band is denied)

| Feature | CN 14–17 | US 13–17 | Adults |
|---|---|---|---|
| clubJoin | allowed with guardian consent | allowed | allowed |
| eventRegistration | family-flagged events only, guardian co-registration | family-flagged events only | allowed |
| directMessagesWithNonConnections | denied | denied | allowed |
| publicLocationVisibility | denied | denied | allowed |
| paidOrders | guardian consent | store parental consent (Ask to Buy / PermissionKit) | allowed |
| merchantSide | denied | denied | allowed |
| studioPublishing | denied | denied | allowed |

The conditions (guardian consent, family flag, co-registration, store consent) are `AgeGateRequirement`s. The gated
feature's own flow has to enforce them in phase 2, and so does the server. The entry-point check
(`CheinAgeGate.featureAllowed(_:)`) and the backend aspect only answer whether a band may enter at all.

> Owner review: the gates for clubJoin, DM, location, merchant and studio are this lane's conservative proposal. The
> brief named those features without fixing the per-band values. Adjust the values in `AgePolicy.decision` and in
> `AgeGatePolicy` together.

## CN minor time policy (CAC 2024 《移动互联网未成年人模式建设指南》)

- Daily limit: 60 min under 16, 120 min for 16–17. Unknown gets the strictest value, 60.
- A break reminder every 30 min.
- Quiet hours 22:00–06:00.
- The guardian can override all of these (`guardianOverridable`).
- US: no time policy.
- Not enforced anywhere yet. It's data for phase 2.

## Storage

Only the **age band** and the **date of the 18th birthday** (`adult_from`, a UTC calendar date) are stored server-side.
The full birth date is never sent. `AgePolicy.record(birthDate:)` derives both on the device. A 29 February birthday
turns 18 on 1 March in a common year. Each band boundary is a whole number of years before `adult_from`, so the band can
be recomputed from it as time passes, and a minor band ends automatically on the 18th birthday.

> Owner / legal flag: `ums_member` already has a pre-existing `birthday` column (profile birthday, `datetime`). The new
> policy says full birth dates must not be stored server-side. This PR doesn't touch that column. Decide whether to stop
> writing it or drop it, in a separate reviewed migration.

## Phase-1 behaviour (unchanged)

| Surface | Before | After (teen access off) |
|---|---|---|
| L01 sign-in gate question | 你已年满 18 周岁吗？ / Are you 18 or older? (literal) | Same text, from `minimumAge` (18) |
| Gate buttons | 已满 18 周岁 / 未满 18 周岁 | Same text, from `minimumAge` |
| Gate message, 暂时无法注册 detail | 城瘾目前只面向 18 周岁及以上的用户。 | Same text, from `minimumAge` |
| 开始之前 → 未成年人保护 row | 不满 18 周岁需要监护人授权后报名。 / Under 18s need a guardian's permission to sign up. | **Copy fix:** 城瘾目前只面向 18 周岁及以上的用户。 / Chein is currently for people 18 and older. (now matches the gate and LegalCopy §10) |
| AppStorage keys `questify.ageGate.adult.v1` / `.declined.v1` | used | unchanged |
| L15 `guardianFlowOpen` (live provider) | no live provider exists; DEBUG samples only | default from policy: CN and teen access on → false |
| Declared Age Range request (external-game launch, iOS 26+) | `ageGates: 18` | US `ageGates: 13, 16, 18`; CN `18`. Mapping: lower ≥ 18 → adult, upper ≤ 18 → under 18 (the upper bound is the next gate above the age), declined/unknown → birth-date form (never adult). An answer from this app start is used again |
| Club join apply, official event sign-up, checkout confirm, template publish, DM from profile, share live location, switch to merchant side | open to signed-in players | `CheinAgeGate.featureAllowed` guard first. Always true for adults; every signed-in player is an adult in phase 1 (`viewerBand = .adult`) |
| Backend gated endpoints | open | `@AgeGated`. Adults and accounts with no recorded `age_band` (every existing account) pass. Only a stored minor band is denied |

## Texas (SB 2420) and Apple

What Apple asks of developers (Apple Developer news 2025-10-08, 2025-11-04, 2025-12-23):

1. **Declared Age Range API** (iOS 26+). From 2026-01-01, new Apple Accounts in Texas are age-assured. An app requests
   the range, and the response gives the category (under 13 / 13–15 / 16–17 / 18+), the assurance method, and whether
   significant changes need consent. **Code:** `L15AgeRangeBridge` requests the policy's gates (US [13, 16, 18]). It is
   asked once per app start in the US storefront, and on the external-game launch path when there is no answer yet.
2. **Consent revocation.** A parent can withdraw consent for an app. The system then blocks the app from launching on
   the child's device, and the developer can receive an App Store Server Notification for it. **Code:** not handled yet.
   Phase 2 / backend has to subscribe to the notification and set the account to a restricted state.
3. **Significant Change API** (PermissionKit `SignificantAppUpdateTopic`). It asks the parent to consent again when the
   app changes significantly. A change in age rating counts as significant under Texas law; the StoreKit `ageRatingCode`
   property detects one. **Code:** not used yet. In phase 2, opening a gated feature to teens is a significant change.
4. **Age rating questionnaire.** The App Store Connect age rating must stay current. Apple introduced the new 13+ / 16+ /
   18+ ratings. **Action (owner):** while teen access is off, keep the questionnaire answers consistent with an 18+
   audience, and redo them before phase 2.

**Legal status (needs re-checking):** on 2025-12-23 Apple said a district court injunction had suspended enforcement of
SB 2420, and paused its Texas-specific plans. Later press (June 2026) reported Apple bringing the Texas age verification
back with an effective date of 4 June 2026. This lane could not open that source, so the current status is **unverified**.
Utah and Louisiana laws also take effect in 2026. The Declared Age Range API is available worldwide on iOS 26+.

**Unverified: Declared Age Range on the China storefront.** Assume it is not available or not age-assured there. CN uses
the birth-date path (`declaredAgeGates == [18]` for CN, plus the L15 birth-date form).

Sources: https://developer.apple.com/news/?id=btkirlj8 · https://developer.apple.com/news/?id=2ezb6jhj ·
https://developer.apple.com/news/?id=8jzbigf4 · https://developer.apple.com/documentation/declaredagerange/

## Phase-2 follow-ups (not in this PR)

- An account read for `age_band` / `adult_from` (app) and a write route (backend: `updateAgeRecord` with owner check).
- `viewerBand` from the account instead of `.unknown` once teen access is on.
- L15 `L15AgeBand` still hard-codes 14 (the CN flow). Switch it to `CheinAgeGate` when the US teen flow exists.
- L15 `L15MinorRules` row 下单付款不需要授权 contradicts the paidOrders gate (CN guardian consent). It only shows while the
  guardian flow is open, so change it with phase 2.
- The DM gate currently sits on every DM start (app profile action, backend `/api/im/start`). Narrow it to
  non-connections when the connection check is wired.
- Enforce the CN time policy. Handle consent revocation and significant changes (Texas).
- Legal text: `handoff/AGE-POLICY-PHASE2-LEGAL-DRAFT.md` (not shipping).
