import SwiftUI
import CheinDesign

enum L16Tone {
    case warning, success, accent, seal, destructive, secondary

    var color: Color {
        switch self {
        case .warning: CheinColor.warning
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .seal: CheinColor.sealInk
        case .destructive: CheinColor.destructive
        case .secondary: CheinColor.textSecondary
        }
    }
}

enum L16Format {
    static func grouped(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// Prototype growth-board multiplier. Not a layout token.
    static func growthPoints(_ points: Int) -> Int {
        Int((Double(points) * 1.7).rounded())
    }
}

enum L16Outside {
    static func message(for pageID: String) -> CheinCopy {
        switch pageID {
        case "login":
            CheinCopy(zh: "已打开登录", en: "Opened sign-in")
        case "roam":
            CheinCopy(zh: "已打开漫游", en: "Opened Roam")
        case "play-session":
            CheinCopy(zh: "已打开对局", en: "Opened the session")
        case "play-hub":
            CheinCopy(zh: "已打开玩法", en: "Opened play")
        case "city-stamp":
            CheinCopy(zh: "已打开邮票册", en: "Opened the stamp album")
        case "roam-passport":
            CheinCopy(zh: "已打开漫游护照", en: "Opened the roam passport")
        case "user-profile":
            CheinCopy(zh: "已打开个人主页", en: "Opened the profile")
        case "points-history":
            CheinCopy(zh: "已打开积分明细", en: "Opened points history")
        default:
            CheinCopy(zh: "已打开下一页", en: "Opened the next page")
        }
    }
}

struct L16Dest: Identifiable {
    let id = UUID()
    var pageID: String
    var state: String
    var param: String?
}

struct L16DialogSpec: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var cancel: CheinCopy = CheinCopy(zh: "取消", en: "Cancel")
    var destructive = false
    let onConfirm: () -> Void
}

@MainActor
final class L16Bus: ObservableObject {
    @Published var toast: String?
    @Published var showShare = false
    @Published var dialog: L16DialogSpec?
    @Published var pending: L16Dest?
    @Published var pushToken = 0
    @Published var popToken = 0
    private var toastNonce = 0

    func say(_ copy: CheinCopy, lang: CheinLang) {
        toast = copy.text(lang)
        toastNonce += 1
        let nonce = toastNonce
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if self.toastNonce == nonce { self.toast = nil }
        }
    }

    func share() { showShare = true }

    func ask(_ spec: L16DialogSpec) { dialog = spec }

    func closeDialog() { dialog = nil }

    func push(_ pageID: String, state: String = "normal", param: String? = nil, lang: CheinLang) {
        let id = CheinLink.to(pageID)
        if L16Growth.pages.contains(where: { $0.id == id }) {
            pending = L16Dest(pageID: id, state: state, param: param)
            pushToken += 1
        } else {
            say(L16Outside.message(for: id), lang: lang)
        }
    }

    func pop() { popToken += 1 }
}

struct L16Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L16ScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct L16Page<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let title: CheinCopy
    var large: Bool
    var collapses: Bool
    private let trail: () -> AnyView
    private let content: () -> Content
    @State private var scroll: CGFloat = 0

    init(title: CheinCopy, large: Bool = true, collapses: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.collapses = collapses
        self.trail = { AnyView(EmptyView()) }
        self.content = content
    }

    init<Trail: View>(title: CheinCopy, large: Bool = true, collapses: Bool = true, @ViewBuilder trail: @escaping () -> Trail, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.large = large
        self.collapses = collapses
        self.trail = { AnyView(trail()) }
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            nav
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: L16ScrollKey.self,
                            value: proxy.frame(in: .named("l16")).minY
                        )
                    }
                    .frame(height: 0)
                    if large {
                        Text(title.text(lang))
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .opacity(collapses ? max(0, 1 - scroll) : 1)
                            .accessibilityAddTraits(.isHeader)
                    }
                    content()
                    Color.clear.frame(height: CheinSpace.sectionTop)
                }
            }
            .coordinateSpace(name: "l16")
            .onPreferenceChange(L16ScrollKey.self) { value in
                let y = max(0, -value)
                scroll = min(1, y / CheinSpace.fieldHeight)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var nav: some View {
        ZStack {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.rowHeight)
                .opacity(large ? (collapses ? scroll : 0) : 1)
        }
        .frame(minHeight: CheinSpace.hit)
        .background {
            if collapses && scroll > 0 {
                Rectangle().fill(.ultraThinMaterial)
            }
        }
        .overlay(alignment: .leading) {
            CheinBackButton { bus.pop() }
                .padding(.leading, CheinSpace.side)
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 0) { trail() }
                .padding(.trailing, CheinSpace.side)
        }
    }
}

struct L16IconButton: View {
    @Environment(\.cheinLang) private var lang
    let systemName: String
    let label: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16TextButton: View {
    let title: String
    var systemName: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(spacing: CheinRadius.xs) {
                if let systemName {
                    Image(systemName: systemName)
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16Submit: View {
    let title: String
    let ready: Bool
    let missing: String
    let action: () -> Void
    @State private var note: String?
    @State private var warn = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            CheinButton(title) {
                if ready {
                    note = nil
                    action()
                } else {
                    note = missing
                    warn += 1
                }
            }
            .opacity(ready ? 1 : 0.35)
            .cheinHaptic(.warning, trigger: warn)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L16Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L16Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L16Section: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                Text(trailing)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L16Meter: View {
    let fraction: Double
    var fill: Color = CheinColor.success

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(CheinColor.secondaryFill)
            Capsule()
                .fill(fill)
                .frame(width: max(0, geo.size.width * fraction))
        }
        .frame(height: CheinRadius.xs)
        .accessibilityValue(Text("\(Int((fraction * 100).rounded()))"))
    }
}

struct L16Tag: View {
    let text: String
    var tone: L16Tone = .secondary

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tone.color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}

struct L16Status: View {
    @Environment(\.cheinLang) private var lang
    var symbol: String = "tray"
    var spinning = false
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            if spinning {
                ProgressView()
                    .tint(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title1))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L16Skeleton: View {
    var rows: Int = 4

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L16Banner: View {
    let text: String
    var systemName: String = "exclamationmark.triangle"
    var tone: Color = CheinColor.warning

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: systemName)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tone)
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L16LinkRow: View {
    let title: String
    var subtitle: String?
    var value: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: CheinSpace.side)
                if let value {
                    Text(value)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16TextArea: View {
    let placeholder: String
    @Binding var text: String
    var limit: Int

    var body: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CheinRadius.xs)
                        .padding(.leading, CheinRadius.xs)
                }
                TextEditor(text: $text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: CheinSpace.fieldHeight * 2)
                    .onChange(of: text) { _, newValue in
                        if newValue.count > limit {
                            text = String(newValue.prefix(limit))
                        }
                    }
            }
            Text("\(min(text.count, limit))/\(limit)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L16Segments: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int
    @State private var taps = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: index == i) {
                        index = i
                        taps += 1
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L16Sheet<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let title: CheinCopy
    var ready: Bool?
    var missing: String?
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                CheinGlassClose { dismiss() }
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                if let ready, let missing, let onConfirm {
                    CheinFormConfirm(isComplete: ready, missing: missing, action: onConfirm)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct L16ShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    @Environment(\.dismiss) private var dismiss

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Touch and hold to save it.")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos")),
    ]

    var body: some View {
        L16Sheet(title: CheinCopy(zh: "分享", en: "Share")) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    ForEach(items.indices, id: \.self) { i in
                        shareButton(items[i])
                    }
                }
            }
        }
    }

    private func shareButton(_ item: (CheinCopy, String, CheinCopy)) -> some View {
        Button {
            dismiss()
            bus.say(item.2, lang: lang)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: item.1)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(.ultraThinMaterial, in: Circle())
                Text(item.0.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L16Press())
        .accessibilityLabel(Text(item.0.text(lang)))
    }
}

struct L16DialogView: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let spec: L16DialogSpec
    @State private var taps = 0

    var body: some View {
        ZStack {
            CheinColor.secondaryFill
                .ignoresSafeArea()
                .onTapGesture { bus.closeDialog() }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if spec.destructive {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity)
                }
                Text(spec.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                Text(spec.message.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                if spec.destructive {
                    Button {
                        taps += 1
                        let action = spec.onConfirm
                        bus.closeDialog()
                        action()
                    } label: {
                        Text(spec.confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.destructive, in: Capsule())
                    }
                    .buttonStyle(L16Press())
                    .cheinHaptic(.warning, trigger: taps)
                } else {
                    CheinButton(spec.confirm.text(lang)) {
                        let action = spec.onConfirm
                        bus.closeDialog()
                        action()
                    }
                }
                CheinButton(spec.cancel.text(lang), kind: .secondary) {
                    bus.closeDialog()
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
        .accessibilityAddTraits(.isModal)
    }
}

extension View {
    @ViewBuilder
    func l16SheetChrome(full: Bool = false) -> some View {
        #if os(iOS)
        self
            .presentationDetents(full ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
        #else
        self.presentationBackground(CheinColor.ground)
        #endif
    }
}

public struct L16Screen: View {
    @Environment(\.cheinLang) private var lang
    @StateObject private var bus = L16Bus()
    @State private var stack: [L16Dest]

    public init(pageID: String, state: String = "normal", param: String? = nil) {
        _stack = State(initialValue: [L16Dest(pageID: pageID, state: state, param: param)])
    }

    public var body: some View {
        let top = stack.last ?? L16Dest(pageID: "character", state: "normal", param: nil)
        ZStack {
            page(top)
                .id(top.id)
            if let dialog = bus.dialog {
                L16DialogView(spec: dialog)
            }
            if let toast = bus.toast {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                .allowsHitTesting(false)
            }
        }
        .environmentObject(bus)
        .sheet(isPresented: $bus.showShare) {
            L16ShareSheet()
                .l16SheetChrome()
        }
        .onChange(of: bus.pushToken) { _, _ in
            if let dest = bus.pending {
                stack.append(dest)
                bus.pending = nil
            }
        }
        .onChange(of: bus.popToken) { _, _ in
            if stack.count > 1 {
                stack.removeLast()
            } else {
                bus.say(CheinCopy(zh: "已返回", en: "Went back"), lang: lang)
            }
        }
    }

    @ViewBuilder
    private func page(_ dest: L16Dest) -> some View {
        switch dest.pageID {
        case "character":
            CharacterPage(state: dest.state)
        case "orient-score":
            OrientScorePage(state: dest.state)
        case "badges":
            BadgesPage(state: dest.state)
        case "badge-3d":
            Badge3DPage(state: dest.state, name: dest.param)
        case "growth":
            GrowthCenterPage(state: dest.state)
        case "leaderboard":
            LeaderboardPage(state: dest.state)
        case "video-bounty":
            VideoBountyPage(state: dest.state)
        case "collection-book":
            CollectionBookPage(state: dest.state, deck: dest.param)
        case "report":
            ReportPage(state: dest.state, target: dest.param)
        case "report-list":
            ReportListPage(state: dest.state)
        case "report-detail":
            ReportDetailPage(state: dest.state, reportID: dest.param)
        case "complaint":
            ComplaintPage(state: dest.state)
        case "appeal":
            AppealPage(state: dest.state)
        case "invite":
            InvitePage(state: dest.state)
        default:
            L16Status(
                symbol: "questionmark",
                title: CheinCopy(zh: "页面未完成", en: "This page is not ready"),
                detail: CheinCopy(zh: dest.pageID, en: dest.pageID)
            )
        }
    }
}
