import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
import CheinDesign
import CheinRoute

// Sheets owned by my-projects / project-detail (prototype projects.js `sheets`). Routed from L17Host via L17OwnedSheets.

struct L17OwnedSheets: View {
    let item: L17Presented
    @Binding var session: L17Session

    var body: some View {
        if item.sampleOnly && L17Live.isLive {
            L17SampleOnlySheet(session: $session)
        } else {
            sheet
        }
    }

    @ViewBuilder
    private var sheet: some View {
        switch item {
        case .audit(let id):
            L17AuditBody(projectID: id, session: $session)
        case .appeal(let id):
            L17AppealBody(projectID: id, session: $session)
        case .clubs:
            L17ClubsBody(session: $session)
        case .merchants:
            L17MerchantsBody(session: $session)
        case .customers:
            L17CustomersBody(session: $session)
        case .broadcast:
            L17BroadcastBody(session: $session)
        case .qr:
            L17QRBody(session: $session)
        case .qrLink(let link):
            L17QRBody(session: $session, link: link)
        default:
            L17SheetRouter(item: item, session: $session)
        }
    }
}

/// Shared row and stat pieces for the owned sheets.
private struct L17ProjSheetRow: View {
    var symbol: String?
    let title: CheinCopy
    var sub: CheinCopy?
    var value: CheinCopy?
    var chevron: Bool = true

    var body: some View {
        HStack(spacing: L17Metric.stack) {
            if let symbol {
                L17Icon(name: symbol, style: .subhead, color: CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L17Text(title, style: .body, weight: .medium)
                if let sub {
                    L17Text(sub, style: .caption, color: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                L17Text(value, style: .footnote, color: CheinColor.textSecondary)
            }
            if chevron {
                L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }
}

private struct L17ProjSheetGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

private struct L17ProjSheetStats: View {
    let items: [(String, CheinCopy)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider().frame(maxHeight: CheinHit.minimum) }
                VStack(spacing: CheinRadius.xs / 4) {
                    L17Text(L17Copy(item.0, item.0), style: .title3, weight: .bold, alignment: .center)
                        .monospacedDigit()
                    L17Text(item.1, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

private struct L17ProjGroupTitle: View {
    let title: CheinCopy

    var body: some View {
        L17Text(title, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, L17Metric.tight)
            .padding(.top, L17Metric.stack)
    }
}

// MARK: - audit

struct L17AuditBody: View {
    let projectID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var project: L17Project {
        var base = L17Data.project(projectID)
        if let status = session.statusOverride[projectID] { base.status = status }
        return base
    }

    private var status: String {
        switch session.pageState {
        case "rejected": return "未通过"
        case "review": return "审核中"
        case "draft": return "草稿"
        default: return project.status
        }
    }

    private var reason: CheinCopy {
        if L17Live.isLive { return project.reason ?? L17ProjOps.liveRejectReason }
        return project.reason ?? L17Data.project("pj4").reason ?? L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover image contains a third-party trademark. Please replace it and resubmit")
    }

    private var rows: [L17ProjTimelineItem] {
        if L17Live.isLive { return L17ProjOps.liveAuditRows(status: status, reason: reason) }
        if status == "未通过" {
            return [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                L17ProjTimelineItem(tone: CheinColor.destructive, title: L17Copy("审核未通过", "Not approved"), detail: reason)
            ]
        }
        if status == "审核中" {
            return [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月10日 09:12", "Dec 10, 09:12")),
                L17ProjTimelineItem(tone: CheinColor.warning, title: L17Copy("等待平台审核", "Awaiting platform review"), detail: L17Copy("通常 1 个工作日内完成", "Usually done within 1 business day"))
            ]
        }
        if status == "草稿" { return [] }
        if project.kind == "template" {
            return [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交广场审核", "Submit to Plaza for review"), detail: L17Copy("11月28日 11:30", "Nov 28, 11:30")),
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("广场审核通过", "Plaza review approved"), detail: L17Copy("12月1日 10:05", "Dec 1, 10:05"))
            ]
        }
        return [
            L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月1日 10:02", "Dec 1, 10:02")),
            L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("平台审核通过", "Platform review passed"), detail: L17Copy("12月1日 15:40", "Dec 1, 15:40")),
            L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("开始售票", "Start selling tickets"), detail: L17Copy("12月2日 00:00", "Dec 2, 00:00"))
        ]
    }

    var body: some View {
        let appealed = session.appealed.contains(projectID)
        let canAppeal = status == "未通过" && !appealed && !L17Live.isLive
        let photos = session.appealPhotos[projectID] ?? 0
        var items = rows
        if appealed {
            items.append(L17ProjTimelineItem(
                tone: CheinColor.warning,
                title: L17Copy("申诉", "Appeal"),
                detail: photos > 0
                    ? L17Copy("已提交，等待平台复核 · \(photos) 张图片", "Submitted, awaiting platform re-review · \(photos) images")
                    : L17Copy("已提交，等待平台复核", "Submitted, awaiting platform re-review")
            ))
        }
        return VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(
                title: L17Copy("审核记录", "Review history"),
                isComplete: canAppeal, missing: L17Copy("申诉", "Appeal"),
                actionLabel: L17Copy("申诉", "Appeal"),
                onConfirm: canAppeal ? { session.show(.appeal(projectID)) } : nil
            ) { session.presented = nil }
            if items.isEmpty {
                L17Text(L17Copy("暂无记录", "No records"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, L17Metric.stack)
            } else {
                L17ProjTimeline(items: items)
                    .padding(.horizontal, L17Metric.tight)
            }
            VStack(spacing: L17Metric.tight) {
                if canAppeal {
                    CheinButton(L17Copy("申诉", "Appeal").text(lang)) { session.show(.appeal(projectID)) }
                }
                if appealed {
                    CheinButton(L17Copy("读取原申诉结果", "Load original appeal result").text(lang), kind: .secondary, haptic: .light) {
                        session.report(L17Copy("原申诉结果：平台复核中", "Original appeal result: Under platform review"))
                    }
                }
                // No 关闭 here: the header's ✕ closes the sheet (the approved sheet draws no bottom close).
            }
        }
        .padding(L17Metric.inset)
    }
}

// MARK: - appeal

struct L17AppealBody: View {
    let projectID: String
    @Binding var session: L17Session
    @State private var reason = ""
    @State private var photos: [Int] = []
    @State private var nextPhoto = 0
    @State private var limitTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tile: CGFloat { CheinSpace.rowHeight + L17Metric.tight }
    private var symbols: [String] { ["moon.stars", "fork.knife", "building.2", "camera", "sun.max", "figure.walk"] }
    private var ready: Bool { !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("申诉理由", "Appeal reason") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("申诉", "Appeal"), isComplete: ready, missing: missing, onConfirm: submitNow) { session.presented = nil }
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                TextField(
                    L17Copy("写清你认为处理有误的理由（500 字内），每条内容只能申诉一次", "Explain why you think this was handled wrongly (within 500 characters). Each item can be appealed only once.").text(lang),
                    text: $reason,
                    axis: .vertical
                )
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(4...8)
                .padding(L17Metric.stack)
                .frame(minHeight: CheinSpace.fieldHeight * 2, alignment: .topLeading)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityLabel(Text(missing.text(lang)))
                .onChange(of: reason) { _, new in
                    if new.count > 500 { reason = String(new.prefix(500)) }
                }
                HStack {
                    L17Text(L17Copy("每条内容只能申诉一次", "Each item can be appealed only once"), style: .caption, color: CheinColor.textTertiary)
                    Spacer()
                    L17Text(L17Copy("\(min(reason.count, 500))/500", "\(min(reason.count, 500))/500"), style: .caption, color: CheinColor.textTertiary)
                        .monospacedDigit()
                }
            }
            L17Text(L17Copy("申诉图片（选填，最多 6 张）", "Appeal images (optional, up to 6)"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.top, L17Metric.tight)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: L17Metric.tight, alignment: .leading)], alignment: .leading, spacing: L17Metric.tight) {
                ForEach(Array(photos.enumerated()), id: \.element) { index, photo in
                    Button(action: { remove(photo) }) {
                        L17Mark(symbol: symbols[photo % symbols.count], picture: L17Pic.photoPool[photo % L17Pic.photoPool.count])
                            .frame(width: tile, height: tile)
                            .overlay(alignment: .topTrailing) {
                                L17Icon(name: "xmark", style: .caption, color: CheinColor.textPrimary)
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                    .background(CheinColor.surface, in: Circle())
                                    .offset(x: L17Metric.tight, y: -L17Metric.tight)
                            }
                    }
                    .buttonStyle(L17PressStyle())
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                    .accessibilityLabel(Text(L17Copy("移除第\(index + 1)张附件", "Remove attachment \(index + 1)").text(lang)))
                }
                if photos.count < 6 {
                    Button(action: addPhoto) {
                        L17Icon(name: "plus", color: CheinColor.textSecondary)
                            .frame(width: tile, height: tile)
                            .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs / 4, dash: [CheinRadius.xs / 2])))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("添加申诉图片", "Add appeal images").text(lang)))
                }
            }
            .padding(.top, L17Metric.tight)
            VStack(spacing: L17Metric.tight) {
                L17ProjCommit(title: L17Copy("提交申诉", "Submit appeal"), isComplete: ready, missing: missing, action: submitNow)
                CheinButton(L17Copy("返回审核记录", "Back to review history").text(lang), kind: .secondary, haptic: .light) { session.show(.audit(projectID)) }
            }
            .padding(.top, L17Metric.tight)
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.warning, trigger: limitTick)
    }

    private func addPhoto() {
        guard photos.count < 6 else {
            limitTick += 1
            session.report(L17Copy("最多 6 张", "Up to 6 photos"))
            return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            photos.append(nextPhoto)
            nextPhoto += 1
        }
    }

    private func remove(_ photo: Int) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            photos.removeAll { $0 == photo }
        }
    }

    private func submitNow() {
        guard ready else {
            session.report(missing)
            return
        }
        session.appealed.insert(projectID)
        session.appealPhotos[projectID] = photos.count
        session.presented = nil
        session.report(L17Copy("申诉已提交，正在核对结果", "Appeal submitted; verifying the result"))
    }
}

// MARK: - clubs

struct L17ClubsBody: View {
    @Binding var session: L17Session
    @State private var invited: Set<String> = []
    @State private var toggleTick = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("合作俱乐部", "Partner clubs")) { session.presented = nil }
            L17ProjSheetStats(items: [
                ("1", L17Copy("已合作", "Partnered")),
                ("1", L17Copy("等回复", "Awaiting reply")),
                ("2", L17Copy("可邀约", "Can be invited"))
            ])
            L17ProjGroupTitle(title: L17Copy("已邀约", "Invited"))
            L17ProjSheetGroup {
                club(L17Copy("外滩夜行俱乐部", "Bund Night Walk Club"), L17Copy("已接受 · 负责人 阿柚", "Accepted · Lead: A-You"))
                Divider().padding(.leading, CheinSpace.rowHeight + L17Metric.tight)
                club(L17Copy("苏州河摄影社", "Suzhou Creek Photo Club"), L17Copy("已读 · 等回复", "Read · Awaiting reply"))
            }
            L17ProjGroupTitle(title: L17Copy("可以邀约的俱乐部", "Clubs you can invite"))
            L17ProjSheetGroup {
                invite("c3", L17Copy("寻味城市小队", "Taste the City squad"), L17Copy("上海 · 12 位成员", "Shanghai · 12 members"))
                Divider().padding(.leading, L17Metric.inset)
                invite("c4", L17Copy("静安城市漫步团", "Jing'an City Walk Club"), L17Copy("上海 · 31 位成员", "Shanghai · 31 members"))
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.selection, trigger: toggleTick)
    }

    private func club(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        Button(action: {
            session.presented = nil
            session.go("club-detail")
        }) {
            L17ProjSheetRow(symbol: "person.2", title: title, sub: sub)
        }
        .buttonStyle(L17PressStyle())
    }

    private func invite(_ id: String, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        let on = invited.contains(id)
        return HStack(spacing: L17Metric.tight) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L17Text(title, style: .body, weight: .medium)
                L17Text(sub, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: { toggle(id) }) {
                L17ProjPill(title: on ? L17Copy("已发出邀约", "Invite sent") : L17Copy("邀约", "Invite"), kind: on ? .outline : .secondary)
            }
            .buttonStyle(L17PressStyle())
            .accessibilityAddTraits(on ? .isSelected : [])
            Button(action: {
                session.presented = nil
                session.go("club-detail")
            }) {
                L17ProjPill(title: L17Copy("主页", "Profile"), kind: .secondary)
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(.horizontal, L17Metric.inset)
        .frame(minHeight: CheinSpace.rowHeight)
        .animation(CheinMotion.press, value: on)
    }

    private func toggle(_ id: String) {
        toggleTick += 1
        if invited.contains(id) {
            invited.remove(id)
            session.report(L17Copy("已撤回邀约", "Invite withdrawn"))
        } else {
            invited.insert(id)
            session.report(L17Copy("已发出邀约", "Invite sent"))
        }
    }
}

// MARK: - merchants

struct L17MerchantsBody: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var nodes: [L17Node] { L17Data.chapters.flatMap(\.nodes) }
    private var taken: [CheinCopy] {
        [
            L17Copy("思南咖啡", "Sinan Cafe"),
            L17Copy("周公馆书店", "Zhou Residence Bookstore"),
            L17Copy("音乐厅小卖部", "Concert hall snack shop"),
            L17Copy("大世界面包房", "Great World bakery")
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("招商", "Merchant recruitment")) { session.presented = nil }
            L17ProjSheetStats(items: [
                ("4/6", L17Copy("已招站点", "Stops recruited")),
                ("1", L17Copy("待处理申请", "Pending requests")),
                ("2", L17Copy("还没人接", "Nobody has taken it yet"))
            ])
            L17ProjGroupTitle(title: L17Copy("站点", "Stops"))
            L17ProjSheetGroup {
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    if index > 0 { Divider().padding(.leading, L17Metric.inset) }
                    Button(action: {
                        session.presented = nil
                        session.go(index < taken.count ? "topic-merchant-info" : "topic-merchant-apply",
                                   params: L17LiveCache.merchantParams(topicLaneID: L17LiveCache.chaptersKey, node: node))
                    }) {
                        L17ProjSheetRow(
                            title: node.name,
                            sub: index < taken.count
                                ? L17Copy("已承接 · \(taken[index].zh)", "Taken · \(taken[index].en)")
                                : L17Copy("还没人接 · 分润档", "Nobody has taken it yet · Revenue-share tier"),
                            value: index < taken.count ? L17Copy("已承接", "Taken") : L17Copy("招商", "Merchant recruitment")
                        )
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            CheinButton(L17Copy("收到的申请（1）", "Received requests (1)").text(lang)) {
                session.presented = nil
                session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: L17LiveCache.chaptersKey))
            }
            .padding(.top, L17Metric.tight)
        }
        .padding(L17Metric.inset)
    }
}

// MARK: - customers

struct L17CustomersBody: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private func showBroadcast() { session.show(.broadcast) }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            // The sample broadcast reaches nobody (its 已发送给 3 位玩家 is a toast only): previews only.
            L17SheetHeader(title: L17Copy("客户", "Customers"), isComplete: true, missing: L17Copy("完成", "Done"), actionLabel: L17Copy("定向广播", "Targeted broadcast"), onConfirm: CheinData.samplesAllowed ? showBroadcast : nil) { session.presented = nil }
            L17ProjSheetGroup {
                ForEach(Array(L17Data.regs.enumerated()), id: \.element.0) { index, row in
                    if index > 0 { Divider().padding(.leading, L17Metric.inset) }
                    Button(action: {
                        session.presented = nil
                        session.go("order-detail")
                    }) {
                        L17ProjSheetRow(
                            title: row.1,
                            sub: L17Copy("\(row.2.zh) · 1 份", "\(row.2.en) · 1 portion"),
                            value: row.3
                        )
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            if CheinData.samplesAllowed {
                CheinButton(L17Copy("定向广播", "Targeted broadcast").text(lang), action: showBroadcast)
                    .padding(.top, L17Metric.tight)
            }
        }
        .padding(L17Metric.inset)
    }
}

// MARK: - broadcast

struct L17BroadcastBody: View {
    @Binding var session: L17Session
    @State private var text = ""
    @Environment(\.cheinLang) private var lang

    private var ready: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("广播内容", "Broadcast content") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("定向广播", "Targeted broadcast"), isComplete: ready, missing: missing, onConfirm: send) { session.presented = nil }
            TextField(
                L17Copy("写给已购票玩家的一段通知（例如集合地点变更）", "A notice for ticketed players (e.g., meeting point change)").text(lang),
                text: $text,
                axis: .vertical
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(4...8)
            .padding(L17Metric.stack)
            .frame(minHeight: CheinSpace.fieldHeight * 2, alignment: .topLeading)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityLabel(Text(missing.text(lang)))
            L17ProjCommit(title: L17Copy("发送", "Send"), isComplete: ready, missing: missing, action: send)
        }
        .padding(L17Metric.inset)
    }

    private func send() {
        guard ready else {
            session.report(missing)
            return
        }
        session.presented = nil
        // Previews only: the entry is hidden in Release and live sessions (the broadcast reaches nobody).
        guard CheinData.samplesAllowed else { return }
        session.report(L17Copy("已发送给 3 位玩家", "Sent to 3 players"))
    }
}

// MARK: - qr

/// The theme's share link as a QR code, drawn with Core Image: dark modules on white with a four-module quiet zone,
/// scaled without smoothing. L17Topics cannot reach the other lanes' QR helpers (L11, L13, L18), so this is its own copy
/// of the same steps.
enum L17ThemeQR {
    static func image(for text: String) -> CGImage? {
        #if canImport(CoreImage)
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let code: CIImage = filter.outputImage else { return nil }
        let padded: CIImage = code.composited(over: CIImage(color: CIColor.white))
            .cropped(to: code.extent.insetBy(dx: -4, dy: -4))
        let scaled: CIImage = padded.samplingNearest().transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        return CIContext().createCGImage(scaled, from: scaled.extent)
        #else
        return nil
        #endif
    }
}

/// 主题二维码. With `link` (a live theme): its real share link as a QR code, and 保存图片 writes the picture to Photos
/// after the system's permission question; 已保存到相册 only once Photos answered, a refusal says so. Either answer
/// closes the sheet first, so the page's toast is seen. Without `link`: the review host's sample.
struct L17QRBody: View {
    @Binding var session: L17Session
    var link: String? = nil
    @Environment(\.cheinLang) private var lang
    @State private var saving = false
    @State private var savedTick = 0
    @State private var refusedTick = 0

    private func saveImage() {
        session.presented = nil
        // Previews only: the sample QR entry is hidden in Release and live sessions (nothing is written to Photos).
        guard CheinData.samplesAllowed else { return }
        session.report(L17Copy("已保存到相册", "Saved to Photos"))
    }

    private func save(_ image: CGImage) {
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            let added: Bool = await CheinPhotoSave.save(image: image)
            saving = false
            if added { savedTick += 1 } else { refusedTick += 1 }
            // The toast is drawn on the page, under an open sheet: close the sheet first, then report either answer.
            session.presented = nil
            session.report(added ? CheinPhotoSave.saved : CheinPhotoSave.denied)
        }
    }

    var body: some View {
        if let link {
            live(link)
        } else {
            sample
        }
    }

    private func live(_ link: String) -> some View {
        let code: CGImage? = L17ThemeQR.image(for: link)
        return VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("主题二维码", "Theme QR code")) { session.presented = nil }
            Group {
                if let code {
                    Image(decorative: code, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "qrcode")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(CheinColor.primaryText)
                }
            }
            .frame(width: 150, height: 150)
            .frame(width: 200, height: 200)
            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityElement()
            .accessibilityLabel(Text(L17Copy("主题二维码", "Theme QR code").text(lang)))
            .accessibilityAddTraits(.isImage)
            L17Text(L17Copy("玩家扫码直接进入主题购票页", "Players scan the code to go straight to the theme ticket page"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            if let code {
                CheinButton(saving ? L17Copy("正在保存", "Saving").text(lang) : L17Copy("保存图片", "Save image").text(lang),
                            enabled: !saving, haptic: .light) { save(code) }
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.success, trigger: savedTick)
        .cheinHaptic(.error, trigger: refusedTick)
    }

    private var sample: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("主题二维码", "Theme QR code"), isComplete: true, missing: L17Copy("完成", "Done"), actionLabel: L17Copy("保存图片", "Save image"), onConfirm: saveImage) { session.presented = nil }
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .foregroundStyle(CheinColor.primaryText)
                .padding(L17Metric.block)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(Text(L17Copy("主题二维码", "Theme QR code").text(lang)))
            L17Text(L17Copy("玩家扫码直接进入主题购票页", "Players scan the code to go straight to the theme ticket page"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L17Copy("保存图片", "Save image").text(lang), haptic: .success, action: saveImage)
        }
        .padding(L17Metric.inset)
    }
}
