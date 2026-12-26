# Release notes (en-US)

Version in the tree: `1.0.0` (`Config/Base.xcconfig`); the build number is raised for each upload
(`testflight-upload-checklist.md` step 2). Not submitted. What's New draft for App Store Connect.

```text
First release. Hold Go, walk, and light up the city. Collect stamps and badges, keep them in your passport, join clubs, and open your tickets at the door.

Location is precise and is not used to track you. During a roam walk you start, your route keeps recording in the background, and iOS shows the location indicator until you pause or finish.

This version does not take payment of any kind, does not sell a digital good, and does not offer password sign-in. A demo account is —.
```

Support URL, privacy-policy URL, and a review password are —.

Checked 2026-12-26 against `ui/batch-1222-b34`: background location `Config/Info.plist` `UIBackgroundModes` and the
location text in `Config/Base.xcconfig`; no payment `Core/ReleaseCommerce.swift` (`v1NoPurchase`); no password
sign-in in Release `App/LoginView.swift`.
