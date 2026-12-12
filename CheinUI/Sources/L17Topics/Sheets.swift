import SwiftUI
import CheinDesign

struct L17SheetRouter: View {
    let item: L17Presented
    @Binding var session: L17Session

    var body: some View {
        switch item {
        case .menu(let menu):
            L17MenuSheet(menu: menu, session: $session)
        case .share(let text):
            L17ShareSheet(text: text)
        case .audit(let id):
            L17AuditSheet(projectID: id, session: $session)
        case .appeal(let id):
            L17AppealSheet(projectID: id, session: $session)
        case .clubs:
            L17ClubsSheet(session: $session)
        case .merchants:
            L17MerchantsSheet(session: $session)
        case .customers:
            L17CustomersSheet(session: $session)
        case .broadcast:
            L17BroadcastSheet(session: $session)
        case .qr:
            L17QRSheet(session: $session)
        case .withdraw:
            L17WithdrawSheet(session: $session)
        case .receiver:
            L17ReceiverSheet(session: $session)
        case .preview(let id):
            L17PreviewSheet(gameID: id, session: $session)
        case .report:
            L17ReportSheet(session: $session)
        case .viewer(let caption):
            L17ViewerSheet(caption: caption, session: $session)
        case .reviews(let id):
            L17ReviewsSheet(gameID: id, session: $session)
        case .allTags:
            L17AllTagsSheet(session: $session)
        case .buy:
            L17BuySheet(session: $session)
        case .sessionPick:
            L17SessionSheet(session: $session)
        case .checkout:
            L17CheckoutSheet(session: $session)
        case .vote:
            L17VoteSheet(session: $session)
        case .prep:
            L17PrepSheet(session: $session)
        case .photo:
            L17PhotoSheet(session: $session)
        case .loginHint:
            L17LoginHintSheet(session: $session)
        }
    }
}

struct L17AuditSheet: View {
    let projectID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var project: L17Project { L17Data.project(projectID) }

    private var status: String {
        switch session.pageState {
        case "rejected": return "未通过"
        case "review": return "审核中"
        case "draft": return "草稿"
        default: return project.status
        }
    }

    private var rows: [(Color, CheinCopy, CheinCopy)] {
        if status == "未通过" {
            return [
                (CheinColor.success, L17Copy("提交审核", "Submitted"), L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                (CheinColor.destructive, L17Copy("审核未通过", "Didn't pass"), project.reason ?? L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover includes a third-party logo. Replace it and submit again"))
            ]
        }
        if status == "审核中" {
            return [
                (CheinColor.success, L17Copy("提交审核", "Submitted"), L17Copy("12月10日 09:12", "Dec 10, 09:12")),
                (CheinColor.warning, L17Copy("等待平台审核", "Waiting for review"), L17Copy("通常 1 个工作日内完成", "Usually within one working day"))
            ]
        }
        if status == "草稿" { return [] }
        if project.kind == "template" {
            return [
                (CheinColor.success, L17Copy("提交广场审核", "Submitted to the square"), L17Copy("11月28日 11:30", "Nov 28, 11:30")),
                (CheinColor.success, L17Copy("广场审核通过", "Square review passed"), L17Copy("12月1日 10:05", "Dec 1, 10:05"))
            ]
        }
        return [
            (CheinColor.success, L17Copy("提交审核", "Submitted"), L17Copy("12月1日 10:02", "Dec 1, 10:02")),
            (CheinColor.success, L17Copy("平台审核通过", "Review passed"), L17Copy("12月1日 15:40", "Dec 1, 15:40")),
            (CheinColor.success, L17Copy("开始售票", "Tickets on sale"), L17Copy("12月2日 00:00", "Dec 2, 00:00"))
        ]
    }

    var body: some View {
        let appealed = session.appealed.contains(projectID)
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("审核记录", "Review history")) { session.presented = nil }
            if rows.isEmpty {
                L17Text(L17Copy("暂无记录", "No history yet"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            } else {
                ForEach(rows, id: \.1.zh) { row in
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Circle().fill(row.0).frame(width: L17Metric.stack, height: L17Metric.stack).padding(.top, L17Metric.tight)
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(row.1, style: .body, weight: .semibold)
                            L17Text(row.2, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                }
            }
            if appealed {
                L17Text(L17Copy("申诉已提交，等待平台复核", "Appeal submitted, waiting for another look"), style: .footnote, color: CheinColor.warning)
            }
            if status == "未通过" && !appealed {
                CheinButton(L17Copy("申诉", "Appeal").text(lang)) { session.show(.appeal(projectID)) }
            }
            if appealed {
                CheinButton(L17Copy("读取原申诉结果", "Read the original appeal").text(lang), kind: .secondary) {
                    session.report(L17Copy("原申诉结果：平台复核中", "Original appeal: the platform is reviewing it again"))
                }
            }
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.presented = nil }
        }
        .padding(L17Metric.inset)
    }
}

struct L17AppealSheet: View {
    let projectID: String
    @Binding var session: L17Session
    @State private var reason = ""
    @State private var photos = 0
    @Environment(\.cheinLang) private var lang

    private var ready: Bool { !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("请填写申诉理由", "Write the appeal reason") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("申诉", "Appeal"), isComplete: ready, missing: missing, onConfirm: submit) { session.presented = nil }
            CheinField(L17Copy("写清你认为处理有误的理由，每条内容只能申诉一次", "Say why the decision is wrong. Each item can be appealed once").text(lang), text: $reason)
            L17Text(L17Copy("\(min(reason.count, 500))/500", "\(min(reason.count, 500))/500"), style: .caption, color: CheinColor.textTertiary)
            L17Text(L17Copy("申诉图片（选填，最多 6 张）", "Appeal photos (optional, up to 6)"), style: .footnote, color: CheinColor.textSecondary)
            HStack {
                ForEach(0..<photos, id: \.self) { index in
                    Button(action: { photos = max(0, photos - 1) }) {
                        L17Mark(symbol: "photo").frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L17Copy("移除第\(index + 1)张申诉图片", "Remove appeal photo \(index + 1)").text(lang)))
                }
                if photos < 6 {
                    Button(action: { photos += 1 }) {
                        L17Icon(name: "plus").frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L17Copy("添加申诉图片", "Add an appeal photo").text(lang)))
                }
            }
            L17Commit(title: L17Copy("提交申诉", "Submit appeal"), isComplete: ready, missing: missing, action: submit)
            CheinButton(L17Copy("返回审核记录", "Back to review history").text(lang), kind: .secondary) { session.show(.audit(projectID)) }
        }
        .padding(L17Metric.inset)
    }

    private func submit() {
        guard ready else {
            session.report(missing)
            return
        }
        if photos > 6 {
            session.report(L17Copy("最多 6 张", "6 photos at most"))
            return
        }
        session.appealed.insert(projectID)
        session.presented = nil
        session.report(L17Copy("申诉已提交，正在核对结果", "Appeal submitted. We're checking the result"))
    }
}

struct L17ClubsSheet: View {
    @Binding var session: L17Session
    @State private var invited: Set<String> = []
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("合作俱乐部", "Partner clubs")) { session.presented = nil }
                HStack {
                    count("1", L17Copy("已合作", "Partnered"))
                    count("1", L17Copy("等回复", "Waiting"))
                    count("2", L17Copy("可邀约", "Open to invite"))
                }
                L17Text(L17Copy("已邀约", "Invited"), style: .title3, weight: .semibold)
                club(L17Copy("外滩夜行俱乐部", "Bund Night Club"), L17Copy("已接受 · 负责人 阿柚", "Accepted · lead Ayou"))
                club(L17Copy("苏州河摄影社", "Suzhou Creek Photo Club"), L17Copy("已读 · 等回复", "Read · waiting for a reply"))
                L17Text(L17Copy("可以邀约的俱乐部", "Clubs you can invite"), style: .title3, weight: .semibold)
                invite(id: "c3", L17Copy("寻味城市小队", "Flavor City crew"), L17Copy("上海 · 12 位成员", "Shanghai · 12 members"))
                invite(id: "c4", L17Copy("静安城市漫步团", "Jing'an city walkers"), L17Copy("上海 · 31 位成员", "Shanghai · 31 members"))
            }
            .padding(L17Metric.inset)
        }
    }

    private func count(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .title2, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private func club(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        Button(action: { session.go("club-detail"); session.presented = nil }) {
            HStack {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(title, style: .body, weight: .semibold)
                    L17Text(sub, style: .caption, color: CheinColor.textSecondary)
                }
                Spacer()
                L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
    }

    private func invite(id: String, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .body, weight: .semibold)
                L17Text(sub, style: .caption, color: CheinColor.textSecondary)
            }
            Spacer()
            Button(action: {
                invited.insert(id)
                session.report(L17Copy("已发出邀约", "Invite sent"))
            }) {
                L17Text(invited.contains(id) ? L17Copy("已发出邀约", "Invite sent") : L17Copy("邀约", "Invite"), style: .footnote, weight: .semibold)
                    .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .disabled(invited.contains(id))
            Button(action: { session.go("club-detail"); session.presented = nil }) {
                L17Text(L17Copy("主页", "Home"), style: .footnote, weight: .semibold)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

struct L17MerchantsSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var nodes: [L17Node] { L17Data.chapters.flatMap(\.nodes) }
    private var taken: [CheinCopy] {
        [
            L17Copy("思南咖啡", "Sinan Coffee"),
            L17Copy("周公馆书店", "Zhou Residence Books"),
            L17Copy("音乐厅小卖部", "Concert Hall shop"),
            L17Copy("大世界面包房", "Great World bakery")
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("招商", "Merchants")) { session.presented = nil }
                HStack {
                    metric("4/6", L17Copy("已招站点", "Stops filled"))
                    metric("1", L17Copy("待处理申请", "Open applications"))
                    metric("2", L17Copy("还没人接", "Still open"))
                }
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    Button(action: {
                        session.presented = nil
                        session.go(index < taken.count ? "topic-merchant-info" : "topic-merchant-apply")
                    }) {
                        HStack {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(node.name, style: .body, weight: .semibold)
                                L17Text(index < taken.count ? L17Copy("已承接 · \(taken[index].zh)", "Taken · \(taken[index].en)") : L17Copy("还没人接 · 分润档", "Nobody yet · share tier"), style: .caption, color: CheinColor.textSecondary)
                            }
                            Spacer()
                            L17Text(index < taken.count ? L17Copy("已承接", "Taken") : L17Copy("招商", "Recruit"), style: .caption, weight: .semibold)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
                CheinButton(L17Copy("收到的申请（1）", "Applications (1)").text(lang)) {
                    session.presented = nil
                    session.go("topic-merchant-info")
                }
            }
            .padding(L17Metric.inset)
        }
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .title3, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }
}

struct L17CustomersSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("客户", "Customers")) { session.presented = nil }
            ForEach(L17Data.regs, id: \.0) { row in
                Button(action: { session.presented = nil; session.go("order-detail") }) {
                    HStack {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(row.1, style: .body, weight: .semibold)
                            L17Text(L17Copy("\(row.2.zh) · 1 份", "\(row.2.en) · 1 ticket"), style: .caption, color: CheinColor.textSecondary)
                        }
                        Spacer()
                        L17Text(row.3, style: .caption, color: row.3.zh == "已核销" ? CheinColor.success : CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            CheinButton(L17Copy("定向广播", "Direct notice").text(lang)) { session.show(.broadcast) }
        }
        .padding(L17Metric.inset)
    }
}

struct L17BroadcastSheet: View {
    @Binding var session: L17Session
    @State private var text = ""

    private var ready: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("请填写广播内容", "Write the notice first") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("定向广播", "Direct notice"), isComplete: ready, missing: missing, onConfirm: send) { session.presented = nil }
            CheinField(L17Copy("写给已购票玩家的一段通知（例如集合地点变更）", "A note for players who already bought (for example, a new meeting point)").text(lang), text: $text)
            L17Commit(title: L17Copy("发送", "Send"), isComplete: ready, missing: missing, action: send)
        }
        .padding(L17Metric.inset)
    }

    @Environment(\.cheinLang) private var lang

    private func send() {
        guard ready else {
            session.report(missing)
            return
        }
        session.presented = nil
        session.report(L17Copy("已发送给 3 位玩家", "Sent to 3 players"))
    }
}

struct L17QRSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("主题二维码", "Theme QR code")) { session.presented = nil }
            L17Mark(symbol: "qrcode").frame(width: L17Metric.hero, height: L17Metric.hero)
            L17Text(L17Copy("玩家扫码直接进入主题购票页", "A scan opens the theme's ticket page"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L17Copy("保存图片", "Save image").text(lang)) {
                session.report(L17Copy("已保存到相册", "Saved to Photos"))
            }
        }
        .padding(L17Metric.inset)
    }
}
