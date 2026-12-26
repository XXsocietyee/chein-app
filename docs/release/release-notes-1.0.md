# Release notes: Chein 1.0

Draft for TestFlight "What to Test" and the App Store "What's New". Not submitted. Voice per `ux-strategy.md` §4.6.

The app is named Chein (`INFOPLIST_KEY_CFBundleDisplayName`). Tree version is `1.0.0` (`Config/Base.xcconfig`); the build number is raised for each upload (`testflight-upload-checklist.md` step 2).

## What's New (App Store)

en-US:

```text
First release. Hold Go, walk, and light up the city. Collect stamps and badges, keep them in your passport, join clubs, and open your tickets at the door.
```

zh-Hans:

```text
首个版本。按住「走起」，走一走，点亮这座城。盖章、集徽章，收进护照；加入俱乐部；到场出示门票。
```

## TestFlight: what to test

The current text for the next build is in `testflight-notes.md`.

## Known limits in 1.0

- Payouts and withdrawals are off. There is no way to withdraw money in this version.
- No in-app purchases, virtual goods or payment of any kind (`Core/ReleaseCommerce.swift`, `v1NoPurchase`).
- Password sign-in is not part of the release build.
- One app for China and the US on the same production service; the market comes from the account at run time, China when unknown (`tools/check_release_preflight.py`, `Config/Release.xcconfig`).
- Unknown values show "—", not 0.

## Owner to provide

- Build number for each upload (the version is `1.0.0`)
- Support and privacy URLs: OWNER-TO-PROVIDE (see `app-store-pack.md` §2)

## Not verified

Nothing here was run in an archived build. Feature names match the voice table; the owner confirms each against the final archive.
