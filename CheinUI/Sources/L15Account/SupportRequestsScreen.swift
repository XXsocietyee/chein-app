import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// st-support · phones C1 (客服记录) and C2 (一条记录（点编号复制）), design/ui1-1222 `ui1-settings/index.html`.
// Page id `support-requests`; with `params["no"]` (a valid CS/CK number) it is one request.

struct SupportRequestsScreen: View {
    let state: String
    let params: [String: String]

    var body: some View {
        if let number = params["no"], SupportRequestsRules.validNumber(number) {
            SupportRequestDetailScreen(number: number, state: state)
        } else if let number = Self.sampleOne(state) {
            SupportRequestDetailScreen(number: number, state: "normal")
        } else {
            SupportRequestListScreen(state: state)
        }
    }
}

extension SupportRequestsScreen {
    /// CheinHost `support-requests@steps` (proto C2, one request with its steps): the first sample request. Debug
    /// samples only; a Release build has no such state and keeps the list.
    @MainActor static func sampleOne(_ state: String) -> String? {
        #if DEBUG
        guard state == "steps", CheinData.samplesAllowed, SupportRequestsSource.data == nil else { return nil }
        return SupportRequestsSample.rows().first?.number
        #else
        return nil
        #endif
    }
}

/// One loading outcome both screens share.
/// Texts of 客服记录 as its approved HTML writes them (#882).
enum SupportRequestsCopy {
    /// The list's and the detail's load error.
    static let loadFailed = C("加载失败", "Couldn't load")
    static let loadFailedDetail = C("网络异常，请稍后重试", "Network error. Please try again later.")
    static let newRequest = C("提交反馈", "Send feedback")
}

enum SupportRequestsPhase: Equatable {
    case loading, normal, empty, error, signedOut, off, missing

    /// Prototype / CheinHost state names (Catalog states) → phase. Debug samples only.
    init(sampleState: String) {
        switch sampleState {
        case "loading": self = .loading
        case "empty": self = .empty
        case "error": self = .error
        case "signed-out": self = .signedOut
        case "off": self = .off
        case "missing": self = .missing
        default: self = .normal
        }
    }
}

// MARK: C1 · 客服记录

private struct SupportRequestListScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: String
    @State private var phase: SupportRequestsPhase = .loading
    @State private var rows: [SupportRequestSummary] = []
    @State private var next: Int64?
    @State private var loadingMore = false
    @State private var moreFailed = false

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // `.lt2`: 30 pt bold title.
                    AccountLargeTitle(title: C("客服记录", "Support requests"))
                    content
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .refreshable { await Task { @MainActor in await load(reset: true) }.value }
            .background(SupportRequestsPalette.ground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if phase != .signedOut && phase != .off { SupportRequestsWriteButton() }
            }
        }
        .background(SupportRequestsPalette.ground.ignoresSafeArea())
        // Runs again each time the page shows: after 提交反馈 the new request is on top.
        .task { await load(reset: false) }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: phase)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            // `.st-sup .sk`: four 88 pt cards where the requests go.
            SupportRequestSkeleton(heights: [88, 88, 88, 88])
        case .signedOut:
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Sign in to view"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go(CheinLink.to("login")) }
        case .off, .missing:
            // The server does not offer it: a plain line, never an error.
            AccountStatus(systemImage: "tray", title: C("客服记录暂不可用", "Support requests aren’t available"))
        case .error:
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: SupportRequestsCopy.loadFailed,
                detail: SupportRequestsCopy.loadFailedDetail,
                actionTitle: C("重试", "Retry")
            ) { Task { await load(reset: true) } }
        case .empty:
            AccountStatus(systemImage: "tray", title: C("还没有客服记录", "No support requests yet"))
        case .normal:
            LazyVStack(spacing: 12) {
                ForEach(rows) { row in
                    SupportRequestCard(row: row) {
                        hub.go("support-requests", params: ["no": row.number])
                    }
                    .onAppear { if row.id == rows.last?.id { Task { await loadMore() } } }
                }
                if loadingMore {
                    ProgressView().frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                } else if moreFailed {
                    Button(hub.text(C("加载更多", "Load more"))) { Task { await loadMore(force: true) } }
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(SupportRequestsPalette.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func load(reset: Bool) async {
        guard let data = SupportRequestsSource.data else {
            #if DEBUG
            if CheinData.samplesAllowed {
                phase = SupportRequestsPhase(sampleState: state)
                rows = phase == .normal ? SupportRequestsSample.rows() : []
                return
            }
            #endif
            phase = .off
            return
        }
        guard data.isSignedIn else { rows = []; next = nil; phase = .signedOut; return }
        if rows.isEmpty { phase = .loading }
        let read = await data.supportRequests(cursor: 0)
        guard !Task.isCancelled else { return }
        switch read {
        case .loaded(let page):
            // Back from one request: the older pages already read stay, and with them the place in the list.
            let keepsOlder = !reset && rows.count > page.items.count
            rows = keepsOlder ? SupportRequestsRules.merge(page.items, rows) : page.items
            if !keepsOlder { next = page.next }
            moreFailed = false
            phase = page.items.isEmpty ? .empty : .normal
        case .signedOut: rows = []; phase = .signedOut
        case .off, .missing: rows = []; phase = .off
        case .failed:
            // A failed refresh keeps the rows already shown.
            if rows.isEmpty { phase = .error } else { hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning) }
        }
    }

    private func loadMore(force: Bool = false) async {
        guard let data = SupportRequestsSource.data, let cursor = next, !loadingMore, !moreFailed || force else { return }
        loadingMore = true
        moreFailed = false
        let result = await data.supportRequests(cursor: cursor)
        loadingMore = false
        switch result {
        case .loaded(let page):
            rows = SupportRequestsRules.merge(rows, page.items)
            next = page.next
        case .signedOut: rows = []; next = nil; phase = .signedOut
        case .off, .missing: rows = []; next = nil; phase = .off
        case .failed: moreFailed = true
        }
    }
}

/// `.foot .wbtn`: white 52 pt capsule on a fade to black; opens the existing feedback form (`complaint`).
/// On C1, and on a 待补充 request (C2), because the page itself cannot send anything.
private struct SupportRequestsWriteButton: View {
    @EnvironmentObject private var hub: AccountHub

    var body: some View {
        Button {
            hub.go(CheinLink.to("complaint"))
        } label: {
            Text(hub.text(SupportRequestsCopy.newRequest))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(SupportRequestsPalette.onInk)
                .multilineTextAlignment(.center)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(SupportRequestsPalette.ink, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(AccountPressStyle())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, Self.barTop)
        .padding(.bottom, 8)
        // The kit fade, as 账号注销's bar: rows end above it and are never readable beside or below the button.
        // Both callers put this bar in `.safeAreaInset(edge: .bottom, spacing: 0)`.
        .cheinBottomFade(overlapping: Self.barTop)
    }

    /// The bar's own top padding, which the fade covers first.
    private static let barTop: CGFloat = 28
}

/// `.tk`: date + state label on one line, the subject in two lines below.
private struct SupportRequestCard: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let row: SupportRequestSummary
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                AccountRowLayout.line(typeSize, spacing: 8).callAsFunction {
                    if let at = row.createdAt {
                        Text(SupportRequestsRules.rowTime(at, lang: hub.lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(SupportRequestsPalette.meta)
                            .monospacedDigit()
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    SupportRequestChip(status: row.status)
                }
                Text(row.subject)
                    .font(.chein(.body, weight: row.status.isFinished ? .medium : .semibold))
                    .foregroundStyle(row.status.isFinished ? SupportRequestsPalette.finishedText : SupportRequestsPalette.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SupportRequestsPalette.card, in: RoundedRectangle(cornerRadius: SupportRequestsPalette.ticketRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: SupportRequestsPalette.ticketRadius, style: .continuous))
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityText: String {
        var parts = [row.subject, hub.text(row.status.label)]
        if let at = row.createdAt { parts.append(SupportRequestsRules.rowTime(at, lang: hub.lang)) }
        return parts.joined(separator: hub.lang == .zh ? "，" : ", ")
    }
}

/// `.chp`: white label for open states, grey for finished ones. The word carries the state, not the colour.
private struct SupportRequestChip: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let status: SupportRequestStatus

    var body: some View {
        Text(hub.text(status.label))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(status.isFinished ? SupportRequestsPalette.finishedLabel : SupportRequestsPalette.onInk)
            // One line as drawn; "More info needed" is wider than a small phone at the largest text and wraps there.
            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .frame(minHeight: SupportRequestsPalette.chipHeight)
            .background(status.isFinished ? SupportRequestsPalette.fill : SupportRequestsPalette.ink, in: RoundedRectangle(cornerRadius: SupportRequestsPalette.chipHeight / 2, style: .continuous))
    }
}

/// `.st-sup .sk`: cards of the page's own fill and corners, 12 pt apart.
private struct SupportRequestSkeleton: View {
    @EnvironmentObject private var hub: AccountHub
    let heights: [CGFloat]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(heights.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: SupportRequestsPalette.ticketRadius, style: .continuous)
                    .fill(SupportRequestsPalette.card)
                    .frame(height: heights[index])
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(hub.text(C("正在加载", "Loading"))))
    }
}

// MARK: C2 · 一条记录

private struct SupportRequestDetailScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let number: String
    let state: String
    @State private var phase: SupportRequestsPhase = .loading
    @State private var detail: SupportRequestDetail?

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: detail.map { AnyView(SupportRequestChip(status: $0.summary.status).cheinBarText().environmentObject(hub)) }, trailingIsStatus: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content }
                    .padding(.bottom, CheinSpace.sectionTop)
            }
            .refreshable { await load() }
            .background(SupportRequestsPalette.ground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Review 12-22: 待补充 asks for something this page cannot send, so it offers the feedback form.
                if phase == .normal, detail?.summary.status == .pendingMember { SupportRequestsWriteButton() }
            }
        }
        .background(SupportRequestsPalette.ground.ignoresSafeArea())
        .task { await load() }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: phase)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            // The text, the steps and the two rows: 120, 60 and 104 pt.
            SupportRequestSkeleton(heights: [120, 60, 104])
                .padding(.top, 12)
        case .signedOut:
            AccountStatus(systemImage: "person", title: C("登录后查看", "Sign in to view"), actionTitle: C("登录", "Sign in")) {
                hub.go(CheinLink.to("login"))
            }
        case .off:
            AccountStatus(systemImage: "tray", title: C("客服记录暂不可用", "Support requests aren’t available"))
        case .missing, .empty:
            AccountStatus(systemImage: "magnifyingglass", title: C("没有找到这条记录", "This request wasn’t found"))
        case .error:
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: SupportRequestsCopy.loadFailed,
                detail: SupportRequestsCopy.loadFailedDetail,
                actionTitle: C("重试", "Retry")
            ) { Task { await load() } }
        case .normal:
            if let detail { SupportRequestBody(detail: detail) }
        }
    }

    private func load() async {
        guard let data = SupportRequestsSource.data else {
            #if DEBUG
            if CheinData.samplesAllowed {
                let sample = SupportRequestsSample.detail(number)
                let wanted = SupportRequestsPhase(sampleState: state)
                detail = wanted == .normal ? sample : nil
                phase = wanted == .normal && sample == nil ? .missing : wanted
                return
            }
            #endif
            phase = .off
            return
        }
        guard data.isSignedIn else { detail = nil; phase = .signedOut; return }
        if detail == nil { phase = .loading }
        switch await data.supportRequest(number: number) {
        case .loaded(let value): detail = value; phase = .normal
        case .signedOut: detail = nil; phase = .signedOut
        case .off: detail = nil; phase = .off
        case .missing: detail = nil; phase = .missing
        case .failed: if detail == nil { phase = .error } else { hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning) }
        }
    }
}

private struct SupportRequestBody: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let detail: SupportRequestDetail
    @State private var copied = false

    var body: some View {
        // `.say`: the member's own words, 23 pt semibold.
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(detail.shownTexts.enumerated()), id: \.offset) { _, text in
                Text(text)
                    .font(.chein(.title2, weight: .semibold))
                    // 23 pt at 1.45: the lines stand 33 pt apart.
                    .lineSpacing(5)
                    .foregroundStyle(SupportRequestsPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 16)

        SupportRequestSteps(steps: detail.shownSteps)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 30)

        // `.gl`: 类型 and 编号 (tap copies).
        VStack(spacing: 0) {
            if let category = SupportRequestsRules.category(detail.summary.category) {
                LabeledContent {
                    Text(hub.text(category)).foregroundStyle(SupportRequestsPalette.meta)
                } label: {
                    Text(hub.text(C("类型", "Type"))).foregroundStyle(SupportRequestsPalette.ink)
                }
                .font(.chein(.subhead))
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(minHeight: CheinSpace.cta)
                Rectangle().fill(SupportRequestsPalette.fill).frame(height: 1).accessibilityHidden(true)
            }
            Button(action: copy) {
                AccountRowLayout.line(typeSize, spacing: 8).callAsFunction {
                    Text(hub.text(C("编号", "Number")))
                        .foregroundStyle(SupportRequestsPalette.ink)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    Text(copied ? hub.text(C("已复制", "Copied")) : detail.summary.number)
                        .foregroundStyle(SupportRequestsPalette.meta)
                        .monospacedDigit()
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    Image(systemName: "square.on.square")
                        .font(.chein(.subhead))
                        .foregroundStyle(SupportRequestsPalette.meta)
                        .accessibilityHidden(true)
                }
                .font(.chein(.subhead))
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(hub.text(C("编号", "Number")) + " " + detail.summary.number))
            .accessibilityHint(Text(hub.text(C("复制编号", "Copies the number"))))
            .accessibilityAddTraits(.isButton)
        }
        .background(SupportRequestsPalette.card, in: RoundedRectangle(cornerRadius: SupportRequestsPalette.groupRadius, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 28)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.2))
            copied = false
        }
    }

    private func copy() {
        let number = detail.summary.number
        #if canImport(UIKit)
        UIPasteboard.general.string = number
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(number, forType: .string)
        #endif
        copied = true
        hub.pulse(.light)
        AccessibilityNotification.Announcement(hub.text(C("已复制编号", "Number copied"))).post()
    }
}

/// `.st`: the steps that happened, each a white check with a rail to the next.
private struct SupportRequestSteps: View {
    @EnvironmentObject private var hub: AccountHub
    let steps: [SupportRequestStep]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let last = index == steps.count - 1
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(SupportRequestsPalette.ink)
                            .frame(width: SupportRequestsPalette.stepDot, height: SupportRequestsPalette.stepDot)
                            .overlay {
                                Image(systemName: "checkmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(SupportRequestsPalette.onInk)
                            }
                        if !last {
                            Rectangle()
                                .fill(SupportRequestsPalette.ink)
                                .frame(width: SupportRequestsPalette.stepRail)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(hub.text(step.kind.label))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(SupportRequestsPalette.ink)
                        if let at = step.at {
                            Text(SupportRequestsRules.stepTime(at, lang: hub.lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(SupportRequestsPalette.meta)
                                .monospacedDigit()
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, last ? 0 : 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(SupportRequestsRules.stepLabel(step, lang: hub.lang)))
            }
        }
    }
}

#if DEBUG
#Preview("support-requests") { L15AccountScreen(pageID: "support-requests") }
#Preview("support-requests · empty") { L15AccountScreen(pageID: "support-requests", state: "empty") }
#Preview("support-requests · loading") { L15AccountScreen(pageID: "support-requests", state: "loading") }
#Preview("support-requests · error") { L15AccountScreen(pageID: "support-requests", state: "error") }
#Preview("support-requests · signed-out") { L15AccountScreen(pageID: "support-requests", state: "signed-out") }
#Preview("support-requests · one") { L15AccountScreen(pageID: "support-requests", params: ["no": "CK20261222001"]) }
#endif
