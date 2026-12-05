# Cloud lanes 2026-12-05: common brief (iOS app)

You are one of six cloud agents working in parallel on Chein / 城瘾, a city-exploration quest game: home discovery, a fog-of-war roam map, in-play mini-games, clubs, activities, profile. This repo is the iOS SwiftUI app (`XXsocietyee/chein-app`). The WeChat mini-program (`XXsocietyee/chengyin`, folder `chengyinhub-xcx/`) is the mature product and the behavioural reference.

The owner's goal is Apple Design Award level. The last audit (2026-11-28) scored the app 2.5 to 3 out of 5 on every lens and called the screens "forms and lists, not crafted objects". The finding behind these lanes: most of what the app needs is already written and is not connected to a screen, and the reward moments are flat.

A coordinator session on the owner's Mac reviews, builds and integrates your branch. You cannot ask questions during the run. Make the best decision and record every judgement call in the pull request description.

## Base branch and git rules

- Base: `parity/g11-integrated`. Run `git fetch origin parity/g11-integrated` and branch from `origin/parity/g11-integrated`. Do not base on `main`; it is thousands of commits behind.
- Branch name: given in your lane brief (`feature/cloud-1205-<lane>`).
- Push your branch and open a DRAFT pull request against `parity/g11-integrated`. Title style: `[cloud-1205-<lane>] <what it does>`.
- Never merge. Never push to `parity/g11-integrated` or `main`. Never force-push a branch you did not create. No secrets.
- That base branch receives pushes every day. Keep the diff surgical so it rebases cleanly: no drive-by reformatting, no renames, no unrelated cleanup.
- If you cannot push or open a PR, say exactly what failed and leave the work committed.

## You cannot compile

There is no Xcode or macOS in your container, and SwiftUI does not build on Linux. This is the main risk of your lane. Earlier lanes on this repo shipped code that never compiled.

- Read the definition of every type, modifier and initializer you call before you call it. Copy existing call sites; do not invent signatures.
- Prefer editing existing files. `Questify.xcodeproj` lists files explicitly (no synchronized folders): a new `.swift` file is not compiled unless it is added to `project.pbxproj` in every place a sibling file appears (file reference, group, Sources build phase for the right target). If you add a file, add it there by mirroring a sibling exactly, and say so in the PR.
- Deployment target is iOS 17. Guard iOS 18+ API with `if #available`.
- If a Swift toolchain is available or quick to install, run `swiftc -parse` on every file you changed to catch syntax errors, and say whether you did.
- The coordinator will run the iOS build on your branch afterwards. List in the PR the 5 places most likely to fail to compile, so they are checked first.

## Checks you can run

- The repo has Python lint scripts under `tools/` (`check_*.py`, design lint with `tools/design_lint_baseline.json`, a motion lint that forbids raw animation curves outside `App/DesignSystem`, an accessibility lint with `tools/a11y_lint_baseline.txt`). Find the ones relevant to your change, run them, and do not let any baseline grow.
- Strings: the app ships English and Simplified Chinese through String Catalogs. Any new user-facing string needs both languages, added the way the repo does it (see the `tools/add_*_localizations.py` scripts). Prefer reusing existing keys.
- Unit tests live in `Tests/AppUnitTests` and `Tests/CoreTests`. Add or adjust tests for logic you add (for example queue dedupe), following the nearest existing test. You cannot run them; say so.

## The design system you must use

- Read `docs/parity-g11/motion.md` and `docs/parity-g11/ds-core.md` first.
- Motion tokens: `CYMotion.press`, `.snappy`, `.smooth`, `.morph`, `.enter`, `.exit`, `.celebrate`, plus `CYMotion.Stagger`, applied with `.cyMotion(...)` or `CYMotion.animate(...)`. Tokens carry their own Reduce Motion fallback. Pages use only tokens: no raw `.spring(...)`, `.easeInOut(...)` or `withAnimation(.linear...)` outside `App/DesignSystem`.
- Reduce Motion: use the `@QuestifyReduceMotion` wrapper (system setting plus the in-app setting), not the raw environment value.
- Haptics: use the named helpers (`cyHaptic`, `CYHaptic`, `CYHaptics`), not raw `.sensoryFeedback` or UIKit generators, so the in-app haptics switch works.
- Components: text through `cyText`, sheets through `cySheet`, loading through `CYSkeleton`, empty states through `CYEmptyState`, images through `CYAsyncImage`. Do not hand-roll what the kit has.
- Player screens are dark. Layered surfaces (#000 / #111 / #1C1C1E), continuous corners, 8 pt grid, 44 pt targets, Dynamic Type through the largest accessibility size, VoiceOver labels on every control.

## The owner's standing design rules

Earlier work was rejected for breaking these. Follow them exactly.

1. Motion is physics: springs that start from the finger's velocity and can be interrupted by a new touch. No keyframe fakery.
2. Do not add confetti, particle bursts or dissolve effects. Where an existing component already has one, do not make it bigger; prefer the object itself moving with a spring.
3. Restraint. One hero moment per flow, large type, real art, one primary action per screen. Do not stack effects. Cut taglines, helper text and secondary labels.
4. No UI sound effects (decided 2026-12-05). Haptics carry feedback: light, once per completed action, never during a drag.
5. In play and story UI every action is a tappable button; never require a swipe. Popups are centred with no outline or border.
6. If a result needs an art asset (illustration, per-badge art, a render), say so in the PR. Do not fake art with SwiftUI primitives or SF Symbols standing in for real art.
7. Follow the named reference closely, not "inspired by".
8. Entrances may overshoot, exits never. One bounce only. The bigger the surface, the smaller the overshoot. No rebound on payment, destructive or error states.
9. Fog-of-war roam and City Monopoly are two separate games. Never mix them.
10. Honest states: unknown values show a dash, never a fake zero. No dark patterns.

Shared spring strengths across app and mini-program, mass 1: soft = stiffness 260, damping 26 (about 2% overshoot, large surfaces); standard = 400, 30 (about 5%, controls); bouncy = 300, 20 (about 10%, small things). Map these onto the existing `CYMotion` tokens; do not add a parallel token set.

## Out of scope for every lane

- Purchases, payouts and merchant screens (switched off for v1: `ReleaseCommerce.v1NoPurchase`, `PlayerLaunch.merchantCenterEnabled`).
- City Monopoly (`App/CityKit`).
- Backend contracts, route firewalls, write leases.
- Files another lane owns (see "Lanes" below). If you must touch one, keep it to the minimum and call it out.

## Lanes running in parallel

| Lane | Owns |
| --- | --- |
| `reward-moments` | Celebration queue, badge unlock, check-in and stamp, roam finish and settlement moments |
| `onboarding` | First-launch onboarding and permission primers |
| `page-motion` | Skeleton shimmer and content swap, staggered page entrances, hero zoom on lists, activity detail arrival |
| `mp-effects` | Mini-program effect parity: hold-to-end, topic story fan, route progress, fragment fly, dot-matrix QR |

## Final message and PR description

State: the branch and PR link; what changed, screen by screen; what you verified and how; what you could not verify (compilation, rendering); the 5 most likely compile failures; every judgement call; art assets that are needed; and what the reviewer should look at first on a device, with the exact navigation path to reach each screen.

Background, optional: the full plan is a Claude Doc at https://claude.ai/artifact/SoLweqxgeo9PEP4a11EMRe. If you have Claude Docs tools you may read it. These briefs are sufficient without it.
