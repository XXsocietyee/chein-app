import CheinDesign
import SwiftUI

struct WorkbenchScreen: View {
    @State private var state: String
    @State private var left = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: state)
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "俱乐部管理", en: "Club management"),
            onBack: { left = true }
        ) {
            if state == "error" {
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没能进入俱乐部管理", en: "Couldn't open club management"),
                    detail: CheinCopy(zh: "暂时无法进入俱乐部管理，请重试或返回俱乐部", en: "Can't open club management right now. Retry or go back to the club"),
                    actionTitle: CheinCopy(zh: "重试进入", en: "Retry joining"),
                    action: enterClub
                )
                CheinButton(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang), kind: .secondary) {
                    left = true
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                OfficeLoading(label: CheinCopy(
                    zh: "正在进入俱乐部管理…（站内管理已统一进俱乐部详情）",
                    en: "Opening club management… (In-app management now lives in club details)"
                ))
                .padding(.bottom, CheinSpace.side)
                CheinButton(CheinCopy(zh: "立即进入俱乐部详情 · 管理", en: "Go to club details now · Manage").text(lang), kind: .secondary) {
                    enterClub()
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .task(id: state) {
            guard state == "normal" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.redirect)
            guard !Task.isCancelled, state == "normal" else { return }
            enterClub()
        }
    }

    private func enterClub() {
        office.open(CheinLink.to("club-detail"))
    }
}

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"]) { WorkbenchScreen(state: $0) }
}
