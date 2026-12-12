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
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "席位管理仅购票人可看", en: "Seat management is visible only to the ticket buyer"))
        default:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "席位暂未加载", en: "Seats haven't loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload")) { state = "normal" }
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(L05Tone.color(0))
                    .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.sectionTop)
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    }
                L05Text(copy: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"), style: .title3, weight: .bold)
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
            HStack {
                L05Text(copy: CheinCopy(zh: "一起玩的人", en: "Who you play with"), style: .title3, weight: .bold)
                L05Text(copy: CheinCopy(zh: "2/4", en: "2/4"), style: .title3, color: CheinColor.textSecondary)
                Spacer()
                L05LinkButton(title: CheinCopy(zh: "邀请", en: "Invite")) { sheet = .invite }
                    .frame(width: CheinSpace.rowHeight + CheinSpace.side)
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
            L05Section(title: CheinCopy(zh: "怎么玩", en: "How to play"))
            PlayModePicker(mode: $mode)
            L05Section(title: CheinCopy(zh: "已邀请", en: "Invited"))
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
                    .frame(width: CheinSpace.rowHeight + CheinSpace.side)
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
                        L05Text(copy: tag, style: .caption, weight: .bold, color: CheinColor.primaryText)
                            .padding(.horizontal, CheinRadius.xs)
                            .background(CheinColor.warning, in: Capsule())
                            .offset(y: CheinSpace.side)
                    }
                }
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                L05Text(copy: name, style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(width: CheinSpace.rowHeight)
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
                        L05Text(copy: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"), style: .title3, weight: .bold)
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
            CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) {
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
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var phone = ""
    @State private var note: CheinCopy?

    private var phoneDigits: String { phone.filter(\.isNumber) }
    private var complete: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && phoneDigits.count == 11 && phoneDigits.hasPrefix("1") }
    private var missing: String {
        if name.trimmingCharacters(in: .whitespaces).isEmpty {
            return CheinCopy(zh: "请填写称呼", en: "Enter a form of address").text(lang)
        }
        return CheinCopy(zh: "手机号格式不对", en: "Phone number format is wrong").text(lang)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ZStack {
                L05Text(copy: CheinCopy(zh: "转赠第 4 席", en: "Transfer seat 4"), style: .title3, weight: .bold, align: .center)
                HStack {
                    CheinGlassClose { dismiss() }
                    Spacer()
                    CheinFormConfirm(isComplete: complete, missing: missing) { finish() }
                }
            }
            field(CheinCopy(zh: "称呼", en: "Name to address you"), prompt: CheinCopy(zh: "对方怎么称呼", en: "What should you call them"), text: $name, limit: 20)
            field(CheinCopy(zh: "手机号", en: "Phone number"), prompt: CheinCopy(zh: "11 位手机号", en: "11-digit phone number"), text: $phone, limit: 11)
            if let note {
                L05Text(copy: note, style: .footnote, color: CheinColor.destructive)
            }
            CheinButton(CheinCopy(zh: "确认转赠", en: "Confirm gift").text(lang)) { finish() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
    }

    private func field(_ title: CheinCopy, prompt: CheinCopy, text: Binding<String>, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L05Text(copy: title, style: .footnote, color: CheinColor.textSecondary)
            TextField("", text: text, prompt: Text(prompt.text(lang)).foregroundStyle(CheinColor.textTertiary))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                #if os(iOS)
                .keyboardType(limit == 11 ? .numberPad : .default)
                #endif
                .onChange(of: text.wrappedValue) { value in
                    if value.count > limit { text.wrappedValue = String(value.prefix(limit)) }
                }
        }
    }

    private func finish() {
        guard complete else {
            note = CheinCopy(zh: missing == CheinCopy(zh: "请填写称呼", en: "Enter a form of address").text(lang) ? "请填写称呼" : "手机号格式不对", en: missing)
            return
        }
        note = nil
        onDone(CheinCopy(zh: "已转赠，对方会收到短信", en: "Gifted; they'll get a text message"))
    }
}

struct EditNameSheet: View {
    var onDone: (CheinCopy) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var name = "探索者"

    private var complete: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ZStack {
                L05Text(copy: CheinCopy(zh: "以谁的身份游玩", en: "Play as whom"), style: .title3, weight: .bold, align: .center)
                HStack {
                    CheinGlassClose { dismiss() }
                    Spacer()
                    CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: "请填写称呼", en: "Enter a form of address").text(lang)) { save() }
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: CheinCopy(zh: "游戏内称呼", en: "In-game name"), style: .footnote, color: CheinColor.textSecondary)
                TextField("", text: $name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: name) { value in
                        if value.count > 12 { name = String(value.prefix(12)) }
                    }
            }
            CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang)) { save() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func save() {
        guard complete else { return }
        onDone(CheinCopy(zh: "已保存", en: "Saved"))
    }
}
