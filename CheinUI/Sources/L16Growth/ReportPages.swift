import SwiftUI
import CheinDesign

struct ReportPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let target: String?
    @State private var phase: String
    @State private var reason: String = ""
    @State private var detail = ""
    @State private var shots: [Int] = []
    @State private var hint = ""

    init(state: String, target: String?) {
        self.state = state
        self.target = target
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy {
        if let target, !target.isEmpty {
            return CheinCopy(zh: "举报\(target)", en: "Report \(target)")
        }
        return CheinCopy(zh: "举报", en: "Report")
    }

    private var targetWord: CheinCopy {
        switch target {
        case "帖文": CheinCopy(zh: "帖文", en: "post")
        case "用户": CheinCopy(zh: "用户", en: "user")
        case "活动": CheinCopy(zh: "活动", en: "event")
        case "俱乐部": CheinCopy(zh: "俱乐部", en: "club")
        default: CheinCopy(zh: "内容", en: "content")
        }
    }

    private var chosen: (CheinCopy, CheinCopy, CheinCopy?)? {
        L16Library.reportReasons.first { $0.0.zh == reason }
    }

    private var formReady: Bool {
        detail.trimmingCharacters(in: .whitespacesAndNewlines).count >= 5
    }

    var body: some View {
        L16Page(title: title) {
            switch phase {
            case "loading":
                L16Status(spinning: true, title: CheinCopy(zh: "正在读取举报原因", en: "Loading report reasons"))
            case "load-failed":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "暂时无法举报", en: "Can't report right now"), detail: CheinCopy(zh: "举报原因没有加载出来，请检查网络", en: "Report reasons didn't load. Check your network"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { bus.pop() }
                    .padding(.horizontal, CheinSpace.side)
            case "submitting":
                L16Status(spinning: true, title: CheinCopy(zh: "正在提交举报", en: "Submitting report"), detail: CheinCopy(zh: "请勿离开本页", en: "Please don't leave this page"))
            case "success":
                L16Status(symbol: "checkmark.circle", title: CheinCopy(zh: "举报已提交", en: "Report submitted"), detail: CheinCopy(zh: "受理编号 RP20261211-0231。处理进度会通过系统消息通知你。", en: "Case RP20261211-0231. Progress arrives in system messages."), actionTitle: CheinCopy(zh: "知道了", en: "Got it")) { bus.pop() }
                CheinButton(CheinCopy(zh: "查看我的举报", en: "View my reports").text(lang), kind: .secondary) { bus.push("report-list", lang: lang) }
                    .padding(.horizontal, CheinSpace.side)
            case "failed":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报没有提交成功", en: "Report couldn't be submitted"), detail: CheinCopy(zh: "说明里包含无法识别的内容，请修改后再试", en: "The description contains unrecognizable content. Edit it and try again"), actionTitle: CheinCopy(zh: "返回修改", en: "Back to edit")) { phase = "form" }
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { bus.pop() }
                    .padding(.horizontal, CheinSpace.side)
            case "unknown":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "提交结果未知", en: "Submission result unknown"), detail: CheinCopy(zh: "网络中断，暂时无法确认是否已提交。再试一次不会重复提交。", en: "Network interrupted; can’t confirm if it was submitted yet. Trying again won’t submit twice."), actionTitle: CheinCopy(zh: "再试一次", en: "Try again")) { phase = "submitting" }
                CheinButton(CheinCopy(zh: "稍后再说", en: "Maybe later").text(lang), kind: .secondary) { bus.pop() }
                    .padding(.horizontal, CheinSpace.side)
            case "form":
                form
            default:
                reasons
            }
        }
        .task(id: phase) {
            if phase == "loading" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !Task.isCancelled else { return }
                phase = "normal"
            } else if phase == "submitting" {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                guard !Task.isCancelled else { return }
                phase = "success"
            }
        }
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(CheinCopy(zh: "你正在举报这个\(targetWord.zh)，请选择原因", en: "You're reporting this \(targetWord.en). Choose a reason.").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            L16Group {
                ForEach(L16Library.reportReasons.indices, id: \.self) { i in
                    let item = L16Library.reportReasons[i]
                    Button {
                        reason = item.0.zh
                    } label: {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(item.0.text(lang))
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !item.1.zh.isEmpty {
                                    Text(item.1.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: reason == item.0.zh ? "checkmark.circle.fill" : "circle")
                                .font(.chein(.title3))
                                .foregroundStyle(reason == item.0.zh ? CheinColor.success : CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                    .accessibilityAddTraits(reason == item.0.zh ? .isSelected : [])
                }
            }
            Text(CheinCopy(zh: "恶意举报会影响你的账号信誉", en: "Malicious reports affect your account reputation").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            L16Submit(
                title: CheinCopy(zh: "下一步", en: "Next").text(lang),
                ready: !reason.isEmpty,
                missing: CheinCopy(zh: "请选择原因", en: "Choose a reason").text(lang)
            ) { phase = "form" }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var form: some View {
        let current = chosen ?? L16Library.reportReasons[2]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(CheinCopy(zh: "举报原因：\(current.0.zh)", en: "Reason: \(current.0.en)").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            if let note = current.2 {
                L16Banner(text: note.text(lang))
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(CheinCopy(zh: "具体说明", en: "Details").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                L16TextArea(placeholder: CheinCopy(zh: "写一下具体发生了什么，便于平台核实", en: "Describe what happened so we can verify").text(lang), text: $detail, limit: 300)
                Text(hint.isEmpty ? (formReady ? CheinCopy(zh: "描述清晰会更快处理", en: "A clear description gets handled faster").text(lang) : CheinCopy(zh: "至少 5 个字", en: "At least 5 characters").text(lang)) : hint)
                    .font(.chein(.footnote))
                    .foregroundStyle(hint.isEmpty ? CheinColor.textSecondary : CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(shots, id: \.self) { shot in
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                .fill(CheinColor.surface)
                                .overlay {
                                    Image(systemName: "photo")
                                        .font(.chein(.title3))
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                            Button {
                                shots.removeAll { $0 == shot }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L16Press())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除截图", en: "Delete screenshot").text(lang)))
                        }
                        .frame(minHeight: CheinSpace.rowHeight + CheinSpace.side)
                    }
                    Button {
                        if shots.count >= 3 {
                            bus.say(CheinCopy(zh: "最多 3 张截图", en: "Up to 3 screenshots"), lang: lang)
                        } else {
                            shots.append((shots.max() ?? 0) + 1)
                        }
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: "camera")
                                .font(.chein(.title3))
                            Text(CheinCopy(zh: "添加截图", en: "Add screenshot").text(lang))
                                .font(.chein(.caption))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L16Press())
                }
                Text(CheinCopy(zh: "被举报方看不到你的身份。", en: "The reported party can’t see your identity.").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.side) {
                CheinButton(CheinCopy(zh: "换个原因", en: "Choose another reason").text(lang), kind: .secondary) { phase = "normal" }
                L16Submit(
                    title: CheinCopy(zh: "提交举报", en: "Submit report").text(lang),
                    ready: formReady,
                    missing: CheinCopy(zh: "请至少写 5 个字说明", en: "Write at least 5 characters").text(lang)
                ) {
                    hint = ""
                    phase = "submitting"
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct ReportListPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var more = false
    @State private var loadingMore = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的举报", en: "My reports")) {
            switch phase {
            case "signed-out":
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后查看举报进度", en: "Log in to view report progress"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { bus.push("login", lang: lang) }
            case "loading":
                L16Skeleton()
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报记录加载失败", en: "Couldn't load report records"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
            case "empty":
                L16Status(symbol: "shield", title: CheinCopy(zh: "还没有举报记录", en: "No reports yet"), detail: CheinCopy(zh: "在帖文、用户或活动的「更多」里可以举报", en: "You can report from “More” on a post, user, or event"))
            default:
                L16Segments(titles: [
                    CheinCopy(zh: "全部", en: "All"),
                    CheinCopy(zh: "处理中", en: "Processing"),
                    CheinCopy(zh: "已有结论", en: "Concluded"),
                ], index: $tab)
                list
            }
        }
    }

    private var rows: [L16Report] {
        let all = L16Library.reports + (more ? L16Library.moreReports : [])
        switch tab {
        case 1: return all.filter { !$0.decided }
        case 2: return all.filter { $0.decided }
        default: return all
        }
    }

    @ViewBuilder
    private var list: some View {
        if rows.isEmpty {
            L16Status(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已出结论的举报", en: "No reports with a ruling yet")
                : CheinCopy(zh: "没有处理中的举报", en: "No reports in progress"))
        } else {
            L16Group {
                ForEach(rows) { report in
                    L16LinkRow(
                        title: "\(report.target.text(lang)) · \(report.reason.text(lang))",
                        subtitle: [report.created, report.eta?.text(lang)].compactMap { $0 }.joined(separator: "\n")
                    ) {
                        bus.push("report-detail", param: report.id, lang: lang)
                    }
                    .overlay(alignment: .topTrailing) {
                        L16Tag(text: report.stage.text(lang), tone: report.tone)
                            .padding(.trailing, CheinSpace.rowHeight)
                            .padding(.top, CheinRadius.xs)
                            .allowsHitTesting(false)
                    }
                }
            }
            if tab == 0 && !more {
                L16TextButton(title: loadingMore ? CheinCopy(zh: "正在加载…", en: "Loading…").text(lang) : CheinCopy(zh: "加载更多", en: "Load more").text(lang)) {
                    loadingMore = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        more = true
                        loadingMore = false
                    }
                }
            } else {
                Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct ReportDetailPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    let reportID: String?
    @State private var phase: String
    @State private var showForm = false
    @State private var showConfirm = false
    @State private var showBusy = false
    @State private var showOk = false
    @State private var draft = ""
    @State private var hint = ""

    init(state: String, reportID: String?) {
        self.state = state
        self.reportID = reportID
        _phase = State(initialValue: state)
    }

    private var report: L16Report {
        if phase == "investigating" { return L16Library.reports[1] }
        return L16Library.report(id: reportID)
    }

    private var appealing: Bool { phase == "appealing" }
    private var ready: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 }
    private var missing: String { CheinCopy(zh: "请至少写 10 个字说明异议", en: "Write at least 10 characters explaining your objection").text(lang) }

    var body: some View {
        L16Page(title: CheinCopy(zh: "举报进度", en: "Report progress")) {
            switch phase {
            case "loading":
                L16Skeleton(rows: 3)
            case "missing-param":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "no-permission":
                L16Status(symbol: "lock", title: CheinCopy(zh: "暂时不能查看这条举报", en: "Can't view this report right now"), detail: CheinCopy(zh: "仅举报人可查看", en: "Visible only to the reporter"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报进度加载失败", en: "Report progress failed to load"), detail: CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
            default:
                detail
            }
        }
        .onChange(of: bus.sheetClear) { _, _ in
            showForm = false
            showConfirm = false
            showBusy = false
            showOk = false
        }
        .l16Sheet(isPresented: $showConfirm) {
            L16Sheet(title: CheinCopy(zh: "确认提交申诉", en: "Confirm appeal submission")) {
                Text(CheinCopy(zh: "提交后举报会进入「申诉中」，申诉说明提交后不能修改。", en: "After submitting, the report moves to \"Appeal in progress.\" Appeal notes can't be edited once submitted.").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(draft)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                CheinButton(CheinCopy(zh: "返回修改", en: "Back to edit").text(lang), kind: .secondary) { showForm = true }
                CheinButton(CheinCopy(zh: "确认提交", en: "Confirm submission").text(lang)) {
                    showBusy = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_100_000_000)
                        showOk = true
                    }
                }
            }
        }
        .l16Sheet(isPresented: $showBusy) {
            L16Sheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal")) {
                L16Status(spinning: true, title: CheinCopy(zh: "正在提交申诉…", en: "Submitting appeal…"))
            }
        }
        .l16Sheet(isPresented: $showOk) {
            L16Sheet(title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted")) {
                L16Status(symbol: "checkmark.circle", title: CheinCopy(zh: "申诉已受理", en: "Appeal accepted"), detail: CheinCopy(zh: "受理编号 AP-0931。平台会重新调查，结果会更新在举报进度里。", en: "Case no. AP-0931. The platform will investigate again, and results will be updated in report progress."), actionTitle: CheinCopy(zh: "知道了", en: "Got it")) {
                    showForm = false
                    showConfirm = false
                    showBusy = false
                    showOk = false
                    phase = "appealing"
                }
            }
        }
        .l16Sheet(isPresented: $showForm, full: true) {
            L16Sheet(title: CheinCopy(zh: "提交申诉", en: "Submit appeal"), ready: ready, missing: missing, onConfirm: nextAppeal) {
                L16TextArea(placeholder: CheinCopy(zh: "说明你对处理结论的异议和相关事实", en: "Explain your objection to the decision and the relevant facts").text(lang), text: $draft, limit: 300)
                if !hint.isEmpty {
                    Text(hint)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                L16Submit(title: CheinCopy(zh: "下一步", en: "Next").text(lang), ready: ready, missing: missing, action: nextAppeal)
            }
        }
    }

    private var detail: some View {
        let stage = appealing ? CheinCopy(zh: "申诉中", en: "Appeal in progress") : report.stage
        let tone: L16Tone = appealing ? .warning : report.tone
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L16Card {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text("\(report.target.text(lang)) · \(report.reason.text(lang))")
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    L16Tag(text: stage.text(lang), tone: tone)
                }
                Text(appealing
                    ? CheinCopy(zh: "申诉已受理，平台会重新调查", en: "Appeal accepted; the platform will investigate again").text(lang)
                    : report.hint.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CheinCopy(zh: "提交于 \(report.created)", en: "Submitted \(report.created)").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if let eta = report.eta, !appealing {
                    Text(eta.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    Image(systemName: "lock")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.success)
                    Text(CheinCopy(zh: "被举报方看不到你的身份和举报内容", en: "The reported party can’t see your identity or report content").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.success)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let decision = report.decision {
                L16Section(title: CheinCopy(zh: "处理结论", en: "Outcome").text(lang))
                L16Card {
                    Text(decision.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let desc = report.desc, !desc.zh.isEmpty {
                L16Section(title: CheinCopy(zh: "你的举报说明", en: "Your report details").text(lang))
                L16Card {
                    Text(desc.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            L16Section(title: CheinCopy(zh: "处理进度", en: "Progress").text(lang))
            L16Card {
                timeline
            }
            if report.appealable && !appealing {
                CheinButton(CheinCopy(zh: "提交申诉", en: "Submit appeal").text(lang), kind: .secondary) { showForm = true }
                    .padding(.horizontal, CheinSpace.side)
            } else if appealing {
                Text(CheinCopy(zh: "申诉已受理，复核结果会更新在这里", en: "Appeal accepted; review results will be updated here").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
            }
            L16TextButton(title: CheinCopy(zh: "查看我的全部举报", en: "View all my reports").text(lang)) {
                bus.push("report-list", lang: lang)
            }
        }
    }

    private var nodes: [(String, String)] {
        var list: [(CheinCopy, String)] = [(CheinCopy(zh: "举报已提交", en: "Report submitted"), report.created)]
        if report.stage.zh == "已受理" || report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「已受理」", en: "Enter \"Accepted\""), report.created))
        }
        if report.stage.zh == "调查中" || report.decided {
            list.append((CheinCopy(zh: "进入「调查中」", en: "Enter \"Under investigation\""), "2026-12-09 10:00"))
        }
        if report.decided {
            list.append((CheinCopy(zh: "进入「\(report.stage.zh)」", en: "Enter \"\(report.stage.en)\""), "2026-12-05 18:20"))
        }
        if appealing {
            list.append((CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), CheinCopy(zh: "刚刚", en: "Just now").text(lang)))
        }
        return list.map { ($0.0.text(lang), $0.1) }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(nodes.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Circle()
                        .fill(i == nodes.count - 1 ? CheinColor.success : CheinColor.textTertiary)
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(nodes[i].0)
                            .font(.chein(.body, weight: i == nodes.count - 1 ? .semibold : .regular))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(nodes[i].1)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func nextAppeal() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count < 10 {
            hint = missing
            return
        }
        hint = ""
        draft = text
        showForm = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 320_000_000)
            showConfirm = true
        }
    }
}
