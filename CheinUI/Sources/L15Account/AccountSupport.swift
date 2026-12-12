import CheinDesign
import Combine
import SwiftUI

func C(_ zh: String, _ en: String) -> CheinCopy {
    CheinCopy(zh: zh, en: en)
}

/// Layout stand-ins where CheinDesign has no token at the prototype's size.
/// Hero band uses eight section gaps (the prototype hero is taller than one token).
/// Tight stacks use the 12 pt radius. Icon wells use the 44 pt hit target (prototype wells are slightly smaller).
/// Crop zoom, pan and the 1 pt frame rule are the prototype's crop stage, not spacing tokens.
/// The tab indicator width is the prototype's 36 pt fill thumb (24 + 12).
enum AccountMetrics {
    static let hero = CheinSpace.sectionTop * 8
    static let tight = CheinRadius.s
    static let hair = CheinRadius.xs
    static let profilePhoto = CheinSpace.rowHeight + CheinSpace.fieldHeight
    static let personPhoto = CheinSpace.rowHeight + CheinRadius.l
    static let listPhoto = CheinSpace.cta
    static let dim = 0.35
    static let scrim = 0.72
    static let cropMin: CGFloat = 1
    static let cropMax: CGFloat = 3
    static let cropStep: CGFloat = 0.25
    static let cropSide = CheinSpace.sectionTop * 10
    static let cropPan: CGFloat = 110
    static let cropScrim = 0.6
    static let cropEdge = 0.8
    static let cropGrid = 0.3
    static let rule: CGFloat = 1
    static let tabMark = CheinSpace.titleToContent + CheinRadius.s
    /// Prototype save, crop, and avatar waits. The 4s undo window is only for swipe-delete.
    static let settle: TimeInterval = 1.3
}

struct L15Route: Hashable {
    var pageID: String
    var state: String
    var params: [String: String]
}

struct AccountProfile {
    var name: String
    var intro: String
    var phone: String
    var pics: [String]
    var wechat: Bool
    var prefs: [String]
    var avatarReview: Bool
    var uploading: Bool = false

    static let sample = AccountProfile(
        name: "城瘾玩家",
        intro: "",
        phone: "",
        pics: [],
        wechat: false,
        prefs: ["城市探索"],
        avatarReview: false
    )

    static let empty = AccountProfile(
        name: "",
        intro: "",
        phone: "",
        pics: [],
        wechat: false,
        prefs: [],
        avatarReview: false
    )

    var maskedPhone: String {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 7 else { return phone }
        return "\(digits.prefix(3))****\(digits.suffix(4))"
    }
}

struct AccountAddress: Identifiable, Equatable {
    var id: String
    var name: String
    var phone: String
}

struct AccountPerson: Identifiable {
    var id: String
    var name: CheinCopy
    var sub: CheinCopy
    var mutual: Bool
}

enum AccountSample {
    static let takenNicknames = ["城瘾玩家", "探索者", "城市漫游者", "admin"]
    static let prefOptions = ["城市探索", "美食寻味", "夜游", "摄影", "历史人文", "解谜推理", "亲子", "户外徒步", "约会"]
    static let addresses = [
        AccountAddress(id: "a1", name: "林野", phone: "13800008001"),
        AccountAddress(id: "a2", name: "周小满", phone: "13912345678")
    ]
    static let people = [
        AccountPerson(id: "u2", name: C("阿柚", "A-You"), sub: C("Lv.4 · 苏州河摄影社", "Lv.4 · Suzhou Creek Photo Society"), mutual: true),
        AccountPerson(id: "u3", name: C("老周", "Lao Zhou"), sub: C("Lv.3 · 外滩夜行俱乐部", "Lv.3 · Bund Night Walk Club"), mutual: false),
        AccountPerson(id: "u4", name: C("一颗橙", "An orange"), sub: C("Lv.2 · 上海", "Lv.2 · Shanghai"), mutual: true),
        AccountPerson(id: "u5", name: C("河岸记录者", "Riverbank recorder"), sub: C("Lv.6 · 本周 +320 EXP", "Lv.6 · +320 XP this week"), mutual: false),
        AccountPerson(id: "u6", name: C("夜行地图册", "Night Walk atlas"), sub: C("Lv.5 · 上海", "Lv.5 · Shanghai"), mutual: false)
    ]
    static let posts: [(id: String, whereWhen: CheinCopy, text: CheinCopy)] = [
        ("p1", C("外滩夜行俱乐部 · 2 小时前", "Bund Night Walk Club · 2h ago"), C("昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock.")),
        ("p2", C("苏州河摄影社 · 昨天", "Suzhou Creek Photo Club · Yesterday"), C("胶片计划第二站，光线刚刚好。", "Film plan stop 2, the light is just right."))
    ]
    static let devicePhone = "13800008001"
    static let cheinID = "CY208816"

    static func nicknameIssue(_ raw: String, current: String) -> CheinCopy? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.count < 2 {
            return C("昵称至少 2 个字", "Nickname must be at least 2 characters")
        }
        if value.contains(where: { "<>{}\\".contains($0) }) {
            return C("昵称不能包含特殊符号", "Nicknames can't contain special characters")
        }
        if takenNicknames.contains(value), value != current {
            return C("这个昵称已被使用", "This nickname is already taken")
        }
        return nil
    }

    static func suggestions(for raw: String) -> [String] {
        let base = String((raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "城瘾玩家" : raw).prefix(8))
        return ["\(base)_沪", "\(base)2026", "夜行\(base)", "\(base)·漫游"]
    }

    static func validMobile(_ raw: String) -> Bool {
        let digits = raw.filter(\.isNumber)
        return digits.count == 11 && digits.first == "1"
    }
}

struct AccountDialog: Identifiable {
    let id = UUID()
    var title: CheinCopy
    var message: CheinCopy?
    var confirmTitle: CheinCopy
    var cancelTitle: CheinCopy?
    var destructive: Bool
    var onConfirm: () -> Void
}

struct AccountAction: Identifiable {
    let id = UUID()
    var title: CheinCopy
    var destructive: Bool = false
    var primary: Bool = false
    var onTap: () -> Void
}

struct AccountSheetBox: Identifiable {
    let id = UUID()
    let content: AnyView
}

final class AccountHub: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    @Published var lang: CheinLang
    @Published var stack: [L15Route] = []
    @Published var toast: String?
    @Published var dialog: AccountDialog?
    @Published var actionTitle: CheinCopy?
    @Published var actionMessage: CheinCopy?
    @Published var actions: [AccountAction] = []
    @Published var sheet: AccountSheetBox?
    @Published var hapticTick = 0
    var haptic: CheinHaptic = .selection
    @Published var profile = AccountProfile.sample
    @Published var addresses = AccountSample.addresses
    @Published var following: [String: Bool] = [:]
    @Published var notifyActivity = true
    @Published var notifyClub = true
    @Published var notifyOrder = true
    @Published var notifySystem = false
    @Published var notifySound = true
    @Published var homeCity = true
    @Published var nearby = false
    @Published var roamWithdrawn = false
    @Published var mediaMore = false
    @Published var cacheCleared = false
    @Published var aiCleared = false
    @Published var marketing: [String: Bool] = [
        "m0-event": true, "m0-coupon": true,
        "m1-event": false, "m1-coupon": false,
        "m2-event": true, "m2-coupon": false
    ]

    init(lang: CheinLang = .zh) {
        self.lang = lang
    }

    func text(_ copy: CheinCopy) -> String {
        copy.text(lang)
    }

    func pulse(_ kind: CheinHaptic) {
        haptic = kind
        hapticTick += 1
    }

    func say(_ copy: CheinCopy, haptic kind: CheinHaptic = .success) {
        toast = text(copy)
        pulse(kind)
    }

    func go(_ pageID: String, params: [String: String] = [:], state: String = "normal") {
        dismissOverlays()
        pulse(.selection)
        stack.append(L15Route(pageID: CheinLink.to(pageID), state: state, params: params))
    }

    func back() {
        dismissOverlays()
        pulse(.selection)
        if !stack.isEmpty {
            stack.removeLast()
        }
    }

    func dismissOverlays() {
        dialog = nil
        actions = []
        actionTitle = nil
        actionMessage = nil
        sheet = nil
    }

    func ask(
        _ title: CheinCopy,
        message: CheinCopy? = nil,
        confirm: CheinCopy,
        cancel: CheinCopy? = C("取消", "Cancel"),
        destructive: Bool = false,
        onConfirm: @escaping () -> Void
    ) {
        actions = []
        sheet = nil
        dialog = AccountDialog(
            title: title,
            message: message,
            confirmTitle: confirm,
            cancelTitle: cancel,
            destructive: destructive,
            onConfirm: onConfirm
        )
        pulse(.warning)
    }

    func choose(_ title: CheinCopy? = nil, message: CheinCopy? = nil, _ items: [AccountAction]) {
        dialog = nil
        sheet = nil
        actionTitle = title
        actionMessage = message
        actions = items
        pulse(.light)
    }

    func present<V: View>(_ view: V) {
        dialog = nil
        actions = []
        sheet = AccountSheetBox(content: AnyView(AccountSheetWrap { view }))
        pulse(.light)
    }

    func share() {
        present(AccountShareSheet())
    }
}

struct AccountSheetWrap<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(.settings)
            #if os(iOS)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            #endif
    }
}

struct AccountChromeModifier: ViewModifier {
    @EnvironmentObject private var hub: AccountHub

    func body(content: Content) -> some View {
        content
            .overlay { dialogLayer }
            .overlay { actionLayer }
            .overlay(alignment: .bottom) { toastLayer }
            .sheet(item: sheetBinding) { box in box.content }
            .cheinHaptic(hub.haptic, trigger: hub.hapticTick)
            .task(id: hub.toast) {
                guard hub.toast != nil else { return }
                try? await Task.sleep(for: .seconds(CheinUndo.window))
                hub.toast = nil
            }
    }

    private var sheetBinding: Binding<AccountSheetBox?> {
        Binding(get: { hub.sheet }, set: { hub.sheet = $0 })
    }

    @ViewBuilder private var toastLayer: some View {
        if let toast = hub.toast {
            Text(toast)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, AccountMetrics.tight)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
                .accessibilityAddTraits(.isStaticText)
        }
    }

    @ViewBuilder private var dialogLayer: some View {
        if let dialog = hub.dialog {
            ZStack {
                CheinColor.settingsGround.opacity(AccountMetrics.scrim)
                    .ignoresSafeArea()
                    .onTapGesture { hub.dialog = nil }
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Text(hub.text(dialog.title))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = dialog.message {
                        Text(hub.text(message))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    pill(
                        dialog.confirmTitle,
                        primary: !dialog.destructive,
                        destructive: dialog.destructive
                    ) {
                        hub.dialog = nil
                        dialog.onConfirm()
                    }
                    if let cancel = dialog.cancelTitle {
                        pill(cancel, primary: false, destructive: false) {
                            hub.dialog = nil
                        }
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
            }
        }
    }

    @ViewBuilder private var actionLayer: some View {
        if !hub.actions.isEmpty {
            ZStack(alignment: .bottom) {
                CheinColor.settingsGround.opacity(AccountMetrics.scrim)
                    .ignoresSafeArea()
                    .onTapGesture { hub.dismissOverlays() }
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.cta, height: AccountMetrics.hair)
                        .frame(maxWidth: .infinity)
                    if let title = hub.actionTitle {
                        Text(hub.text(title))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let message = hub.actionMessage {
                        Text(hub.text(message))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(hub.actions) { item in
                        let solo = hub.actions.count == 1 && !item.destructive
                        pill(item.title, primary: solo || item.primary, destructive: item.destructive) {
                            hub.dismissOverlays()
                            item.onTap()
                        }
                    }
                    pill(C("取消", "Cancel"), primary: false, destructive: false) {
                        hub.dismissOverlays()
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
            }
        }
    }

    private func pill(_ title: CheinCopy, primary: Bool, destructive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(destructive ? CheinColor.destructive : (primary ? CheinColor.primaryText : CheinColor.textPrimary))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(primary && !destructive ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct AccountIconButton: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let label: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(hub.text(label)))
        .cheinHaptic(.light, trigger: taps)
    }
}

struct AccountNav: View {
    @EnvironmentObject private var hub: AccountHub
    var showsBack: Bool = true
    var title: CheinCopy? = nil
    var trailing: AnyView? = nil

    var body: some View {
        ZStack {
            if let title {
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                    .frame(maxWidth: .infinity)
            }
            HStack(spacing: CheinSpace.side) {
                if showsBack {
                    CheinBackButton { hub.back() }
                        .accessibilityLabel(Text(hub.text(C("返回", "Back"))))
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                Spacer(minLength: 0)
                if let trailing {
                    trailing
                }
            }
        }
        .padding(.horizontal, AccountMetrics.tight)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

struct AccountScreen<Content: View>: View {
    var ground: CheinGround = .settings
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(ground)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .tint(CheinColor.textPrimary)
    }
}

struct AccountLargeTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            Text(hub.text(title))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let subtitle {
                Text(hub.text(subtitle))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

struct AccountGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct AccountSectionTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy

    var body: some View {
        Text(hub.text(title))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, AccountMetrics.tight)
    }
}

struct AccountFoot: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, AccountMetrics.tight)
    }
}

struct AccountRow: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var systemImage: String?
    var showsChevron: Bool = true
    var destructive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: AccountMetrics.tight) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                }
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(title))
                        .font(.chein(.body))
                        .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(hub.text(subtitle))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(hub.text(value))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.trailing)
                }
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct AccountBanner: View {
    enum Tone { case info, success, failure }
    @EnvironmentObject private var hub: AccountHub
    var tone: Tone = .info
    let text: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: AccountMetrics.tight) {
            Image(systemName: tone == .failure ? "exclamationmark.triangle" : (tone == .success ? "checkmark.circle" : "info.circle"))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(color)
            Text(hub.text(text))
                .font(.chein(.footnote))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(hub.text(actionTitle))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var color: Color {
        switch tone {
        case .info: CheinColor.textPrimary
        case .success: CheinColor.success
        case .failure: CheinColor.destructive
        }
    }
}

struct AccountStatus: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: systemImage)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !hub.text(detail).trimmingCharacters(in: .whitespaces).isEmpty {
                Text(hub.text(detail))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(hub.text(actionTitle), action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct AccountSkeleton: View {
    var rows: Int = 5

    var body: some View {
        VStack(spacing: AccountMetrics.tight) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct AccountPrimaryBar: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var enabled: Bool = true
    var missing: CheinCopy?
    var destructive: Bool = false
    let action: () -> Void
    @State private var note: String?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: AccountMetrics.tight) {
            Button {
                taps += 1
                if enabled {
                    note = nil
                    action()
                } else if let missing {
                    note = hub.text(missing)
                    hub.pulse(.warning)
                }
            } label: {
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(destructive ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                    .opacity(enabled ? 1 : AccountMetrics.dim)
            }
            .buttonStyle(.plain)
            .cheinHaptic(enabled ? (destructive ? .warning : .medium) : .warning, trigger: taps)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
    }
}

struct AccountTabs: View {
    @EnvironmentObject private var hub: AccountHub
    let titles: [CheinCopy]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                Button {
                    selection = index
                    hub.pulse(.selection)
                } label: {
                    VStack(spacing: AccountMetrics.hair) {
                        Text(hub.text(titles[index]))
                            .font(.chein(.body, weight: selection == index ? .bold : .regular))
                            .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                        Capsule()
                            .fill(selection == index ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0))
                            .frame(width: AccountMetrics.tabMark, height: AccountMetrics.hair)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.glass, value: selection)
    }
}

struct AccountToggleRow: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?
    var systemImage: String?
    @Binding var isOn: Bool
    let onText: CheinCopy
    let offText: CheinCopy

    var body: some View {
        Button {
            isOn.toggle()
            hub.say(isOn ? onText : offText, haptic: .selection)
        } label: {
            HStack(spacing: AccountMetrics.tight) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                }
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(title))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle {
                        Text(hub.text(subtitle))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(isOn ? CheinColor.primaryFill : CheinColor.secondaryFill)
                    .frame(width: CheinSpace.cta, height: CheinSpace.titleToContent)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle()
                            .fill(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(AccountMetrics.hair)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .accessibilityLabel(Text(hub.text(title)))
                    .accessibilityValue(Text(hub.text(isOn ? onText : offText)))
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(CheinMotion.glass, value: isOn)
    }
}

struct AccountShareSheet: View {
    @EnvironmentObject private var hub: AccountHub

    private var items: [(CheinCopy, String, CheinCopy)] {
        [
            (C("微信好友", "WeChat friends"), "bubble.left", C("已发送给微信好友", "Sent to WeChat friend")),
            (C("朋友圈", "Moments"), "sparkles", C("已分享到朋友圈", "Shared to Moments")),
            (C("复制链接", "Copy link"), "link", C("已复制链接", "Link copied")),
            (C("生成海报", "Create poster"), "photo", C("海报已生成，长按可保存", "Poster ready. Long-press to save it.")),
            (C("保存图片", "Save image"), "square.and.arrow.down", C("已保存到相册", "Saved to Photos"))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("分享", "Share"), onConfirm: nil)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(items.indices, id: \.self) { index in
                        let item = items[index]
                        Button {
                            hub.sheet = nil
                            hub.say(item.2)
                        } label: {
                            VStack(spacing: AccountMetrics.tight) {
                                Image(systemName: item.1)
                                    .font(.chein(.title3, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                Text(hub.text(item.0))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
    }
}

struct AccountSheetHeader: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var isComplete: Bool = true
    var missing: String = ""
    var onConfirm: (() -> Void)?

    var body: some View {
        HStack(spacing: AccountMetrics.tight) {
            CheinGlassClose { hub.sheet = nil }
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing, action: onConfirm)
                    .accessibilityLabel(Text(hub.text(C("完成", "Done"))))
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct AccountField: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var required: Bool = false
    @Binding var text: String
    var hint: CheinCopy
    var error: Bool = false
    var limit: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            HStack(spacing: AccountMetrics.hair) {
                Text(hub.text(title))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                if required {
                    Text("*")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.destructive)
                }
            }
            TextField(hub.text(title), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(error ? CheinColor.destructive.opacity(AccountMetrics.dim) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: text) { _, newValue in
                    if let limit, newValue.count > limit {
                        text = String(newValue.prefix(limit))
                    }
                }
            Text(hub.text(hint))
                .font(.chein(.footnote))
                .foregroundStyle(error ? CheinColor.destructive : CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

enum AccountLinks {
    static let titles: [String: CheinCopy] = [
        "login": C("登录", "Sign in"),
        "post-detail": C("帖文", "Posts"),
        "badges": C("收集册", "Collection"),
        "leaderboard": C("完整排行榜", "Leaderboard"),
        "topic-list": C("推荐主题", "Featured themes"),
        "club-detail": C("俱乐部", "Club"),
        "im-chat": C("聊天", "Chat"),
        "report": C("举报", "Report"),
        "club-apply": C("成为主理人", "Become a club host"),
        "merchant-intro": C("成为商家", "Partner with Chein"),
        "my-likes": C("我的收藏", "Saved"),
        "invite": C("邀请记录", "Invite history"),
        "widgets-gallery": C("小组件", "Widgets"),
        "onb-hero": C("欢迎", "Welcome"),
        "complaint": C("投诉与建议", "Complaints & suggestions"),
        "appeal": C("我的申诉", "My appeals"),
        "report-list": C("我的举报", "My reports"),
        "invoice-list": C("我的发票", "My invoices"),
        "privacy-nearby": C("附近可见", "Nearby Visibility"),
        "withdraw-history": C("提现记录", "Withdrawal history"),
        "ticket-wallet": C("票夹", "Tickets"),
        "order-list": C("我的订单", "My orders"),
        "my-teams": C("我的队伍", "My teams"),
        "roam": C("漫游", "Roam"),
        "clubs": C("俱乐部", "Clubs")
    ]
}

struct ExternalPage: View {
    let pageID: String

    var body: some View {
        AccountScreen(ground: .content) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(title: AccountLinks.titles[pageID] ?? C(pageID, pageID))
            }
        }
    }
}
