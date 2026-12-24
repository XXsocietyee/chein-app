import CheinRoute
import CheinDesign
import SwiftUI

// ui-1 st-privacy (WIP) — design/ui1-1222 ui1-settings phone A1: 隐私与定位 › 你的数据.
// Three rows: 使用数据 (switch), 我的资料副本 (→ my-data-copy, lane st-data-copy), 同意记录 (→ consent-record).
// Every row is behind its server switch: a row the server does not offer is left out, never shown as an error.
// The app registers `PrivacyYourDataSource` (App/CheinDataPrivacyYourDataLive.swift). With nothing registered (previews,
// CheinHost, unit tests) the group shows the design's sample rows in Debug only, and nothing in Release.

public enum PrivacyUsageRead: Sendable, Equatable {
    /// The server does not offer the switch (route not admitted, 404, unreadable answer).
    case hidden
    case ready(on: Bool)
    /// Signed out: the choice lives on this phone and is sent right after sign-in. Off until the person turns it on.
    case onPhone(on: Bool)
}

public enum PrivacyUsageWrite: Sendable, Equatable {
    case saved(on: Bool)
    /// The switch goes back and the page offers 重试 (network, ANALYTICS_PREFERENCE_UNAVAILABLE, 20 a minute).
    case failed
    case signInRequired
}

public struct ConsentRecordItem: Sendable, Equatable, Identifiable {
    /// The record's `requestId`; it opens the original text.
    public let id: String
    public let titleZh: String
    public let titleEn: String
    /// `docVersion` as the server sends it.
    public let version: String
    public let date: Date?
    public let revoked: Bool
    /// `document.availability == SOURCE_AVAILABLE`.
    public let sourceAvailable: Bool

    public init(id: String, titleZh: String, titleEn: String, version: String, date: Date?, revoked: Bool, sourceAvailable: Bool) {
        self.id = id; self.titleZh = titleZh; self.titleEn = titleEn; self.version = version
        self.date = date; self.revoked = revoked; self.sourceAvailable = sourceAvailable
    }
}

public enum ConsentRecordRead: Sendable, Equatable {
    /// 403 / not admitted: hide 同意记录.
    case notOffered
    case failed
    case page([ConsentRecordItem], next: String?)
}

public struct ConsentRecordOriginal: Sendable, Equatable {
    public let title: String
    public let content: String
    public let version: String
    public init(title: String, content: String, version: String) { self.title = title; self.content = content; self.version = version }
}

@MainActor public protocol PrivacyYourDataSource: AnyObject {
    func privacyUsage() async -> PrivacyUsageRead
    func privacyUsageSet(_ on: Bool) async -> PrivacyUsageWrite
    /// `/api/config/features → personalDataCopy == true` and signed in.
    func privacyDataCopyOffered() async -> Bool
    func consentRecords(before cursor: String?) async -> ConsentRecordRead
    /// Nil when the text could not be read; the row then says so in a toast.
    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginal?
}

@MainActor enum PrivacyYourDataResolver {
    static var source: PrivacyYourDataSource? { CheinData.resolve(PrivacyYourDataSource.self) }
}

/// What 你的数据 knows: the server's three offers and the usage switch. The page owns it and loads it from a view that is
/// always on screen (`PrivacyScreen`), because the group is empty until the answers arrive and an empty view's `.task`
/// never runs (the group stayed empty for good).
@MainActor final class PrivacyYourDataModel: ObservableObject {
    @Published var usage: PrivacyUsageRead?
    @Published var usageOn = false
    @Published var saving = false
    @Published var failed = false
    @Published var copyOffered = false
    @Published var consentOffered = false
    var window = PrivacyUsageWindow()

    var showsUsage: Bool { if let usage, usage != .hidden { return true }; return false }
    var showsGroup: Bool { showsUsage || copyOffered || consentOffered }

    /// The registered source; in CheinHost `privacy@live` the scripted one that answers late (DEBUG only).
    static func source(state: String) -> PrivacyYourDataSource? {
        if let live = PrivacyYourDataResolver.source { return live }
        #if DEBUG
        if CheinData.samplesAllowed, state == "live" { return PrivacyYourDataLateSample.shared }
        #endif
        return nil
    }

    /// `state` is the page's review state (proto usage-on, usage-failed, copy-off, consent-off, data-server-off, signed-out).
    func load(state: String) async {
        failed = false
        guard let source = Self.source(state: state) else {
            // Samples: Debug previews / CheinHost only.
            guard CheinData.showsSample("privacy"), state != "data-server-off" else { usage = .hidden; return }
            usageOn = state == "usage-on"
            usage = state == "signed-out" ? .onPhone(on: usageOn) : .ready(on: usageOn)
            copyOffered = !["copy-off", "signed-out"].contains(state)
            consentOffered = !["consent-off", "signed-out"].contains(state)
            failed = state == "usage-failed"
            return
        }
        async let read = source.privacyUsage()
        async let copy = source.privacyDataCopyOffered()
        async let records = source.consentRecords(before: nil)
        let (u, c, r) = await (read, copy, records)
        guard !Task.isCancelled else { return }
        usage = u
        switch u {
        case .ready(let on), .onPhone(let on): usageOn = on
        case .hidden: break
        }
        copyOffered = c
        if case .notOffered = r { consentOffered = false } else { consentOffered = true }
        // A failed first page still shows the row: the page itself has the error state and 重试.
    }
}

/// The group on 隐私与定位, between the location rows and 我的待审媒体. It draws what `model` holds; the page loads it.
struct PrivacyYourDataGroup: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var hub: AccountHub
    @ObservedObject var model: PrivacyYourDataModel
    /// Review state of the page (proto states usage-on, usage-failed, copy-off, consent-off, data-server-off, signed-out).
    let state: String

    var body: some View {
        if model.showsGroup {
            AccountSectionTitle(title: C("你的数据", "Your data"))
                .padding(.vertical, -CheinSpace.cardGap)
            AccountGroup(rise: 2) {
                if model.showsUsage { usageRow }
                if model.copyOffered {
                    AccountRow(title: C("我的资料副本", "Copy of my data"), systemImage: "arrow.down.to.line", tint: PrivacyYourDataStyle.well) {
                        hub.go("my-data-copy")
                    }
                }
                if model.consentOffered {
                    AccountRow(title: C("同意记录", "Consent history"), systemImage: "doc.badge.checkmark", tint: PrivacyYourDataStyle.well) {
                        hub.go("consent-record")
                    }
                }
            }
            if model.failed {
                AccountBanner(tone: .failure, text: C("使用数据设置未更新", "Usage data setting not updated"), actionTitle: C("重试", "Try again"), busy: model.saving) {
                    set(!model.usageOn)
                }
            }
        }
    }

    private var usageRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "chart.bar")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                .background(PrivacyYourDataStyle.well, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            // System switch (NATIVE-RULES §1: no custom switches); the label and its line are one element.
            Toggle(isOn: Binding(get: { model.usageOn }, set: { set($0) })) {
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(C("使用数据", "Usage data")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    // What it is for, next to the switch that asks for it: the one line consent needs.
                    Text(hub.text(C("用于改进服务和推荐", "Improves the app and suggestions")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.chein)
            .disabled(model.saving)
        }
        .padding(.vertical, (62 - CheinHit.minimum) / 2)
        .frame(minHeight: 56)
        .padding(.horizontal, 18)
    }

    private func set(_ next: Bool) {
        guard !model.saving else { return }
        let before = model.usageOn
        guard model.window.admit(Date()) else {
            model.failed = true; hub.pulse(.warning); return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { model.usageOn = next }
        hub.pulse(.selection)
        guard let source = PrivacyYourDataModel.source(state: state) else {
            if state == "usage-failed" { revert(to: before) }
            return
        }
        model.saving = true
        Task { @MainActor in
            let result = await source.privacyUsageSet(next)
            model.saving = false
            switch result {
            case .saved(let on):
                model.failed = false
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { model.usageOn = on }
            case .failed:
                revert(to: before)
            case .signInRequired:
                revert(to: before)
                hub.say(C("请先登录", "Sign in first"), haptic: .warning)
            }
        }
    }

    private func revert(to value: Bool) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { model.usageOn = value; model.failed = true }
        hub.pulse(.warning)
    }
}

/// Client copy of the server's 20 changes a minute, so the 21st never leaves the phone.
struct PrivacyUsageWindow: Equatable {
    static let limit = 20
    private(set) var stamps: [Date] = []
    mutating func admit(_ now: Date) -> Bool {
        stamps.removeAll { now.timeIntervalSince($0) >= 60 }
        guard stamps.count < Self.limit else { return false }
        stamps.append(now); return true
    }
}

enum PrivacyYourDataStyle {
    /// The approved page's own tile for a row without a colour, as on 漫游定位.
    static var well: Color { CheinPaper.leadWell }
}

#if DEBUG
/// CheinHost `privacy@live`: the live 你的数据 with scripted answers that arrive after the page is on screen, so the
/// picture proves the group loads by itself (it stayed empty while its own `.task` hung on the empty group).
@MainActor final class PrivacyYourDataLateSample: PrivacyYourDataSource {
    static let shared = PrivacyYourDataLateSample()
    private var on = false
    private let delay: Duration = .seconds(1.2)

    func privacyUsage() async -> PrivacyUsageRead {
        try? await Task.sleep(for: delay)
        return .ready(on: on)
    }

    func privacyUsageSet(_ on: Bool) async -> PrivacyUsageWrite {
        try? await Task.sleep(for: .seconds(0.4))
        self.on = on
        return .saved(on: on)
    }

    func privacyDataCopyOffered() async -> Bool {
        try? await Task.sleep(for: delay)
        return true
    }

    func consentRecords(before cursor: String?) async -> ConsentRecordRead {
        try? await Task.sleep(for: delay)
        return .page([], next: nil)
    }

    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginal? { nil }
}
#endif
