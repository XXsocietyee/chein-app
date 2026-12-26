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
    /// False when the list says the text was not kept. True when it was kept or the list does not say.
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

public enum ConsentRecordOriginalRead: Sendable, Equatable {
    case text(ConsentRecordOriginal)
    /// The server answered and has no text for this record: the row becomes 原文未保存.
    case notKept
    /// The text could not be read; the row says so in a toast and can be tapped again.
    case failed
}

@MainActor public protocol PrivacyYourDataSource: AnyObject {
    func privacyUsage() async -> PrivacyUsageRead
    func privacyUsageSet(_ on: Bool) async -> PrivacyUsageWrite
    /// Signed in, and the page 我的资料副本 has something to offer (its switch, its route, a proof this phone can give).
    func privacyDataCopyOffered() async -> Bool
    func consentRecords(before cursor: String?) async -> ConsentRecordRead
    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginalRead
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
    /// Counts each change twice, when it goes out and when its answer is here, so a read that began before the answer
    /// never puts the old value back.
    private(set) var changes = 0
    var window = PrivacyUsageWindow()

    var showsUsage: Bool { if let usage, usage != .hidden { return true }; return false }
    var showsGroup: Bool { showsUsage || copyOffered || consentOffered }
    /// The server has not answered yet: a spinner stands where the switch goes, so no position is claimed and no second
    /// tap is possible. Signed out the choice is this phone's own and needs no answer.
    var waiting: Bool { if saving, case .ready = usage { return true }; return false }

    /// A change goes out. The value shown stays the confirmed one until `finish`.
    func begin(_ next: Bool) {
        saving = true
        changes += 1
        if case .onPhone = usage { usageOn = next }
    }

    /// The answer. False when the server does not hold what was asked for; the switch shows what it does hold.
    @discardableResult
    func finish(_ result: PrivacyUsageWrite, wanted: Bool) -> Bool {
        saving = false
        changes += 1
        if case .saved(let on) = result {
            if case .onPhone = usage { usage = .onPhone(on: on) } else { usage = .ready(on: on) }
        }
        if let usage {
            switch usage {
            case .ready(let on), .onPhone(let on): usageOn = on
            case .hidden: break
            }
        }
        failed = result != .saved(on: wanted)
        return !failed
    }

    /// `state` is the page's review state (proto usage-on, usage-failed, copy-off, consent-off, data-server-off, signed-out).
    func load(state: String) async {
        failed = false
        guard let source = PrivacyYourDataResolver.source else {
            // Samples: Debug previews / CheinHost only.
            guard CheinData.showsSample("privacy"), state != "data-server-off" else { usage = .hidden; return }
            usageOn = state == "usage-on"
            usage = state == "signed-out" ? .onPhone(on: usageOn) : .ready(on: usageOn)
            copyOffered = !["copy-off", "signed-out"].contains(state)
            consentOffered = !["consent-off", "signed-out"].contains(state)
            failed = state == "usage-failed"
            return
        }
        let before = changes
        async let read = source.privacyUsage()
        async let copy = source.privacyDataCopyOffered()
        async let records = source.consentRecords(before: nil)
        let (u, c, r) = await (read, copy, records)
        guard !Task.isCancelled else { return }
        // A change that is being saved, or was saved since this read began, is newer than what the read says.
        if !saving, before == changes {
            usage = u
            switch u {
            case .ready(let on), .onPhone(let on): usageOn = on
            case .hidden: break
            }
        }
        copyOffered = c
        if case .notOffered = r { consentOffered = false } else { consentOffered = true }
        // A failed first page still shows the row: the page itself has the error state and 重试.
    }
}

/// The group on 隐私与定位, between the location rows and 我的照片审核. It draws what `model` holds; the page loads it.
struct PrivacyYourDataGroup: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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
                    AccountRow(title: C("同意记录", "Consent history"), systemImage: "checkmark.rectangle.portrait", tint: PrivacyYourDataStyle.well) {
                        hub.go("consent-record")
                    }
                }
            }
            if model.failed {
                AccountBanner(tone: .plain, text: C("使用数据设置未更新", "Usage data setting not updated"), actionTitle: C("重试", "Try again"), busy: model.saving, glyph: "exclamationmark.triangle") {
                    set(!model.usageOn)
                }
                // `.pad > .banner`: 32 pt from the edge.
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var usageRow: some View {
        // QA-387: stacked at accessibility sizes, as the other rows of the page.
        AccountRowLayout.line(typeSize, spacing: 12).callAsFunction {
            // Drawn into a 20 pt box: it stays inside its tile at every text size.
            Image(systemName: "chart.bar")
                .resizable()
                .scaledToFit()
                .font(.chein(.body, weight: .semibold))
                .cheinBarText()
                .frame(width: PrivacyYourDataStyle.symbol, height: PrivacyYourDataStyle.symbol)
                .foregroundStyle(Color.white)
                .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                .background(PrivacyYourDataStyle.well, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            if model.waiting {
                HStack(spacing: 12) {
                    usageLabel
                        .frame(maxWidth: .infinity, alignment: .leading)
                    AccountSpinner(size: CheinRadius.m + 2)
                        .frame(minWidth: CheinHit.minimum)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(hub.text(C("正在保存", "Saving"))))
            } else {
                // System switch (NATIVE-RULES §1: no custom switches); the label and its line are one element.
                Toggle(isOn: Binding(get: { model.usageOn }, set: { set($0) })) { usageLabel }
                    .toggleStyle(.cheinSwitchOnly) // a consent: the switch alone toggles it
                    .disabled(model.saving)
            }
        }
        .padding(.vertical, (62 - CheinHit.minimum) / 2 + PrivacyMetrics.twoLine)
        .frame(minHeight: 56)
        .padding(.horizontal, 18)
        .l15SpokenSwitch(C("使用数据", "Usage data"), hint: C("用于改进服务和推荐", "Improves the app and suggestions"),
                         isOn: model.waiting ? nil : model.usageOn, waiting: L15SpokenSwitch.saving, lang: hub.lang) { set($0) }
    }

    private var usageLabel: some View {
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

    private func set(_ next: Bool) {
        guard !model.saving else { return }
        guard model.window.admit(Date()) else {
            model.failed = true; hub.pulse(.warning); return
        }
        hub.pulse(.selection)
        guard let source = PrivacyYourDataResolver.source else {
            // Samples answer at once.
            show(state == "usage-failed" ? .failed : .saved(on: next), wanted: next)
            return
        }
        model.begin(next)
        Task { @MainActor in
            let result = await source.privacyUsageSet(next)
            show(result, wanted: next)
            if result == .signInRequired { hub.say(C("请先登录", "Sign in first"), haptic: .warning) }
        }
    }

    private func show(_ result: PrivacyUsageWrite, wanted: Bool) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { _ = model.finish(result, wanted: wanted) }
        if model.failed { hub.pulse(.warning) }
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
    static let symbol: CGFloat = 20
}
