# Launch prep — make swift/cheinui-only shippable today (owner 2026-12-17: "I'd like us to be able to launch today")

Worktree: this folder, branch `native/launch-1217` (from swift/cheinui-only baf25117e). Commit here; don't push.
Read first: `docs/release/LAUNCH-STATUS.md`, `docs/release/launch-readiness.md`, `docs/release/TESTFLIGHT.md`,
`docs/release-readiness-checklist.md`, `docs/release/app-review-notes.md`. They were written for an older tree
(parity/g2-launch); re-check every item against THIS tree (CheinUI app: `CheinUI/`, `App/`, `Config/`).

## Do
1. **Release build compiles.** Build the Release configuration for the simulator and fix every error/warning that
   blocks it. Builds: ONLY via `/usr/bin/lockf -k /Volumes/iOS_Dev_Drive/chein-build/.build.lock` around xcodebuild
   (one build at a time on this Mac), DerivedData `/Volumes/iOS_Dev_Drive/chein-build/dd-launch`, pass
   `'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox'`, `VALIDATE_CAS_EXEC=/usr/bin/true`. See `../xb.sh` for the flags.
   Also try `tools/archive_unsigned.py` (or an unsigned `xcodebuild archive ... CODE_SIGNING_ALLOWED=NO`) and record the result.
2. **Smoke run** the Debug build on simulator `B9EDBC65-4D27-40CB-9521-A41ED05EAE35` (W2): launch, every tab, the main
   push pages from each tab, sign-in screen, settings, account deletion entry. Fix crashes, blank screens, placeholder
   text (TODO/lorem/xxx/测试), debug-only UI visible in Release, English leaking into zh-Hans. Screenshot evidence to
   `docs/release/launch-1217/`.
3. **Review blockers you can fix in code** (re-verify each): background modes that nothing uses (2.5.4), report entry
   on UGC, account deletion path, purpose strings, privacy manifest vs real data use, ATS, `ITSAppUsesNonExemptEncryption`,
   version/build number (bump build), app icon present at all sizes, launch screen, no all-access pass products
   (通行证/通票 — owner removed them), no UI sounds.
4. Don't change page designs: the roam / club / my-published / wallet pages are being re-copied from the mini-program in
   other lanes; don't touch `CheinUI/Sources/**` view layout except to fix crashes or Release-only breakage.
5. Never touch production data, never upload to App Store Connect, never change signing team settings.

## Report
Rewrite `docs/release/LAUNCH-STATUS.md` for this tree: fixed today (commits), still blocked in code, and an
**owner checklist** of what only the owner can do (signing / team / App Store Connect app record / upload, WeChat AppID +
Pay merchant + OpenSDK, ICP 备案, age rating, review notes decisions, legal texts), each with the exact step.
