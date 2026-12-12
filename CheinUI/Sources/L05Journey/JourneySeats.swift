import SwiftUI
import CheinDesign

struct JourneySeatsPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var mode = 0
    @State private var sheet: SeatSheet?
    @State private var ask: L05Ask?
    @State private var toast: CheinCopy?

    private enum SeatSheet: String, Identifiable {
        case invite, transfer, edit
        var id: String { rawValue }
    }

    private var blocked: Bool {
        ["loading", "missing-param", "no-permission", "error"].contains(state)
    }
    private var solo: Bool { state == "solo" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "开局大厅", en: "Round lobby")) {
            if blocked {
                blockedBody
            } else {
                ScrollView { live }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        L05CTA {
                            CheinButton(CheinCopy(zh: "去起点", en: "Go to start").text(lang)) {
                                l05.open(CheinLink.to("play-session"))
                            }
                        }
                    }
            }
        }
        .sheet(item: $sheet) { item in
            sheetBody(item).l05Detent(full: item != .invite)
        }
        .l05AskOverlay($ask)
        .l05Toast($toast)
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05Skeleton(rows: 3)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "席位管理仅购票人可看", en: "Seat management is visible only to the ticket buyer"), boxed: true)
        default:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "席位暂未加载", en: "Seats haven't loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true, busy: true) { state = "normal" }
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(L05Tone.color(0))
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.sectionTop)
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    }
                L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
                    .padding(CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            L05Group {
                L05Cell(title: CheinCopy(zh: "以 探索者 身份游玩", en: "Play as Explorer"), value: CheinCopy(zh: "编辑", en: "Edit"), strong: true, chevron: true) {
                    sheet = .edit
                }
            }
            .padding(.top, CheinSpace.cardGap)
            if !solo {
                company
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var company: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                L05Text(copy: CheinCopy(zh: "一起玩的人", en: "Who you play with"), style: .body, weight: .bold)
                L05Text(copy: CheinCopy(zh: "2/4", en: "2/4"), style: .body, weight: .medium, color: CheinColor.textSecondary)
                Spacer(minLength: CheinRadius.xs)
                L05LinkButton(title: CheinCopy(zh: "邀请", en: "Invite")) { sheet = .invite }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                seat(name: CheinCopy(zh: "探索者", en: "Explorer"), mark: "探", tag: CheinCopy(zh: "房主", en: "Homeowner"), open: false) {
                    toast = CheinCopy(zh: "这是你", en: "This is you")
                }
                seat(name: CheinCopy(zh: "阿柚 · 第 2 席", en: "A-You · Seat 2"), mark: "柚", tag: nil, open: false) {
                    l05.open(CheinLink.to("friend-profile"))
                }
                seat(name: CheinCopy(zh: "空位", en: "Open spot"), mark: "+", tag: nil, open: true) { sheet = .invite }
                seat(name: CheinCopy(zh: "空位", en: "Open spot"), mark: "+", tag: nil, open: true) { sheet = .invite }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap)
            L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"))
            PlayModePicker(mode: $mode)
            L05GroupLabel(title: CheinCopy(zh: "已邀请", en: "Invited"))
            L05Group {
                HStack(spacing: CheinRadius.s) {
                    Text("3")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: CheinCopy(zh: "小北", en: "Xiao Bei"), style: .body, weight: .semibold)
                        L05Text(copy: CheinCopy(zh: "链接 · 24 小时后过期", en: "Link · Expires in 24 hours"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinRadius.xs)
                    L05LinkButton(title: CheinCopy(zh: "撤回", en: "Withdraw"), danger: true) {
                        ask = L05Ask(
                            title: CheinCopy(zh: "撤回邀请？", en: "Withdraw invitation?"),
                            message: CheinCopy(zh: "小北将不能再用这个链接加入", en: "Xiao Bei can no longer join using this link"),
                            confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                            destructive: true
                        ) { toast = CheinCopy(zh: "已撤回", en: "Withdrawn") }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            L05Group {
                HStack(spacing: CheinRadius.s) {
                    Text("4")
                        .font(.chein(.body, weight: .bold))
                    L05Text(copy: CheinCopy(zh: "可转赠", en: "Can be gifted"), style: .body, weight: .semibold)
                    Spacer(minLength: CheinRadius.xs)
                    L05LinkButton(title: CheinCopy(zh: "转赠给同伴", en: "Give to a companion")) { sheet = .transfer }
                }
                .padding(.leading, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .padding(.top, CheinSpace.cardGap)
        }
    }

    private func seat(name: CheinCopy, mark: String, tag: CheinCopy?, open: Bool, action: @escaping () -> Void) -> some View {
        L05HitButton(action: action) {
            VStack(spacing: CheinRadius.xs) {
                ZStack {
                    if open {
                        Circle().stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs, CheinRadius.xs]))
                        Text(mark)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textSecondary)
                    } else {
                        Circle().fill(CheinColor.primaryFill)
                        Text(mark)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                    }
                    if let tag {
                        L05Text(copy: tag, style: .caption, weight: .bold, color: CheinColor.primaryText, align: .center)
                            .fixedSize(horizontal: true, vertical: true)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, 1)
                            .background(CheinColor.warning, in: Capsule())
                            .offset(y: CheinSpace.side)
                    }
                }
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                L05Text(copy: name, style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            }
            .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: SeatSheet) -> some View {
        switch item {
        case .invite:
            inviteSheet
        case .transfer:
            TransferSheet { outcome in
                sheet = nil
                toast = outcome
            }
        case .edit:
            EditNameSheet { outcome in
                sheet = nil
                toast = outcome
            }
        }
    }

    private var inviteSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "邀请同行", en: "Invite a companion"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(L05Tone.color(0))
                    .frame(height: CheinSpace.rowHeight * 3)
                HStack {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
                        L05Text(copy: CheinCopy(zh: "探索者 邀请你 · 剩 2 席", en: "Explorer invites you · 2 spots left"), style: .subhead, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "qrcode")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                }
                .padding(CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "发给微信好友", en: "Send to WeChat friends").text(lang)) {
                sheet = nil
                toast = CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")
            }
            L05BusyButton(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary) {
                sheet = nil
                toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }
}

struct TransferSheet: View {
    var onDone: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var phone = ""
    @State private var phoneError = false
    @State private var banner: CheinCopy?
    @State private var spinning = false
    @State private var taps = 0
    @State private var warned = 0

    private var phoneDigits: String { phone.filter(\.isNumber) }
    private var phoneOK: Bool { phoneDigits.count == 11 && phoneDigits.hasPrefix("1") }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "转赠第 4 席", en: "Transfer seat 4"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            L05InsetField(
                title: CheinCopy(zh: "称呼", en: "Name to address you"),
                prompt: CheinCopy(zh: "对方怎么称呼", en: "What should you call them"),
                text: $name,
                limit: 20
            )
            L05InsetField(
                title: CheinCopy(zh: "手机号", en: "Phone number"),
                prompt: CheinCopy(zh: "11 位手机号", en: "11-digit phone number"),
                text: $phone,
                limit: 11,
                digits: true,
                error: phoneError,
                hint: phoneError ? CheinCopy(zh: "手机号格式不对", en: "Phone number format is wrong") : nil
            )
            Button(action: submit) {
                HStack(spacing: CheinRadius.xs) {
                    Text(CheinCopy(zh: "确认转赠", en: "Confirm gift").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if spinning {
                        ProgressView().controlSize(.small).tint(CheinColor.primaryText)
                    }
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L05PressStyle())
            .disabled(spinning)
            .cheinHaptic(.medium, trigger: taps)
            .cheinHaptic(.warning, trigger: warned)
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
        .overlay(alignment: .bottom) {
            if let banner {
                Text(banner.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .onChange(of: phone) { _ in phoneError = false }
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }

    private func submit() {
        guard !spinning else { return }
        taps += 1
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            warned += 1
            banner = CheinCopy(zh: "请填写称呼", en: "Enter a form of address")
            return
        }
        guard phoneOK else {
            warned += 1
            phoneError = true
            banner = nil
            return
        }
        phoneError = false
        banner = nil
        spinning = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            onDone(CheinCopy(zh: "已转赠，对方会收到短信", en: "Gifted; they'll get a text message"))
        }
    }
}

struct EditNameSheet: View {
    var onDone: (CheinCopy) -> Void
    @State private var name = "探索者"

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "以谁的身份游玩", en: "Play as whom"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            L05InsetField(
                title: CheinCopy(zh: "游戏内称呼", en: "In-game name"),
                prompt: CheinCopy(zh: "探索者", en: "Explorer"),
                text: $name,
                limit: 12
            )
            L05BusyButton(title: CheinCopy(zh: "保存", en: "Save")) {
                onDone(CheinCopy(zh: "已保存", en: "Saved"))
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }
}

struct L05InsetField: View {
    let title: CheinCopy
    let prompt: CheinCopy
    @Binding var text: String
    var limit: Int
    var digits: Bool = false
    var error: Bool = false
    var hint: CheinCopy? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ZStack(alignment: .topLeading) {
                TextField("", text: $text, prompt: Text(prompt.text(lang)).foregroundStyle(CheinColor.textTertiary))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    #if os(iOS)
                    .keyboardType(digits ? .numberPad : .default)
                    #endif
                L05Text(copy: title, style: .caption, color: CheinColor.textTertiary)
                    .padding(.top, CheinRadius.s)
                    .padding(.horizontal, CheinSpace.side)
                    .allowsHitTesting(false)
            }
            .background(
                error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface,
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .onChange(of: text) { value in
                var next = value
                if digits { next = String(next.filter(\.isNumber)) }
                if next.count > limit { next = String(next.prefix(limit)) }
                if next != value { text = next }
            }
            if let hint {
                L05Text(copy: hint, style: .caption, color: CheinColor.destructive)
                    .padding(.horizontal, CheinRadius.xs)
            }
        }
    }
}
