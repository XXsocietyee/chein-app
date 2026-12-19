import SwiftUI
import CheinDesign

// Shared sheet / pop-up infrastructure of lane L05 (used by the album pages, journey-xmas and journey-settle).
// The album pages themselves live in Album*.swift.

struct L05SheetHost<Content: View>: View {
    var full: Bool
    var token: String
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        CheinSheetHost(kind: full ? .tall : .medium, onClose: onDismiss) {
            content().environment(\.l05DismissSheet, onDismiss)
        }
        .id(token)
    }
}


private struct L05PopAsk: ViewModifier {
    @Binding var ask: L05Ask?
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content.overlay {
            if let item = ask {
                CheinAlertHost(
                    item.title.text(lang),
                    message: item.message?.text(lang),
                    actions: [CheinPopupAction(item.confirm.text(lang), role: item.destructive ? .destructive : .standard) {
                        ask = nil
                        item.go()
                    }],
                    cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                    onClose: { if ask?.id == item.id { ask = nil } }
                )
            }
        }
    }
}

extension View {
    func l05PopAsk(_ ask: Binding<L05Ask?>) -> some View {
        modifier(L05PopAsk(ask: ask))
    }
}
