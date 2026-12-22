import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// sc-collection (the cabinet, L21CabinetViews.swift) and sc-item (L21ShopViews.swift) — proto player.js.

extension View {
    func l21LargeTitle(_ large: Bool = true) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }

    /// The lane's toast: one line above the bottom edge, gone after 1.6 s.
    func l21Toast(_ toast: Binding<String?>) -> some View {
        modifier(L21ToastModifier(toast: toast))
    }
}

private struct L21ToastModifier: ViewModifier {
    @Binding var toast: String?
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 40)
                        .transition(.opacity)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(CheinMotion.pop, value: toast)
            .task(id: toast) {
                guard toast != nil else { return }
                try? await Task.sleep(for: .milliseconds(1600))
                toast = nil
            }
    }
}

// MARK: - sc-collection

struct L21CollectionPage: View {
    let initial: String

    init(initial: String) {
        self.initial = initial
    }

    // Drawn again in ui2-1222: a dark cabinet, one object under the lamp, one shelf per district
    // (L21CabinetViews.swift). The district chips are gone; the old `district` state opens at the second shelf.
    var body: some View {
        L21CabinetScreen(initial: initial)
    }
}

/// A C sheet: title, one group of icon rows, one primary button.
struct L21RowsSheet: View {
    let title: String
    let rows: [(String, String, String)]
    var foot: String? = nil
    let button: String
    let action: () -> Void
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 16)
                L21Group {
                    ForEach(rows.indices, id: \.self) { index in
                        if index > 0 { L21Hairline(inset: 60) }
                        L21Row(title: rows[index].1, subtitle: rows[index].2.isEmpty ? nil : rows[index].2) { L21RowIcon(symbol: rows[index].0) }
                    }
                }
                if let foot { L21Foot(text: foot) }
                CheinCapsuleButton(button, haptic: .light, action: action)
                    .padding(.top, 14)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(palette.sheet.ignoresSafeArea())
    }
}

// MARK: - sc-item

struct L21ItemPage: View {
    let state: String
    let itemID: String?

    // Drawn again in ui2-1222: a found item is the second form of sc-find, a missing one only its outline
    // (L21ShopViews.swift).
    var body: some View {
        L21ShopItemScreen(state: state, itemID: itemID)
    }
}

#if DEBUG
private struct L21PreviewStack<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        NavigationStack { content }
            .environmentObject(L21Nav())
            .preferredColorScheme(.dark)
    }
}

#Preview("sc-item normal") { L21PreviewStack { L21ItemPage(state: "normal", itemID: nil) } }
#Preview("sc-item hidden") { L21PreviewStack { L21ItemPage(state: "hidden", itemID: nil) } }
#Preview("sc-item limited") { L21PreviewStack { L21ItemPage(state: "limited", itemID: nil) } }
#Preview("sc-item locked") { L21PreviewStack { L21ItemPage(state: "locked", itemID: nil) } }
#Preview("sc-item locked-hidden") { L21PreviewStack { L21ItemPage(state: "locked-hidden", itemID: nil) } }
#Preview("sc-item loading") { L21PreviewStack { L21ItemPage(state: "loading", itemID: nil) } }
#Preview("sc-item offline") { L21PreviewStack { L21ItemPage(state: "offline", itemID: nil) } }
#Preview("sc-item not-open") { L21PreviewStack { L21ItemPage(state: "not-open", itemID: nil) } }
#endif

/// The leading back at the lane's root (opened as a route from another lane or a link): a pushed page has the system
/// back instead, so this draws nothing there.
struct L21RootBackButton: View {
    @Environment(\.cheinPushedPage) private var pushed
    @EnvironmentObject private var nav: L21Nav

    var body: some View {
        if !pushed {
            CheinBackButton { nav.back() }
        }
    }
}
