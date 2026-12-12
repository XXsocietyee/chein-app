import CheinDesign
import SwiftUI

struct WorkbenchScreen: View {
    @State private var state: String
    @State private var departed = false
    @State private var retrying = false
    @State private var backTaps = 0
    @State private var arrived = 0
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: state)
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "俱乐部管理", en: "Club management"),
            onBack: leave
        ) {
            if state == "error" {
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没能进入俱乐部管理", en: "Couldn't open club management"),
                    detail: CheinCopy(zh: "暂时无法进入俱乐部管理，请重试或返回俱乐部", en: "Can't open club management right now. Retry or go back to the club"),
                    actionTitle: CheinCopy(zh: "重试进入", en: "Retry joining"),
                    busy: retrying,
                    hugAction: true,
                    action: { retrying = true }
                )
                HStack {
                    Spacer(minLength: 0)
                    Button(action: {
                        backTaps += 1
                        leave()
                    }) {
                        HStack(spacing: CheinSpace.xsSpace) {
                            Image(systemName: "chevron.left")
                            Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(OfficePressStyle())
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .cheinHaptic(.selection, trigger: backTaps)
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
            guard !Task.isCancelled, state == "normal", !departed else { return }
            enterClub()
        }
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying, !departed else { return }
            arrived += 1
            enterClub()
        }
        .cheinHaptic(.success, trigger: arrived)
    }

    private func leave() {
        departed = true
        retrying = false
        office.back()
    }

    private func enterClub() {
        guard !departed else { return }
        departed = true
        office.open(CheinLink.to("club-detail") + "?id=c1&tab=manage")
    }
}

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"]) { WorkbenchScreen(state: $0) }
}
