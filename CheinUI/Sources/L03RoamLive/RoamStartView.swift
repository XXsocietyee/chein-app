import SwiftUI
import CheinDesign

struct RoamStartPage: View {
    var state: String
    var isRoot: Bool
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
                L03StateBox(symbol: "person", title: L03Text.signInTitle.text(lang), detail: L03Text.signInDetail.text(lang), actionTitle: L03Text.signIn.text(lang)) {
                    chrome.go("login")
                }
            } else if shown == "loading" {
                L03Skeleton(rows: 5)
            } else {
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(L03Text.start.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .sheet(item: $sheet) { item in
            sheetView(item).l03DetentLarge(item == .safety)
        }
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
                if shown == "in-progress" {
                    L03Banner(text: L03Text.unfinished.text(lang))
                        .padding(.top, CheinSpace.side)
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.endSave.text(lang), kind: .secondary) { askEnd() }
                        CheinButton(L03Text.resume.text(lang)) { chrome.go("roam-session") }
                    }
                    .padding(CheinSpace.side)
                }
                map
                    .frame(height: L03Measure.mapBand)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(CheinSpace.side)
                L03SectionTitle(text: L03Text.pickRoute.text(lang))
                VStack(spacing: 0) {
                    ForEach(Array(L03Data.choices.enumerated()), id: \.element.id) { index, choice in
                        Button {
                            picked = index
                            chrome.say(L03Text.selected.text(lang) + choice.name.text(lang))
                        } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: choice.symbol)
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(L03Paint.color(choice.tone), in: CheinRadius.continuous(CheinRadius.s))
                                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                                    Text(choice.name.text(lang))
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(choice.detail.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: L03Measure.tight)
                                if picked == index {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(CheinColor.success)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                L03SectionTitle(text: L03Text.settings.text(lang))
                VStack(spacing: 0) {
                    toggle(L03Text.record.text(lang), sub: L03Text.recordSub.text(lang), on: $record)
                    toggle(L03Text.notify.text(lang), sub: nil, on: $notify)
                    toggle(L03Text.background.text(lang), sub: L03Text.backgroundSub.text(lang), on: $background)
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                L03SectionTitle(text: L03Text.checks.text(lang))
                VStack(spacing: 0) {
                    check(L03Text.permission.text(lang), value: blocked ? L03Text.off.text(lang) : L03Text.on.text(lang), tint: blocked ? CheinColor.destructive : CheinColor.success) {
                        if blocked {
                            chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03Text.allowMap, confirm: L03Text.allow, destructive: false) {
                                mode = "normal"
                                chrome.say(L03Text.locationOn, lang)
                            })
                        } else {
                            chrome.say(L03Text.locationOn, lang)
                        }
                    }
                    check(L03Text.camera.text(lang), value: L03Text.on.text(lang), tint: CheinColor.success) {
                        chrome.say(L03Text.cameraOn, lang)
                    }
                    check(L03Text.safety.text(lang), value: nil, tint: CheinColor.warning) {
                        sheet = .safety
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                CheinButton(L03Text.start.text(lang), enabled: !blocked && !starting, disabledReason: blocked ? L03Text.locationBlocks.text(lang) : nil) {
                    starting = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(700))
                        starting = false
                        chrome.go("roam-session")
                    }
                }
                .padding(CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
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
            L03Tag(text: L03Text.tapPins.text(lang))
                .padding(L03Measure.tight)
        }
    }

    private func toggle(_ title: String, sub: String?, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub {
                    Text(sub)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(CheinColor.accent)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func check(_ title: String, value: String?, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                Circle().fill(tint).frame(width: CheinRadius.m, height: CheinRadius.m)
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: L03Measure.tight)
                if let value {
                    Text(value)
                        .font(.chein(.body))
                        .foregroundStyle(tint)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func askEnd() {
        chrome.ask(L03Dialog(title: L03Text.endLastTitle, message: L03Text.endLastMsg, confirm: L03Text.endSave, destructive: true) {
            mode = "normal"
            chrome.say(lang == .en ? "Saved the 1.4 km and the blocks you lit" : "已保存已走的 1.4 km 和点亮的街区")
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
            L03SpotSheet(poi: L03Data.poi(id))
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
