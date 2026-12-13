import CheinDesign
import SwiftUI

/// `club-workbench` is the mini-program's legacy redirect shell: it shows a skeleton and, after 1.6 s,
/// pushes the club detail "manage" tab. The error state offers a busy retry and a way back to the club.
struct WorkbenchScreen: View {
    @State private var state: String
    /// Set once the automatic 1.6 s redirect has fired (or the page was left), so it never fires twice.
    @State private var redirected = false
    @State private var retrying = false
    @State private var backTaps = 0
    @State private var arrived = 0
    @State private var skeletonShown = false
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
                errorBody
            } else {
                redirectBody
            }
        }
        .task(id: state) {
            guard state == "normal" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.redirect)
            guard !Task.isCancelled, state == "normal", !redirected else { return }
            redirected = true
            enterClub()
        }
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            arrived += 1
            enterClub()
        }
        .cheinHaptic(.success, trigger: arrived)
    }

    private var redirectBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The prototype's skeleton blocks fade in after 0.3 s (`skIn .2s ease .3s`), so a fast redirect never flashes them.
            OfficeLoading(label: CheinCopy(
                zh: "正在进入俱乐部管理…（站内管理已统一进俱乐部详情）",
                en: "Opening club management… (In-app management now lives in club details)"
            ))
            .opacity(skeletonShown ? 1 : 0)
            .onAppear {
                withAnimation(CheinMotion.glass.delay(0.3)) { skeletonShown = true }
            }
            .accessibilityAddTraits(.updatesFrequently)
            CheinButton(CheinCopy(zh: "立即进入俱乐部详情 · 管理", en: "Go to club details now · Manage").text(lang), kind: .secondary) {
                redirected = true
                enterClub()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    private var errorBody: some View {
        VStack(spacing: 0) {
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "没能进入俱乐部管理", en: "Couldn't open club management"),
                detail: CheinCopy(zh: "暂时无法进入俱乐部管理，请重试或返回俱乐部", en: "Can't open club management right now. Retry or go back to the club"),
                actionTitle: CheinCopy(zh: "重试进入", en: "Retry joining"),
                busy: retrying,
                hugAction: true,
                action: {
                    guard !retrying else { return }
                    retrying = true
                }
            )
            HStack {
                Spacer(minLength: 0)
                Button(action: {
                    backTaps += 1
                    leave()
                }) {
                    HStack(spacing: CheinSpace.xsSpace) {
                        Image(systemName: "chevron.left")
                            .font(.chein(.footnote, weight: .semibold))
                        Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(OfficePressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang)))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .cheinHaptic(.selection, trigger: backTaps)
        }
    }

    private func leave() {
        redirected = true
        retrying = false
        office.back()
    }

    private func enterClub() {
        office.open(CheinLink.to("club-detail") + "?id=c1&tab=manage")
    }
}

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"]) { WorkbenchScreen(state: $0) }
}
