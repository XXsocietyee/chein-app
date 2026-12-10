# Liquid Dark API contract (binding for ALL wave-8 lanes and std-components) — 12-10
Everything runs in parallel. std-components owns App/DesignSystem/** and implements exactly these signatures; page lanes call ONLY these + existing APIs and never edit App/DesignSystem/**. If you need something missing, build it privately in your own file (fileprivate) and note it in your PR.

## Existing APIs (restyled by std-components; page lanes just use them)
- `CYField(label:placeholder:text:isRequired:maxLength:multiline:helperText:errorText:isSuccess:isDisabled:forcedState:)` → becomes the 58 pt capsule with a floating label, focus fill, ⊗ clear, helper/counter line and error tint (std-refs §3). Use it for EVERY text input on player screens (replace raw TextField/Form rows).
- `Button { } label: { Text(...) }.buttonStyle(CYDSButtonStyle(kind: .primary | .secondary | .destructive, isLoading: busy))` → white primary / stroked dark secondary / spinner while loading. `.disabled(!valid)` gives the grey disabled look.
- `CYGlassIconButton(systemImage:label:action:)` → the 48 pt circle chrome button (back `arrow.left`, `xmark`, `ellipsis`, `questionmark`).
- `CYRevolutConfirmModal(title:message:primaryTitle:secondaryTitle:isBusy:onPrimary:onSecondary:)` → tier-1 floating dialog (every non-destructive confirm / permission / "are you sure").
- `CYRevolutBottomInfoCard(title:message:linkTitle:onLink:confirmTitle:onConfirm:)` → compact inset sheet ("Got it" explainers, tips, rule notes).
- `CYEmptyState(systemImage:_:detail:actionTitle:...)` → the outlined-card empty state.
- `.cyLayeredSheet`, `.cyFullScreenGlassCover`, `.cyCardSheet` + `CYFloatingCard`, `CYStatusChip`, `CYProgressiveCardBlur`, `CYAmbientGlow`, `CYField`'s sibling `CYFormSearchRow`.

## New APIs (std-components adds them with EXACTLY these signatures, internal access)
```swift
extension View {
    /// Black canvas + one warm ambient glow, tinted by the active theme look when `tint` is nil and a look is set.
    func cyLiquidCanvas(tint: Color? = nil) -> some View
    /// Pins content 16 pt above the safe area / keyboard (spring), with the canvas fading under it.
    func cyBottomCTA<C: View>(@ViewBuilder _ content: () -> C) -> some View
    /// Large left title that collapses into a centred inline title over a progressive blur on scroll.
    func cyLargeTitle(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) -> some View
}
struct CYGroupedCard<Content: View>: View { init(@ViewBuilder content: () -> Content) }
struct CYCardRow<Trailing: View>: View {
    init(systemImage: String?, title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil,
         action: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing)
}
extension CYCardRow where Trailing == EmptyView {   // chevron when action != nil
    init(systemImage: String?, title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, action: (() -> Void)? = nil)
}
struct CYCapsuleActionRow: View {
    init(systemImage: String, title: LocalizedStringKey, actionTitle: LocalizedStringKey, action: @escaping () -> Void)
}
struct CYCodeField: View { init(code: Binding<String>, length: Int = 6) }
struct CYSearchSheet<Results: View>: View {
    init(text: Binding<String>, prompt: LocalizedStringKey, onClose: @escaping () -> Void, @ViewBuilder results: () -> Results)
}
struct CYPickerSheet<ID: Hashable>: View {   // searchable single-choice list (city, topic, sort, state…)
    init(title: LocalizedStringKey, options: [(id: ID, title: String, detail: String?)], selection: Binding<ID?>, onClose: @escaping () -> Void)
}
```
Verbatim strings (user data) go through the `String` overloads only where the existing API has them; never hard-code CJK.
