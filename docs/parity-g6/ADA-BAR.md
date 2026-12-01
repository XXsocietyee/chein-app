# Apple Design Award quality bar (owner, 2026-12-01)

Owner: "Our app also needs to win an Apple design award. You should pay attention to this when making it."

This bar applies to EVERY lane and every change, on top of mini-program parity. Parity decides WHAT a screen contains (content, copy, order, rules, flows). This bar decides HOW it is built on iOS.

## The bar
1. **Native, not ported.** Use SwiftUI system components and patterns: NavigationStack, sheets with presentationDetents and drag indicators, toolbars, menus, swipe actions, context menus, searchable, refreshable, ShareLink, PhotosPicker, MapKit, SF Symbols (with symbol effects where they add meaning), system materials. Never reproduce a WeChat widget pixel by pixel when a native control does the job.
2. **Delight with restraint.** Purposeful motion: matchedGeometryEffect for continuity, spring animations, phaseAnimator/keyframeAnimator for celebrations (badge unlock, chapter finish, medal), sensoryFeedback haptics on meaningful moments (arrival, correct/wrong answer, unlock, purchase). Every animation has a Reduce Motion fallback. Never block the user on an animation.
3. **Inclusive by default.** Every interactive element has a VoiceOver label, hint and trait; reading order is logical; custom controls expose accessibilityAdjustableAction or custom actions; Dynamic Type works up to AX5 without truncating key text (use ViewThatFits and layout switching); minimum 44x44 pt tap targets; WCAG AA contrast in light and dark; no information carried by colour alone; Chinese and English both complete.
4. **Visual craft.** Consistent spacing, type scale and radius from the app's DesignSystem/Theme tokens; correct safe areas; no clipped or overlapping text; images with placeholders and no layout jump; correct dark mode; route looks (STARDUST/PAPER/SURVIVAL/CYBER) feel deliberate.
5. **Fast and stable.** No work on the main thread during scroll; lazy stacks for long lists; images downsampled; cold start does nothing non-critical before first frame; no force unwraps on player paths; every loading state has a skeleton or progress, every error has a retry.
6. **Platform integration where it already exists.** Polish the existing Live Activity / Dynamic Island for an active route run, deep links, share sheets, haptics, location-permission flow. Do NOT add new surfaces (widgets, App Clips, App Intents/Shortcuts, iPad layouts) without owner approval; list them as proposals instead.

## Limits (unchanged owner rules)
- No new pages/screens/tabs without owner approval. Polish existing screens element by element.
- Do not restyle approved visuals or change brand colours, logo, fonts or approved motion. If something approved fails the bar (for example contrast), record it for the owner rather than changing it.
- No crowded screens: one-line puzzle titles, short rules, at most 6 rows / 4 options, no helper captions under controls, no repeated text.
