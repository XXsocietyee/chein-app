import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 登录的设备 (`signed-in-devices`, ui1-settings phone B1). Opened from 设置 → 隐私与消息 (that row is lane st-update's).
/// Layout copied from the design: large title, the drawn phone with this phone's lines, 其他设备 with one 退出 per row,
/// 退出其他全部设备. Behaviour is system: push + edge swipe back (AccountNav), system confirmation dialog, buttons for
/// every action (no hidden swipe), Dynamic Type reflow, Reduce Motion jumps to the end state, haptics only.
struct SignedInDevicesScreen: View {
    private enum Phase: Equatable {
        case loading
        case loaded
        case signedOut
        /// The feature is not offered: a plain line, never an error (the settings row is hidden in that case).
        case unavailable
        case failed
    }

    private enum Ask: Identifiable {
        case row(SignedInDevicesRow)
        case others

        var id: String {
            switch self {
            case .row(let row): "row-" + row.id
            case .others: "others"
            }
        }
    }

    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var scroll = AccountScrollModel()
    let state: String
    @State private var phase: Phase = .loading
    @State private var devices: [SignedInDevice] = []
    /// One short line under the header (rate limit, a stopped mini-program sign-out); nil hides it.
    @State private var line: CheinCopy?
    @State private var lineIsError = false
    @State private var busy: Set<String> = []
    @State private var ask: Ask?
    @State private var now = Date()

    init(state: String) {
        self.state = state
    }

    private var calendar: Calendar { Calendar.current }
    private var source: CheinSource<SignedInDevicesData> { CheinData.source(SignedInDevicesData.self, page: "signed-in-devices") }

    var body: some View {
        VStack(spacing: 0) {
            AccountNav()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    AccountLargeTitle(title: C("登录的设备", "Signed-in devices"), style: .title1)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .coordinateSpace(.named(AccountScrollModel.space))
        .environmentObject(scroll)
        .background(SignedInDevicesPalette.ground.ignoresSafeArea())
        .accountInlineBar()
        .tint(SignedInDevicesPalette.ink)
        .confirmationDialog(askTitle, isPresented: askShown, titleVisibility: .visible, presenting: ask) { item in
            // The design's confirm is white, not red: red is only for errors on this page.
            Button(hub.text(C("退出", "Sign out"))) { confirm(item) }
            Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
        } message: { item in
            if let message = askMessage(item) { Text(hub.text(message)) }
        }
        .task { await load(first: true) }
        .refreshable { await load(first: false) }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            loadingView
        case .signedOut:
            status(C("登录后查看登录的设备", "Sign in to see your devices"), action: C("登录", "Sign in")) { hub.go("login") }
        case .unavailable:
            status(C("暂时不能查看登录的设备", "Signed-in devices aren't available yet"), action: nil, perform: nil)
        case .failed:
            status(C("设备列表暂未加载", "Couldn't load your devices"), action: C("重试", "Retry")) {
                Task { await load(first: true) }
            }
        case .loaded:
            loadedView
        }
    }

    @ViewBuilder private var loadedView: some View {
        let parts = SignedInDevicesModel.split(devices)
        if let current = parts.current {
            header(current)
        }
        if let line {
            Text(hub.text(line))
                .font(.chein(.subhead))
                .foregroundStyle(lineIsError ? SignedInDevicesPalette.error : SignedInDevicesPalette.glyph)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SignedInDevicesMetrics.rowSide)
                .padding(.vertical, AccountMetrics.tight)
                .background(SignedInDevicesPalette.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.m)
                .transition(.opacity)
        }
        if !parts.rows.isEmpty {
            Text(hub.text(C("其他设备", "Other devices")))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(SignedInDevicesPalette.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SignedInDevicesMetrics.groupTitleSide)
                .padding(.top, CheinSpace.side + 4)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(parts.rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle().fill(SignedInDevicesPalette.raised).frame(height: 1).accessibilityHidden(true)
                    }
                    rowView(row)
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(SignedInDevicesPalette.card, in: RoundedRectangle(cornerRadius: SignedInDevicesMetrics.cardRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: SignedInDevicesMetrics.cardRadius, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, AccountMetrics.tight)
            Button { ask = .others } label: {
                Text(hub.text(C("退出其他全部设备", "Sign out of all other devices")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(SignedInDevicesPalette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, AccountMetrics.tight)
                    .frame(maxWidth: .infinity, minHeight: SignedInDevicesMetrics.capsule)
                    .background(SignedInDevicesPalette.card, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(AccountPressStyle())
            .disabled(busy.contains(Self.othersKey))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop - 2)
        }
    }

    /// The drawn phone (decoration, hidden from VoiceOver) and this phone's lines, read as one element.
    private func header(_ current: SignedInDevice) -> some View {
        let lines = SignedInDevicesModel.currentLines(current, now: now, calendar: calendar)
        let text = VStack(alignment: .leading, spacing: 0) {
            Text(hub.text(lines[0]))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(SignedInDevicesPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(lines.dropFirst().dropLast().enumerated()), id: \.offset) { index, item in
                Text(hub.text(item))
                    .font(.chein(.subhead))
                    .foregroundStyle(SignedInDevicesPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, index == 0 ? 5 : 1)
            }
            HStack(spacing: 6) {
                Circle().fill(SignedInDevicesPalette.ink).frame(width: SignedInDevicesMetrics.dot, height: SignedInDevicesMetrics.dot)
                Text(hub.text(SignedInDevicesModel.thisPhone))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(SignedInDevicesPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, AccountMetrics.tight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lines.map { hub.text($0) }.joined(separator: hub.lang == .zh ? "，" : ", ")))

        return Group {
            if typeSize.isAccessibilitySize {
                // Accessibility sizes: the drawing goes above the text so the lines keep the full width.
                VStack(alignment: .leading, spacing: SignedInDevicesMetrics.headerGap) {
                    drawnPhone
                    text
                }
            } else {
                HStack(alignment: .center, spacing: SignedInDevicesMetrics.headerGap) {
                    drawnPhone
                    text.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, SignedInDevicesMetrics.headerSide)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, 6)
    }

    /// `.dvp`: 82 × 168, 21 pt corners, 2.5 pt light frame, the design's night photo, a small notch.
    private var drawnPhone: some View {
        let shape = RoundedRectangle(cornerRadius: SignedInDevicesMetrics.phoneRadius, style: .continuous)
        return CheinPicture("fe-night.jpg")
            .frame(width: SignedInDevicesMetrics.phoneWidth, height: SignedInDevicesMetrics.phoneHeight)
            .clipShape(shape)
            .overlay(shape.strokeBorder(SignedInDevicesPalette.glyph, lineWidth: SignedInDevicesMetrics.phoneBorder))
            .overlay(alignment: .top) {
                Capsule()
                    .fill(SignedInDevicesPalette.ground)
                    .frame(width: SignedInDevicesMetrics.notchWidth, height: SignedInDevicesMetrics.notchHeight)
                    .padding(.top, 7)
            }
            .accessibilityHidden(true)
    }

    private func rowView(_ row: SignedInDevicesRow) -> some View {
        let name = SignedInDevicesModel.name(row)
        let detail = SignedInDevicesModel.detail(row, now: now, calendar: calendar)
        let label = VStack(alignment: .leading, spacing: 1) {
            Text(hub.text(name))
                .font(.chein(.body))
                .foregroundStyle(SignedInDevicesPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(hub.text(detail))
                    .font(.chein(.footnote))
                    .foregroundStyle(SignedInDevicesPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)

        let exit = Button { ask = .row(row) } label: {
            ZStack {
                if busy.contains(row.id) {
                    ProgressView().tint(SignedInDevicesPalette.ink)
                } else {
                    Text(hub.text(C("退出", "Sign out")))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(SignedInDevicesPalette.ink)
                        .fixedSize()
                }
            }
            .padding(.horizontal, SignedInDevicesMetrics.pillSide)
            .frame(minHeight: SignedInDevicesMetrics.pillHeight)
            .background(SignedInDevicesPalette.raised, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        .disabled(!busy.isEmpty)
        .accessibilityLabel(Text(hub.text(C("退出 \(name.zh)", "Sign out of \(name.en)"))))

        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    HStack(alignment: .firstTextBaseline, spacing: SignedInDevicesMetrics.rowGap) {
                        icon(row.kind)
                        label
                    }
                    exit
                }
            } else {
                HStack(spacing: SignedInDevicesMetrics.rowGap) {
                    icon(row.kind)
                    label.frame(maxWidth: .infinity, alignment: .leading)
                    exit
                }
            }
        }
        .padding(.horizontal, SignedInDevicesMetrics.rowSide)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: SignedInDevicesMetrics.rowMin, alignment: .leading)
    }

    /// The design's three line icons, as the closest SF Symbols (decoration; the name says what it is).
    private func icon(_ kind: SignedInDeviceKind) -> some View {
        let symbol = switch kind {
        case .app: "iphone"
        case .miniProgram: "square.grid.2x2"
        case .unknown: "questionmark.square.dashed"
        }
        return Image(systemName: symbol)
            .font(.chein(.body))
            .foregroundStyle(SignedInDevicesPalette.glyph)
            .accessibilityHidden(true)
    }

    private var loadingView: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            RoundedRectangle(cornerRadius: SignedInDevicesMetrics.phoneRadius, style: .continuous)
                .fill(SignedInDevicesPalette.card)
                .frame(width: SignedInDevicesMetrics.phoneWidth, height: SignedInDevicesMetrics.phoneHeight)
                .padding(.horizontal, SignedInDevicesMetrics.headerSide)
                .padding(.top, CheinSpace.side)
            RoundedRectangle(cornerRadius: SignedInDevicesMetrics.cardRadius, style: .continuous)
                .fill(SignedInDevicesPalette.card)
                .frame(height: SignedInDevicesMetrics.rowMin * 3)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(hub.text(C("正在加载", "Loading"))))
    }

    private func status(_ title: CheinCopy, action: CheinCopy?, perform: (() -> Void)?) -> some View {
        VStack(spacing: CheinRadius.m) {
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(SignedInDevicesPalette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let action, let perform {
                Button(action: perform) {
                    Text(hub.text(action))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(SignedInDevicesPalette.ground)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side + 10)
                        .padding(.vertical, AccountMetrics.hair)
                        .frame(minHeight: CheinHit.minimum)
                        .background(SignedInDevicesPalette.ink, in: Capsule())
                }
                .buttonStyle(AccountPressStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side + 12)
        .padding(.top, CheinSpace.sectionTop * 4)
    }

    // MARK: Confirmation

    private static let othersKey = "__others"

    private var askShown: Binding<Bool> {
        Binding(get: { ask != nil }, set: { if !$0 { ask = nil } })
    }

    private var askTitle: String {
        switch ask {
        case .row(let row)?:
            let name = SignedInDevicesModel.name(row)
            return hub.text(C("退出 \(name.zh)？", "Sign out of \(name.en)?"))
        case .others?:
            return hub.text(C("其他设备都要重新登录。", "Other devices will need to sign in again."))
        case nil:
            return ""
        }
    }

    private func askMessage(_ item: Ask) -> CheinCopy? {
        guard case .row(let row) = item, row.kind == .miniProgram, row.count > 1 else { return nil }
        return C("\(row.count) 个小程序登录都会退出。", "All \(row.count) mini-program sign-ins will end.")
    }

    private func confirm(_ item: Ask) {
        ask = nil
        switch item {
        case .row(let row): Task { await signOut(row) }
        case .others: Task { await signOutOthers() }
        }
    }

    // MARK: Data

    private func load(first: Bool) async {
        now = Date()
        switch source {
        case .unavailable:
            phase = .unavailable
        case .sample:
            #if DEBUG
            applySample()
            #else
            phase = .unavailable
            #endif
        case .live(let data):
            guard data.isSignedIn else { phase = .signedOut; return }
            if first && devices.isEmpty { phase = .loading }
            apply(await data.devicesList())
        }
    }

    #if DEBUG
    private func applySample() {
        let sample = SignedInDevicesSample.devices(now: now)
        line = nil
        switch state {
        case "loading": phase = .loading
        case "signed-out": phase = .signedOut
        case "error": phase = .failed
        case "unavailable": phase = .unavailable
        case "only-this": devices = Array(sample.prefix(1)); phase = .loaded
        case "rate-limited": devices = sample; phase = .loaded; line = Self.rateLine
        default: devices = sample; phase = .loaded
        }
    }
    #endif

    private static let rateLine = C("操作太频繁，请稍后再试", "Too many tries. Try again in a minute.")

    private func apply(_ read: SignedInDevicesRead) {
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
            switch read {
            case .loaded(let list) where SignedInDevicesModel.isUsable(list):
                devices = list
                phase = .loaded
            case .loaded:
                // No entry for this phone (an empty list included): couldn't load, with 重试.
                if devices.isEmpty { phase = .failed } else { setLine(C("设备列表暂未更新", "Couldn't refresh your devices"), error: true) }
            case .signedOut:
                phase = .signedOut
            case .unavailable:
                phase = .unavailable
            case .rateLimited:
                // Keep what is on screen; one short line.
                if devices.isEmpty { phase = .failed } else { setLine(Self.rateLine, error: false) }
            case .failed:
                if devices.isEmpty { phase = .failed } else { setLine(C("设备列表暂未更新", "Couldn't refresh your devices"), error: true) }
            }
        }
    }

    private func setLine(_ copy: CheinCopy?, error: Bool) {
        line = copy
        lineIsError = error
    }

    private func remove(_ ids: [String]) {
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
            devices.removeAll { ids.contains($0.id) }
        }
    }

    private func signOut(_ row: SignedInDevicesRow) async {
        guard case .live(let data) = source else {
            #if DEBUG
            hub.pulse(.success)
            remove(row.deviceIDs)
            #endif
            return
        }
        busy.insert(row.id)
        defer { busy.remove(row.id) }
        setLine(nil, error: false)
        if row.kind == .miniProgram, row.count > 1 {
            // One after the other; stop at the first failure and say how many are left.
            let outcome = await SignedInDevicesModel.revokeEach(row.deviceIDs) { id in await data.devicesRevoke(deviceID: id) }
            remove(outcome.ended)
            if let stopped = outcome.stopped {
                if stopped == .signedOut { phase = .signedOut; return }
                hub.pulse(.warning)
                withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
                    setLine(SignedInDevicesModel.leftLine(outcome.left, because: stopped), error: stopped != .rateLimited)
                }
            } else {
                hub.pulse(.success)
            }
            return
        }
        guard let id = row.deviceIDs.first else { return }
        handle(await data.devicesRevoke(deviceID: id), ids: row.deviceIDs)
    }

    private func signOutOthers() async {
        let ids = devices.filter { !$0.current }.map(\.id)
        guard case .live(let data) = source else {
            #if DEBUG
            hub.pulse(.success)
            remove(ids)
            #endif
            return
        }
        busy.insert(Self.othersKey)
        defer { busy.remove(Self.othersKey) }
        setLine(nil, error: false)
        handle(await data.devicesRevokeOthers(), ids: ids)
    }

    private func handle(_ result: SignedInDevicesRevoke, ids: [String]) {
        switch result {
        case .revoked:
            hub.pulse(.success)
            remove(ids)
        case .notFound:
            // Already gone on the server: read the list again, no error.
            Task { await load(first: false) }
        case .rateLimited:
            hub.pulse(.warning)
            withAnimation(reduceMotion ? nil : CheinMotion.sheet) { setLine(Self.rateLine, error: false) }
        case .signedOut:
            phase = .signedOut
        case .unavailable:
            phase = .unavailable
        case .failed:
            hub.pulse(.error)
            withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
                setLine(C("没有退出，请重试", "Couldn't sign out. Try again."), error: true)
            }
        }
    }
}

#if DEBUG
#Preview("signed-in-devices") { L15AccountScreen(pageID: "signed-in-devices") }
#Preview("signed-in-devices · only-this") { L15AccountScreen(pageID: "signed-in-devices", state: "only-this") }
#Preview("signed-in-devices · rate-limited") { L15AccountScreen(pageID: "signed-in-devices", state: "rate-limited") }
#Preview("signed-in-devices · error") { L15AccountScreen(pageID: "signed-in-devices", state: "error") }
#Preview("signed-in-devices · signed-out") { L15AccountScreen(pageID: "signed-in-devices", state: "signed-out") }
#Preview("signed-in-devices · AX") {
    L15AccountScreen(pageID: "signed-in-devices").environment(\.dynamicTypeSize, .accessibility3)
}
#endif
