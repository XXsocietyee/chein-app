import CheinRoute
import CheinDesign
import SwiftUI

// ui-1 st-privacy (WIP) — design/ui1-1222 ui1-settings phone A1: 隐私与定位 › 你的数据.
// Three rows: 使用数据 (switch), 我的资料副本 (→ my-data-copy, lane st-data-copy), 我同意过的 (→ consent-record).
// Every row is behind its server switch: a row the server does not offer is left out, never shown as an error.
// The app registers `PrivacyYourDataSource` (App/CheinDataPrivacyYourDataLive.swift). With nothing registered (previews,
// CheinHost, unit tests) the group shows the design's sample rows in Debug only, and nothing in Release.

public enum PrivacyUsageRead: Sendable, Equatable {
    /// The server does not offer the switch (route not admitted, 404, unreadable answer).
    case hidden
    case ready(on: Bool)
    /// Signed out: the choice lives on this phone and is sent right after sign-in.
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
    /// 403 / not admitted: hide 我同意过的.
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

/// The group on 隐私与定位, between the location rows and 我的待审媒体.
struct PrivacyYourDataGroup: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var hub: AccountHub
    /// Review state of the page (proto states usage-off, usage-failed, copy-off, consent-off, data-server-off, signed-out).
    let state: String

    @State private var usage: PrivacyUsageRead?
    @State private var usageOn = true
    @State private var saving = false
    @State private var failed = false
    @State private var copyOffered = false
    @State private var consentOffered = false
    @State private var window = PrivacyUsageWindow()

    private var signedOut: Bool { state == "signed-out" || { if case .onPhone = usage { return true }; return false }() }
    private var showsUsage: Bool { if let usage, usage != .hidden { return true }; return false }

    var body: some View {
        Group {
            if showsUsage || copyOffered || consentOffered {
                AccountSectionTitle(title: C("你的数据", "Your data"))
                    .padding(.vertical, -CheinSpace.cardGap)
                AccountGroup(rise: 2) {
                    if showsUsage { usageRow }
                    if copyOffered {
                        AccountRow(title: C("我的资料副本", "Copy of my data"), systemImage: "arrow.down.to.line", tint: PrivacyYourDataStyle.well) {
                            hub.go("my-data-copy")
                        }
                    }
                    if consentOffered {
                        AccountRow(title: C("我同意过的", "What I agreed to"), systemImage: "doc.badge.checkmark", tint: PrivacyYourDataStyle.well) {
                            hub.go("consent-record")
                        }
                    }
                }
                if failed {
                    AccountBanner(tone: .failure, text: C("使用数据没有改成，请重试", "Usage data wasn't changed. Try again."), actionTitle: C("重试", "Try again"), busy: saving) {
                        set(!usageOn)
                    }
                }
            }
        }
        .task(id: state) { await load() }
    }

    private var usageRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "chart.bar")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                .background(PrivacyYourDataStyle.well, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            // System switch (NATIVE-RULES §1: no custom switches); the label and its state line are one element.
            Toggle(isOn: Binding(get: { usageOn }, set: { set($0) })) {
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(C("使用数据", "Usage data")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(hub.text(subtitle))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.chein)
            .disabled(saving)
        }
        .padding(.vertical, (62 - CheinHit.minimum) / 2)
        .frame(minHeight: 56)
        .padding(.horizontal, 18)
    }

    private var subtitle: CheinCopy {
        if signedOut { return C("保存在本机，登录后同步", "Kept on this phone until you sign in") }
        return usageOn ? C("正在发送", "Sending") : C("已停止", "Stopped")
    }

    private func load() async {
        failed = false
        guard let source = PrivacyYourDataResolver.source else {
            // Samples: Debug previews / CheinHost only.
            guard CheinData.showsSample("privacy"), state != "data-server-off" else { usage = .hidden; return }
            usage = state == "signed-out" ? .onPhone(on: true) : .ready(on: state != "usage-off")
            if case .ready(let on) = usage { usageOn = on } else { usageOn = true }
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

    private func set(_ next: Bool) {
        guard !saving else { return }
        let before = usageOn
        guard window.admit(Date()) else {
            failed = true; hub.pulse(.warning); return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { usageOn = next }
        hub.pulse(.selection)
        guard let source = PrivacyYourDataResolver.source else {
            if state == "usage-failed" { revert(to: before) }
            return
        }
        saving = true
        Task { @MainActor in
            let result = await source.privacyUsageSet(next)
            saving = false
            switch result {
            case .saved(let on):
                failed = false
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { usageOn = on }
            case .failed:
                revert(to: before)
            case .signInRequired:
                revert(to: before)
                hub.say(C("登录后再改", "Sign in to change this"), haptic: .warning)
            }
        }
    }

    private func revert(to value: Bool) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { usageOn = value; failed = true }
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
    /// Black-and-white icon well for this page (owner rule: black, white and grey only). CheinPaper has no neutral
    /// well other than `leadWell`; listed under "For U10" in the PR.
    static var well: Color { CheinPaper.leadWell }
}
