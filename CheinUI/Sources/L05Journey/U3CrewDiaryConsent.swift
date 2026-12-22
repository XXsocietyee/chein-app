import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// u3 · crew-diary sharing sheet: 让大家看到你去了哪？
//
// First visit: one switch per group, every switch OFF until the player turns one on; 开始分享 is disabled until
// then; 先不用 (or a swipe down) leaves everything off. Later the same sheet is reached from the pill menu
// (分享设置): switches apply at once, 完成 closes, and 删除我的位置记录 keeps the old sheet's destructive alert
// (L05FootprintConsent copy). Footprints are sensitive personal information (PIPL): nothing is shared by default.

enum U3CrewDiaryConsentMode: String, Identifiable {
    case first
    case settings

    var id: String { rawValue }
}

struct U3CrewDiaryConsent: View {
    let mode: U3CrewDiaryConsentMode
    @Binding var sharing: Set<U3CrewDiaryGroup>
    let notice: (CheinCopy) -> Void
    let close: () -> Void
    @State private var draft: Set<U3CrewDiaryGroup>
    @State private var confirmDelete = false
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var groupPicture: CGFloat = 34

    init(mode: U3CrewDiaryConsentMode, sharing: Binding<Set<U3CrewDiaryGroup>>, notice: @escaping (CheinCopy) -> Void, close: @escaping () -> Void) {
        self.mode = mode
        _sharing = sharing
        self.notice = notice
        self.close = close
        _draft = State(initialValue: mode == .first ? [] : sharing.wrappedValue)
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private func binding(_ group: U3CrewDiaryGroup) -> Binding<Bool> {
        Binding(
            get: { draft.contains(group) },
            set: { on in
                if on { draft.insert(group) } else { draft.remove(group) }
                if mode == .settings { sharing = draft }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("让大家看到你去了哪？", "Let others see where you went?"))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(t("只在你选的群里显示，随时可以关", "Only in the groups you pick. Turn it off any time."))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                groups.padding(.top, 18).padding(.horizontal, -4)
                VStack(alignment: .leading, spacing: 12) {
                    Label { Text(t("去过的地方、照片和印章", "Places you went, photos and stamps")) } icon: { Image(systemName: "checkmark") }
                        .foregroundStyle(CheinColor.textPrimary)
                    Label { Text(t("不会显示实时位置和走过的路线", "Never your live location or the route you walked")) } icon: { Image(systemName: "xmark") } // native-ok: a "not shown" mark in a list, not a close control
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .font(.chein(.subhead))
                .padding(.top, 22)
                .padding(.horizontal, 6)
                if mode == .settings {
                    Button(t("删除我的位置记录", "Delete my location records"), role: .destructive) { confirmDelete = true }
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                        .padding(.top, 10)
                        .padding(.horizontal, 6)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 26)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { footer }
        .presentationDetents([.fraction(0.68), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground { CheinPresentationSurface() }
        .cheinAlert(
            t("删除我的位置记录？", "Delete my location records?"),
            message: t("会删除你所有的行走轨迹和足迹记录，已盖的印章会保留。删除后不能恢复。", "This deletes all your walking tracks and footprints; your stamps stay. It can't be undone."),
            isPresented: $confirmDelete,
            actions: [CheinPopupAction(t("删除", "Delete"), role: .destructive) { notice(CheinCopy(zh: "位置记录已删除", en: "Location records deleted")) }]
        )
    }

    private var groups: some View {
        VStack(spacing: 0) {
            ForEach(Array(U3CrewDiaryGroup.allCases.enumerated()), id: \.element) { index, group in
                if index > 0 {
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 16 + groupPicture + 12)
                }
                Toggle(isOn: binding(group)) {
                    HStack(spacing: 12) {
                        CheinPicture(group.picture)
                            .frame(width: groupPicture, height: groupPicture)
                            .clipShape(Circle())
                        Text(group.name.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .toggleStyle(.chein)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 58)
            }
        }
        .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }

    @ViewBuilder private var footer: some View {
        VStack(spacing: 4) {
            if mode == .first {
                // Same sentence as L05FootprintConsent: location history needs its own consent in China (PIPL).
                if lang == .zh {
                    Text("依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 8)
                }
                CheinCapsuleButton(t("开始分享", "Start sharing")) {
                    sharing = draft
                    notice(CheinCopy(zh: "已开始分享", en: "Sharing on"))
                    close()
                }
                .disabled(draft.isEmpty)
                Button(t("先不用", "Not now")) { close() }
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            } else {
                CheinCapsuleButton(t("完成", "Done")) { close() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

// MARK: - photo full screen

struct U3CrewDiaryPhotoItem: Identifiable, Hashable {
    let id: String
    let path: String
}

/// Tap the small photo = full screen (zoom from the thumbnail); tap again = back to its place.
struct U3CrewDiaryPhotoViewer: View {
    let item: U3CrewDiaryPhotoItem
    let namespace: Namespace.ID
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        Button { dismiss() } label: {
            CheinPicture(item.path, mode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .opacity(reduceMotion && !shown ? 0 : 1)
        .onAppear { if reduceMotion { withAnimation(.easeOut(duration: 0.2)) { shown = true } } }
        .accessibilityLabel(Text(CheinCopy(zh: "照片", en: "Photo").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "轻点关闭", en: "Tap to close").text(lang)))
        .accessibilityAddTraits(.isImage)
        .modifier(U3CrewDiaryZoom(id: item.id, namespace: namespace, enabled: !reduceMotion))
    }
}

/// The thumbnail the full-screen photo zooms from (iOS 18+; earlier systems use the plain cover).
struct U3CrewDiaryZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct U3CrewDiaryZoom: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    let enabled: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            if enabled {
                content.navigationTransition(.zoom(sourceID: id, in: namespace))
            } else {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}
