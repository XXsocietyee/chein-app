import CheinAssets
import CheinRoute
import CheinDesign
import SwiftUI

/// Finger-release springs and rubber-band tracking for this lane. Button motion stays on `CheinMotion`.
enum L09Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }

    static func release(_ fallback: Animation, response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        velocity == 0 ? fallback : spring(response: response, dampingFraction: dampingFraction, velocity: velocity)
    }
}
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct OfficeActions {
    var report: (CheinCopy, CheinHaptic) -> Void
    var open: (String) -> Void
    var back: () -> Void
    var share: (String) -> Void
    var customerRemark: (Int) -> CheinCopy? = { _ in nil }
    var saveCustomerRemark: (Int, CheinCopy) -> Void = { _, _ in }

    static let idle = OfficeActions(
        report: { _, _ in },
        open: { _ in },
        back: {},
        share: { _ in }
    )
}

private struct OfficeActionsKey: EnvironmentKey {
    static let defaultValue = OfficeActions.idle
}

private struct OfficeEventOpsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var officeEventOps: Bool {
        get { self[OfficeEventOpsKey.self] }
        set { self[OfficeEventOpsKey.self] = newValue }
    }

    var office: OfficeActions {
        get { self[OfficeActionsKey.self] }
        set { self[OfficeActionsKey.self] = newValue }
    }
}

struct OfficeShareItem: Identifiable, Equatable {
    let id = UUID()
    let text: String
}

struct OfficePush: Hashable, Identifiable {
    let id = UUID()
    let page: String
}

struct OfficeHost<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss
    @State private var notice: CheinCopy?
    @State private var noticeHaptic = CheinHaptic.success
    @State private var noticeTick = 0
    @State private var pushed: [OfficePush] = []
    @State private var savedRemark: (id: Int, value: CheinCopy)?
    @State private var shareItem: OfficeShareItem?
    @State private var cover: OfficePush?
    @Environment(\.officeParams) private var params

    var body: some View {
        let actions = OfficeActions(
            report: { copy, haptic in
                notice = copy
                noticeHaptic = haptic
                noticeTick += 1
            },
            open: { id in
                let route = OfficeRoutes.parse(id)
                if route.id == "club-customer-detail", savedRemark?.id != (route.memberId ?? 41) { savedRemark = nil }
                if OfficeRoutes.opensModally(id) {
                    cover = OfficePush(page: CheinLink.to(id))
                } else {
                    pushed.append(OfficePush(page: CheinLink.to(id)))
                }
            },
            back: {
                if !pushed.isEmpty { pushes.wrappedValue = Array(pushed.dropLast()) }
                else if isPresented { dismiss() }
                else { CheinRoute.exitRoute() }
            },
            share: { shareItem = OfficeShareItem(text: $0) },
            customerRemark: { savedRemark?.id == $0 ? savedRemark?.value : nil },
            saveCustomerRemark: { savedRemark = ($0, $1) }
        )
        // Each linked page is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            content()
                .environment(\.office, actions)
        } destination: { push in
            OfficeLinkedPage(pageID: push.page)
                .environment(\.office, actions)
        } chrome: { page in
            page.overlay(alignment: .bottom) {
                if let notice {
                    OfficeText(copy: notice, style: .footnote, weight: .semibold)
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !pushed.isEmpty) }
        .officeCover(item: $cover, params: params)
        .sheet(item: $shareItem) { item in
            OfficeShareSheet(text: item.text) { copy, haptic in
                notice = copy
                noticeHaptic = haptic
                noticeTick += 1
                shareItem = nil
            }
            .cheinPresentation(.medium)
        }
        .task(id: noticeTick) {
            guard notice != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            notice = nil
        }
        .cheinHaptic(noticeHaptic, trigger: noticeTick)
    }

    /// The linked pages as the lane path; a pop (system or the page's own back) drops them, and leaving the
    /// customer list forgets the remark saved on it.
    private var pushes: Binding<[OfficePush]> {
        Binding(
            get: { pushed },
            set: { next in
                let kept = Set(next.map(\.id))
                if pushed.contains(where: { !kept.contains($0.id) && OfficeRoutes.parse($0.page).id == "club-customers" }) {
                    savedRemark = nil
                }
                pushed = next
            }
        )
    }
}

private extension View {
    /// A modal task opened from this lane: its own host and stack, Cancel to leave (a sheet on macOS).
    @ViewBuilder
    func officeCover(item: Binding<OfficePush?>, params: [String: String]) -> some View {
        #if os(iOS)
        fullScreenCover(item: item) { push in
            CheinNavigationRoot { OfficeHost { OfficeLinkedPage(pageID: push.page) } }
                .environment(\.officeParams, params)
                .cheinOwnsNavigation()
        }
        #else
        sheet(item: item) { push in
            CheinNavigationRoot { OfficeHost { OfficeLinkedPage(pageID: push.page) } }
                .environment(\.officeParams, params)
                .cheinOwnsNavigation()
        }
        #endif
    }
}

struct OfficeLinkedPage: View {
    let pageID: String
    @Environment(\.office) private var office
    /// The pushing page's params: an in-lane push keeps its `clubId` unless the link names another.
    @Environment(\.officeParams) private var parentParams

    /// Pages this lane owns open in place (inside the current `OfficeHost`, keeping `memberId` / `state`);
    /// every other page id is pushed as the owning lane's real screen through `CheinRoutedPage`, with
    /// the link's query passed on as params — the prototype's `P.nav.push(id, params)`.
    var body: some View {
        let route = OfficeRoutes.parse(pageID)
        let params = OfficeRoutes.params(pageID)
        let linkedState = params["state"] ?? "normal"
        let merged: [String: String] = parentParams.merging(params) { (_: String, new: String) -> String in new }
        if route.id == "club-customer-detail" {
            CustomerDetailScreen(state: linkedState, memberId: route.memberId ?? 41)
                .environment(\.officeParams, merged)
        } else if L09ClubOffice.pages.contains(where: { $0.id == route.id }) {
            L09ClubOffice.page(id: route.id, state: linkedState, params: merged)
                .environment(\.officeParams, merged)
        } else {
            CheinRoutedPage(id: route.id, state: linkedState, params: params) { laneFallback(route.id) }
        }
    }

    /// Previews and unit tests run without the app resolver: a titled page with a back button.
    private func laneFallback(_ id: String) -> some View {
        return VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
            OfficeText(copy: OfficeRoutes.title(id), style: .largeTitle, weight: .bold)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

enum OfficeRoutes {
    /// Editing tasks open modally (Cancel / discard), not as pushes.
    static func isModal(_ id: String) -> Bool { id == "club-event-ops" }

    /// 活动运营 is an editing task; one session of it (`activityId`) is a page about that session, pushed like any other.
    static func opensModally(_ raw: String) -> Bool {
        isModal(parse(raw).id) && L09Params.int(params(raw), "activityId") == nil
    }

    static func parse(_ raw: String) -> (id: String, memberId: Int?) {
        let parts = raw.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let id = String(parts.first ?? "")
        var memberId: Int?
        if parts.count > 1 {
            for pair in parts[1].split(separator: "&") {
                let item = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                if item.count == 2, item[0] == "memberId" {
                    memberId = Int(item[1])
                }
            }
        }
        return (id, memberId)
    }

    /// The link's query (`?a=1&b=2`) as route params.
    static func params(_ raw: String) -> [String: String] {
        let parts = raw.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var result: [String: String] = [:]
        guard parts.count > 1 else { return result }
        for pair in parts[1].split(separator: "&") {
            let item = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            if item.count == 2 {
                result[String(item[0])] = String(item[1])
            }
        }
        return result
    }

    static func title(_ pageID: String) -> CheinCopy {
        switch parse(pageID).id {
        case "club-detail":
            CheinCopy(zh: "俱乐部", en: "Club")
        case "club-customer-detail", "club-customers":
            CheinCopy(zh: "客户", en: "Customers")
        case "club-topic-detail":
            CheinCopy(zh: "活动详情", en: "Event details")
        case "topic-detail":
            CheinCopy(zh: "主题详情", en: "Theme details")
        case "club-payout":
            CheinCopy(zh: "个人收款", en: "Personal payments")
        case "club-create":
            CheinCopy(zh: "创建俱乐部", en: "Create club")
        case "publish-topic":
            CheinCopy(zh: "发布主题", en: "Publish theme")
        default:
            CheinCopy(zh: parse(pageID).id, en: parse(pageID).id)
        }
    }
}

struct OfficeText: View {
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinColor.textPrimary
    var alignment: TextAlignment = .leading
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct OfficePage<Content: View>: View {
    let title: CheinCopy
    var navTitle: CheinCopy?
    var showsLargeTitle: Bool = true
    /// The lane root's back (a pushed page uses the system back).
    var onBack: (() -> Void)?
    /// A modal task (a cover): Cancel at `.cancellationAction` instead of a back; it asks before dropping edits.
    var onCancel: (() -> Void)?
    var trailing: AnyView?
    var titleAccessory: AnyView?
    /// A full-bleed hero page: the scroll content starts under the transparent bar and status bar.
    var bleedsTop: Bool = false
    /// The bar title once the hero has scrolled away (`data-hero-title`); nil keeps `navTitle`.
    var scrolledTitle: CheinCopy?
    /// Pull to refresh: reads the server again while the page keeps what it shows. Nil: no pull.
    var onRefresh: (@MainActor () async -> Void)?
    /// Leaving would lose a changed draft: the back arrow asks 放弃修改？ first and the edge swipe is off.
    var asksBeforeLeaving: Bool = false
    @ViewBuilder var content: () -> Content
    @State private var pastHero = false
    @State private var askLeave = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    @Environment(\.officeEventOps) private var eventOps
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if showsLargeTitle, let titleAccessory {
                    titleAccessory
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, CheinSpace.side)
                }
                content()
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(OfficeRefresh(action: onRefresh))
        .ignoresSafeArea(.container, edges: bleedsTop ? .top : [])
        .modifier(OfficeHeroTitle(enabled: scrolledTitle != nil, past: $pastHero))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if eventOps { CheinAmbientGround().ignoresSafeArea() }
            else { CheinColor.ground.ignoresSafeArea() }
        }
        .navigationTitle((showsLargeTitle ? title : (pastHero ? scrolledTitle : nil) ?? navTitle)?.text(lang) ?? "")
        .officeTitleMode(large: showsLargeTitle)
        .navigationBarBackButtonHidden(onCancel != nil || asksBeforeLeaving)
        .toolbar {
            if let onCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button { onCancel() } label: { OfficeText(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body) }
                }
            } else if asksBeforeLeaving || !pushed {
                ToolbarItem(placement: .officeLead) {
                    CheinBackButton {
                        if asksBeforeLeaving { askLeave = true } else { (onBack ?? office.back)() }
                    }
                }
            }
            if let trailing {
                ToolbarItem(placement: .officeTrail) { trailing }
            }
        }
        .officeAlert(isPresented: $askLeave) {
            OfficeDialog(
                title: CheinCopy(zh: "放弃修改？", en: "Discard changes?"),
                confirm: CheinCopy(zh: "放弃", en: "Discard"),
                destructive: true,
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Keep editing"),
                onConfirm: {
                    askLeave = false
                    (onBack ?? office.back)()
                }
            )
        }
    }
}

/// Tracks whether the hero (about 240 pt) has scrolled under the bar (iOS 18 / macOS 15).
private struct OfficeHeroTitle: ViewModifier {
    let enabled: Bool
    @Binding var past: Bool

    func body(content: Content) -> some View {
        if enabled {
            if #available(iOS 18, macOS 15, *) {
                content.onScrollGeometryChange(for: Bool.self) { geo in
                    geo.contentOffset.y + geo.contentInsets.top > 240
                } action: { _, now in
                    if now != past { past = now }
                }
            } else {
                content
            }
        } else {
            content
        }
    }
}

extension ToolbarItemPlacement {
    static var officeLead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var officeTrail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func officeTitleMode(large: Bool) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(large ? .large : .inline)
        #else
        self
        #endif
    }
}

/// `.refreshable` only where the page reads something (an empty pull is never offered). Whether `action` is nil
/// must stay the same for the life of the page (is it live?): switching it makes the scroll view new.
struct OfficeRefresh: ViewModifier {
    let action: (@MainActor () async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

struct OfficeSection<Trailing: View>: View {
    let title: CheinCopy
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: CheinCopy, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    @Environment(\.officeEventOps) private var eventOps

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = eventOps && typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: eventOps ? .center : .firstTextBaseline, spacing: eventOps ? CheinRadius.xs : CheinSpace.side))
        layout {
            OfficeText(copy: title, style: .title3, weight: .bold)
            if !stacked { Spacer(minLength: eventOps ? 0 : CheinSpace.side) }
            trailing()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, eventOps ? 22 : CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, eventOps ? 9 : CheinSpace.side)
    }
}

extension OfficeSection where Trailing == EmptyView {
    init(_ title: CheinCopy) {
        self.init(title) { EmptyView() }
    }
}

struct OfficeCard<Content: View>: View {
    /// `.clubs-b-card.raised` — the one-palette `--raised` step above `--elev` (`CheinColor.raised`).
    var raised: Bool = false
    @ViewBuilder var content: () -> Content

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            CheinRadius.continuous(eventOps ? CheinRadius.m : CheinRadius.card)
                .fill(raised ? CheinColor.raised : CheinColor.surface)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct OfficeDangerButton: View {
    let title: String
    var enabled: Bool = true
    var busy: Bool = false
    var closesSheet: Bool = false
    let action: () -> Void
    @Environment(\.officeSheetDismiss) private var dismissSheet
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
            if closesSheet { dismissSheet() }
        }) {
            HStack(spacing: CheinSpace.side) {
                if busy {
                    ProgressView()
                        .tint(CheinColor.destructive)
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.destructive.opacity(0.16), in: Capsule())
            .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(OfficePressStyle())
        .disabled(!enabled)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct OfficeMiniButton: View {
    let title: String
    var prominent: Bool = true
    var enabled: Bool = true
    let action: () -> Void
    @State private var taps = 0

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        Button(action: {
            guard enabled else { return }
            taps += 1
            action()
        }) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(prominent ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, eventOps ? 13 : CheinSpace.side)
                .frame(minHeight: eventOps ? 32 : CheinHit.minimum)
                .background(prominent ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .disabled(!enabled)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct OfficeIconButton: View {
    let systemName: String
    let label: CheinCopy
    var tint: Color = CheinColor.textPrimary
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct OfficeLine: View {
    let title: String
    var subtitle: String?
    var value: String?
    var valueColor: Color = CheinColor.textSecondary
    var showsChevron: Bool = false
    var titleColor: Color = CheinColor.textPrimary
    var action: (() -> Void)?
    @State private var taps = 0

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        Group {
            if let action {
                Button(action: {
                    taps += 1
                    action()
                }) {
                    row(chevron: showsChevron || true)
                }
                .buttonStyle(OfficePressStyle())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                row(chevron: showsChevron)
            }
        }
    }

    private func row(chevron: Bool) -> some View {
        HStack(alignment: .center, spacing: eventOps ? CheinRadius.s : CheinSpace.side) {
            VStack(alignment: .leading, spacing: eventOps ? 2 : CheinSpace.xsSpace) {
                Text(title)
                    .font(.chein(eventOps ? .subhead : .body, weight: eventOps ? .medium : nil))
                    .foregroundStyle(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: eventOps ? 0 : CheinSpace.side)
            if let value {
                Text(value)
                    .font(.chein(eventOps ? .subhead : .body))
                    .foregroundStyle(valueColor)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: eventOps ? 64 : CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }
}

extension CheinSpace {
    /// The prototype's 2pt label gap has no spacing token. `CheinRadius.xs` is the nearest scale (8).
    static var xsSpace: CGFloat { CheinRadius.xs }
}

struct OfficeKV: View {
    let key: String
    let value: String
    var valueColor: Color = CheinColor.textPrimary
    var strike: Bool = false
    var strong: Bool = false
    /// Check-in rows follow the prototype's 9pt key-value padding. Other office rows stay 44pt.
    var tall: Bool = true
    /// Check-in keys use the faint ink. Other office rows keep the secondary ink.
    var keyColor: Color = CheinColor.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(key)
                .font(.chein(.footnote))
                .foregroundStyle(keyColor)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.footnote, weight: strong ? .bold : .regular))
                .foregroundStyle(valueColor)
                .strikethrough(strike)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, tall ? 0 : CheinRadius.xs)
        .frame(minHeight: tall ? CheinHit.minimum : 0)
    }
}

struct OfficeStat: View {
    let value: String
    let label: String
    var action: (() -> Void)?
    @State private var taps = 0

    var body: some View {
        if let action {
            Button(action: {
                taps += 1
                action()
            }) {
                stack
            }
            .buttonStyle(OfficePressStyle())
            .cheinHaptic(.selection, trigger: taps)
        } else {
            stack
        }
    }

    private var stack: some View {
        VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }
}

enum OfficeSkeleton {
    case list
    case cards
    case profile
    case detail
    /// `.cdirect-sk` (club-director): four 68pt raised blocks, radius 20.
    case panels
}

/// `ui.skeleton(kind)` (STATE-SPEC): warm shimmering `.sk` blocks (radius 12; Reduce Motion keeps them static) in the page's own layout, then the caption.
/// `list` — 5 rows of a 112×70 lead block and two lines (16pt at 80%, 12pt at 55%); `cards` — three 180pt
/// blocks; `profile` — a 74pt circle with two lines, a 52pt and a 140pt block; `detail` — a 260pt hero, then
/// a 28pt / 16pt line and two 120pt blocks.
struct OfficeLoading: View {
    let label: CheinCopy
    var kind: OfficeSkeleton = .list
    /// The prototype's `B.loading(label, kind)` shows the caption; a bare `ui.skeleton()` does not.
    var showsLabel: Bool = true
    @Environment(\.cheinLang) private var lang

    private let gap: CGFloat = CheinRadius.s
    private let leadWidth: CGFloat = 112
    private let leadHeight: CGFloat = 70
    private let cardHeight: CGFloat = 180
    private let avatar: CGFloat = 74
    private let heroHeight: CGFloat = 260
    private let panelHeight: CGFloat = 68

    var body: some View {
        VStack(alignment: .leading, spacing: gap) {
            switch kind {
            case .list:
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .center, spacing: gap) {
                        block(width: leadWidth, height: leadHeight)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            line(height: CheinSpace.side, fraction: 0.8)
                            line(height: CheinRadius.s, fraction: 0.55)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            case .cards:
                ForEach(0..<3, id: \.self) { _ in
                    block(height: cardHeight)
                        .padding(.horizontal, CheinSpace.side)
                }
            case .profile:
                HStack(alignment: .center, spacing: gap) {
                    L09CheckinShimmer { Circle().fill(CheinColor.surface) }
                        .frame(width: avatar, height: avatar)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        line(height: CheinSpace.side + CheinRadius.xs / 2 * 3, fraction: 0.6)
                        line(height: CheinRadius.s + 2, fraction: 0.4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
                block(height: CheinSpace.cta)
                    .padding(.horizontal, CheinSpace.side)
                block(height: cardHeight - CheinRadius.card * 2)
                    .padding(.horizontal, CheinSpace.side)
            case .detail:
                L09CheckinShimmer { Rectangle().fill(CheinColor.surface) }
                    .frame(maxWidth: .infinity)
                    .frame(height: heroHeight)
                VStack(alignment: .leading, spacing: gap) {
                    line(height: CheinRadius.l, fraction: 0.7)
                    line(height: CheinSpace.side, fraction: 0.5)
                    block(height: cardHeight - CheinSpace.sectionTop * 2)
                    block(height: cardHeight - CheinSpace.sectionTop * 2)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side - gap)
            case .panels:
                ForEach(0..<4, id: \.self) { _ in
                    L09CheckinShimmer { CheinRadius.continuous(CheinRadius.card).fill(CheinColor.raised) }
                        .frame(maxWidth: .infinity)
                        .frame(height: panelHeight)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            if showsLabel {
                OfficeText(copy: label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func block(width: CGFloat? = nil, height: CGFloat) -> some View {
        L09CheckinShimmer { CheinRadius.continuous(CheinRadius.s).fill(CheinColor.surface) }
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? CGFloat.infinity : nil)
    }

    private func line(height: CGFloat, fraction: CGFloat) -> some View {
        OfficeFractionLayout(fraction: fraction) {
            L09CheckinShimmer { CheinRadius.continuous(height / 2).fill(CheinColor.surface) }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Fills `fraction` of the proposed width (a skeleton line at 80% / 55% of its column).
private struct OfficeFractionLayout: Layout {
    let fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.map { $0.isFinite ? $0 : 0 } ?? 0
        let height = proposal.height.map { $0.isFinite ? $0 : 0 } ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = ProposedViewSize(width: bounds.width * fraction, height: bounds.height)
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: size)
        }
    }
}

/// The prototype's `ui.empty / ui.error / ui.signedOut / ui.noPermission` state box (STATE-SPEC): no card, a
/// 64pt icon tile with two ring halos, a bold 20pt title, an optional 15pt detail and at most ONE action — an
/// auto-width 44pt capsule (cream primary, or the muted secondary capsule). `hugAction` is kept for call-site
/// compatibility; every state-box action hugs its label now.
struct OfficeStatus: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var busy: Bool = false
    var hugAction: Bool = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private let tile: CGFloat = 64
    private let innerRing: CGFloat = 104
    private let outerRing: CGFloat = 148
    private let detailWidth: CGFloat = 270
    private let actionSide: CGFloat = 22

    var body: some View {
        VStack(spacing: 0) {
            icon
                .padding(.bottom, CheinRadius.xs + 2)
            OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                OfficeText(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: detailWidth)
                    .padding(.top, CheinRadius.xs)
            }
            if busy, let actionTitle {
                HStack(spacing: CheinRadius.xs) {
                    label(actionTitle)
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                .modifier(OfficeStateCapsule(primary: primary, side: actionSide))
                .padding(.top, CheinRadius.m - 2)
                .accessibilityElement(children: .combine)
            } else if let actionTitle, let action {
                Button(action: {
                    taps += 1
                    action()
                }) {
                    label(actionTitle)
                        .modifier(OfficeStateCapsule(primary: primary, side: actionSide))
                }
                .buttonStyle(OfficePressStyle())
                .fixedSize(horizontal: true, vertical: true)
                .padding(.top, CheinRadius.m - 2)
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.vertical, CheinRadius.l)
        .padding(.horizontal, CheinRadius.card)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.l)
    }

    private var icon: some View {
        Image(systemName: symbol)
            .font(.chein(.title2, weight: .semibold))
            .symbolVariant(.fill)
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: tile, height: tile)
            .background {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(LinearGradient(colors: [CheinColor.raised, CheinColor.sheet], startPoint: .top, endPoint: .bottom))
                    .overlay {
                        CheinRadius.continuous(CheinRadius.card)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
                    }
                    .shadow(color: Color.black.opacity(0.4), radius: CheinRadius.s, y: CheinRadius.xs)
            }
            .background {
                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                    .frame(width: innerRing, height: innerRing)
            }
            .background {
                Circle()
                    .stroke(Color.white.opacity(0.035), lineWidth: 1)
                    .frame(width: outerRing, height: outerRing)
            }
            .accessibilityHidden(true)
    }

    private func label(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The state box's one action: an auto-width 44pt capsule, 22pt sides.
private struct OfficeStateCapsule: ViewModifier {
    let primary: Bool
    let side: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, side)
            .frame(minHeight: CheinHit.minimum)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .overlay {
                if !primary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
            }
            .contentShape(Capsule())
    }
}

/// `ui.offline()` and the other tinted banners: the tint at 14% behind 13pt text in the tint, a 16pt leading
/// glyph, 12/14 padding, radius 12, 16pt side margin. Content from cache stays below it.
struct OfficeBanner: View {
    let copy: CheinCopy
    var symbol: String = "wifi.slash"
    var tint: Color = CheinColor.destructive

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            OfficeText(copy: copy, style: .footnote, weight: .medium, color: tint)
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinSpace.bannerInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(CheinColor.bannerOpacity), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

struct OfficeInlineError: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var warning: Bool = false
    var busy: Bool = false
    /// Page-level errors sit in the side margin. Errors already inside a padded card turn this off.
    var inset: Bool = true
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: warning ? "wifi.slash" : "exclamationmark.triangle")
                .font(.chein(.body))
                .foregroundStyle(warning ? CheinColor.warning : CheinColor.destructive)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                OfficeText(copy: title, style: .body, weight: .semibold, color: warning ? CheinColor.warning : CheinColor.destructive)
                if let detail {
                    OfficeText(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                OfficeMiniButton(title: actionTitle.text(lang), prominent: false, enabled: !busy, action: action)
                    .opacity(busy ? 0.4 : 1)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, inset ? CheinSpace.side : 0)
    }
}

/// The copy of an A alert (`.officeAlert`): title, consequence, one confirm and the cancel title.
struct OfficeDialog {
    let title: CheinCopy
    var message: CheinCopy?
    let confirm: CheinCopy
    var destructive: Bool = false
    var cancelTitle: CheinCopy = CheinCopy(zh: "取消", en: "Cancel")
    let onConfirm: () -> Void
}

extension View {
    /// C (`.medium`) or D (`.tall`) on the CheinDesign kit; `officeSheetDismiss` inside closes it.
    func officeSheet<Item: Identifiable, V: View>(
        item: Binding<Item?>,
        kind: @escaping (Item) -> CheinPresentationKind = { _ in .medium },
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss) { value in
            content(value)
                .environment(\.officeSheetDismiss, { item.wrappedValue = nil })
                .cheinPresentation(kind(value))
        }
    }

    func officeSheet<V: View>(
        isPresented: Binding<Bool>,
        kind: CheinPresentationKind = .medium,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> V
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content()
                .environment(\.officeSheetDismiss, { isPresented.wrappedValue = false })
                .cheinPresentation(kind)
        }
    }

    /// A — the system alert for a confirm.
    func officeAlert(isPresented: Binding<Bool>, dialog: @escaping () -> OfficeDialog?) -> some View {
        modifier(OfficeAlertModifier(isPresented: isPresented, dialog: dialog))
    }

    /// B — the system action sheet (call / copy number, 更多).
    func officeActions(_ title: CheinCopy? = nil, isPresented: Binding<Bool>, actions: [(CheinCopy, () -> Void)]) -> some View {
        modifier(OfficeActionsModifier(title: title, isPresented: isPresented, actions: actions))
    }
}

private struct OfficeAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    let dialog: () -> OfficeDialog?
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        let dialog = dialog()
        content.cheinAlert(
            dialog?.title.text(lang) ?? "",
            message: dialog?.message?.text(lang),
            isPresented: $isPresented,
            actions: dialog.map { [CheinPopupAction($0.confirm.text(lang), role: $0.destructive ? .destructive : .standard, action: $0.onConfirm)] } ?? [],
            cancel: dialog?.cancelTitle.text(lang)
        )
    }
}

private struct OfficeActionsModifier: ViewModifier {
    let title: CheinCopy?
    @Binding var isPresented: Bool
    let actions: [(CheinCopy, () -> Void)]
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content.cheinActions(
            title?.text(lang),
            isPresented: $isPresented,
            actions: actions.map { CheinPopupAction($0.0.text(lang), action: $0.1) }
        )
    }
}

/// Body of an L09 D sheet: the kit tall sheet with the lane's content spacing and the action pinned in the dock.
struct OfficeTallSheet<Content: View, Dock: View>: View {
    let title: CheinCopy
    var subtitle: CheinCopy?
    @ViewBuilder var content: () -> Content
    @ViewBuilder var dock: () -> Dock
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinTallSheet(title: title.text(lang), subtitle: subtitle?.text(lang)) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                content()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .frame(maxWidth: .infinity, alignment: .leading)
        } dock: {
            dock()
        }
    }
}

/// Body of an L09 C sheet: the card padding, scrolling when it outgrows the medium detent.
struct OfficeSheetCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .padding(CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

struct OfficeSheet<Content: View>: View {
    let title: CheinCopy
    var isComplete: Bool = true
    var missing: CheinCopy = CheinCopy(zh: "", en: "")
    var showsConfirm: Bool = false
    var onConfirm: () -> Void = {}
    /// A medium sheet as tall as its content (the kit's `cheinSheetBody`), scrolling once it outgrows the screen.
    var fitsContent: Bool = false
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if fitsContent {
            VStack(alignment: .leading, spacing: 0) {
                header
                inner
            }
            .cheinSheetBody()
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header
                ScrollView {
                    inner
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var inner: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
            OfficeText(copy: title, style: .title3, weight: .bold)
                .frame(maxWidth: .infinity)
            if showsConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing.text(lang), action: onConfirm)
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }
}

struct OfficeShareSheet: View {
    let text: String
    let onOutcome: (CheinCopy, CheinHaptic) -> Void
    @Environment(\.cheinLang) private var lang

    private var items: [(CheinCopy, CheinCopy)] { Self.board }

    /// The approved board's rows (label, toast), as previews show them.
    static var board: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
            (CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
            (CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied")),
            (CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Long-press to save")),
            (CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
        ]
    }

    /// Release and live sessions keep the system share and the real copy only: the other rows send, make or save
    /// nothing. Previews keep the approved board.
    private var shownItems: [(CheinCopy, CheinCopy)] { Self.shown(items, samplesAllowed: CheinData.samplesAllowed) }

    static func shown(_ items: [(CheinCopy, CheinCopy)], samplesAllowed: Bool) -> [(CheinCopy, CheinCopy)] {
        samplesAllowed ? items : items.filter { $0.0.zh == "复制链接" }
    }

    var body: some View {
        OfficeSheet(title: CheinCopy(zh: "分享", en: "Share"), onClose: {
            onOutcome(CheinCopy(zh: "已关闭分享", en: "Share closed"), .light)
        }) {
            ShareLink(item: text) {
                Text(CheinCopy(zh: "系统分享", en: "System share").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(OfficePressStyle())
            ForEach(Array(shownItems.enumerated()), id: \.offset) { _, item in
                CheinButton(item.0.text(lang), kind: .secondary) {
                    if item.0.zh == "复制链接" {
                        OfficePasteboard.copy(text)
                    }
                    onOutcome(item.1, .success)
                }
            }
        }
    }
}

/// Prototype `B.mark(name, src, size)`: a round avatar — the fixture's own picture (aspect-fill,
/// `object-fit:cover`) when it has one, otherwise the name's first character on the raised fill.
struct OfficeMark: View {
    let name: String
    var diameter: CGFloat = CheinSpace.hit
    /// Picture path relative to `assets/`, exactly as the prototype fixture writes it. Empty = initial.
    var avatar: String = ""
    /// A picture the server sent. It wins over `avatar`; a missing or failed one shows the mark without it.
    var remote: String? = nil

    var body: some View {
        L09CheckinRemoteImage(url: remote) { local }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }

    @ViewBuilder private var local: some View {
        Group {
            if avatar.isEmpty {
                Text(String((name.isEmpty ? "城" : name).prefix(1)))
                    .font(.chein(.body, weight: .semibold))
                    .minimumScaleFactor(0.5)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: diameter, height: diameter)
                    .background(CheinColor.secondaryFill, in: Circle())
            } else {
                CheinPicture(avatar)
                    .frame(width: diameter, height: diameter)
                    .background(CheinColor.secondaryFill)
                    .clipShape(Circle())
            }
        }
    }
}

/// `B.AV` in clubs-b/00-shared.js — the club fixtures' avatars, in the prototype's order.
enum OfficeAvatar {
    static let all: [String] = ["clubs-b/memoji-1.webp", "clubs-b/memoji-2.webp", "clubs-b/memoji-3.webp", "avatar.jpg", "clubs-b/d_profile.webp"]
    static let linXia = all[0]
}

struct OfficeFieldLabel: View {
    let title: CheinCopy
    var required: Bool = false
    var hint: CheinCopy?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.xsSpace) {
            OfficeText(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            if required {
                OfficeText(copy: CheinCopy(zh: "*", en: "*"), style: .footnote, color: CheinColor.destructive)
            }
            Spacer(minLength: CheinSpace.side)
            if let hint {
                OfficeText(copy: hint, style: .caption, color: CheinColor.textTertiary)
            }
        }
    }
}

enum OfficePasteboard {
    static func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

/// Prototype timers (redirect, refund, bind). Not layout tokens; CheinMotion has no duration for these waits.
enum OfficeWait {
    static let redirect: UInt64 = 1_600_000_000
    static let refund: UInt64 = 1_300_000_000
    static let bind: UInt64 = 1_100_000_000
    static let save: UInt64 = 900_000_000
    static let settle: UInt64 = 500_000_000
    static let search: UInt64 = 300_000_000
    static let submit: UInt64 = 1_000_000_000
    static let cancel: UInt64 = 700_000_000
}

struct OfficeWrap: Layout {
    var spacing: CGFloat = CheinSpace.side

    /// An item wider than the whole row (largest text sizes) wraps its text instead of running off the edge.
    private func fitted(_ view: LayoutSubview, in width: CGFloat) -> CGSize {
        let size = view.sizeThatFits(.unspecified)
        return size.width > width ? view.sizeThatFits(ProposedViewSize(width: width, height: nil)) : size
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = fitted(view, in: maxWidth)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += row + spacing
                row = 0
            }
            row = max(row, size.height)
            x += size.width + spacing
        }
        return CGSize(width: proposal.width ?? x, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = fitted(view, in: bounds.width)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            row = max(row, size.height)
            x += size.width + spacing
        }
    }
}

struct OfficeCallButton: View {
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            Image(systemName: "phone.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.success)
                .frame(width: eventOps ? 34 : CheinHit.minimum, height: eventOps ? 34 : CheinHit.minimum)
                .background(CheinColor.success.opacity(0.16), in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct OfficePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct OfficeSettle<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var shown = false

    var body: some View {
        content()
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.98)
            .offset(y: shown ? 0 : -CheinRadius.xs)
            .onAppear {
                withAnimation(CheinMotion.push) { shown = true }
            }
    }
}

private struct OfficeSheetDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var officeSheetDismiss: () -> Void {
        get { self[OfficeSheetDismissKey.self] }
        set { self[OfficeSheetDismissKey.self] = newValue }
    }
}

struct OfficeSheetCancel: View {
    var filled: Bool = false
    @Environment(\.officeSheetDismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            dismiss()
        } label: {
            Text(CheinCopy(zh: "取消", en: "Cancel").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: filled ? CheinSpace.cta : CheinHit.minimum)
                .background(filled ? CheinColor.primaryFill.opacity(0.07) : Color.clear, in: Capsule())
        }
        .buttonStyle(OfficePressStyle())
        .cheinHaptic(.light, trigger: taps)
    }
}

struct OfficeStateGallery<Screen: View>: View {
    let states: [String]
    @ViewBuilder var screen: (String) -> Screen
    @State private var state: String
    @State private var lang = CheinLang.zh

    init(states: [String], @ViewBuilder screen: @escaping (String) -> Screen) {
        self.states = states
        self.screen = screen
        _state = State(initialValue: states.first ?? "normal")
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: CheinSpace.side) {
                    CheinChip(lang == .zh ? "中文" : "English", isOn: true) {
                        lang = lang == .zh ? .en : .zh
                    }
                    ForEach(states, id: \.self) { item in
                        CheinChip(item, isOn: item == state) { state = item }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.side)
            }
            OfficeHost {
                screen(state)
            }
            .id(state)
            .environment(\.cheinLang, lang)
        }
        .background(CheinColor.ground)
    }
}

/// The prototype's `.chips button` (proto.css): 36 pt capsule, 16 pt side padding, 15 pt medium text,
/// a 0.5 pt hairline and an 8 % fill; the selected chip is the white pill with semibold text.
/// `CheinChip` is smaller (13 pt, 14 pt padding), which the screenshots show as too tight.
struct OfficeFilterChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    init(_ title: String, isOn: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isOn = isOn
        self.action = action
    }

    static var spacing: CGFloat { CheinRadius.xs + CheinRadius.xs / 4 }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.hit - CheinRadius.xs)
                .background(isOn ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .overlay(
                    Capsule().strokeBorder(isOn ? Color.clear : CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                )
                .padding(.vertical, CheinRadius.xs / 2)
                .contentShape(Capsule())
                .animation(CheinMotion.glass, value: isOn)
        }
        .buttonStyle(OfficePressStyle())
    }
}
