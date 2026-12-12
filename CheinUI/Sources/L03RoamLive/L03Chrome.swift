import SwiftUI
import CheinDesign

enum L03Measure {
    /// Prototype lengths that have no CheinSpace step. Composed from the nearest tokens.
    /// mapBand ≈ 210 (prototype map card 220). hero ≈ 202 (photo 200).
    /// hudDrop ≈ 114 (HUD top 110). railDrop = 186 (side rail 200).
    /// dock corner uses CheinRadius.l (28) for the prototype's 32.
    static var mapBand: CGFloat { CheinSpace.sectionTop * 7 }
    /// Recap hero is 330 in the prototype: eleven section steps.
    static var recapMap: CGFloat { CheinSpace.sectionTop * 11 }
    static var hero: CGFloat { CheinSpace.rowHeight * 3 + CheinSpace.side }
    static var hudDrop: CGFloat { CheinSpace.rowHeight + CheinSpace.cta }
    static var railDrop: CGFloat { CheinSpace.rowHeight * 3 }
    static var tight: CGFloat { CheinRadius.xs }
}

enum L03Paint {
    static func color(_ tone: L03Tone) -> Color {
        switch tone {
        case .warning: CheinColor.warning
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .destructive: CheinColor.destructive
        }
    }
}

extension ToolbarItemPlacement {
    static var l03Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l03Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    @ViewBuilder
    func l03LargeNav() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03InlineNav() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03HideBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03DetentLarge(_ large: Bool) -> some View {
        #if os(iOS)
        self
            .presentationDetents(large ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CheinColor.ground)
        #else
        self
        #endif
    }

    @ViewBuilder
    func l03SwipeDelete(_ label: String, action: @escaping () -> Void) -> some View {
        #if os(iOS)
        self.swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive, action: action) { Text(label) }
        }
        #else
        self
        #endif
    }
}

struct L03Dialog: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

struct L03MenuItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

struct L03Menu: Identifiable {
    let id = UUID()
    let title: CheinCopy?
    let items: [L03MenuItem]
}

struct L03UndoBox: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let undo: () -> Void
    let commit: () -> Void
}

final class L03Chrome: ObservableObject {
    @Published var path: [String] = []
    @Published var notice: String?
    @Published var dialog: L03Dialog?
    @Published var menu: L03Menu?
    @Published var undo: L03UndoBox?
    @Published var preferredPick: Int?
    @Published var routeID: String?
    private var noticeTask: Task<Void, Never>?
    private var undoTask: Task<Void, Never>?

    func say(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    func say(_ copy: CheinCopy, _ lang: CheinLang) {
        say(copy.text(lang))
    }

    func go(_ id: String) {
        path.append(CheinLink.to(id))
    }

    func pop() {
        if !path.isEmpty { path.removeLast() }
    }

    func ask(_ dialog: L03Dialog) { self.dialog = dialog }

    func showMenu(_ menu: L03Menu) { self.menu = menu }

    func offerUndo(_ box: L03UndoBox) {
        if let pending = undo { pending.commit() }
        undo = box
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            guard !Task.isCancelled else { return }
            guard let self, self.undo?.id == box.id else { return }
            box.commit()
            self.undo = nil
        }
    }

    func takeUndo() {
        undoTask?.cancel()
        undo?.undo()
        undo = nil
    }

    func maps(for name: String, lang: CheinLang) {
        let title = CheinCopy(zh: "导航到\(name)", en: "Navigate to \(name)")
        showMenu(L03Menu(title: title, items: [
            .init(title: L03Text.apple, destructive: false) { [weak self] in self?.say(L03Text.openApple, lang) },
            .init(title: L03Text.amap, destructive: false) { [weak self] in self?.say(L03Text.openAmap, lang) },
            .init(title: L03Text.tencent, destructive: false) { [weak self] in self?.say(L03Text.openTencent, lang) }
        ]))
    }
}

struct L03Root: View {
    let pageID: String
    let state: String
    @StateObject private var chrome = L03Chrome()
    @Environment(\.cheinLang) private var lang

    var body: some View {
        NavigationStack(path: $chrome.path) {
            L03Page(pageID: pageID, state: state, isRoot: true)
                .navigationDestination(for: String.self) { id in
                    L03Page(pageID: id, state: "normal", isRoot: false)
                }
        }
        .environmentObject(chrome)
        .background(CheinColor.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) { notice }
        .overlay { dialogLayer }
        .sheet(item: $chrome.menu) { menu in
            L03MenuSheet(menu: menu)
                .environmentObject(chrome)
                .l03DetentLarge(false)
        }
    }

    @ViewBuilder private var notice: some View {
        if let notice = chrome.notice {
            Text(notice)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, L03Measure.tight)
                .frame(maxWidth: .infinity)
                .background(CheinColor.surface, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
                .accessibilityAddTraits(.isStaticText)
        }
    }

    @ViewBuilder private var dialogLayer: some View {
        if let dialog = chrome.dialog {
            ZStack {
                CheinColor.ground.opacity(0.72).ignoresSafeArea()
                    .onTapGesture { chrome.dialog = nil }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(dialog.title.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = dialog.message {
                        Text(message.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if dialog.destructive {
                        L03DangerButton(dialog.confirm.text(lang)) {
                            chrome.dialog = nil
                            dialog.action()
                        }
                    } else {
                        CheinButton(dialog.confirm.text(lang), haptic: .success) {
                            chrome.dialog = nil
                            dialog.action()
                        }
                    }
                    CheinButton(L03Text.cancel.text(lang), kind: .secondary, haptic: .light) {
                        chrome.dialog = nil
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(CheinSpace.side)
            }
            .transition(.opacity)
        }
    }
}

struct L03Page: View {
    let pageID: String
    let state: String
    let isRoot: Bool

    var body: some View {
        switch pageID {
        case "roam-start": RoamStartPage(state: state, isRoot: isRoot)
        case "roam-session": RoamSessionPage(state: state, isRoot: isRoot)
        case "roam-map": RoamMapPage(state: state, isRoot: isRoot)
        case "roam-nearby": RoamNearbyPage(state: state, isRoot: isRoot)
        case "poi-detail": POIDetailPage(state: state, isRoot: isRoot)
        case "official-routes": OfficialRoutesPage(state: state, isRoot: isRoot)
        case "official-route": OfficialRoutePage(state: state, isRoot: isRoot)
        default: L03HandoffPage(pageID: pageID, isRoot: isRoot)
        }
    }
}

struct L03HandoffPage: View {
    let pageID: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(title.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L03Text.handoffLead.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(title.text(lang))
        .l03LargeNav()
        .l03HideSystemBack()
        .toolbar {
            if !isRoot {
                ToolbarItem(placement: .l03Lead) {
                    CheinBackButton { chrome.pop() }
                }
            }
        }
    }

    private var title: CheinCopy {
        L03Data.handoff[pageID] ?? CheinCopy(zh: "下一页", en: "Next page")
    }
}

struct L03DangerButton: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.destructive, in: Capsule())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.warning, trigger: taps)
    }
}

struct L03GlassButton: View {
    let symbol: String
    let label: String
    var badge: String?
    var lit = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(badge)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                    }
                }
        }
        .buttonStyle(.plain)
        .foregroundStyle(lit ? CheinColor.success : CheinColor.textPrimary)
        .background {
            Circle().fill(lit ? AnyShapeStyle(CheinColor.success.opacity(0.22)) : AnyShapeStyle(.ultraThinMaterial))
        }
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

struct L03RoundButton: View {
    let symbol: String
    let label: String
    var primary = false
    var danger = false
    var prominent = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(icon)
                .frame(width: side, height: side)
                .background(fill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .cheinHaptic(danger ? .warning : .medium, trigger: taps)
    }

    private var side: CGFloat {
        if prominent { return CheinSpace.rowHeight + L03Measure.tight }
        if primary { return CheinSpace.rowHeight }
        return CheinSpace.fieldHeight
    }

    private var icon: Color {
        if danger { return CheinColor.destructive }
        if primary { return CheinColor.primaryText }
        return CheinColor.textPrimary
    }

    private var fill: Color {
        if primary { return CheinColor.primaryFill }
        if danger { return CheinColor.destructive.opacity(0.18) }
        return CheinColor.secondaryFill
    }
}

struct L03Banner: View {
    enum Tone { case warning, info, error }

    let text: String
    var symbol = "location"
    var tone: Tone = .warning
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(tone == .warning ? CheinColor.textPrimary : ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: L03Measure.tight)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .buttonStyle(.plain)
            }
        }
        .padding(CheinSpace.side)
        .background(tone == .warning ? AnyShapeStyle(CheinColor.surface) : AnyShapeStyle(ink.opacity(0.14)), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var ink: Color {
        switch tone {
        case .warning: CheinColor.warning
        case .info: CheinColor.accent
        case .error: CheinColor.destructive
        }
    }
}

struct L03StateBox: View {
    let symbol: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var enabled = true
    var disabledReason: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: Circle())
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle, enabled: enabled, disabledReason: disabledReason, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
    }
}

struct L03Skeleton: View {
    var rows = 4
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.fieldHeight)
            }
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(L03Text.loading.text(lang))
    }
}

struct L03SectionTitle: View {
    let text: String
    var prominent = false

    var body: some View {
        Text(text)
            .font(.chein(prominent ? .title3 : .subhead, weight: .bold))
            .foregroundStyle(prominent ? CheinColor.textPrimary : CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct L03Tag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}

struct L03MenuSheet: View {
    let menu: L03Menu
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                if let title = menu.title {
                    Text(title.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                CheinGlassClose { dismiss() }
            }
            ForEach(menu.items) { item in
                if item.destructive {
                    L03DangerButton(item.title.text(lang)) {
                        dismiss()
                        item.action()
                    }
                } else {
                    CheinButton(item.title.text(lang), kind: .secondary) {
                        dismiss()
                        item.action()
                    }
                }
            }
            CheinButton(L03Text.cancel.text(lang), kind: .secondary, haptic: .light) { dismiss() }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct L03UndoBar: View {
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let undo = chrome.undo {
            HStack(spacing: CheinSpace.cardGap) {
                Text(undo.message.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: L03Measure.tight)
                Button(L03Text.undo.text(lang)) { chrome.takeUndo() }
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct L03SheetHeader: View {
    let title: String
    let close: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: L03Measure.tight)
            CheinGlassClose(action: close)
        }
    }
}

struct L03BackToolbar: ViewModifier {
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome

    func body(content: Content) -> some View {
        content
            .l03HideSystemBack()
            .toolbar {
                if !isRoot {
                    ToolbarItem(placement: .l03Lead) {
                        CheinBackButton { chrome.pop() }
                    }
                }
            }
    }
}

extension View {
    func l03Back(isRoot: Bool) -> some View {
        modifier(L03BackToolbar(isRoot: isRoot))
    }

    @ViewBuilder
    func l03HideSystemBack() -> some View {
        #if os(iOS)
        self.navigationBarBackButtonHidden(true)
        #else
        self
        #endif
    }
}

struct L03ShareButton: View {
    let title: String
    let item: String
    var primary = false

    var body: some View {
        ShareLink(item: item) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .tint(CheinColor.textPrimary)
    }
}

/// A CheinButton with the prototype's line icon beside the title.
struct L03IconButton: View {
    let title: String
    var symbol: String
    var kind: CheinButton.Kind = .primary
    var enabled = true
    var disabledReason: String? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    private var filled: Bool {
        if case .primary = kind { return true }
        return false
    }

    var body: some View {
        VStack(spacing: L03Measure.tight) {
            Button {
                taps += 1
                action()
            } label: {
                HStack(spacing: L03Measure.tight) {
                    Image(systemName: symbol)
                        .font(.chein(.body, weight: .semibold))
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(.plain)
            .foregroundStyle(filled ? CheinColor.primaryText : CheinColor.textPrimary)
            .background(filled ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .disabled(!enabled)
            .cheinHaptic(haptic, trigger: taps)
            if !enabled, let disabledReason, !disabledReason.isEmpty {
                Text(disabledReason)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct L03SpotSheet: View {
    let poi: L03POI
    var session = false
    var arrived = false
    var checked = false
    var meters = 0
    var onCheckIn: (() -> Void)?
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: poi.name.text(lang)) { dismiss() }
                HStack(spacing: CheinSpace.cardGap) {
                    Text(poi.kind.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(L03Paint.color(poi.tone))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(L03Paint.color(poi.tone).opacity(0.2), in: Capsule())
                    Text(status)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if session {
                    sessionActions
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                            dismiss()
                            chrome.go(CheinLink.to("poi-detail"))
                        }
                        CheinButton(L03Text.code.text(lang), kind: .secondary) {
                            dismiss()
                            chrome.go(CheinLink.to("citynode-code"))
                        }
                    }
                } else {
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                            dismiss()
                            chrome.go(CheinLink.to("poi-detail"))
                        }
                        CheinButton(L03Text.navigate.text(lang)) {
                            dismiss()
                            chrome.maps(for: poi.name.text(lang), lang: lang)
                        }
                    }
                    L03IconButton(title: L03Text.cast.text(lang), symbol: "camera", kind: .secondary) {
                        dismiss()
                        chrome.go(CheinLink.to("city-stamp"))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    @ViewBuilder private var sessionActions: some View {
        if checked {
            CheinButton(L03Text.checked.text(lang), enabled: false, disabledReason: L03Text.stampIn.text(lang)) {}
        } else if arrived {
            L03IconButton(title: L03Text.checkIn.text(lang), symbol: "checkmark", haptic: .heavy) {
                dismiss()
                onCheckIn?()
            }
        } else {
            CheinButton(L03Text.notYet.text(lang), kind: .secondary) {
                chrome.say(L03Text.within, lang)
            }
        }
    }

    private var status: String {
        if !session { return poi.sub.text(lang) }
        if checked { return L03Text.stampIn.text(lang) }
        if arrived { return L03Text.arrivedHere.text(lang) }
        return L03Text.about.text(lang) + "\(meters)" + L03Text.metersUnit.text(lang)
    }
}
