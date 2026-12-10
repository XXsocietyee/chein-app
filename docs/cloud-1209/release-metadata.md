# Lane release-metadata (cloud-1209, wave 5) — plan step F7
Prepare App Store / TestFlight metadata for the player app in zh-Hans and en-US, ready for upload with fastlane deliver:
- `fastlane/metadata/{zh-Hans,en-US}/`: name (≤30), subtitle (≤30), description, keywords (≤100 chars), promotional_text, release_notes, support_url / marketing_url / privacy_url (use the existing chengyinhub.com URLs found in the repo; leave a TODO where none exists), plus `fastlane/metadata/review_information/` notes for App Review (demo account placeholders, how to reach City Fog / City Monopoly / city orienteering without a real city walk — use the design-fixture or demo-route facts from the repo).
- Check every `NS*UsageDescription` in InfoPlist catalogs has zh-Hans + en and explains the player benefit (location, camera, photos, motion, notifications, calendar).
- `docs/release/app-privacy-20261210.md`: the App Privacy (nutrition label) answers derived from PrivacyInfo.xcprivacy and the code (data collected, linked, tracking off).
- `docs/release/screenshot-plan-20261210.md`: 6.9" and 6.1" screenshot list per language, each mapped to a design fixture name (`--design-fixture …`).
Tone per TRANSLATION.md. Branch `cloud/1209-release-metadata` from origin/parity/g11-integrated, draft PR. Never merge.
