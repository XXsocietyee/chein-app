# 城印 Chein: what stands between the app and an Apple Design Award

*Prepared 2026-12-11. Audit target: the HTML player prototype (`app/proto`, 183 pages; see `overview/scan.json`). Evidence:*
- *the contact sheets in `/tmp/claude-501/shots` (qa0–2, z0/z1, p, g, v, row4, en);*
- *two new sheets in this folder:*
  - *`shots-gameplay.jpg`: city-fog, play-session, orienteering, monopoly, xmas-hunt, roam-session;*
  - *`shots-collect-tickets.jpg`: p3-stamp-album, p3-badge-3d, poi-challenge, ticket-detail, journey-report, free-explore.*

**The short version.** The prototype is broad. It covers almost every mini-program feature and draws it competently in dark iOS 26 glass. But ADA winners are judged on *depth*: one idea executed with unusual craft, and woven into the platform (Live Activities, widgets, haptics, Watch, accessibility).

Today Chein looks like a well-made port of a mini-program. To compete, it needs three things:
1. **Own one signature moment.** The seal (印) landing when you arrive is the obvious candidate, and the product's name already promises it.
2. **Make the city itself the hero.** That means real maps and real fog, not abstract grids.
3. **Reach an accessibility and platform-integration baseline.** The last four years of winners make this table stakes.

---

## (a) What the Apple Design Awards reward

Since 2023 the ADAs have had six categories. Each gives one app winner and one game winner, chosen from 36 finalists (2024 also had a Spatial Computing category). Apple's own definitions, from [developer.apple.com/design/awards](https://developer.apple.com/design/awards/):

| Category | Apple's definition | What that means in practice (from winner write-ups) |
|---|---|---|
| **Delight and Fun** | Experiences that are "memorable, engaging, and satisfying", enhanced by Apple technologies | Personality and charm:<br>- grug's hand-drawn neolithic voice (2026)<br>- Duolingo's quests and leaderboards (2023)<br>- Bears Gratitude's warmth (2024)<br>- Denim's (2025 finalist) custom haptics and SwiftUI animation |
| **Inclusivity** | "A great experience for all by reflecting a variety of backgrounds, abilities, and languages" | Full VoiceOver, Dynamic Type, Increase Contrast and Differentiate Without Color:<br>- Guitar Wiz 2026<br>- Art of Fauna 2025<br>- Universe 2023, which supports 17+ languages<br>- puffies. adds Reduce Motion and high-contrast modes<br>- oko (2024) uses haptic and audio signals for blind pedestrians |
| **Innovation** | "State-of-the-art" experiences that use Apple technologies in a "novel" way that sets them apart in their genre | A novel core mechanic:<br>- Blue Prince builds the map as you explore (2026)<br>- SwingVision uses the camera and Neural Engine<br>- MARVEL SNAP's "snap" mechanic |
| **Interaction** | "Intuitive interfaces and effortless controls that are perfectly tailored to their platform" | Platform-native controls and system surfaces:<br>- Flighty: Live Activities and Dynamic Island (2023)<br>- Moonlitt: "best-in-class Liquid Glass integration" and "easy onboarding" (2026)<br>- Crouton: cooking-mode clarity (2024)<br>- Mela (2025 finalist): Dynamic Island timers |
| **Social Impact** | Apps that "improve lives in a meaningful way and shine a light on crucial issues" | Real-world benefit, told with clarity and reliability:<br>- Watch Duty (2025)<br>- Gentler Streak's non-pushy tone (2024) |
| **Visuals and Graphics** | "Stunning imagery, skillfully drawn interfaces, and high-quality animations with a distinctive and cohesive theme" | One cohesive theme carried everywhere:<br>- Tide Guide: aquatic theme, sky-matched palette, custom chart animations, Liquid Glass (2026)<br>- Any Distance: animated 3D route maps, AR, share cards (2023)<br>- Rooms: 8-bit world plus sound (2024) |

**Patterns across the 2023–2026 winners.** These are synthesised from the write-ups below.
1. **One cohesive theme, applied to every surface**: icon, widgets, Live Activity, share card and empty states.
2. **System integration as craft, not checklist.** Flighty's Dynamic Island *borrows airport signage*. Tide Guide's palette *follows the sky*.
3. **Accessibility is named explicitly in the citations** in 2023, 2024, 2025 and 2026. Since 2025 the App Store also shows [Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels): VoiceOver, Voice Control, Larger Text, Dark Interface, Differentiate Without Color, Sufficient Contrast, Reduced Motion, Captions and Audio Descriptions. These labels make gaps public.
4. **"Boringly obvious" interaction.** In Ryan Jones's words about Flighty: "We want Flighty to work so well that it feels almost boringly obvious."
5. **Shareable output that looks better than a screenshot.** Any Distance's cards and 3D routes are the precedent.

**Apple guidance this app must honour:**

- **Liquid Glass ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials))**
  - Liquid Glass is "a distinct functional layer for controls and navigation… that floats above the content layer".
  - "**Don't use Liquid Glass in the content layer**." "**Use Liquid Glass effects sparingly**… Limit these effects to the most important functional elements."
  - Use the clear variant only over rich media, with a 35% dimming layer if the content behind it is bright.
  - Apple reportedly revised Liquid Glass for iOS 27 at WWDC 2026 ([Wikipedia](https://en.wikipedia.org/wiki/Liquid_Glass)). Build on system components so the app inherits that revision for free.
- **Accessibility ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))**
  - Let text enlarge "by at least 200 percent".
  - Contrast of 4.5:1 (WCAG AA), or a higher-contrast scheme under Increase Contrast.
  - "Convey information with more than color alone."
  - Touch targets of 44×44 pt.
  - Under Reduce Motion, reduce "automatic and repetitive animations, including zooming, scaling, and peripheral motion". The guidance says *reduce*, not delete.
- **Haptics ([HIG: Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics))**
  - Use system patterns "according to their documented meanings".
  - Keep a consistent cause-and-effect relationship.
  - Prefer short haptics for discrete events.
  - Make haptics optional.
- **Live Activities ([HIG: Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities))**
  - Support the compact, minimal, expanded and Lock Screen presentations.
  - The minimal presentation must fit a 28 pt circle.
  - Keep margins concentric, and don't draw content to the edge of the Dynamic Island.
- **Maps ([HIG: Maps](https://developer.apple.com/design/human-interface-guidelines/maps))**
  - Cluster overlapping points of interest.
  - Give annotations the app's style.
  - Keep custom controls in contrast with the map.

---

## (b) The winners most comparable to Chein, and what made each one win

Pokémon GO is often cited as the reference for this genre, but it **has not won an ADA**. Below are the verified winners closest to Chein's mix of walking, maps, collecting, social and tickets.

| App (year, category) | Why it's comparable | Craft details that won it | Lesson for Chein |
|---|---|---|---|
| **Any Distance** (2023, Visuals and Graphics) ([Behind the Design](https://developer.apple.com/news/?id=uiiopcl8); [open-source notes](https://www.spottedinprod.com/blog/any-distance-goes-open-source)) | You walk, a route is drawn, and you share it with friends | - Animated 3D route maps (SceneKit) and AR route playback<br>- Route lines animated frame by frame on MapKit (`strokeEnd` driven by `CADisplayLink`)<br>- Share cards that mix photos and stats<br>- Collectible medals<br>- **Route clipping on by default** (start and end trimmed for privacy)<br>- Data lives in HealthKit<br>- Apple Watch app | Chein's `journey-report` and `roam-record` are plain stat lists. The finish of every walk should be an animated route replay plus a privacy-safe share card. |
| **Flighty** (2023, Interaction) ([Behind the Design](https://developer.apple.com/news/?id=970ncww4); [Spotlight on the Dynamic Island](https://developer.apple.com/news/?id=mis6swzt)) | A live, location-bound journey with stages | - The Dynamic Island changes role with the journey stage: a departure board before the gate, then a circular progress chart in flight<br>- A visual language taken from airport signage<br>- Lock and Home Screen widgets<br>- "Boringly obvious" information up front | An active roam or chapter run is exactly a Flighty-style journey. Put the next stop, distance and city % in the Dynamic Island, and let its role change between "walking to", "arrived" and "solve the riddle". |
| **Tide Guide** (2026 V&G winner; 2026 and 2023 Interaction finalist) ([Newsroom](https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/); [tideguide.com](https://tideguide.com/)) | Location-based, glanceable, uses time of day | - Full-screen charts "filled with custom animations"<br>- **A palette that matches the sky**<br>- A cohesive aquatic theme<br>- Liquid Glass integration<br>- A large set of configurable widgets and a Live Activity | Chein's themes (夜行, 圣诞, 城市定向) already exist as config. Drive the map tint, glass tint and widget art from the real time of day and weather in the player's city. |
| **Moonlitt** (2026, Interaction) ([Newsroom](https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/); [press kit](https://www.flippinghues.com/moonlitt/press-kit/apple-design-awards-2026-winner)) | A single-purpose dark app with a sky or map theme and rich glass | - "Best-in-class Liquid Glass integration"<br>- Easy onboarding<br>- Broad platform support | Glass should sit only on controls, over a beautiful content layer (the city), never stacked. Onboarding should reach first value in under a minute. |
| **Duolingo** (2023, Delight and Fun) ([2023 winners](https://developer.apple.com/design/awards/2023/)) | Streaks, quests, leaderboards, and characters with personality | - Quests, friend challenges and leagues, wrapped in a strong character voice<br>- Celebratory, juicy feedback | Chein has 声望, badges and leaderboards, but no daily reason to come back and no character voice. The 猫 / 一猫三主 companion could be that voice. |
| **Blue Prince** (2026, Innovation game) and **Rooms** (2024, V&G) ([2026 winners](https://developer.apple.com/design/awards/); [Rooms article](https://developer.apple.com/news/?id=sqd5xv4n)) | Exploration that reveals a world as you go (fog) and user-made spaces (themes/templates) | - Blue Prince builds the map as you explore, with environmental storytelling in notes and pictures<br>- Rooms: one nostalgic style applied everywhere, "from 4-year-olds to their grandparents" | City Fog / Mist is Chein's Blue Prince: the city reveals itself as you walk. The 老建筑年份线索 chapters are environmental storytelling. The theme editor is Chein's Rooms, so keep it playful rather than form-like. |

Two more data points sit on the edges: Lumy (2025 Delight finalist), with its widgets, Live Activities and Watch sync, and Watch Duty (2025 Social Impact), which won on map reliability under stress. Both show that **sky- and map-centric apps keep getting recognised when the system surfaces are first-class**.

---

## (c) Where the prototype stands, category by category

Ratings: ● strong, ◐ partial, ○ weak or absent. ADA level means ● in at least two categories and nothing at ○ on accessibility.

### Visuals and Graphics: ◐

**Strengths**
- The art direction of the illustrated covers (night alleys, xiaolongbao, the bridge at dusk) is warm and consistent. See `home`, `clubs`, `template`, `club-detail`, and `xmas-intro` (z0 #6).
- The perforated postage stamps in `p3-stamp-album` are the most characterful asset in the app.
- The chapter card stack on the topic-preview / chapter page (第一章 · 门牌上的年份) is a good start on "story as object".

**Weaknesses**
1. **The city is never the hero.** The maps are abstract navy grids with generic pins:
   - `roam` (qa0 #6)
   - `roam-session`, `orienteering`, `xmas-hunt`, `monopoly` (shots-gameplay #3–6)

   `city-fog` (shots-gameplay #1) shows *no fog at all*, just "1.7%" and three progress bars, even though fog is the game.
2. **Too much glass.** Glass appears in the content layer, stacked three deep: tab bar plus floating 继续游戏 mini-player plus avatar orb. On `home`, `clubs`, `post-feed`, `template`, `roam`, `club-detail` and `me` (qa0, z1, row4), the mini-player covers list content and on `me` collides with the tab bar (z1 #3). This breaks "don't use Liquid Glass in the content layer" and "use sparingly".
3. **Generic chrome.** Two elements read as default rather than designed:
   - the white pill CTAs (保存, 开始创建, 开始入驻)
   - the big green 出发 button on `city-fog`
4. **`p3-badge-3d` is a flat gold coin with one character** (shots-collect #2). The page is named "3D", so the badge should earn the name.
5. **Route cards on `roam` are harsh.** The opaque white and green NO.01 cards fight the dark glass.

### Interaction: ◐

**Strengths**
- The native iOS 26 vocabulary is in place: segmented controls, inset-grouped lists, sheets with grabbers, action sheets, island toasts and a lens tab bar (`proto.js`).
- Every element is wired, and the states are rich: offline, under review and others, 5–9 states per page.
- `ticket-detail` is genuinely good. It has a rotating dynamic QR code, a 调亮屏幕 brightness button, a 横屏出示 landscape view and a 钱包 button (shots-collect #4).
- The motion study (`motion-study/SPEC.md`) is excellent groundwork.

**Weaknesses**
1. **Navigation sprawl.** There are 183 pages across 25 areas, with about seven top-level destinations: 首页·漫游·俱乐部·帖文 plus the avatar menu with 频道·发布·我的. There are also duplicate ids: `badges`/`p3-badge-wall`, `badge-3d`/`p3-badge-3d`, `friend-profile`/`user-profile`. Judges reward focus.
2. **Arrival is a timer.** Check-in in `play-session` and `xmas-hunt` is simulated (`xmas.js:79`). There is no distance or accuracy pill and no too-far state (FEATURE-GAPS §1.3).
3. **The motion items not yet copied** in SPEC §"NOT copied" are all unbuilt: lens proportions, button-to-menu morph, card zoom jelly, sequenced sheets, scroll-edge fade mask. So is interruptibility, because CSS keyframes can't be grabbed mid-flight.
4. **Reduce Motion is a global kill switch** (`proto.css:307`, every duration set to 0.01 ms). Apple asks for *reduced* motion such as cross-fades, not none.
5. **Onboarding is unclear.** `login` exists, but I found no first-run that gets a new player to a first stamp. Location-permission priming appears only as an error state (`no-permission`).

### Delight and Fun: ◐

**Strengths**
- The content has real charm: 今天的信 riddles, 一猫三主, the 圣诞寻树 story.
- City Monopoly has a working HUD (声望, 2/9, Lv2, 1/2 机会).
- There are small celebratory keyframes: `heart`, `burst`, `landBounce`.

**Weaknesses**
1. **No owned moment.** The app is literally named "City Seal", yet arriving and stamping is a dialog plus a toast. Nothing makes you *feel* that you stamped the city.
2. **The end-of-run screen is an accounting sheet.** `journey-report` (shots-collect #5) lists 名次, 提示扣减 and 主题背包 with 结算/分享 pills.
3. **No streak, daily quest or companion voice.** FEATURE-GAPS §1.4 confirms there is no streak and no daily tasks.
4. **No sound.** This is an owner decision, so delight must come from haptics and motion. Today neither exists in a form the player can feel.

### Inclusivity: ○ → ◐ (the biggest risk)

**Strengths**
- 615 `aria-label`s are present.
- Tabs use `role="tab"`, and toggles set `aria-pressed`.
- There is a zh-Hans/EN switch.

**Weaknesses**
1. **Fixed pixel type everywhere.** `proto.css` sets 12–13 px text in 16 rules, and many secondary labels sit on photos, for example the member counts on `clubs` cards. Nothing tests Dynamic Type or AX sizes. Grey-on-photo captions will fail 4.5:1 contrast.
2. **Colour-only states.** Several states rely on colour alone:
   - presence dots (green or grey)
   - 营业中 / 即将打烊 dots on `free-explore`
   - the monopoly ownership rings
   - the red required-field asterisks on the theme editor (`template-editor`, qa2 #1)
3. **Maps and games aren't usable with VoiceOver.** Map pins, fog cells and monopoly tiles are SVG with no accessible list alternative.
4. **The EN locale leaks Chinese and breaks layout** (en.jpg):
   - "3近期团"
   - "4Event"
   - "DOOR PLATE上'S YR PORTIONS"
   - "Holy" as a server initial
   - a home text list that clips "My tickets" under the mini-player

   Judges notice this kind of thing immediately.

### Innovation: ◐ on paper, ○ as shipped

- **The ideas are innovative:**
  - Mist v2's glow, lamps and 7 m/s no-pickup rule
  - the face-down "三十秒留白" ritual
  - tilt-to-flip chapters
  - an AI shop NPC
  - City Monopoly on real streets with visitor tolls
- **The prototype simulates all of them, and some are missing** (FEATURE-GAPS §1.3–1.4: kits 25 of 47; no compass, accelerometer or microphone).
- **Innovation is judged on the shipped native experience.** That means CoreLocation, Core Motion, Metal shaders and on-device ML.

### Social Impact: ◐ (an under-told story)

- **Chein has a real impact narrative:**
  - getting people walking
  - sending foot traffic to small local merchants (自由探索: six neighbourhood shops, one card)
  - urban-heritage storytelling (老建筑年份线索)
  - clubs that meet offline
- **Nothing in the UI frames this as impact.** Merchants appear as coupons. There's no "you supported 4 independent shops this month" and no heritage credit.
- **Safety and privacy for a location-social app are thin:**
  - nearby presence is absent
  - there's no route clipping
  - there's no visible location-sharing control on the map

---

## (d) Top 20 improvements, ranked by impact on ADA-level quality

Columns: **HTML** means it can be shown in the prototype now. **Native** means it is only possible in the SwiftUI app.

### 1. Signature moment: "落印" (the seal lands) on every check-in
- **What.** On arrival, the station card morphs (matched geometry) into a seal. The player **presses and holds** the seal for 600 ms. A ring fills, then the seal stamps down with:
  - scale 1.08 → 0.94 → 1.0 (spring response 0.32 s, damping 0.62)
  - ink spreading outward over 320 ms (a radial mask with a slightly rough edge)
  - paper grain

  The new stamp then flies into the passport icon in the tab bar (380 ms) and the passport badge bumps.
- **Haptics.**
  - A `.sensoryFeedback(.increase)` tick at 25/50/75% of the hold.
  - On impact: `UIImpactFeedbackGenerator(style: .heavy)`, intensity 1.0, plus a `UINotificationFeedbackGenerator.success` 120 ms later.
  - The full sequence is a Core Haptics pattern: transient (sharpness 0.8) plus a 0.15 s continuous decay.
- **Where.** `play-session` arrival, `poi-challenge` medal, `roam-session` check-in, `city-stamp`, `xmas-hunt` tree. Each stamp's design comes from the theme config (seal shape, ink colour, the city's 篆 glyph).
- **Why.** It turns the app's name into its feel. This is the Delight and Fun bar.
- **Build.**
  - **HTML:** the morph, hold ring, ink mask and fly-to-passport.
  - **Native:** Core Haptics, plus a Metal ink-bleed shader via `layerEffect`.
- **Reduce Motion.** A cross-fade to the inked seal, with haptics kept.

### 2. Make the fog real, and make the city the content layer
- **What.**
  - Replace the abstract navy grids with a real map: MapKit with a custom dark style. MapKit in mainland China uses AutoNavi data; the current prototype pipeline uses OSM tiles.
  - Add a **mist layer drawn by a shader**: undiscovered geohash-7 cells stay foggy, while walked bands within 20 m are clear and glow out to 170 m with soft noise edges.
  - As you walk, the fog peels back in real time (a 0.6 s dissolve per cell). Lamps light with a bloom pulse.
  - `city-fog` must *open on the fog map*, with the "1.7%" overlaid as a glass HUD rather than replacing the map.
- **Where.** `city-fog`, `roam`, `roam-session`, `roam-map`, `roam-passport`, `monopoly` (tilted 3D camera, per the owner's v9 direction).
- **Why.** Visuals and Graphics plus Innovation. This is Chein's Blue Prince: the world reveals itself through play.
- **Build.**
  - **HTML:** an SVG/canvas mask over the OSM tiles to show the look.
  - **Native:** a SwiftUI `Map` with a `MapPolygon` mask, or an `MKOverlayRenderer` backed by Metal; geohash tiling; a reveal batch to `/api/roam/reveal`.

### 3. Live Activity and Dynamic Island for an active roam or chapter run
- **What.** One Live Activity per active run. Its content changes with the stage, Flighty-style:

  | Presentation | Walking to a stop | Arrived | Puzzle |
  |---|---|---|---|
  | Compact leading | Arrow glyph pointing to the next stop (rotates with heading) | Seal glyph | ? glyph |
  | Compact trailing | "320 m" | | "2/3" |
  | Minimal (28 pt circle) | City % ring | | |

  - **Expanded:** next stop name and chapter, ETA, a 3-dot progress bar, and buttons for 暂停 and 提示 (App Intents in the Live Activity).
  - **Lock Screen and StandBy:** a mini route strip with stamps.
- **Where.** `roam-session`, `play-session`, `orienteering` (the 60-minute countdown is a perfect fit), `monopoly` (the visiting-toll timer), `xmas-hunt`.
- **Why.** This is the Interaction-category signature (Flighty, Mela). Players walk with the phone locked.
- **Build.** **Native only:** ActivityKit, push-token updates, and `Text(timerInterval:)` for the countdowns.

### 4. Accessibility baseline good enough to claim every Accessibility Nutrition Label
- **What.**
  - **Larger Text:**
    - Use semantic text styles everywhere.
    - Station and ticket cards must reflow to a vertical layout at `.accessibility1`+ and be tested to AX5.
    - Cap the decorative display titles (城市定向, 老建筑年份线索) with `.dynamicTypeSize(...DynamicTypeSize.accessibility2)`.
  - **VoiceOver:**
    - Each map pin gets a label like "老麦咖啡馆, 第二站, 未到达, 距离 320 米", with the trait `.button`.
    - Fog, monopoly and route maps get an **accessible list rotor**: "Stops", "Unowned tiles", "Lamps".
    - Arrival is announced with `AccessibilityNotification.Announcement`.
    - QR codes get a "show code number" alternative.
  - **Differentiate Without Color:** add shapes or text to presence dots, 营业中 / 即将打烊, monopoly ownership and the red asterisks.
  - **Sufficient Contrast:** run a 4.5:1 audit on every caption over a photo. Add a 35% dim behind clear glass on bright art, per the HIG.
  - **Reduced Motion:** replace the global 0.01 ms kill with real alternatives (cross-fades instead of zooms and parallax; no lens stretch).
  - **Voice Control:** visible names match the accessibility labels.
- **Where.** Everywhere. Start with `home`, `roam`, `play-session`, `ticket-detail`, `checkout` and `channel-chat`.
- **Why.** Accessibility is cited in winner write-ups every year, and the labels are now public on the App Store.
- **Build.**
  - **HTML:** a text-size slider in the review panel (`--type-scale` multiplying every font size), plus the shape fixes and the Reduce Motion alternatives.
  - **Native:** the Dynamic Type, VoiceOver rotor and Voice Control audit.

### 5. One floating glass layer: fix stacking and overlap
- **What.**
  - Merge the 继续游戏 mini-player *into* the tab bar as an accessory, so it minimises on scroll the way Apple Music does: `tabViewBottomAccessory` plus `.tabBarMinimizeBehavior(.onScrollDown)`.
  - Never float it over list content.
  - Hide it on pushed pages such as `club-detail`, `post-detail` and the settings pages.
  - Remove glass from content cards.
  - Replace the frosted header band with the iOS 26 **scroll edge effect** (a soft fade of about 60 pt; SPEC item 7).
- **Where.** `home`, `clubs`, `post-feed`, `template`, `roam` and `me` (z1 #3 collision); `club-detail` (qa2 #4–6).
- **Why.** Interaction plus V&G. This is exactly what Moonlitt was praised for: glass only where it's functional.
- **Build.**
  - **HTML:** now.
  - **Native:** free with system `TabView`.

### 6. A haptic vocabulary applied consistently

| Event | Haptic |
|---|---|
| Tab or segment change | `.selection` |
| Like, follow | `.impact(.light)` |
| Seal | Custom (see #1) |
| Arrival within radius | `.notification(.success)` plus a Watch tap |
| Too far or wrong answer | `.notification(.warning)` |
| Dice roll in monopoly | Rattle: Core Haptics with 6 transients at decreasing intensity |
| Buy a tile | `.impact(.medium)` then `.success` |
| Toll paid | `.notification(.warning)`, softened |
| Fog cell clears | `.impact(.soft, intensity: 0.4)`, throttled to at most 1 per second |
| Pull-to-refresh threshold | `.impact(.rigid)` |
| QR shown | None (keep it calm) |

- **Settings.** Add a 触感反馈 switch in `settings`.
- **Why.** Owner rule: no UI sound, haptics instead. Haptics are therefore the *only* non-visual channel, and the HIG asks for consistent cause and effect.
- **Build.**
  - **HTML:** document the table in a review-panel "haptic" overlay that flashes the haptic name, so reviewers can see it.
  - **Native:** `.sensoryFeedback` and Core Haptics.

### 7. Walk recap as a signature artefact (Any Distance's lesson)
- **What.** At the end of a roam or chapter run, replace the accounting list with a recap:
  1. **A 3D route replay:** the route draws itself over the city in 4 s (camera pitch 45°, heading follows the path), and stamps drop at each stop with a light haptic.
  2. **A stat strip:** km, stops, time, and how much of the city was lit.
  3. **The share card:** themed per topic, in 9:16 and 1:1, with a QR or topic code.

  **Route clipping is on by default**: the first and last 200 m are hidden so a home address never leaks. Tapping the eye icon on any stat hides it.
- **Where.** `journey-report`, `roam-record`, `tools-monthly-recap`, `xmas-hunt` finale, `checkout-success` (a lighter version).
- **Why.** V&G plus growth. The current share is a static sheet (FEATURE-GAPS #10).
- **Build.**
  - **HTML:** a canvas replay plus card.
  - **Native:** MapKit `MapCamera` keyframes (`mapCameraKeyframeAnimator`) and `ImageRenderer` for the poster. Save to Photos and share with `ShareLink`.

### 8. Localisation quality: zh-Hans and English as first-class
- **What.**
  - Fix the EN leaks listed in (c) Inclusivity: 3近期团, 4Event, "DOOR PLATE上'S", Holy.
  - Plurals: "1 member" / "26 members".
  - A pseudo-locale pass (+40% length) on every page.
  - Never uppercase CJK-mixed titles.
  - Show distances, times and prices with `formatted()`.
  - Consider zh-Hant (HK/TW explorers).
- **Where.** `en.jpg` pages: `home`, `clubs`, `channel`, topic-preview.
- **Why.** Inclusivity names languages explicitly (Universe won with 17+).
- **Build.**
  - **HTML:** the i18n dictionary in `i18n.js`.
  - **Native:** a String Catalog with `LocalizedStringResource`.

### 9. First-run in under 60 seconds to a first stamp, and honest permission priming
- **What.** The flow runs three screens before the first stamp:
  1. **A city hero:** the player's own city under fog, with a single 开始.
  2. **Location priming,** explaining why "When In Use" matters and *why Always is optional*, with a live preview of the fog lifting.
  3. **A walk-free first stamp:** "stamp where you stand", which awards the 城印 of your current district.

  Then the app lands on `roam`, with the passport showing 1 stamp.
  - Defer login until the player wants to save, post or buy (resume the pending action; FEATURE-GAPS #24).
  - Handle "reduced accuracy" with a clear UI.
- **Where.** New `onboarding` pages, `login`, `roam` (`no-permission` state).
- **Why.** Moonlitt's "easy onboarding" was cited. Most players judge the app in the first minute.
- **Build.**
  - **HTML:** now.
  - **Native:** `CLLocationManager` / `CLServiceSession` (iOS 18+) and the authorization states.

### 10. Widgets: passport, city %, next event and streak
- **What.**
  - **Small:** a city-% ring over a fogged mini-map of your district.
  - **Medium:** the next club event, with a countdown and 感兴趣 (an interactive App Intent button).
  - **Large:** the passport page with the latest 6 stamps.
  - **Lock Screen** circular (city %) and rectangular (next stop / next event).
  - **StandBy:** a night-mode passport.
  - **Control Center control:** 开始漫游.

  Widget art follows the theme and the sky (Tide Guide's lesson): dawn, day, dusk, night tints.
- **Where.** Data from `roam-passport`, `p3-stamp-album`, `activity-list`, `growth`.
- **Why.** Interaction and Delight. Lumy and Tide Guide were recognised for their widgets.
- **Build.** **Native only:** WidgetKit, `AppIntentConfiguration`, ControlWidget.

### 11. Maps craft: clustering, camera choreography, offline
- **What.**
  - **Clustering:** cluster pins at low zoom (HIG) and expand them with a spring.
  - **Camera:** fly the camera between stops (pitch 0° → 40° during the transition). Monopoly uses a tilted 3D camera.
  - **Pins:** custom annotations in the theme's seal language, with the selected pin lifting 6 pt and casting a glass shadow.
  - **Offline:** download route tiles plus station content when a topic is bought ("可离线游玩" badge), and play fully offline with a queued sync.
  - **Contrast:** keep custom controls in contrast with the map (a thin stroke).
- **Where.** `roam-map`, `search-map`, `orienteering`, `monopoly`, `official-route`, `play-session`.
- **Why.** V&G plus Interaction. Watch Duty shows how much map reliability matters.
- **Build.**
  - **HTML:** clustering and camera tweening over the OSM tiles.
  - **Native:** MapKit; offline via cached tiles plus a SwiftData store; App Store packs for chapters.

### 12. Finish the motion spec, with interruptibility
- **What.** Implement the 16 "NOT copied" items in `motion-study/SPEC.md`, prioritising:
  1. the card-to-page zoom with the jelly undershoot (topic cards to `topic-detail`)
  2. the button-to-menu morph (nav ellipsis)
  3. sequenced sheets (`.92` scale, 8 pt drop, 20% dim)
  4. the scroll-edge fade
  5. avatar-into-island on `me` scroll

  Every transition must be grabbable mid-flight. That rules out CSS keyframes in native; use spring animations driven by gesture velocity.
- **Why.** Interaction. Fluid, interruptible motion is what makes "native" feel native.
- **Build.**
  - **HTML:** WAAPI with velocity handoff.
  - **Native:** `matchedTransitionSource` plus `.navigationTransition(.zoom)`, and `withAnimation(.spring(...))` interruptible by default.

### 13. Apple Watch companion for the walk itself
- **What.**
  - A compass arrow to the next stop, with distance.
  - **A wrist tap on arrival** (`WKInterfaceDevice.play(.success)`).
  - Stamp confirmation on the wrist ("tap to 落印").
  - City-% and streak complications.
  - Steps and distance written to HealthKit as a walking workout (optional).
- **Where.** `roam-session`, `play-session`, `orienteering`.
- **Why.** A walking game where the phone stays in the pocket. Any Distance, Headspace and Lumy all used Watch integration as a differentiator.
- **Build.** **Native only.**

### 14. App Intents: Siri, Spotlight, Shortcuts, Action button
- **What.** Intents:
  - 开始漫游 / 继续上次的游戏
  - 显示我的入场码 (opens `ticket-detail` directly to the QR, brightness up)
  - 今天的信 (reads the daily riddle)
  - 我的城市点亮了多少

  Also:
  - Expose topics, clubs and stamps as App Entities so they're searchable in Spotlight.
  - Action-button support for 落印 or 出示入场码.
  - With Apple Intelligence on, "继续外滩夜行".
- **Why.** Interaction. A platform-tailored experience.
- **Build.** **Native only.**

### 15. Real Wallet passes and ticket polish
- **What.**
  - The 钱包 button on `ticket-detail` adds a PKPass that carries:
    - the event time and **relevantDate / location**, so it surfaces on the Lock Screen near 老码头
    - the rotating barcode via pass updates
    - the club colours
  - `coupon-detail` passes for merchants.
  - After check-in, the pass flips to "已入场" via a push update.
- **Where.** `ticket-wallet`, `ticket-detail`, `coupon-detail`, `checkout-success`.
- **Why.** The ticket screen is already strong; Wallet makes it best-in-class.
- **Build.** **Native plus server** (pass signing).

### 16. Real sensor kits (innovation that only native can show)
- **What.** Port the missing kits (25 of 47 today):
  - compass (`CLHeading`)
  - tilt-to-flip chapter (Core Motion attitude)
  - the face-down "三十秒留白" ritual (proximity plus attitude), with a 30 s haptic heartbeat and a reward
  - shout / quiet-hold (microphone level)
  - steps (CMPedometer)
  - an AR "find the year on the door plate" kit, using the Vision text recogniser on the camera feed for the 老建筑年份线索 chapter
- **Where.** `play-kit`, `play-session`, `poi-challenge`.
- **Why.** Innovation: novel use of Apple technology in the genre.
- **Build.**
  - **HTML:** demo states only.
  - **Native:** the real thing.

### 17. Cut the IA to a focused core
- **What.**
  - Merge the duplicate ids.
  - Fold 帖文 into 俱乐部, or 频道 into 俱乐部, so there are 3 tabs plus the avatar.
  - Move merchant and owner tooling (`club-workbench`, `club-settlement`, `topic-pricing-partner`, `earnings-analysis` and so on) behind a "主理人模式" switch so players never see it.
  - The `home` EN version, a bare text list, needs the same card treatment as zh.
- **Why.** Every winner does one thing superbly. Seven destinations dilute the story judges hear: "walk your city, lift the fog, stamp it."
- **Build.**
  - **HTML:** now.
  - **Native:** follows.

### 18. A distinctive visual system beyond "dark glass"
- **What.** Define Chein's own material language: **ink, seal-red and paper**, set against the night city.
  - **Seal red:** a single accent (`#C8102E`-ish, contrast-checked).
  - **Paper grain:** on collection surfaces (passport, stamp album, journey report).
  - **Display type:** a 篆/楷 character for city seals, and SF Pro for UI.
  - **Badges:** make `p3-badge-3d` a real 3D cast-metal seal (RealityKit or SceneKit model with gyro parallax and a specular sweep).
  - **App icon:** layered in Icon Composer (seal plus fog layers) with dark, clear and tinted variants.
  - **CTAs:** replace the generic white pills with themed buttons.
- **Why.** V&G asks for a "distinctive and cohesive theme". Dark glass alone is the iOS 26 default, not a theme.
- **Build.**
  - **HTML:** tokens and textures now.
  - **Native:** RealityKit and Icon Composer.

### 19. Performance and resilience as a design feature
- **What.**
  - **Frame rate:** 120 Hz ProMotion on the map and fog. Measure with Instruments; the glass was 14 fps in Safari per notes.
  - **Launch:** cold launch to an interactive `roam` in under 1 s.
  - **Loading:** skeletons, never spinners, for anything over 300 ms. Optimistic like and follow.
  - **Recovery:** crash and kill recovery for long walks ("继续你上次的漫游？", FEATURE-GAPS #6).
  - **Flaky networks:** an "结果待确认" state for arrive and answer on poor networks (FEATURE-GAPS #7).
- **Why.** Interaction. A dropped check-in destroys trust in the core moment.
- **Build.**
  - **HTML:** the states already exist; wire them into the flows.
  - **Native:** Instruments, background tasks, persistence.

### 20. Tell the Social Impact story in the product
- **What.**
  - **Monthly recap:** "This month you walked 23 km and supported 4 independent shops", with a list of merchants and a link back to them.
  - **Heritage credit:** "You uncovered 12 building years; contributed to the 老城记忆 map".
  - **Club impact:** group walks count.
  - **Safety:**
    - nearby presence is opt-in, with fuzzed location
    - a one-tap "share my live route with a friend" for night walks (`roam-session`)
    - clear report and block
- **Where.** `tools-monthly-recap`, `free-explore`, `merchant-intro`, `roam-nearby`, `settings` → privacy.
- **Why.** Social Impact is the category where a city-walking game has a credible, distinctive case.
- **Build.**
  - **HTML:** now.
  - **Native:** location sharing via the server.

### Split summary

| HTML prototype can show now | Native SwiftUI only |
|---|---|
| #1 seal motion, #2 fog look, #5 glass layering, #7 recap and share card, #8 localisation, #9 onboarding, #11 clustering and camera, #12 motion spec, #17 IA, #18 visual system, #20 impact UI, #4 text-scale, shapes and Reduce Motion alternatives, #6 haptic map (annotated) | #3 Live Activity / Dynamic Island, #6 real haptics (Core Haptics), #10 widgets and controls, #13 Watch, #14 App Intents / Siri / Action button, #15 Wallet passes, #16 sensors (Core Motion, compass, Vision), #2 Metal fog plus geohash plus CoreLocation, #11 offline maps, #4 VoiceOver rotor and Dynamic Type AX5, #19 120 Hz and background recovery, #18 RealityKit badge and layered icon |

---

## (e) The three signature moments Chein should own

1. **落印: the seal lands.**
   - Hold to stamp: the ring fills with three rising ticks, then a heavy thud plus success.
   - The ink bleeds out in 320 ms, and the stamp flies into the passport.
   - It's on the wrist too (Watch tap), and the Dynamic Island glyph flips to a seal.
   - This is the thing people will describe to friends ("you *stamp* the city") and the moment the name promises. Same gesture everywhere: stations, POIs, city stamps, the Christmas trees.

2. **雾散: the mist lifts as you walk.**
   - Your real city under living mist. Every step clears a band with soft glowing edges, and lamps bloom when you close a loop.
   - The Lock Screen Live Activity shows the city % ticking up.
   - Home Screen widgets show your district as a fogged mini-map that fills in over the weeks.
   - This is the Blue Prince / Tide Guide-level visual idea, and it only works natively.

3. **回放: the walk replays itself.**
   - Finish a run and the camera lifts. The route draws itself over the city in four seconds, and each stamp drops in with a light tap.
   - Then a themed share card follows: privacy-clipped, ready for 朋友圈/小红书, with a topic code that brings friends in.
   - It's the Any Distance lesson applied to city stories: the output is more beautiful than the experience was, so people share it.

---

## Sources
- Apple Design Awards: [2026](https://developer.apple.com/design/awards/), [2025](https://developer.apple.com/design/awards/2025/), [2024](https://developer.apple.com/design/awards/2024/), [2023](https://developer.apple.com/design/awards/2023/)
- Apple Newsroom: [2026 winners](https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/), [2025 winners](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/), [2024 winners](https://www.apple.com/uk/newsroom/2024/06/apple-announces-winners-of-the-2024-apple-design-awards/)
- Behind the Design: [Any Distance](https://developer.apple.com/news/?id=uiiopcl8), [Flighty](https://developer.apple.com/news/?id=970ncww4), [Spotlight on the Dynamic Island](https://developer.apple.com/news/?id=mis6swzt), [Rooms](https://developer.apple.com/news/?id=sqd5xv4n), [2023 roundup](https://developer.apple.com/news/?id=cicpaiqw)
- Developer and press: [Any Distance open-source notes](https://www.spottedinprod.com/blog/any-distance-goes-open-source), [Moonlitt ADA press kit](https://www.flippinghues.com/moonlitt/press-kit/apple-design-awards-2026-winner), [Tide Guide](https://tideguide.com/)
- HIG: [Materials / Liquid Glass](https://developer.apple.com/design/human-interface-guidelines/materials), [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics), [Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities), [Maps](https://developer.apple.com/design/human-interface-guidelines/maps)
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), [Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels), [Liquid Glass (Wikipedia, iOS 27 revision)](https://en.wikipedia.org/wiki/Liquid_Glass)
- Internal: `gap/FEATURE-GAPS.md`, `motion-study/SPEC.md`, `overview/scan.json`, `app/proto/proto.css`, `app/proto/proto.js`
