import SwiftUI
import CheinDesign
import CheinRoute

private struct ComplaintItem: Identifiable {
    let id: String
    let topic: CheinCopy
    var status: CheinCopy
    var tone: L16Tone
    let reason: CheinCopy
    var note: CheinCopy
}

private enum ComplaintSheet: String, Identifiable {
    case topic, type
    var id: String { rawValue }
}

struct ComplaintPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var topic = -1
    @State private var type = -1
    @State private var reason = ""
    @State private var contact = ""
    @State private var sheet: ComplaintSheet?
    @State private var historyItem: ComplaintItem?
    @State private var didFinish = false
    @State private var pickTaps = 0
    /// Live (or Release): only the rows the server sends (set in `init`); the prototype row is for previews and the review host.
    @State private var history: [ComplaintItem] = []
    /// Live: the progress could not be read, which is not the same as no complaints.
    @State private var historyFailed = false
    /// The server's own words for it, if it gave any.
    @State private var historyRefusal = ""
    /// The server's own words for a failed read of the events; empty: the network line.
    @State private var readFailure = ""
    private static let sampleHistory: [ComplaintItem] = [
        ComplaintItem(
            id: "h1",
            topic: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"),
            status: CheinCopy(zh: "已处理", en: "Handled"),
            tone: .success,
            reason: CheinCopy(zh: "集合点临时变更没有提前通知。", en: "The meeting point changed with no notice."),
            note: CheinCopy(zh: "已提醒俱乐部主理人提前 24 小时发布变更通知。", en: "The club host has been reminded to post changes 24 hours ahead.")
        ),
    ]

    private let sampleTopics: [CheinCopy] = [
        CheinCopy(zh: "外滩夜行 · 12月6日", en: "Bund Night Walk · Dec 6"),
        CheinCopy(zh: "街头寻味猎人 · 11月30日", en: "Street food hunter · Nov 30"),
        CheinCopy(zh: "苏州河胶片计划 · 11月18日", en: "Suzhou Creek Film Project · Nov 18"),
    ]
    /// Live complaint topics (L16GrowthData); nil keeps the prototype sample.
    @State private var liveTopics: [L16LiveComplaintTopic]?
    @State private var liveTick = 0
    @State private var signInResume: String?
    /// Refusal or pending text from a live submit, shown in the failed banner.
    @State private var liveFailure: CheinCopy?
    /// The sent complaint may have arrived: the banner offers no 重试, which would send it a second time.
    @State private var livePending = false
    private var topics: [CheinCopy] {
        guard let liveTopics else { return L16Live.data != nil ? [] : sampleTopics }
        return liveTopics.map { item in L16LiveMap.event(item.name) }
    }
    private static let kindKeys: [String] = ["service", "fees", "safety", "advertising", "other"]

    private static func historyItem(_ row: L16LiveComplaint) -> ComplaintItem {
        ComplaintItem(
            id: row.id,
            topic: L16LiveMap.event(row.topic),
            status: L16LiveMap.complaintStatus(row.status),
            tone: row.note == nil ? .warning : .success,
            reason: L16LiveMap.same(row.reason ?? ""),
            note: L16LiveMap.same(row.note ?? "")
        )
    }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        // The page appears again (another tab, back in the app): a complaint being sent, or one whose result is not
        // sent or not known, is not covered by a new read.
        if liveTopics != nil, phase == "submitting" || phase == "failed" { return }
        let chosen: String? = liveTopics.flatMap { rows in rows.indices.contains(topic) ? rows[topic].id : nil }
        phase = "loading"
        let topicsResult = await data.complaintTopics()
        guard !Task.isCancelled else { return }
        let historyResult = await data.complaintHistory()
        guard !Task.isCancelled else { return }
        // A failed history read shows no rows, never an earlier or sample row, and says that it failed.
        if case .loaded(let rows) = historyResult { history = rows.map(Self.historyItem) } else { history = [] }
        if case .failed = historyResult { historyFailed = true } else { historyFailed = false }
        if case .failed(let sentence) = historyResult { historyRefusal = sentence } else { historyRefusal = "" }
        switch topicsResult {
        case .loaded(let value):
            liveTopics = value
            // The event chosen before stays chosen, as the text does.
            topic = value.firstIndex(where: { $0.id == chosen }) ?? -1
            phase = value.isEmpty ? "empty" : "normal"
        case .empty:
            liveTopics = []
            phase = "empty"
        case .failed(let message):
            let refused = ["signed-out", "no-permission", "unavailable"].contains(message)
            readFailure = refused ? "" : message
            phase = refused ? message : "error"
        case .loading:
            break
        }
    }

    /// True when the server answered; a failed read keeps the rows on screen.
    @discardableResult
    private func refreshLiveHistory(_ data: any L16GrowthData) async -> Bool {
        let result = await data.complaintHistory()
        switch result {
        case .loaded(let rows):
            history = rows.map(Self.historyItem)
            historyFailed = false
            return true
        case .empty:
            history = []
            historyFailed = false
            return true
        case .failed, .loading:
            return false
        }
    }

    /// Live submit; returns true when the page should show success.
    private func submitLive(_ data: any L16GrowthData, topics live: [L16LiveComplaintTopic]) async -> Bool {
        guard live.indices.contains(topic) else { return false }
        let kind: String? = Self.kindKeys.indices.contains(type) ? Self.kindKeys[type] : nil
        livePending = false
        let result = await data.submitComplaint(topicID: live[topic].id, kind: kind, reason: reason, contact: contact)
        switch result {
        case .done:
            liveFailure = nil
            await refreshLiveHistory(data)
            return true
        case .rejected(let message):
            liveFailure = L16LiveMap.message(message, fallback: CheinCopy(zh: "投诉没有提交", en: "Complaint not submitted"))
        case .pending(let message):
            liveFailure = L16LiveMap.message(message, fallback: CheinCopy(zh: "提交结果待确认，请稍后在进展里查看", en: "Result pending; check progress below later"))
            livePending = true
            // 处理进展 below shows whether it arrived.
            await refreshLiveHistory(data)
        case .signedOut:
            signInResume = "normal"
            phase = "signed-out"
            return false
        case .unavailable:
            liveFailure = CheinCopy(zh: "投诉暂时无法提交", en: "Complaints can't be submitted right now")
        }
        phase = "failed"
        return false
    }
    private let types: [CheinCopy] = [
        CheinCopy(zh: "服务与履约", en: "Service and fulfillment"),
        CheinCopy(zh: "费用与退款", en: "Fees and refunds"),
        CheinCopy(zh: "安全与纠纷", en: "Safety and disputes"),
        CheinCopy(zh: "虚假宣传", en: "False advertising"),
        CheinCopy(zh: "其他", en: "Other"),
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _history = State(initialValue: L16Live.data != nil || !CheinData.samplesAllowed ? [] : Self.sampleHistory)
    }

    /// US players (the legal documents' market check) give an e-mail address; Chinese players keep 手机号/微信.
    private var contactIsEmail: Bool { L16Live.data?.contactIsEmail ?? false }
    private var contactPlaceholder: CheinCopy {
        contactIsEmail ? CheinCopy(zh: "邮箱（可选）", en: "Email (optional)") : CheinCopy(zh: "手机号/微信（可选）", en: "Phone/WeChat (optional)")
    }
    private var contactSpoken: CheinCopy {
        contactIsEmail
            ? CheinCopy(zh: "联系方式，邮箱（可选）", en: "Contact info, Email (optional)")
            : CheinCopy(zh: "联系方式，手机号或微信（可选）", en: "Contact info, Phone or WeChat (optional)")
    }

    /// 继续投诉 opens the form: live only with an event to choose (without one it could never be sent), and not while
    /// a complaint is being sent.
    private var canFile: Bool { L16Live.data == nil || (!topics.isEmpty && phase != "submitting") }
    private static func hasNote(_ row: ComplaintItem) -> Bool {
        !row.note.zh.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// complaint/index.js `refreshSubmitState`: an event and at least 5 characters (UTF-16, as the form's own check).
    private var writtenLength: Int { reason.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count }
    private var ready: Bool { topic >= 0 && writtenLength >= 5 }
    private var missingField: String {
        if topic < 0 { return CheinCopy(zh: "先选择要投诉的活动", en: "Choose the event first").text(lang) }
        return CheinCopy(zh: "请至少写 5 个字", en: "Write at least 5 characters").text(lang)
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "投诉建议", en: "Feedback")) {
            switch phase {
            case "signed-out":
                L16ComplStateBox(symbol: "person", title: CheinCopy(zh: "登录后发起投诉与查看进展", en: "Sign in to file complaints and track progress"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    bus.push(CheinLink.to("login"), lang: lang)
                }
            case "no-permission":
                L16ComplStateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能发起投诉", en: "Your current role can't file complaints"), detail: CheinCopy(zh: "商家身份请在商家后台联系平台", en: "Merchants: contact us in the merchant portal"), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                    // Live: read again; the form without the server's events could never be sent.
                    if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
                }
            case "loading":
                L16ComplSkeleton(kind: .blocks(4, CheinSpace.rowHeight + CheinRadius.xs))
                Text(CheinCopy(zh: "正在加载可投诉的活动", en: "Loading events you can complain about").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            case "error":
                L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "可投诉活动加载失败", en: "Couldn't load events eligible for complaints"), detail: L16LiveMap.message(readFailure, fallback: L16Network.detail), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                    if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
                }
            case "unavailable":
                // QA-192: the complaint service is not open in this build; an honest state, not a network error.
                L16ComplStateBox(symbol: "lock", title: CheinCopy(zh: "投诉建议暂未开放", en: "Complaints aren't available yet"))
            case "empty":
                L16ComplStateBox(symbol: "ticket", title: CheinCopy(zh: "暂无可投诉的活动", en: "No events to complain about"))
                historyBlock
            case "success":
                L16ComplResult(title: CheinCopy(zh: "投诉已提交", en: "Complaint submitted"), detail: CheinCopy(zh: "3 个工作日内处理", en: "Handled within 3 working days"))
                L16Arrive(index: 1) {
                    CheinButton(CheinCopy(zh: "再提一条", en: "File another").text(lang), kind: .secondary) {
                        didFinish = false
                        phase = "normal"
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                }
                historyBlock
            case "normal", "submitting", "failed":
                if phase == "failed" {
                    failedBanner
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                form
                historyBlock
            default:
                EmptyView()
            }
        }
        // The text and contact fields: a scroll closes the keyboard.
        .scrollDismissesKeyboard(.interactively)
        // No negative top inset: it pulled the first card up into the large title (parity 1224).
        .animation(CheinMotion.push, value: phase)
        .cheinHaptic(.selection, trigger: pickTaps)
        .l16SwipeBack(enabled: sheet == nil && historyItem == nil)
        .allowsHitTesting(historyItem == nil)
        .accessibilityHidden(historyItem != nil)
        .overlay {
            if let row = historyItem {
                historyMenu(row)
            }
        }
        .l16Sheet(item: $sheet) { item in
            switch item {
            case .topic:
                picker(CheinCopy(zh: "选择投诉活动", en: "Choose the event to complain about"), options: topics, selected: topic) { topic = $0; sheet = nil }
            case .type:
                picker(CheinCopy(zh: "选择投诉类型", en: "Choose a complaint type"), options: types, selected: type) { type = $0; sheet = nil }
            }
        }
        .cheinResumesAfterSignIn($signInResume) { phase = $0 }
        .task(id: liveTick) { await loadLive() }
        .task(id: phase) {
            guard phase == "submitting", !didFinish else { return }
            if let data = L16Live.data, let live = liveTopics {
                sheet = nil
                historyItem = nil
                didFinish = true
                // Its own task: leaving the page for another tab must not cut the sending off.
                Task { @MainActor in
                    guard await submitLive(data, topics: live) else { didFinish = false; return }
                    topic = -1
                    type = -1
                    reason = ""
                    contact = ""
                    phase = "success"
                }
                return
            }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled, phase == "submitting", !didFinish else { return }
            sheet = nil
            historyItem = nil
            didFinish = true
            if topic >= 0 {
                let name = topics[topic].zh.split(separator: "·").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? topics[topic].zh
                let enName = topics[topic].en.split(separator: "·").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? topics[topic].en
                let written = reason.trimmingCharacters(in: .whitespacesAndNewlines)
                history.insert(ComplaintItem(id: "h\(history.count + 1)", topic: CheinCopy(zh: name, en: enName), status: CheinCopy(zh: "待处理", en: "Pending"), tone: .warning, reason: CheinCopy(zh: written, en: written), note: CheinCopy(zh: "", en: "")), at: 0)
            }
            topic = -1
            type = -1
            reason = ""
            contact = ""
            phase = "success"
        }
    }

    /// `.banner.err`: a raised strip, 13 pt, with an inline 重试 that resubmits.
    private var failedBanner: some View {
        L16StackRow(spacing: CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Text((liveFailure ?? CheinCopy(zh: "投诉没有提交：网络超时", en: "Complaint not submitted: network timeout")).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !livePending {
                L16HitButton(haptic: .medium) {
                    didFinish = false
                    phase = "submitting"
                } label: {
                    Text(CheinCopy(zh: "重试", en: "Retry").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.accent)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.s : 0)
        .frame(minHeight: CheinHit.minimum)
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    /// What the row cuts at one line, in full: the complaint, then the platform's note (index.wxml shows both).
    private func fullText(_ row: ComplaintItem) -> String {
        var parts = [row.reason.text(lang)]
        if Self.hasNote(row) {
            let label = CheinCopy(zh: "处理说明：", en: "Resolution note: ").text(lang)
            parts.append(label + row.note.text(lang))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    /// Action sheet (B): title, 复制处理说明, 继续投诉, 取消. A pending complaint has no note yet, so it offers no copy.
    private func historyMenu(_ row: ComplaintItem) -> some View {
        let note: String = row.note.text(lang)
        var actions: [CheinPopupAction] = []
        if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            actions.append(CheinPopupAction(CheinCopy(zh: "复制处理说明", en: "Copy resolution note").text(lang)) {
                historyItem = nil
                // The row's own note, written before the message says it was copied.
                CheinShareTargets.copy(note)
                bus.say(CheinCopy(zh: "已复制", en: "Copied"), lang: lang)
            })
        }
        if canFile {
            actions.append(CheinPopupAction(CheinCopy(zh: "对处理结果不满意，继续投诉", en: "Not happy with the result? Follow up").text(lang)) {
                historyItem = nil
                didFinish = false
                phase = "normal"
            })
        }
        return CheinActionsHost(
            row.topic.text(lang),
            message: fullText(row),
            actions: actions,
            cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
            onClose: { historyItem = nil }
        )
    }

    /// The row names the event alone; the sample's list adds its day after ` · ` (trust.js: `split(' · ')[0]`).
    private var chosenTopic: String {
        guard topics.indices.contains(topic) else { return "" }
        let name = topics[topic].text(lang)
        return liveTopics == nil ? name.components(separatedBy: " · ").first ?? name : name
    }

    /// The A form: 活动 / 类型 picker rows in one `.r5-list` card (value + chevron trailing), two capsule-cornered
    /// fields with the label inside, the counter under the content field, one disabled-until-ready primary.
    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L16Arrive(index: 0) {
                L16ListCard {
                    VStack(spacing: 0) {
                        pickerRow(
                            CheinCopy(zh: "活动", en: "Event"),
                            value: topic >= 0 ? chosenTopic : CheinCopy(zh: "选择", en: "Choose").text(lang)
                        ) { sheet = .topic }
                        // batch 25 picture: the two cells of the HTML group have no rule between them.
                        pickerRow(
                            CheinCopy(zh: "类型", en: "Type"),
                            value: type >= 0 ? types[type].text(lang) : CheinCopy(zh: "可选", en: "Optional").text(lang)
                        ) { sheet = .type }
                    }
                    // `.group` keeps 6 pt above and below its cells.
                    .padding(.vertical, CheinRadius.xs * 3 / 4)
                }
                // A choice sets the page back to the form: not while the complaint is on its way.
                .disabled(phase == "submitting" && L16Live.data != nil)
            }
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    fieldLabel(CheinCopy(zh: "投诉内容", en: "Complaint details"), required: true)
                    TextField(CheinCopy(zh: "发生了什么", en: "What happened").text(lang), text: $reason, prompt: Text.cheinPrompt(CheinCopy(zh: "发生了什么", en: "What happened").text(lang)), axis: .vertical)
                        .lineLimit(2...8)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .textFieldStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "投诉内容", en: "Complaint details").text(lang)))
                        .onChange(of: reason) { _, newValue in
                            if newValue.count > 500 { reason = String(newValue.prefix(500)) }
                        }
                }
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                Text("\(min(reason.count, 500))/500")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.leading, CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .disabled(phase == "submitting")
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                fieldLabel(CheinCopy(zh: "联系方式", en: "Contact info"), required: false)
                TextField(contactPlaceholder.text(lang), text: $contact, prompt: Text.cheinPrompt(contactPlaceholder.text(lang)))
                    .textFieldStyle(.plain)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    #if os(iOS)
                    .keyboardType(contactIsEmail ? .emailAddress : .default)
                    .textInputAutocapitalization(contactIsEmail ? .never : .sentences)
                    .textContentType(contactIsEmail ? UITextContentType.emailAddress : nil)
                    #endif
                    .submitLabel(.done)
                    .accessibilityLabel(Text(contactSpoken.text(lang)))
                    .onChange(of: contact) { _, newValue in
                        if newValue.count > 50 { contact = String(newValue.prefix(50)) }
                    }
            }
            .padding(.horizontal, L16Metric.rowInset)
            .padding(.vertical, CheinRadius.s)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .disabled(phase == "submitting")
            if phase == "submitting" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill.opacity(0.38), in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在提交投诉", en: "Submitting complaint").text(lang)))
            } else {
                CheinButton(CheinCopy(zh: "提交投诉", en: "Submit complaint").text(lang), enabled: ready && !livePending) {
                    didFinish = false
                    phase = "submitting"
                }
                .accessibilityHint(ready ? Text("") : Text(missingField))
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    /// `.r5-item` picker row: 17 pt label, the chosen value (or 选择 / 可选) trailing, chevron.
    private func pickerRow(_ label: CheinCopy, value: String, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: CheinRadius.s) {
                // At the accessibility sizes the value stands under the label.
                L16StackRow(spacing: CheinSpace.side + CheinRadius.s) {
                Text(label.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize()
                // One line as drawn (`.r5-is`); at the accessibility sizes the whole value wraps.
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .truncationMode(.middle)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CheinRadius.xs)
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, L16Metric.rowInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16ComplRowPress())
    }

    private func groupTitle(_ copy: CheinCopy, required: Bool) -> some View {
        HStack(spacing: 0) {
            Text(copy.text(lang))
                .foregroundStyle(CheinColor.textSecondary)
            if required {
                Text(" *")
                    .foregroundStyle(CheinColor.destructive)
            }
        }
        // `.group-title { margin: var(--sec-top) 20px 12px; font: 600 15px; color: var(--ink2) }`; the 30 pt top
        // collapses with the large title's margin, so only the page stack gap is added on top of it.
        .font(.chein(.subhead, weight: .semibold))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.top, CheinSpace.sectionTop - CheinSpace.cardGap)
    }

    private func fieldLabel(_ copy: CheinCopy, required: Bool) -> some View {
        HStack(spacing: 0) {
            Text(copy.text(lang))
                .foregroundStyle(CheinColor.textTertiary)
            if required {
                Text(" *")
                    .foregroundStyle(CheinColor.destructive)
            }
        }
        // `.field label`: 500 12px, ink3.
        .font(.chein(.caption, weight: .medium))
        .fixedSize(horizontal: false, vertical: true)
        // batch 25 picture: the label starts at the field's own text edge.
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var historyBlock: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16StackRow(spacing: CheinSpace.side) {
                Text(CheinCopy(zh: "处理进展", en: "Progress").text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let data = L16Live.data {
                    // Live: the page's own history read; 进展已刷新 only after it loaded.
                    L16ComplBusyButton(
                        title: CheinCopy(zh: "刷新", en: "Refresh").text(lang),
                        look: .link,
                        systemName: "arrow.clockwise",
                        done: { bus.say(CheinCopy(zh: "进展已刷新", en: "Progress refreshed"), lang: lang) },
                        work: { await refreshLiveHistory(data) },
                        failed: { bus.say(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"), lang: lang) }
                    )
                } else {
                    L16ComplBusyButton(title: CheinCopy(zh: "刷新", en: "Refresh").text(lang), look: .link, systemName: "arrow.clockwise") {
                        bus.say(CheinCopy(zh: "进展已刷新", en: "Progress refreshed"), lang: lang)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            if historyFailed, history.isEmpty {
                // 刷新 above reads it again.
                Text(L16LiveMap.message(historyRefusal, fallback: CheinCopy(zh: "加载失败", en: "Couldn't load")).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            } else if history.isEmpty {
                Text(CheinCopy(zh: "暂时还没有进度记录", en: "No progress yet").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            }
            L16Arrive(index: 2) {
                L16ListCard {
                    ForEach(Array(history.enumerated()), id: \.element.id) { offset, item in
                        if offset > 0 { L16Hairline() }
                        historyRow(item)
                    }
                }
            }
            Color.clear.frame(height: CheinSpace.titleToContent)
        }
        .animation(CheinMotion.push, value: history.count)
    }

    /// `.r5-item`: topic, then `● 已处理 · <处理说明 or 投诉内容>` on one line, chevron.
    private func historyRow(_ item: ComplaintItem) -> some View {
        // A row with nothing to offer (no note to copy, no event left to complain about) only states.
        let opens = canFile || Self.hasNote(item)
        let line = Self.hasNote(item) ? item.note.text(lang) : item.reason.text(lang)
        return Button {
            historyItem = item
        } label: {
            HStack(spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(item.topic.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    // One line as drawn; at the accessibility sizes it wraps. The menu, or a row without one, shows all.
                    if opens {
                        L16DotStatus(word: item.status.text(lang), tone: item.tone.color, rest: [line], lines: 1)
                    } else {
                        L16DotStatus(word: item.status.text(lang), tone: item.tone.color, rest: [line], lines: 20)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if opens {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            // Pictures 27: a note on two lines touched the card's edges; the row keeps 12 pt above and below.
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: L16Metric.rowHeight)
            .padding(.horizontal, L16Metric.rowInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16ComplRowPress())
        .disabled(!opens)
        .l16Settle()
        .accessibilityHint(Text(opens ? CheinCopy(zh: "打开处理选项", en: "Opens handling options").text(lang) : ""))
        .cheinMenuSource()
    }

    private func picker(_ title: CheinCopy, options: [CheinCopy], selected: Int, choose: @escaping (Int) -> Void) -> some View {
        L16Sheet(title: title, fits: true) {
            VStack(spacing: 0) {
                ForEach(options.indices, id: \.self) { i in
                    Button {
                        pickTaps += 1
                        if phase == "submitting", i != selected { phase = "normal" }
                        choose(i)
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            Text(options[i].text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "checkmark")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.accent)
                                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                .opacity(selected == i ? 1 : 0)
                        }
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minHeight: CheinSpace.fieldHeight - CheinRadius.xs / 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16ComplOptionPress())
                    .accessibilityAddTraits(selected == i ? .isSelected : [])
                }
            }
        }
    }
}

/// `.member-opt:active`: a rounded highlight behind the pressed option.
private struct L16ComplOptionPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.08 : 0))
            )
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}
