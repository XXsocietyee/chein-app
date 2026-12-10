# fastlane metadata — Chein 1.0.0

Store text for `fastlane deliver` in `metadata/en-US` and `metadata/zh-Hans`, plus App Review information in `metadata/review_information`. There is no Fastfile or Deliverfile yet; run deliver with `--metadata_path fastlane/metadata --skip_binary_upload --skip_screenshots` (screenshots: `docs/release/screenshot-plan-20261210.md`).

Copy is written to match the **Release build as configured on `parity/g11-integrated`**. Related docs: `docs/release/app-privacy-20261210.md` (App Privacy answers), `docs/release/screenshot-plan-20261210.md`.

## Field limits (checked)

| Field | Limit | en-US | zh-Hans |
|---|---|---|---|
| name | 30 | 5 | 2 |
| subtitle | 30 | 28 | 11 |
| keywords | 100 | 95 | 58 |
| promotional_text | 170 | 129 | 40 |
| description | 4000 | ~1600 | ~520 |
| release_notes | 4000 | ~180 | ~60 |

Keywords don't repeat the name or subtitle words.

## Owner TODO before `deliver`

Files that still say `TODO(owner)` will be rejected by App Store Connect, which is on purpose: no value is invented.

1. `support_url.txt`, `privacy_url.txt` (both locales): no hosted support page or privacy policy exists in the repo. Host them on `https://www.chengyinhub.com` and paste the HTTPS URLs. `marketing_url.txt` uses `https://www.chengyinhub.com`, the only public site in the repo.
2. `review_information/*`: contact name, phone, email; `demo_user` / `demo_password` are the server's `APP_REVIEW_PHONE` / `APP_REVIEW_CODE`. Prefer entering them in App Store Connect or via env, not in git. The demo account must already own one city orienteering route (the notes send the reviewer to it).
3. `review_information/notes.txt` has one `[OWNER: …]` line about background **audio**: `storyNarration()` still has no caller, so either wire narration and describe the path, or remove `audio` from `UIBackgroundModes` (Config/Info.plist). Delete the bracket line either way.
4. **City Monopoly is off in Release** (`QUESTIFY_CITY_GAME_REGION` empty, `Config/Base.xcconfig:36-38`), but its button still shows under Roam › Map › City Monopoly and opens "City Monopoly is not open in this build." A reviewer may call that incomplete (Guideline 2.1). Either hide the button in Release or set a reviewed region. The store copy therefore does **not** mention City Monopoly.
5. Copyright line and age rating are not in these files (see `docs/release/app-store-pack.md` §2–3; the seller name differs between docs — confirm it).

## If City Monopoly is turned on for Release

Swap these in (and screenshot shot 4 per the plan):

- description, after the City Fog bullet, and change the heading to "THREE WAYS TO PLAY THE CITY" / 「三种玩法，玩转城市」:
  - en: `• City Monopoly: claim places you visit, roll the dice, upgrade your deeds and defend them from other players.`
  - zh: `• 城市大富翁：占下你走到的地点，掷骰子、升级地契，守住它们不被别人抢走。`
- promotional_text:
  - en: `Lift the City Fog, claim streets in City Monopoly, or race your friends in city orienteering. Pick a story, step outside, and let the city play back.` (149)
  - zh: `拨开城市迷雾，在城市大富翁里占下街区，或和朋友来一场城市定向。挑一个故事，出门走走，让城市陪你玩。`
- keywords: add `monopoly` (en, replace `walking`) and `大富翁` (zh).
- review notes: add the path Roam tab › "Map" › "City Monopoly", and how a claim works on site.
