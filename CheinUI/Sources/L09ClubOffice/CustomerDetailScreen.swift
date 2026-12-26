import CheinRoute
import CheinDesign
import SwiftUI

struct CustomerDetailScreen: View {
    private struct Record: Identifiable {
        let id: String
        let day: String
        let month: CheinCopy
        let title: CheinCopy
        let status: CheinCopy
        let tone: Color
        let openLabel: CheinCopy
        /// Live records: the topic the row opens (nil = the row opens nothing).
        var topicID: Int? = nil
        var live: Bool = false
    }

    @State private var mode: String
    @State private var editing: Bool
    @State private var tags: [CheinCopy]
    @State private var remark: CheinCopy
    @State private var draftTags: [CheinCopy]
    @State private var draftRemark: String
    @State private var tagDraft = ""
    @State private var saveError = false
    @State private var saveUnconfirmed = false
    @State private var saving = false
    @State private var saveFromRetry = false
    @FocusState private var tagFocused: Bool
    @State private var reloading = false
    @State private var reloaded = 0
    @State private var seeded = false
    @State private var showPhone = false
    @State private var cancelTaps = 0
    @State private var tagTaps = 0
    @State private var discarded: L09CustDetailDraft?
    @State private var discardTick = 0
    @FocusState private var remarkFocused: Bool
    /// Wave 2 live read: the detail once loaded (nil while the page shows the prototype sample).
    @State private var liveDetail: L09LiveCustomerDetail?
    @State private var liveClubID: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    /// The last 保存 outcome was unknown: 保存 is not offered again for this draft (journal-locked).
    @State private var saveLocked = false
    /// 查看结果 is reading the customer again after an unconfirmed 保存.
    @State private var checking = false
    @State private var saveFailureText: String?
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.officeParams) private var params
    @Environment(\.openURL) private var openURL

    private let memberId: Int
    @State private var person: ClubCustomer
    @State private var records: [Record] = [
        Record(id: "1", day: "31", month: CheinCopy(zh: "8月", en: "Aug"), title: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), status: CheinCopy(zh: "已核销", en: "Redeemed"), tone: CheinColor.success, openLabel: CheinCopy(zh: "查看活动 外滩夜行 · 霓虹拾光", en: "View event Bund Night Walk · Neon Glow")),
        Record(id: "2", day: "12", month: CheinCopy(zh: "8月", en: "Aug"), title: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), status: CheinCopy(zh: "已退款", en: "Refunded"), tone: CheinColor.textTertiary, openLabel: CheinCopy(zh: "查看活动 苏州河夜航", en: "View event Suzhou Creek night cruise")),
        Record(id: "3", day: "28", month: CheinCopy(zh: "7月", en: "Jul"), title: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"), status: CheinCopy(zh: "待核销", en: "Awaiting redemption"), tone: CheinColor.warning, openLabel: CheinCopy(zh: "查看活动 外滩建筑线索", en: "View event Bund building clues"))
    ]

    init(state: String, memberId: Int = 41) {
        let person = ClubFixtures.customer(memberId: memberId)
        self.memberId = memberId
        _person = State(initialValue: person)
        _mode = State(initialValue: state)
        let unconfirmed = state == "save-unconfirmed"
        let startEditing = state == "editing" || state == "save-failed" || unconfirmed
        _editing = State(initialValue: startEditing)
        _tags = State(initialValue: person.tags)
        _remark = State(initialValue: person.remark)
        _draftTags = State(initialValue: person.tags)
        _draftRemark = State(initialValue: person.remark.zh)
        _saveError = State(initialValue: state == "save-failed" || unconfirmed)
        _saveUnconfirmed = State(initialValue: unconfirmed)
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "客户", en: "Customer"),
            navTitle: CheinCopy(zh: "客户", en: "Customer"),
            // The prototype's state boxes sit under the same large 客户 title as the record.
            showsLargeTitle: true,
            onRefresh: refreshAction,
            asksBeforeLeaving: L09LeaveQuestion.asks(editing: editing, changed: draftChanged)
        ) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载客户详情", en: "Loading customer details"), kind: .profile)
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "请登录后查看俱乐部信息", en: "Sign in to view this club"),
                    onSignIn: { signingIn = true }
                )
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "当前身份不能查看客户", en: "Your current role can't view customers"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "refused":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "客户详情加载失败", en: "Couldn't load customer details"),
                    detail: CheinCopy(zh: "网络异常，稍后再试一次", en: "Network error. Try again in a bit"),
                    actionTitle: CheinCopy(zh: "重试加载", en: "Retry loading"),
                    busy: reloading,
                    hugAction: true,
                    action: { reloading = true }
                )
            default:
                // Live never shows the sample record before the first read lands.
                if isLive && liveDetail == nil && mode == "normal" {
                    OfficeLoading(label: CheinCopy(zh: "正在加载客户详情", en: "Loading customer details"), kind: .profile)
                } else {
                    bodyContent
                }
            }
        }
        .officeActions(
            CheinCopy(zh: "联系 \(person.name.zh)", en: "Contact \(person.name.en)"),
            isPresented: $showPhone,
            actions: [
                (CheinCopy(zh: "呼叫 \(person.phone.zh)", en: "Call \(person.phone.en)"), {
                    if let raw = liveDetail?.callURL, let url = URL(string: raw) {
                        showPhone = false
                        openURL(url)
                    } else {
                        office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                    }
                }),
                (CheinCopy(zh: "复制号码", en: "Copy number"), {
                    OfficePasteboard.copy(person.phone.zh)
                    office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
                })
            ]
        )
        .overlay(alignment: .bottom) {
            if discarded != nil {
                L09CheckinUndoBar(
                    label: CheinCopy(zh: "已放弃修改", en: "Changes discarded"),
                    onUndo: undoDiscard
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .interactiveDismissDisabled(L09LeaveQuestion.asks(editing: editing, changed: draftChanged))
        .task(id: discardTick) {
            guard discarded != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.sheet) { discarded = nil }
        }
        .cheinHaptic(.light, trigger: tagTaps)
        .onAppear(perform: seedDraft)
        .onChange(of: lang) { previous, _ in
            if draftRemark == remark.text(previous) {
                draftRemark = remark.text(lang)
            }
        }
        .onChange(of: tagDraft) { _, value in
            if value.count > 12 { tagDraft = String(value.prefix(12)) }
        }
        .onChange(of: draftRemark) { _, value in
            if value.count > 200 { draftRemark = String(value.prefix(200)) }
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .task(id: checking) {
            guard checking else { return }
            await checkLive()
        }
        .task(id: saving) {
            guard saving else { return }
            if liveDetail != nil {
                await saveLive()
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, saving else { return }
            let trimmed = draftRemark.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed != remark.text(lang) {
                remark = CheinCopy(zh: trimmed, en: trimmed)
            }
            office.saveCustomerRemark(person.id, remark)
            tagFocused = false
            remarkFocused = false
            withAnimation(CheinMotion.push) {
                tags = draftTags
                editing = false
                saveError = false
                saveFromRetry = false
                saving = false
                mode = "normal"
            }
            office.report(CheinCopy(zh: "已保存", en: "Saved"), .success)
        }
        .task(id: reloading) {
            guard reloading else { return }
            if isLive {
                reloading = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            withAnimation(CheinMotion.glass) { mode = "normal" }
        }
        .cheinHaptic(.success, trigger: reloaded)
    }

    private var bodyContent: some View {
        let locked = mode == "no-amount" || (liveDetail != nil && liveDetail?.paidAmountText == nil)
        let shownRecords = mode == "no-records" ? [] : records
        let refunded: String = liveDetail.map { (detail: L09LiveCustomerDetail) -> String in String(detail.refundedCount) } ?? "1"
        let paidText: String = liveDetail?.paidAmountText ?? "¥1,280.00"
        let canEdit: Bool = liveDetail?.canEdit ?? true
        let stats: [L09StatItem] = [
            L09StatItem(value: "\(person.verified)", label: CheinCopy(zh: "到店次数", en: "Store visits")),
            L09StatItem(value: "\(person.pending)", label: CheinCopy(zh: "待核销", en: "To redeem"), dot: person.pending > 0 ? CheinColor.warning : nil),
            L09StatItem(value: refunded, label: CheinCopy(zh: "已退款", en: "Refunded"))
        ]
        return VStack(alignment: .leading, spacing: 0) {
            // `.clubs-b-pt` name (34 pt bold) with the 60 pt mark on the right.
            HStack(alignment: .center, spacing: CheinSpace.side) {
                OfficeText(copy: person.name, style: .largeTitle, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                OfficeMark(name: person.name.zh, diameter: 60, avatar: person.avatar, remote: person.avatarURL)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 2)

            OfficeText(copy: recentLine, style: .footnote, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)

            Group {
                if locked {
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        OfficeText(copy: CheinCopy(zh: "无查看权限", en: "No view permission"), style: .title2, weight: .heavy, color: CheinColor.textTertiary)
                        OfficeText(copy: CheinCopy(zh: "累计实付", en: "Total paid"), style: .subhead, weight: .medium, color: CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                } else {
                    let hero: (value: String, currency: String?) = liveDetail == nil ? ("1,280", "¥") : L09CustomersLive.hero(paidText)
                    L09Hero(value: hero.value, label: CheinCopy(zh: "累计实付", en: "Total paid"), currency: hero.currency)
                }
            }
            .padding(.top, CheinSpace.titleToContent + 4)

            // `.row{gap:8px}`: the number, then the call button right after it.
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                OfficeText(copy: person.phone, style: .footnote, color: CheinColor.textSecondary)
                if person.showsCall {
                    OfficeCallButton(
                        label: CheinCopy(zh: "拨打 \(person.name.zh) 的电话", en: "Call \(person.name.en)"),
                        action: { showPhone = true }
                    )
                    .environment(\.officeEventOps, true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)

            L09SettlementSection(CheinCopy(zh: "客户概览", en: "Customer overview"))
            L09Stats(items: stats, stacksLarge: true)
                .padding(.top, CheinRadius.xs)

            L09SettlementSection(CheinCopy(zh: "参与记录", en: "Participation history"))
                .padding(.top, CheinRadius.s)
            if shownRecords.isEmpty {
                L09SettlementCard {
                    OfficeText(copy: CheinCopy(zh: "暂无参与记录", en: "No participation records yet"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(22)
                }
                .padding(.top, CheinRadius.xs)
            } else {
                L09SettlementCard {
                    ForEach(Array(shownRecords.enumerated()), id: \.element.id) { index, record in
                        recordRow(record, divided: index > 0)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }

            L09SettlementSection(editing ? CheinCopy(zh: "编辑标签与备注", en: "Edit tags and notes") : CheinCopy(zh: "标签与备注", en: "Tags and notes")) {
                if editing {
                    Button {
                        cancelEdit()
                    } label: {
                        OfficeText(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .medium)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(OfficePressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "取消编辑标签与备注", en: "Cancel editing tags and notes").text(lang)))
                    .cheinHaptic(.light, trigger: cancelTaps)
                }
            }

            if editing {
                OfficeSettle { editor }
                    .padding(.top, CheinRadius.xs)
                    .transition(.opacity)
            } else {
                OfficeCard {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        if !tags.isEmpty {
                            tagWrap(tags, removable: false)
                        }
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            OfficeText(
                                copy: remark.zh == "喜欢夜场，常带两位朋友"
                                    ? CheinCopy(zh: "备注：喜欢夜场，常带两位朋友", en: "Note: Likes night sessions, often brings two friends")
                                    : (remark.zh.isEmpty
                                        ? CheinCopy(zh: "还没有备注", en: "No notes yet")
                                        : CheinCopy(zh: "备注：\(remark.zh)", en: "Note: \(remark.en)")),
                                style: .subhead,
                                color: remark.zh.isEmpty ? CheinColor.textTertiary : CheinColor.textSecondary
                            )
                            Spacer(minLength: CheinSpace.side)
                            if canEdit {
                                OfficeMiniButton(title: CheinCopy(zh: "编辑", en: "Edit").text(lang), prominent: false) {
                                    beginEdit()
                                }
                                .accessibilityLabel(Text(CheinCopy(zh: "编辑标签与备注", en: "Edit tags and notes").text(lang)))
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.side - CheinRadius.xs / 4)
                }
                .padding(.top, CheinRadius.xs)
                .transition(.opacity)
            }
        }
    }

    /// `B.row({ lead: day/month, html: title, right: r3.dot(tone, status) })` → 活动详情.
    private func recordRow(_ record: Record, divided: Bool) -> some View {
        Button {
            if !record.live {
                office.open(CheinLink.to("topic-detail") + "?id=t1")
            } else if let topicID = record.topicID {
                office.open(CheinLink.to("topic-detail") + "?id=\(topicID)")
            }
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(spacing: 2) {
                    Text(record.day)
                        .font(.chein(.title2, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(CheinColor.textPrimary)
                    OfficeText(copy: record.month, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                }
                .frame(width: CheinHit.minimum)
                OfficeText(copy: record.title, style: .subhead, weight: .semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                L09Dot(tone: record.tone, word: record.status)
                if opensTopic(record) {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if divided {
                    Rectangle()
                        .fill(CheinColor.separator)
                        .frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L09SettlementRowPress())
        .disabled(!opensTopic(record))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(record.openLabel.text(lang)))
        .accessibilityValue(Text(record.status.text(lang)))
        .accessibilityAddTraits(opensTopic(record) ? .isLink : [])
    }

    /// A live record without its theme opens nothing, so it shows no chevron.
    private func opensTopic(_ record: Record) -> Bool {
        !record.live || record.topicID != nil
    }

    private var recentLine: CheinCopy {
        let fixture = CheinCopy(
            zh: "最近互动 08月31日 · 喜欢夜场，常带两位朋友",
            en: "Recent interactions Aug 31 · Likes night sessions, often brings two friends"
        )
        if person.day == "08-31" && remark.zh == "喜欢夜场，常带两位朋友" {
            return fixture
        }
        // No last interaction: the note alone, never a bare 日.
        guard !person.day.isEmpty else { return remark }
        let zhDay = person.day.replacingOccurrences(of: "-", with: "月") + "日"
        let head = CheinCopy(zh: "最近互动 \(zhDay)", en: "Recent interactions \(englishDay(person.day))")
        guard !remark.zh.isEmpty else { return head }
        return CheinCopy(zh: head.zh + " · " + remark.zh, en: head.en + " · " + remark.en)
    }

    private var editor: some View {
        OfficeCard {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if !draftTags.isEmpty {
                    tagWrap(draftTags, removable: true)
                }
                // FORMS-REVOLUT capsule fields (kit `CheinTextField`): floating label, native focus, ⓧ clear.
                HStack(alignment: .center, spacing: CheinRadius.xs) {
                    CheinTextField(
                        CheinCopy(zh: "加个标签，例如：常客", en: "Add a tag, e.g. Regular").text(lang),
                        text: $tagDraft,
                        submitLabel: .done,
                        focus: $tagFocused,
                        onSubmit: addTag
                    )
                    OfficeMiniButton(title: CheinCopy(zh: "添加", en: "Add").text(lang)) { addTag() }
                }
                CheinTextField(
                    CheinCopy(zh: "备注", en: "Note").text(lang),
                    text: $draftRemark,
                    helper: CheinCopy(zh: "口味偏好、常带谁、下次要留意什么", en: "Taste, who they bring, what to watch for").text(lang),
                    limit: 200,
                    multiline: true,
                    submitLabel: .return,
                    focus: $remarkFocused
                )
                if saveError && saveLocked {
                    OfficeInlineError(
                        title: CheinCopy(zh: "未确认", en: "Not confirmed"),
                        actionTitle: CheinCopy(zh: "查看结果", en: "Check result"),
                        busy: checking,
                        inset: false,
                        action: { checking = true }
                    )
                } else if saveError {
                    OfficeInlineError(
                        title: CheinCopy(zh: "标签与备注没保存成功", en: "Tags and notes weren't saved"),
                        detail: saveFailureDetail,
                        actionTitle: CheinCopy(zh: "重试保存", en: "Retry saving"),
                        busy: saving && saveFromRetry,
                        inset: false,
                        action: { save(fromRetry: true) }
                    )
                }
                if saveLocked {
                    EmptyView()
                } else if saving && !saveFromRetry {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                } else {
                    CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang), enabled: !saving, action: { save() })
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func tagWrap(_ items: [CheinCopy], removable: Bool) -> some View {
        OfficeWrap(spacing: CheinRadius.xs) {
            ForEach(items, id: \.self) { tag in
                if removable {
                    Button {
                        removeTag(tag)
                    } label: {
                        (Text(tag.text(lang)) + Text(" ×").foregroundStyle(CheinColor.textSecondary))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L09CheckinPressStyle(pressedScale: 0.94))
                    .accessibilityLabel(Text(removeLabel(tag).text(lang)))
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    Text(tag.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.xs / 2)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .transition(.opacity)
                }
            }
        }
        .animation(CheinMotion.pop, value: items)
    }

    @MainActor private var isLive: Bool { L09Live.data != nil && L09CustomersLive.data != nil }

    /// The server's sentence when it gave one, an unknown outcome's note, else the prototype's retry line.
    private var saveFailureDetail: CheinCopy {
        if saveUnconfirmed {
            return CheinCopy(zh: "网络异常，标签与备注可能没保存成功，请重新打开确认", en: "Network error. Tags and the note may not have saved. Reopen to check.")
        }
        return L09Reason.words(saveFailureText, else: CheinCopy(zh: "标签与备注没保存成功，请重试", en: "Couldn't save tags and notes. Try again."))
    }

    @MainActor @ViewBuilder private var signInSheet: some View {
        if let live = L09Live.data {
            live.l09SignInView()
        }
    }

    /// Pull to refresh for the whole life of a live page. While 标签与备注 is open it returns at once: a read must not
    /// replace what is being typed (and a nil action would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard isLive else { return nil }
        return {
            // `editing` too: a read begun before 标签与备注 opened can set `mode` back to normal under the open form.
            guard mode == "normal", !editing else { return }
            await loadLive()
        }
    }

    /// Reads `api/club/crm/customers/detail` for the linked member of the resolved club.
    @MainActor private func loadLive() async {
        guard let base = L09Live.data, let data = L09CustomersLive.data else { return }
        guard base.l09SignedIn else {
            mode = "signed-out"
            return
        }
        guard let member = L09Params.int(params, "memberId") ?? (memberId != 41 ? memberId : nil) else {
            mode = "refused"
            return
        }
        if liveDetail == nil { mode = "loading" }
        if liveClubID == nil {
            let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: base)
            guard !Task.isCancelled else { return }
            switch club {
            case .loaded(let id):
                liveClubID = id
            case .failed(let message):
                if L09RefreshKeep.keepsPage(message, shown: liveDetail != nil) {
                    office.report(L09RefreshKeep.failed, .error)
                    return
                }
                mode = L09CustomerDetailLive.state(for: message)
                return
            case .empty:
                mode = "refused"
                return
            case .loading:
                return
            }
        }
        guard let clubID = liveClubID else { return }
        let result: CheinLoad<L09LiveCustomerDetail> = await data.l09Customer(clubID: clubID, memberID: member)
        guard !Task.isCancelled else { return }
        switch result {
        case .loading:
            return
        case .empty:
            mode = "refused"
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: liveDetail != nil) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09CustomerDetailLive.state(for: message)
        case .loaded(let detail):
            adopt(detail)
            // 标签与备注 opened while this read was on its way: the form and its state stay.
            if editing, mode == "editing" || mode == "save-failed" { return }
            if mode != "normal" { reloaded += 1 }
            withAnimation(CheinMotion.glass) { mode = "normal" }
        }
    }

    @MainActor private func adopt(_ detail: L09LiveCustomerDetail) {
        liveDetail = detail
        let next: ClubCustomer = L09CustomersLive.person(detail)
        person = next
        tags = next.tags
        remark = next.remark
        if !editing {
            draftTags = next.tags
            draftRemark = next.remark.zh
        }
        records = detail.records.map { (row: L09LiveCustomerRecord) -> Record in
            let badge: (CheinCopy, Color) = L09CustomersLive.status(row.status)
            let title: CheinCopy = L09CustomersLive.server(L09OfficeTime.present(row.title) ?? "")
            return Record(
                id: row.id,
                day: row.day.map { (day: Int) -> String in String(day) } ?? "",
                month: L09CustomersLive.monthCopy(row.month),
                title: title,
                status: badge.0,
                tone: badge.1,
                openLabel: CheinCopy(zh: "查看活动 \(title.zh)", en: "View event \(title.en)"),
                topicID: row.topicID,
                live: true
            )
        }
    }

    /// 保存 through the reviewed `saveCustomer` command; the page shows what the server answered.
    @MainActor private func saveLive() async {
        guard let data = L09CustomersLive.data, let clubID = liveClubID, let detail = liveDetail else {
            saving = false
            return
        }
        let trimmed: String = draftRemark.trimmingCharacters(in: .whitespacesAndNewlines)
        let tagTexts: [String] = draftTags.map { (tag: CheinCopy) -> String in tag.zh }
        let result: L09CustomerSaveResult = await data.l09SaveCustomer(clubID: clubID, memberID: detail.memberID, tags: tagTexts, remark: trimmed)
        switch result {
        case .saved:
            remark = CheinCopy(zh: trimmed, en: trimmed)
            office.saveCustomerRemark(person.id, remark)
            tagFocused = false
            remarkFocused = false
            withAnimation(CheinMotion.push) {
                tags = draftTags
                editing = false
                saveError = false
                saveFromRetry = false
                saving = false
                saveFailureText = nil
                mode = "normal"
            }
            office.report(CheinCopy(zh: "已保存", en: "Saved"), .success)
            // Re-read so counts, tags and remark are the server's.
            liveRun += 1
        case .failed(let message):
            saveFailureText = message
            withAnimation(CheinMotion.push) {
                saveError = true
                saving = false
                mode = "save-failed"
            }
            office.report(CheinCopy(zh: "标签与备注没保存成功", en: "Tags and notes weren't saved"), .error)
        case .unknown:
            saveLocked = true
            withAnimation(CheinMotion.push) {
                saveError = true
                saving = false
                mode = "save-failed"
            }
            // Review: the page reads the customer by itself; that read settles the lock.
            checking = true
        }
    }

    /// 查看结果 (also right after an unconfirmed 保存): reads the customer. What was typed is there: saved, and the page
    /// reads again. Something else: 保存 is offered again with what was typed. No read: still 未确认. Nothing is sent.
    @MainActor private func checkLive() async {
        guard let data = L09CustomersLive.data, let clubID = liveClubID, let detail = liveDetail else {
            checking = false
            return
        }
        let trimmed: String = draftRemark.trimmingCharacters(in: .whitespacesAndNewlines)
        let tagTexts: [String] = draftTags.map { (tag: CheinCopy) -> String in tag.zh }
        let found: L09CustomerCheck = await data.l09CheckCustomer(clubID: clubID, memberID: detail.memberID, tags: tagTexts, remark: trimmed)
        checking = false
        switch found {
        case .unknown:
            return
        case .notSaved:
            withAnimation(CheinMotion.push) {
                saveLocked = false
                saveFailureText = nil
            }
            return
        case .saved:
            break
        }
        remark = CheinCopy(zh: trimmed, en: trimmed)
        office.saveCustomerRemark(person.id, remark)
        withAnimation(CheinMotion.push) {
            saveLocked = false
            tags = draftTags
            editing = false
            saveError = false
            saveFromRetry = false
            saveFailureText = nil
            mode = "normal"
        }
        liveRun += 1
    }

    private func seedDraft() {
        guard !seeded else { return }
        if let saved = office.customerRemark(person.id) { remark = saved }
        draftRemark = remark.text(lang)
        seeded = true
    }

    private func beginEdit() {
        withAnimation(CheinMotion.pop) { discarded = nil }
        saveLocked = false
        saveFailureText = nil
        draftTags = tags
        draftRemark = remark.text(lang)
        saveError = false
        editing = true
        mode = "editing"
    }

    private func cancelEdit() {
        cancelTaps += 1
        // Discarding typed tags or notes is destructive: keep the draft for 4 s behind 撤销.
        let stash: L09CustDetailDraft? = draftChanged
            ? L09CustDetailDraft(tags: draftTags, remark: draftRemark, failed: saveError)
            : nil
        withAnimation(CheinMotion.push) {
            editing = false
            saveError = false
            draftTags = tags
            draftRemark = remark.text(lang)
            mode = "normal"
        }
        tagFocused = false
        remarkFocused = false
        if let stash {
            withAnimation(CheinMotion.pop) {
                discarded = stash
                discardTick += 1
            }
        }
    }

    private func removeTag(_ tag: CheinCopy) {
        tagTaps += 1
        withAnimation(CheinMotion.pop) {
            draftTags.removeAll { $0 == tag }
        }
    }

    private var draftChanged: Bool {
        L09LeaveQuestion.changed(
            draftTags: draftTags.map { (tag: CheinCopy) -> String in tag.text(lang) },
            draftRemark: draftRemark,
            tags: tags.map { (tag: CheinCopy) -> String in tag.text(lang) },
            remark: remark.text(lang)
        )
    }

    private func undoDiscard() {
        guard let stash = discarded else { return }
        discarded = nil
        withAnimation(CheinMotion.push) {
            draftTags = stash.tags
            draftRemark = stash.remark
            saveError = stash.failed
            editing = true
            mode = stash.failed ? "save-failed" : "editing"
        }
        office.report(CheinCopy(zh: "已恢复修改", en: "Changes restored"), .success)
    }

    private func removeLabel(_ tag: CheinCopy) -> CheinCopy {
        switch tag.zh {
        case "夜场":
            return CheinCopy(zh: "移除标签 夜场", en: "Remove tag Evening session")
        default:
            return CheinCopy(zh: "移除标签 \(tag.zh)", en: "Remove tag \(tag.en)")
        }
    }

    private func addTag() {
        let value = tagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            office.report(CheinCopy(zh: "先输入标签", en: "Enter a tag first"), .warning)
            return
        }
        if value.count > 12 {
            office.report(CheinCopy(zh: "单个标签最多 12 字", en: "Each tag can be up to 12 characters"), .warning)
            return
        }
        if draftTags.count >= 8 {
            office.report(CheinCopy(zh: "标签最多 8 个", en: "Up to 8 tags"), .warning)
            return
        }
        if !draftTags.contains(where: { $0.zh == value || $0.en == value }) {
            withAnimation(CheinMotion.pop) {
                draftTags.append(CheinCopy(zh: value, en: value))
            }
        }
        tagDraft = ""
        tagFocused = true
    }

    private func save(fromRetry: Bool = false) {
        guard !saving, !saveLocked else { return }
        if draftRemark.count > 200 {
            office.report(CheinCopy(zh: "备注最多 200 字", en: "Notes up to 200 characters"), .warning)
            return
        }
        saveFromRetry = fromRetry
        saving = true
    }

    private func englishDay(_ day: String) -> String {
        let parts = day.split(separator: "-")
        guard parts.count == 2, let month = Int(parts[0]), let date = Int(parts[1]), (1...12).contains(month) else {
            return day
        }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(names[month - 1]) \(date)"
    }
}

#Preview("club-customer-detail") {
    OfficeStateGallery(states: ["normal", "no-amount", "no-records", "editing", "save-failed", "loading", "no-permission", "refused", "error", "save-unconfirmed", "signed-out"]) {
        CustomerDetailScreen(state: $0)
    }
}

/// Draft kept behind the 4 s undo after 取消 discards edited tags / notes.
fileprivate struct L09CustDetailDraft: Equatable {
    let tags: [CheinCopy]
    let remark: String
    let failed: Bool
}

enum L09CustomerDetailLive {
    /// The detail page has no offline or missing-param box: offline reads as its 网络异常 error, a missing record
    /// as 链接已失效.
    static func state(for message: String) -> String {
        switch message {
        case L09LoadMessage.noPermission: return "no-permission"
        case L09LoadMessage.missingParam: return "refused"
        default: return "error"
        }
    }
}
