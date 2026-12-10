import SwiftUI

/// MP `pages/club/detail` 管理 quick action (CLB-G02): 扫码核销 for the owner, an admin, or
/// `club:activity:manage`. `scan=1` starts the camera once the page has loaded.
/// - CLB-detail-35: 出示二维码 for the owner, an admin or `club:event:checkin` (MP wxml:375-380, js:1078-1101).
/// - CLB-G06: 设置 for every 管理 viewer (MP wxml:390-394, `onSettings` js:3571-3575).
@MainActor struct ClubManageQuickActions: View {
    let canScan: Bool
    let canGovern: Bool
    let canManageActivities: Bool
    var autoStartScan = false
    /// The manage grid owns the visible actions. Sheets and `scan=1` stay on this view.
    var showsRows = true
    var scanRequest: Binding<Bool> = .constant(false)
    let submitScan: ((_ raw: String, _ canGovern: Bool, _ canManageActivities: Bool) async throws -> Bool)?
    var onConsumeAutoStart: () -> Void = {}
    /// CLB-G06: 设置 opens the 俱乐部设置 sheet. Nil hides it.
    var onSettings: (() -> Void)? = nil
    /// CLB-detail-35: 出示二维码. Nil hides it.
    var onGroupCode: (() -> Void)? = nil
    /// V14 hub quick actions: 活动日历, 公开活动, 频道数据. Nil hides each pill.
    var onEventCalendar: (() -> Void)? = nil
    var onPublicActivities: (() -> Void)? = nil
    var onStatsOverview: (() -> Void)? = nil

    @State private var scanning = false
    @State private var busy = false
    @State private var wrongEntry: LocalizedStringKey?
    @State private var resultTitle: LocalizedStringKey?
    @State private var resultMessage: String?
    @State private var showsResult = false

    private var scanOffered: Bool { canScan && submitScan != nil }
    private var hasHubActions: Bool {
        onEventCalendar != nil || onPublicActivities != nil || onStatsOverview != nil
    }

    var body: some View {
        Group {
            if showsRows, scanOffered || onSettings != nil || onGroupCode != nil || hasHubActions {
                Section {
                    if hasHubActions {
                        ClubDetailQuickHubRow(
                            onEventCalendar: onEventCalendar,
                            onPublicActivities: onPublicActivities,
                            onStatsOverview: onStatsOverview
                        )
                    }
                    if scanOffered {
                        Button {
                            scanning = true
                        } label: {
                            Label("club.quick.scan", systemImage: "qrcode.viewfinder")
                        }
                        .disabled(busy)
                        .accessibilityLabel(Text("club.quick.scan.a11y"))
                        .accessibilityIdentifier("club.quick.scan")
                    }
                    if let onGroupCode {
                        Button(action: onGroupCode) {
                            Label("club.quick.groupCode", systemImage: "qrcode")
                        }
                        .accessibilityIdentifier("club.quick.groupCode")
                    }
                    if let onSettings {
                        Button(action: onSettings) {
                            Label("club.quick.settings", systemImage: "gearshape")
                        }
                        .accessibilityLabel(Text("clubR8.settings.open"))
                        .accessibilityIdentifier("club.quick.settings")
                    }
                }
            }
        }
        .task {
            guard autoStartScan, scanOffered else { return }
            scanning = true
            onConsumeAutoStart()
        }
        .onChange(of: scanRequest.wrappedValue) { _, requested in
            guard requested, scanOffered else { return }
            scanning = true
            scanRequest.wrappedValue = false
        }
        .cySheet(isPresented: $scanning) {
                NativeQRScanner { raw in
                    scanning = false
                    Task { await handle(raw) }
                }
                .cySheet(detents: [.large])
            }
            .cyDialogSheet(Text("club.scan.wrongEntry"), isPresented: Binding(get: { wrongEntry != nil }, set: { if !$0 { wrongEntry = nil } })) {
                Button("club.scan.gotIt", role: .cancel) {}
            } message: {
                if let wrongEntry { Text(wrongEntry) }
            }
        .cyDialogSheet(resultTitle.map { Text($0) } ?? Text(verbatim: ""), isPresented: $showsResult) {
            Button("club.scan.ok", role: .cancel) {}
        } message: {
            if let resultMessage { Text(verbatim: resultMessage) }
        }
    }

    /// `ClubScanRoute` explains a bad code in Chinese. The alert uses the matching catalog key.
    static func invalidKey(_ message: String) -> LocalizedStringKey {
        switch message {
        case "这是主题席位码，请由本场带队者从带队核销入口扫码": return "club.scan.invalid.topicSeat"
        case "这是节点核销码，请从「城市节点」页扫码核销": return "club.scan.invalid.cityNode"
        case "暂不支持此动态码": return "club.scan.invalid.unsupported"
        default: return "club.scan.invalid.format"
        }
    }

    static func successKey(kind: String) -> LocalizedStringKey {
        switch kind {
        case "group": return "club.scan.success.group"
        case "dynamic-ticket", "legacy-ticket": return "club.scan.success.ticket"
        default: return "club.scan.success.coupon"
        }
    }

    private func handle(_ raw: String) async {
        switch ClubScanRoute.resolve(raw) {
        case let .invalid(message, _, _):
            wrongEntry = Self.invalidKey(message)
        case let .ready(matched):
            guard let submitScan, !busy else {
                resultTitle = "club.scan.busy"; resultMessage = nil; showsResult = true; return
            }
            busy = true
            defer { busy = false }
            do {
                if try await submitScan(raw, canGovern, canManageActivities) {
                    resultTitle = Self.successKey(kind: matched.kind); resultMessage = nil
                } else {
                    resultTitle = "club.scan.failed"; resultMessage = nil
                }
            } catch let refusal as MPGapServerRefusal {
                resultTitle = "club.scan.failed"; resultMessage = refusal.message
            } catch {
                resultTitle = "club.scan.unknown"; resultMessage = nil
            }
            showsResult = true
        }
    }
}

/// OLED dark Liquid Glass quick-action pills for the club detail hub:
/// 活动日历 (`ClubEventCalendarView`), 公开活动 (`ClubPublicActivityListView`), and 频道数据 (`ClubStatsOverviewView`).
@MainActor struct ClubDetailQuickHubRow: View {
    var onEventCalendar: (() -> Void)? = nil
    var onPublicActivities: (() -> Void)? = nil
    var onStatsOverview: (() -> Void)? = nil

    @Environment(\.locale) private var locale

    private var hasAnyAction: Bool {
        onEventCalendar != nil || onPublicActivities != nil || onStatsOverview != nil
    }

    var body: some View {
        if hasAnyAction {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    if let onEventCalendar {
                        hubPill(
                            title: appLocalized("club.quick.calendar", locale: locale),
                            systemImage: "calendar",
                            identifier: "club.quick.calendar",
                            action: onEventCalendar
                        )
                    }
                    if let onPublicActivities {
                        hubPill(
                            title: appLocalized("club.quick.publicActivities", locale: locale),
                            systemImage: "sparkles.rectangle.stack",
                            identifier: "club.quick.publicActivities",
                            action: onPublicActivities
                        )
                    }
                    if let onStatsOverview {
                        hubPill(
                            title: appLocalized("club.quick.statsOverview", locale: locale),
                            systemImage: "chart.bar.xaxis",
                            identifier: "club.quick.statsOverview",
                            action: onStatsOverview
                        )
                    }
                }
            }
            .accessibilityIdentifier("club.quick.hubRow")
        }
    }

    private func hubPill(title: String, systemImage: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            CYHaptic.select()
            action()
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: systemImage)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .frame(minHeight: CYDS.Size.touch)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
