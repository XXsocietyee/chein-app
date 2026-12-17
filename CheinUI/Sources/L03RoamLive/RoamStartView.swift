import SwiftUI
import CheinDesign

struct RoamStartPage: View {
    var state: String
    var isRoot: Bool
    /// Prototype `params.id`: a topic id renames the first route to the topic's title.
    var topicID: String? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var picked = 0
    @State private var record = true
    @State private var notify = true
    @State private var background = false
    @State private var sheet: StartSheet?
    @State private var starting = false
    @State private var applied = false

    private var shown: String { mode ?? state }
    private var blocked: Bool { shown == "no-permission" }

    var body: some View {
        Group {
            if shown == "signed-out" {
                ScrollView {
                    RoamStatusPanel()
                        .padding(.vertical, 28)
                }
            } else if shown == "loading" {
                loading
            } else {
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinAmbientGround())
        .navigationTitle(L03Text.start.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .l03Sheet(item: $sheet, tall: { $0 == .safety }) { sheetView($0) }
        .cheinHaptic(.selection, trigger: picked)
        .onAppear {
            guard !applied else { return }
            applied = true
            if let pick = chrome.preferredPick {
                picked = pick
                chrome.preferredPick = nil
            }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L03Text.today.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                if shown == "offline" {
                    L03Banner(text: L03Text.offlineStart.text(lang), symbol: "wifi.slash", tone: .error)
                        .padding(.top, CheinSpace.side)
                }
                if shown == "in-progress" {
                    L03Banner(text: L03Text.unfinished.text(lang), symbol: "point.topleft.down.to.point.bottomright.curvepath", tone: .info)
                        .padding(.top, CheinSpace.side)
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.endSave.text(lang), kind: .secondary) { askEnd() }
                        CheinButton(L03Text.resume.text(lang)) { chrome.go(CheinLink.to("roam-session")) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                }
                map
                    .frame(height: 220)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(CheinSpace.side)
                L03SectionTitle(text: L03Text.pickRoute.text(lang))
                VStack(spacing: 0) {
                    ForEach(Array(L03Data.choices.enumerated()), id: \.element.id) { index, choice in
                        Button {
                            picked = index
                            let name = choiceName(index, choice).text(lang)
                            let prefix = L03Text.selected.text(lang)
                            chrome.say(lang == .en ? prefix + " " + name : prefix + name)
                        } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                L03CellIcon(symbol: choice.symbol)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(choiceName(index, choice).text(lang))
                                        .font(.chein(.body, weight: .medium))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(choice.detail.text(lang))
                                        .font(.chein(.subhead))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.accent)
                                    .opacity(picked == index ? 1 : 0)
                                    .scaleEffect(picked == index ? 1 : 0.5)
                                    .animation(CheinMotion.pop, value: picked)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, CheinRadius.s)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L03PressStyle())
                        .accessibilityAddTraits(picked == index ? .isSelected : [])
                    }
                }
                .padding(.vertical, 6)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                L03SectionTitle(text: L03Text.settings.text(lang))
                VStack(spacing: 0) {
                    toggle(L03Text.record.text(lang), sub: L03Text.recordSub.text(lang), on: $record)
                    toggle(L03Text.notify.text(lang), sub: nil, on: $notify)
                    toggle(L03Text.background.text(lang), sub: L03Text.backgroundSub.text(lang), on: $background)
                }
                .padding(.vertical, 6)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                L03SectionTitle(text: L03Text.checks.text(lang))
                VStack(spacing: 0) {
                    check(L03Text.permission.text(lang), symbol: "location.fill", sub: nil, value: blocked ? L03Text.off.text(lang) : L03Text.on.text(lang), tint: blocked ? CheinColor.destructive : CheinColor.success) {
                        if blocked {
                            chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03Text.allowMap, confirm: L03Text.allow, destructive: false) {
                                mode = "normal"
                            })
                        } else {
                            chrome.say(L03Text.locationOn, lang)
                        }
                    }
                    check(L03Text.camera.text(lang), symbol: "camera.fill", sub: nil, value: L03Text.on.text(lang), tint: CheinColor.success) {
                        chrome.say(L03Text.cameraOn, lang)
                    }
                    check(L03Text.safety.text(lang), symbol: "flag.fill", sub: L03Text.safetySub.text(lang), value: nil) {
                        sheet = .safety
                    }
                }
                .padding(.vertical, 6)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Group {
                if starting {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .accessibilityLabel(L03Text.loading.text(lang))
                        .transition(.opacity)
                } else {
                    L03IconButton(title: L03Text.start.text(lang), symbol: "play.fill", enabled: !blocked, disabledReason: blocked ? L03Text.locationBlocks.text(lang) : nil) {
                        withAnimation(CheinMotion.glass) { starting = true }
                        Task {
                            try? await Task.sleep(for: .milliseconds(700))
                            starting = false
                            chrome.go(CheinLink.to("roam-session"))
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .background(LinearGradient(colors: [.clear, CheinColor.ground, CheinColor.ground], startPoint: .top, endPoint: .bottom))
        }
    }

    private var loading: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                CheinColor.textPrimary.opacity(0.06)
                    .frame(height: 260)
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ForEach(0..<4, id: \.self) { row in
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.textPrimary.opacity(0.06))
                            .frame(height: row == 0 ? 28 : row == 1 ? 16 : 120)
                            .containerRelativeFrame(.horizontal) { width, _ in
                                (width - 2 * CheinSpace.side) * (row == 0 ? 0.7 : row == 1 ? 0.5 : 1)
                            }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityLabel(L03Text.loading.text(lang))
    }

    private var map: some View {
        ZStack(alignment: .topLeading) {
            L03Map(
                lit: L03Data.litStart,
                showRoute: true,
                routeProgress: 0,
                pins: L03Data.livePOIs.map(L03Data.poi),
                viewport: L03Viewport(x: L03Data.startViewport.x, y: L03Data.startViewport.y, w: L03Data.startViewport.w, h: L03Data.startViewport.h),
                onPin: { sheet = .pin($0.id) }
            )
            HStack(spacing: L03Measure.tight) {
                Image(systemName: "mappin")
                    .font(.chein(.caption, weight: .semibold))
                Text(L03Text.tapPins.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.ground.opacity(0.6), in: Capsule())
            .padding(CheinSpace.cardGap)
        }
    }

    private func toggle(_ title: String, sub: String?, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(CheinColor.success)
        .padding(.horizontal, 18)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func choiceName(_ index: Int, _ choice: L03StartChoice) -> CheinCopy {
        guard index == 0, let topicID, let title = L03StartTopics.titles[topicID] else { return choice.name }
        return title
    }

    private func check(_ title: String, symbol: String, sub: String?, value: String?, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                L03CellIcon(symbol: symbol)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sub {
                        Text(sub)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: L03Measure.tight)
                if let value {
                    Text(value)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L03PressStyle())
    }

    private func askEnd() {
        chrome.ask(L03Dialog(title: L03Text.endLastTitle, message: L03Text.endLastMsg, confirm: L03Text.endSave, destructive: false) {
            mode = "normal"
        })
    }

    @ViewBuilder private func sheetView(_ item: StartSheet) -> some View {
        switch item {
        case .safety:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L03SheetHeader(title: L03Text.safety.text(lang)) { sheet = nil }
                    Text(L03Text.safety1.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.safety2.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.safety3.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    CheinButton(L03Text.gotIt.text(lang)) { sheet = nil }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.ground.ignoresSafeArea())
        case .pin(let id):
            L03SpotSheet(poi: L03Data.poi(id), onClose: { sheet = nil }, onLeave: { sheet = nil })
        }
    }
}

enum StartSheet: Identifiable, Equatable {
    case safety
    case pin(String)
    var id: String {
        switch self {
        case .safety: "safety"
        case .pin(let id): "pin-\(id)"
        }
    }
}

/// `P.data.topics` titles (proto/data.js) — roam-start shows the picked topic as its first route.
enum L03StartTopics {
    static let titles: [String: CheinCopy] = [
        "t1": CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
        "t2": CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"),
        "t3": CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"),
        "t4": CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"),
        "t5": CheinCopy(zh: "中年的一天", en: "A day in midlife"),
        "t6": CheinCopy(zh: "城市相机", en: "City Camera")
    ]
}

/// v36 .state-box used by the route picker and the live map.
struct RoamStatusPanel: View {
    var onPermission: (() -> Void)? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        let locked = onPermission != nil
        VStack(spacing: 14) {
            Image(systemName: locked ? "lock.fill" : "person.fill")
                .font(.chein(.title2, weight: .semibold))
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text((locked ? L03Text.locationOff : L03Text.signInTitle).text(lang))
                .font(.chein(.title3, weight: .bold))
            Text((locked ? L03Text.locationFollow : L03Text.signInDetail).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: 260)
            Button {
                taps += 1
                if let onPermission { onPermission() }
                else { chrome.go(CheinLink.to("login")) }
            } label: {
                Text((locked ? L03Text.goTurnOn : L03Text.signIn).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.card)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L03PressStyle())
            .cheinHaptic(.medium, trigger: taps)
            .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(CheinColor.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, 32)
        .background(CheinColor.settingsGround.opacity(locked ? 0.75 : 0), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }
}
