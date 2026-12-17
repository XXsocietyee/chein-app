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

struct OfficeHost<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss
    @State private var notice: CheinCopy?
    @State private var noticeHaptic = CheinHaptic.success
    @State private var noticeTick = 0
    @State private var pushed: [String] = []
    @State private var savedRemark: (id: Int, value: CheinCopy)?
    @State private var shareItem: OfficeShareItem?
    @State private var arrived = false
    @State private var drag: CGFloat = 0
    @State private var leaving = false
    @State private var trackingEdge = false
    @State private var sheetOpen = false
    @State private var swipeTick = 0
    @State private var swipeHaptic = CheinHaptic.selection
    @State private var snapArmed = false
    @State private var backToken = 0

    var body: some View {
        let actions = OfficeActions(
            report: { copy, haptic in
                notice = copy
                noticeHaptic = haptic
                noticeTick += 1
            },
            open: { id in
                backToken += 1
                arrived = false
                drag = 0
                leaving = false
                trackingEdge = false
                snapArmed = false
                let route = OfficeRoutes.parse(id)
                if route.id == "club-customer-detail", savedRemark?.id != (route.memberId ?? 41) { savedRemark = nil }
                pushed.append(CheinLink.to(id))
            },
            back: {
                // L08 pushes this host as a NavigationStack destination. The frame renders it inline.
                if !pushed.isEmpty { beginBack(CheinMotion.push) }
                else if isPresented { dismiss() }
                else { CheinRoute.exitRoute() }
            },
            share: { shareItem = OfficeShareItem(text: $0) },
            customerRemark: { savedRemark?.id == $0 ? savedRemark?.value : nil },
            saveCustomerRemark: { savedRemark = ($0, $1) }
        )
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack {
                content()
                    .environment(\.office, actions)
                    .offset(x: behindX(width))
                    .brightness(behindDim(width))
                    .allowsHitTesting(pushed.isEmpty)
                    .accessibilityHidden(!pushed.isEmpty)
                ForEach(Array(pushed.enumerated()), id: \.offset) { index, page in
                    OfficeLinkedPage(pageID: page)
                        .environment(\.office, actions)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .background(CheinColor.ground.ignoresSafeArea())
                        .offset(x: index == pushed.count - 1 ? frontX(width) : behindX(width))
                        .brightness(index == pushed.count - 1 ? 0 : behindDim(width))
                        .allowsHitTesting(index == pushed.count - 1)
                        .accessibilityHidden(index != pushed.count - 1)
                        .simultaneousGesture(edgeSwipe(width))
                        .onAppear {
                            withAnimation(CheinMotion.push) { arrived = true }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !pushed.isEmpty) }
        #if os(iOS)
        .navigationBarBackButtonHidden(true)
        #endif
        .onPreferenceChange(OfficeSheetCoverKey.self) { sheetOpen = $0 }
        .overlay(alignment: .bottom) {
            if let notice {
                OfficeText(copy: notice, style: .footnote, weight: .semibold)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .sheet(item: $shareItem) { item in
            OfficeShareSheet(text: item.text) { copy, haptic in
                notice = copy
                noticeHaptic = haptic
                noticeTick += 1
                shareItem = nil
            }
            .officeFullSheet()
        }
        .task(id: noticeTick) {
            guard notice != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            notice = nil
        }
        .cheinHaptic(noticeHaptic, trigger: noticeTick)
        .cheinHaptic(swipeHaptic, trigger: swipeTick)
    }

    private func beginBack(_ motion: Animation, velocity: CGFloat = 0, response: Double = 0.36, damping: Double = 0.86) {
        guard !pushed.isEmpty else { return }
        backToken += 1
        let token = backToken
        withAnimation(L09Feel.release(motion, response: response, dampingFraction: damping, velocity: velocity)) {
            leaving = true
        } completion: {
            guard token == backToken else { return }
            if pushed.isEmpty == false, OfficeRoutes.parse(pushed.removeLast()).id == "club-customers" { savedRemark = nil }
            leaving = false
            arrived = !pushed.isEmpty
            drag = 0
            trackingEdge = false
            snapArmed = false
        }
    }

    private func frontX(_ width: CGFloat) -> CGFloat {
        if leaving { return width }
        if !arrived { return width }
        return drag
    }

    private func behindX(_ width: CGFloat) -> CGFloat {
        guard !pushed.isEmpty else { return 0 }
        let traveled = min(max(frontX(width), 0), width)
        return -width * 0.3 * (1 - traveled / width)
    }

    private func behindDim(_ width: CGFloat) -> Double {
        guard !pushed.isEmpty else { return 0 }
        let traveled = min(max(frontX(width), 0), width)
        return -0.2 * (1 - traveled / width)
    }

    private func edgeSwipe(_ width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard !sheetOpen else { return }
                if !trackingEdge {
                    guard value.startLocation.x <= CheinSpace.titleToContent else { return }
                    trackingEdge = true
                    if leaving {
                        backToken += 1
                        leaving = false
                    }
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L09Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.width > width / 2
                if inZone, snapArmed == false {
                    snapArmed = true
                    swipeHaptic = .selection
                    swipeTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard trackingEdge else { return }
                trackingEdge = false
                let projected = value.predictedEndTranslation.width
                if projected > width / 2 {
                    if snapArmed == false {
                        swipeHaptic = .selection
                        swipeTick += 1
                    }
                    snapArmed = false
                    beginBack(CheinMotion.swipeBackFinish, velocity: value.velocity.width, response: 0.32, damping: 1)
                } else {
                    snapArmed = false
                    withAnimation(L09Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                        drag = 0
                    }
                }
            }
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
            CheinBackButton { office.back() }
            OfficeText(copy: OfficeRoutes.title(id), style: .largeTitle, weight: .bold)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

enum OfficeRoutes {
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
    var onBack: (() -> Void)?
    var trailing: AnyView?
    var titleAccessory: AnyView?
    @ViewBuilder var content: () -> Content
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if let navTitle {
                    OfficeText(copy: navTitle, style: .body, weight: .semibold)
                }
                HStack(spacing: 0) {
                    CheinBackButton { (onBack ?? office.back)() }
                        .background {
                            if eventOps {
                                Circle().fill(CheinColor.secondaryFill)
                                    .overlay { Circle().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 1) }
                            }
                        }
                    Spacer(minLength: 0)
                    if let trailing {
                        trailing
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if showsLargeTitle {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            // `.clubs-b-pt`: 700 28px, margin 4px 16px 14px — the club host tools use a
                            // 28 pt page title, not the 34 pt `.lt` large title.
                            OfficeText(copy: title, style: .title1, weight: .bold)
                                .accessibilityAddTraits(.isHeader)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if let titleAccessory {
                                titleAccessory
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, eventOps ? 0 : CheinRadius.xs / 2)
                        .padding(.bottom, eventOps ? 0 : CheinRadius.s + CheinRadius.xs / 4)
                    }
                    content()
                    Color.clear.frame(height: CheinSpace.sectionTop)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if eventOps { CheinAmbientGround().ignoresSafeArea() }
            else { CheinColor.ground.ignoresSafeArea() }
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
    /// `.clubs-b-card.raised` — the prototype's `--raised` (#2A2A2C) step above `--elev`, built from tokens:
    /// half of the secondary fill over the surface lands on the same grey.
    var raised: Bool = false
    @ViewBuilder var content: () -> Content

    @Environment(\.officeEventOps) private var eventOps

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                CheinRadius.continuous(eventOps ? CheinRadius.m : CheinRadius.card).fill(CheinColor.surface)
                if raised {
                    CheinRadius.continuous(eventOps ? CheinRadius.m : CheinRadius.card).fill(CheinColor.secondaryFill.opacity(0.5))
                }
            }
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
}

struct OfficeLoading: View {
    let label: CheinCopy
    var kind: OfficeSkeleton = .list
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            switch kind {
            case .list:
                ForEach(0..<5, id: \.self) { _ in
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        bar(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
                            .frame(width: CheinSpace.rowHeight + CheinSpace.fieldHeight - CheinRadius.xs)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            bar(minHeight: CheinSpace.side)
                            bar(minHeight: CheinRadius.s)
                        }
                    }
                }
            case .cards:
                ForEach(0..<3, id: \.self) { _ in
                    bar(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight + CheinSpace.sectionTop + CheinSpace.sectionTop)
                }
            case .profile:
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Circle()
                        .fill(CheinColor.surface)
                        .frame(width: CheinSpace.fieldHeight + CheinSpace.side, height: CheinSpace.fieldHeight + CheinSpace.side)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        bar(minHeight: CheinSpace.side + CheinRadius.xs)
                            .frame(maxWidth: .infinity)
                        bar(minHeight: CheinSpace.side)
                            .frame(maxWidth: .infinity)
                    }
                }
                bar(minHeight: CheinSpace.cta)
                bar(minHeight: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side)
            }
            OfficeText(copy: label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func bar(minHeight: CGFloat) -> some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity, minHeight: minHeight)
    }
}

struct OfficeStatus: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var primary: Bool = true
    var busy: Bool = false
    /// State-box actions hug their label at 44pt. Full-width 52pt stays the default for other office pages.
    var hugAction: Bool = false
    var action: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .background(CheinColor.secondaryFill, in: Circle())
            OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
            if let detail {
                OfficeText(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            if busy {
                HStack(spacing: CheinSpace.side) {
                    if hugAction, let actionTitle {
                        Text(actionTitle.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                .frame(maxWidth: hugAction ? nil : .infinity, minHeight: hugAction ? CheinHit.minimum : CheinSpace.cta)
                .padding(.horizontal, hugAction ? CheinSpace.titleToContent : 0)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            } else if let actionTitle, let action {
                if hugAction {
                    Button(action: {
                        taps += 1
                        action()
                    }) {
                        Text(actionTitle.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.titleToContent)
                            .frame(minHeight: CheinHit.minimum)
                            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(OfficePressStyle())
                    .fixedSize(horizontal: true, vertical: true)
                    .cheinHaptic(.light, trigger: taps)
                } else if primary {
                    CheinButton(actionTitle.text(lang), action: action)
                } else {
                    CheinButton(actionTitle.text(lang), kind: .secondary, action: action)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct OfficeBanner: View {
    let copy: CheinCopy
    var symbol: String = "wifi.slash"
    var tint: Color = CheinColor.destructive

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(tint)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            OfficeText(copy: copy, style: .footnote, color: CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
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

struct OfficeDialog: View {
    let title: CheinCopy
    var message: CheinCopy?
    let confirm: CheinCopy
    var destructive: Bool = false
    var cancelTitle: CheinCopy = CheinCopy(zh: "取消", en: "Cancel")
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeText(copy: title, style: .title3, weight: .bold)
                if let message {
                    OfficeText(copy: message, style: .subhead, color: CheinColor.textSecondary)
                }
                if destructive {
                    OfficeDangerButton(title: confirm.text(lang), action: onConfirm)
                } else {
                    CheinButton(confirm.text(lang), action: onConfirm)
                }
                CheinButton(cancelTitle.text(lang), kind: .secondary, action: onCancel)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
    }
}

struct OfficeSheet<Content: View>: View {
    let title: CheinCopy
    var isComplete: Bool = true
    var missing: CheinCopy = CheinCopy(zh: "", en: "")
    var showsConfirm: Bool = false
    var onConfirm: () -> Void = {}
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                CheinGlassClose(action: onClose)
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
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.sectionTop)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct OfficeShareSheet: View {
    let text: String
    let onOutcome: (CheinCopy, CheinHaptic) -> Void
    @Environment(\.cheinLang) private var lang

    private var items: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
            (CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
            (CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied")),
            (CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Long-press to save")),
            (CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
        ]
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
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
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

    var body: some View {
        Group {
            if avatar.isEmpty {
                Text(String((name.isEmpty ? "城" : name).prefix(1)))
                    .font(.chein(.body, weight: .semibold))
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
        .accessibilityHidden(true)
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

extension View {
    @ViewBuilder
    func officeFullSheet() -> some View {
        #if os(iOS)
        self.presentationDetents([.large]).presentationDragIndicator(.visible)
        #else
        self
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

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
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
            let size = view.sizeThatFits(.unspecified)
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

struct OfficeSheetCoverKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private struct OfficeCardHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

enum OfficeSurfaceKind {
    case sheet
    case menu
}

struct OfficePresenter<Content: View>: View {
    var kind: OfficeSurfaceKind = .sheet
    let onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var presented = false
    @State private var drag: CGFloat = 0
    @State private var leaving = false
    @State private var cardHeight: CGFloat = 0
    @State private var covered = false
    @State private var lightTick = 0
    @State private var snapArmed = false
    @State private var dismissToken = 0

    private var motion: Animation {
        kind == .menu ? CheinMotion.pop : CheinMotion.sheet
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                CheinColor.ground
                    .opacity(0.72 * scrimFade)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { dismiss() }
                surface
                    .background { face }
                    .padding(CheinSpace.side)
                    .background {
                        GeometryReader { card in
                            Color.clear.preference(key: OfficeCardHeightKey.self, value: card.size.height)
                        }
                    }
                    .onPreferenceChange(OfficeCardHeightKey.self) { cardHeight = $0 }
                    .onPreferenceChange(OfficeSheetCoverKey.self) { next in
                        guard next != covered else { return }
                        withAnimation(CheinMotion.sheet) { covered = next }
                    }
                    .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                    .brightness(covered ? -0.2 : 0)
                    .offset(y: yOffset(geo.size.height))
                    .simultaneousGesture(sheetDrag)
                    .preference(key: OfficeSheetCoverKey.self, value: true)
                    .environment(\.officeSheetDismiss, { dismiss() })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            DispatchQueue.main.async {
                withAnimation(motion) { presented = true }
            }
        }
        .cheinHaptic(.light, trigger: lightTick)
    }

    private var surface: some View {
        content()
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var face: some View {
        if kind == .sheet {
            ZStack {
                CheinRadius.continuous(CheinRadius.sheet)
                    .fill(.ultraThinMaterial)
                CheinRadius.continuous(CheinRadius.sheet)
                    .fill(CheinColor.surface.opacity(0.66))
            }
            .opacity(presented && !leaving ? 1 : 0)
            .animation(CheinMotion.glass, value: presented)
            .animation(CheinMotion.glass, value: leaving)
        } else {
            CheinRadius.continuous(CheinRadius.sheet)
                .fill(CheinColor.surface)
        }
    }

    private var scrimFade: Double {
        if !presented || leaving { return 0 }
        let height = max(cardHeight, 1)
        let remain = max(CGFloat(0), CGFloat(1) - max(CGFloat(0), drag) / height)
        return Double(remain)
    }

    private func yOffset(_ container: CGFloat) -> CGFloat {
        if covered { return -CheinRadius.xs }
        if leaving || !presented { return container }
        return drag
    }

    private func dismiss(velocity: CGFloat = 0, tick: Bool = true) {
        guard presented else {
            onDismiss()
            return
        }
        if tick { lightTick += 1 }
        snapArmed = false
        dismissToken += 1
        let token = dismissToken
        let response = kind == .menu ? 0.36 : 0.33
        let damping = kind == .menu ? 0.78 : 1.0
        withAnimation(L09Feel.release(motion, response: response, dampingFraction: damping, velocity: velocity)) {
            leaving = true
        } completion: {
            guard token == dismissToken else { return }
            onDismiss()
        }
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard !covered else { return }
                if leaving {
                    dismissToken += 1
                    leaving = false
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                let raw = value.translation.height
                withTransaction(transaction) {
                    drag = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let height = max(cardHeight, 1)
                let inZone = raw > height / 2
                if inZone, snapArmed == false {
                    snapArmed = true
                    lightTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard !covered else { return }
                let height = max(cardHeight, 1)
                if value.predictedEndTranslation.height > height / 2 {
                    dismiss(velocity: value.velocity.height, tick: snapArmed == false)
                } else {
                    snapArmed = false
                    let response = kind == .menu ? 0.36 : 0.33
                    let damping = kind == .menu ? 0.78 : 1.0
                    withAnimation(L09Feel.release(motion, response: response, dampingFraction: damping, velocity: value.velocity.height)) {
                        drag = 0
                    }
                }
            }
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

private struct OfficeSheetItem: View {
    let title: String
    let action: () -> Void
    @Environment(\.officeSheetDismiss) private var dismiss

    var body: some View {
        CheinButton(title, kind: .secondary) {
            action()
            dismiss()
        }
    }
}

struct OfficeActionCard: View {
    var title: CheinCopy?
    let actions: [(CheinCopy, () -> Void)]
    let onCancel: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficePresenter(kind: .menu, onDismiss: onCancel) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinRadius.xs)
                    .frame(maxWidth: .infinity)
                if let title {
                    OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                }
                ForEach(Array(actions.enumerated()), id: \.offset) { _, item in
                    OfficeSheetItem(title: item.0.text(lang), action: item.1)
                }
                OfficeSheetCancel(filled: true)
            }
        }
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
