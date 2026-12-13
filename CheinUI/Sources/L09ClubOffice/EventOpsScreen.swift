import CheinDesign
import Foundation
import SwiftUI

struct EventOpsScreen: View {
    private struct Person: Identifiable {
        let id: Int
        let name: CheinCopy
        let phone: CheinCopy
        var wait: CheinCopy?
    }

    private struct TopicChoice: Identifiable {
        let id: Int
        let name: CheinCopy
        let range: CheinCopy
        let source: CheinCopy
        let facts: CheinCopy
        let tickets: Int
        let pay: CheinCopy?
        var label: CheinCopy {
            if id == 0 {
                return CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 8月2日–8月16日 · 自有", en: "Bund Night Walk· Neon Glow· Aug 2–Aug 16· Own")
            }
            return CheinCopy(zh: "苏州河夜航 · 9月1日–9月30日 · 合作", en: "Suzhou Creek night cruise· Sep 1–Sep 30· Collaboration")
        }
    }

    private struct Occurrence: Identifiable {
        let id: String
        let when: CheinCopy
        let meta: CheinCopy
        let badge: CheinCopy
        let tone: Color
    }

    private struct Series: Identifiable {
        let id: String
        var title: CheinCopy
        var from: CheinCopy
        var waitlist: Bool
        var occurrences: [Occurrence]
    }

    private enum ActiveSheet: String, Identifiable {
        case topic, lead, date, time, cancel
        var id: String { rawValue }
    }

    private enum Recur: String, CaseIterable {
        case once = "ONCE"
        case weekly = "WEEKLY"
        case custom = "CUSTOM_DATES"
        var copy: CheinCopy {
            switch self {
            case .once: CheinCopy(zh: "单次", en: "Single use")
            case .weekly: CheinCopy(zh: "每周", en: "Weekly")
            case .custom: CheinCopy(zh: "自定义日期", en: "Custom dates")
            }
        }
    }

    private let rosterTabs: [(String, CheinCopy)] = [
        ("registered", CheinCopy(zh: "已报名", en: "Signed up")),
        ("waitlist", CheinCopy(zh: "候补", en: "Waitlist")),
        ("arrived", CheinCopy(zh: "已到场", en: "Arrived")),
        ("noShow", CheinCopy(zh: "未到场", en: "No-show"))
    ]

    @State private var mode: String
    @State private var tab = "registered"
    @State private var roster: [String: [Person]]
    @State private var topics: [TopicChoice]
    @State private var topicIndex = 0
    @State private var recur: Recur = .weekly
    @State private var startDate = "2026-12-13"
    @State private var customDates = ["2026-12-13", "2026-12-20"]
    @State private var count = "4"
    @State private var time = "19:30"
    @State private var leads: [CheinCopy] = [
        CheinCopy(zh: "主理人（默认）", en: "Club manager (default)"),
        CheinCopy(zh: "林夏", en: "Lin Xia"),
        CheinCopy(zh: "阿柚", en: "Ayou")
    ]
    @State private var lead = 0
    @State private var capacity = ""
    @State private var waitlist = true
    @State private var offer = "30"
    @State private var pickIndex = -1
    @State private var draftDate = "2026-12-13"
    @State private var draftHour = "19"
    @State private var draftMinute = "30"
    @State private var series: [Series]
    @State private var expanded: String?
    @State private var editingID: String?
    @State private var sheet: ActiveSheet?
    @State private var cancelReason = ""
    @State private var cancelling = false
    @State private var discard = false
    @State private var phone: Person?
    @State private var markingID: Int?
    @State private var leaving = false
    @State private var submitting = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
        _editingID = State(initialValue: state == "editing" ? "s1" : nil)
        _roster = State(initialValue: [
            "registered": [
                Person(id: 1, name: CheinCopy(zh: "林夏", en: "Lin Xia"), phone: CheinCopy(zh: "138****5621", en: "138****5621")),
                Person(id: 2, name: CheinCopy(zh: "阿柚", en: "Ayou"), phone: CheinCopy(zh: "139****0218", en: "139****0218")),
                Person(id: 3, name: CheinCopy(zh: "周一一", en: "Mon Mon"), phone: CheinCopy(zh: "", en: ""))
            ],
            "waitlist": [
                Person(id: 4, name: CheinCopy(zh: "Momo", en: "Momo"), phone: CheinCopy(zh: "", en: ""), wait: CheinCopy(zh: "候补第 1 位 · 等待空位", en: "Waitlist spot 1 · Waiting for an opening")),
                Person(id: 5, name: CheinCopy(zh: "老陈", en: "Lao Chen"), phone: CheinCopy(zh: "", en: ""), wait: CheinCopy(zh: "已发放名额 · 30 分钟内认领", en: "Spots issued · Claim within 30 minutes"))
            ],
            "arrived": [
                Person(id: 6, name: CheinCopy(zh: "小鹿", en: "Xiao Lu"), phone: CheinCopy(zh: "186****3321", en: "186****3321"))
            ],
            "noShow": []
        ])
        _topics = State(initialValue: [
            TopicChoice(id: 0, name: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), range: CheinCopy(zh: "8月2日–8月16日", en: "Aug 2–Aug 16"), source: CheinCopy(zh: "自有", en: "Own"), facts: CheinCopy(zh: "票价 ¥128 · 集合点 外滩信号台", en: "Ticket price ¥128 · Meet-up point Bund Signal Station"), tickets: 1, pay: nil),
            TopicChoice(id: 1, name: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), range: CheinCopy(zh: "9月1日–9月30日", en: "Sep 1–Sep 30"), source: CheinCopy(zh: "合作", en: "Collaboration"), facts: CheinCopy(zh: "票价 ¥88 · 集合点 四行仓库", en: "Ticket price ¥88 · Meet-up point Sihang Warehouse"), tickets: 2, pay: CheinCopy(zh: "这个主题暂不能在线收款，玩家无法在线报名付费场次", en: "This theme can't take online payments yet, so players can't sign up for paid sessions online"))
        ])
        _series = State(initialValue: [
            Series(id: "s1", title: CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 每周", en: "Bund Night Walk · Neon Glow · Weekly"), from: CheinCopy(zh: "12月13日起", en: "From Dec 13"), waitlist: true, occurrences: [
                Occurrence(id: "a", when: CheinCopy(zh: "12月6日 周六 19:30", en: "Dec 6 Sat 19:30"), meta: CheinCopy(zh: "12 人已报名 · 不可编辑", en: "12 signed up· can't edit"), badge: CheinCopy(zh: "已锁定", en: "Locked"), tone: CheinColor.textSecondary),
                Occurrence(id: "b", when: CheinCopy(zh: "12月13日 周六 19:30", en: "Dec 13 Sat 19:30"), meta: CheinCopy(zh: "8 人已报名", en: "8 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success),
                Occurrence(id: "c", when: CheinCopy(zh: "12月20日 周六 19:30", en: "Dec 20 Sat 19:30"), meta: CheinCopy(zh: "0 人已报名", en: "0 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success),
                Occurrence(id: "d", when: CheinCopy(zh: "11月29日 周六 19:30", en: "Nov 29 Sat 19:30"), meta: CheinCopy(zh: "已退款 6 单", en: "6 orders refunded"), badge: CheinCopy(zh: "本场已取消", en: "This session canceled"), tone: CheinColor.destructive)
            ]),
            Series(id: "s2", title: CheinCopy(zh: "苏州河夜航 · 自定义日期", en: "Suzhou Creek night cruise · custom dates"), from: CheinCopy(zh: "12月14日起", en: "From Dec 14"), waitlist: false, occurrences: [
                Occurrence(id: "e", when: CheinCopy(zh: "12月14日 周日 20:00", en: "Dec 14 Sun 20:00"), meta: CheinCopy(zh: "3 人已报名", en: "3 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success)
            ])
        ])
    }

    private var withActivity: Bool {
        mode != "hub" && mode != "editing" && mode != "series-error" && mode != "topics-error"
    }

    private var editing: Bool { editingID != nil && (mode == "editing" || editingID != nil && mode == "editing") }

    private var isEditing: Bool { mode == "editing" || (editingID != nil && mode == "editing") }

    private var dates: [String] {
        var out: [String] = []
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? TimeZone.current
        let start = DateComponents(year: 2026, month: 12, day: 12)
        guard let origin = calendar.date(from: start) else { return out }
        for offset in 0..<60 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: origin) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            out.append(String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0))
        }
        return out
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "活动运营", en: "Event operations"),
            onBack: { discard = true }
        ) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载活动运营", en: "Loading event operations"))
            case "missing-param":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "缺少俱乐部信息", en: "Club info is missing"), detail: CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "no-permission":
                OfficeStatus(symbol: "lock", title: CheinCopy(zh: "当前身份不能运营活动", en: "Your current role can't run events"), detail: CheinCopy(zh: "当前角色没有活动运营或本场核销权限", en: "Your current role has no event operations or redemption permission for this session"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "error":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "活动运营暂时不可用", en: "Event operations are unavailable right now"), detail: CheinCopy(zh: "活动权限暂时不可用，请稍后重试", en: "Event permissions are temporarily unavailable. Please try again later"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { mode = "normal" })
            case "offline":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    OfficeStatus(symbol: "wifi.slash", title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"), detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { mode = "normal" })
                }
            case "empty":
                OfficeStatus(symbol: "calendar", title: CheinCopy(zh: "暂无可开场的主题", en: "No themes ready to open"), detail: CheinCopy(zh: "先发布或承接一个主题，再来排场次", en: "Publish or take on a theme first, then schedule sessions"), actionTitle: CheinCopy(zh: "发布主题", en: "Publish theme"), action: { clubPush(office, page: "publish-topic", leaving: $leaving) })
            default:
                editor
            }
        }
        .clubPushSettle(leaving)
        .clubSwipeBack(confirms: true) { discard = true }
        .clubSheet(item: $sheet, covered: phone != nil) { sheetBody($0) }
        .clubSheet(item: $phone, card: true) { phoneCard($0) }
        .clubPop(isPresented: $discard) {
            OfficeDialog(
                title: CheinCopy(zh: "放弃未提交的排期？", en: "Discard unsubmitted schedule?"),
                message: CheinCopy(zh: "已填写的排期不会保留。", en: "The schedule you've entered won't be kept."),
                confirm: CheinCopy(zh: "放弃", en: "Give up"),
                destructive: true,
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                onConfirm: {
                    discard = false
                    office.back()
                },
                onCancel: { discard = false }
            )
        }
        .onChange(of: count) { _, new in count = new.filter(\.isNumber) }
        .onChange(of: capacity) { _, new in capacity = new.filter(\.isNumber) }
        .onChange(of: offer) { _, new in offer = new.filter(\.isNumber) }
        .task(id: submitting) {
            guard submitting else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.submit)
            guard !Task.isCancelled, submitting else { return }
            let created = editingID == nil || mode != "editing"
            if mode == "editing" {
                mode = "hub"
                editingID = nil
                office.report(CheinCopy(zh: "未来场次已更新", en: "Upcoming sessions updated"), .success)
            } else {
                let topic = topics[topicIndex]
                series.insert(Series(
                    id: "s\(series.count + 1)",
                    title: seriesTitle(topic: topic, recur: recur),
                    from: CheinCopy(zh: startDate, en: startDate),
                    waitlist: waitlist,
                    occurrences: [Occurrence(id: UUID().uuidString, when: sessionWhen(startDate, time), meta: CheinCopy(zh: "0 人已报名", en: "0 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success)]
                ), at: 0)
                office.report(CheinCopy(zh: "系列场次已创建", en: "Series session created"), .success)
            }
            submitting = false
            _ = created
        }
        .task(id: cancelling) {
            guard cancelling else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.cancel)
            guard !Task.isCancelled, cancelling else { return }
            cancelling = false
            mode = "cancelled"
        }
        .task(id: markingID) {
            guard let id = markingID else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.settle)
            guard !Task.isCancelled, markingID == id else { return }
            applyMark(id)
            markingID = nil
        }
    }

    private func phoneCard(_ person: Person) -> some View {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeText(copy: phoneTitle(person), style: .title3, weight: .bold)
                CheinButton(dialLabel(person).text(lang), kind: .secondary) {
                    phone = nil
                    office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                }
                CheinButton(CheinCopy(zh: "复制号码", en: "Copy number").text(lang), kind: .secondary) {
                    OfficePasteboard.copy(person.phone.zh)
                    phone = nil
                    office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
                }
                Button {
                    phone = nil
                } label: {
                    OfficeText(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(ClubPressStyle())
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
    }

    private var editor: some View {
        let topic = topics[topicIndex]
        let editingNow = mode == "editing"
        return VStack(alignment: .leading, spacing: 0) {
            if withActivity {
                sessionBlock
                rosterBlock
            }
            OfficeSection(CheinCopy(zh: "日期清单", en: "Date list"))
            OfficeCard {
                if mode == "series-error" {
                    OfficeInlineError(
                        title: CheinCopy(zh: "系列列表加载失败", en: "Couldn’t load series list"),
                        detail: CheinCopy(zh: "系列列表加载失败", en: "Couldn’t load series list"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                        action: { mode = "hub" }
                    )
                } else {
                    ForEach(series) { item in
                        OfficeLine(
                            title: item.title.text(lang),
                            subtitle: CheinCopy(zh: item.waitlist ? "候补开启" : "候补关闭", en: item.waitlist ? "Waitlist Turn on" : "Waitlist Close").text(lang),
                            value: editingID == item.id && editingNow ? CheinCopy(zh: "编辑中", en: "Editing").text(lang) : CheinCopy(zh: "编辑未来场次", en: "Edit future sessions").text(lang),
                            valueColor: editingID == item.id && editingNow ? CheinColor.success : CheinColor.textSecondary,
                            showsChevron: true
                        ) { beginEdit(item) }
                        Button {
                            expanded = expanded == item.id ? nil : item.id
                        } label: {
                            HStack {
                                OfficeText(
                                    copy: CheinCopy(zh: "日期清单（含已过去与已取消的场次）", en: "Date list (including past and canceled sessions)"),
                                    style: .footnote,
                                    color: CheinColor.textSecondary
                                )
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.down")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .rotationEffect(.degrees(expanded == item.id ? 180 : 0))
                                    .animation(CheinMotion.push, value: expanded)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(ClubPressStyle())
                        .accessibilityLabel(Text((expanded == item.id ? CheinCopy(zh: "收起日期清单", en: "Collapse date list") : CheinCopy(zh: "展开日期清单", en: "Expand date list")).text(lang)))
                        if expanded == item.id {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                ForEach(item.occurrences) { occ in
                                    Button {
                                        office.report(occurrenceToast(occ), .selection)
                                    } label: {
                                        HStack(alignment: .center, spacing: CheinSpace.side) {
                                            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                                OfficeText(copy: occ.when, style: .subhead, weight: .medium)
                                                OfficeText(copy: occ.meta, style: .caption, color: CheinColor.textTertiary)
                                            }
                                            Spacer(minLength: CheinSpace.side)
                                            Text(occ.badge.text(lang))
                                                .font(.chein(.caption, weight: .semibold))
                                                .foregroundStyle(occ.tone)
                                                .multilineTextAlignment(.trailing)
                                                .fixedSize(horizontal: false, vertical: true)
                                                .padding(.horizontal, CheinSpace.side)
                                                .padding(.vertical, CheinSpace.xsSpace)
                                                .background(occ.tone.opacity(0.16), in: Capsule())
                                        }
                                        .frame(minHeight: CheinHit.minimum)
                                    }
                                    .buttonStyle(ClubPressStyle())
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinSpace.side)
                        }
                    }
                }
                Button {
                    recur = .custom
                    if dates.count > 1 { customDates = [dates[1]] }
                    if mode == "editing" { mode = "hub"; editingID = nil }
                    office.report(CheinCopy(zh: "已开始新的排期", en: "New schedule started"), .success)
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        OfficeText(copy: CheinCopy(zh: "添加日期", en: "Add date"), style: .body)
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: "plus")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .padding(.leading, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
            }
            .animation(CheinMotion.push, value: expanded)
            .animation(CheinMotion.push, value: series.count)

            OfficeSection(editingNow ? CheinCopy(zh: "编辑未来场次", en: "Edit future sessions") : CheinCopy(zh: "重复方式", en: "Repeat pattern"))
            if mode == "topics-error" {
                OfficeInlineError(
                    title: CheinCopy(zh: "可开场主题加载失败", en: "Couldn't load themes available to open"),
                    detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    action: { mode = "hub" }
                )
            }
            if editingNow {
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: "pencil")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    OfficeText(copy: CheinCopy(zh: "编辑中", en: "Editing"), style: .footnote)
                    Spacer(minLength: CheinSpace.side)
                    Button {
                        mode = "hub"
                        editingID = nil
                    } label: {
                        OfficeText(copy: CheinCopy(zh: "退出编辑", en: "Exit editing"), style: .footnote, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(ClubPressStyle())
                }
                .padding(.leading, CheinSpace.side)
                .padding(.trailing, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
            formFields(topic: topic, editingNow: editingNow)
        }
    }

    private var sessionBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "本场管理", en: "Session management"))
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "主持小费", en: "Host tip").text(lang), value: CheinCopy(zh: "暂不可开通", en: "Can't be enabled yet").text(lang), showsChevron: true) {
                    office.report(CheinCopy(zh: "主持小费暂不可开通", en: "Host tips can't be enabled yet"), .warning)
                }
                if mode == "cancelled" {
                    OfficeLine(
                        title: CheinCopy(zh: "本场已取消", en: "This session canceled").text(lang),
                        subtitle: CheinCopy(zh: "原因：讲解员临时生病\n退款任务已受理；通知已进入队列", en: "Reason: Guide suddenly ill\nRefund task accepted; notification queued").text(lang),
                        value: CheinCopy(zh: "本场已取消", en: "This session canceled").text(lang),
                        valueColor: CheinColor.destructive
                    )
                } else if mode == "cancel-failed" {
                    OfficeInlineError(
                        title: CheinCopy(zh: "本场取消未完成", en: "This session's cancellation not completed"),
                        detail: CheinCopy(zh: "退款通道繁忙，请重试", en: "Refund channel busy. Try again")
                    )
                    OfficeDangerButton(title: CheinCopy(zh: "重试取消本场", en: "Retry canceling this session").text(lang)) { sheet = .cancel }
                        .padding(CheinSpace.side)
                } else {
                    OfficeLine(title: CheinCopy(zh: "取消本场", en: "Cancel this session").text(lang), showsChevron: true, titleColor: CheinColor.destructive) {
                        sheet = .cancel
                    }
                }
            }
        }
    }

    private var rosterBlock: some View {
        let list = roster[tab] ?? []
        let total = (roster["registered"]?.count ?? 0) + (roster["arrived"]?.count ?? 0) + (roster["noShow"]?.count ?? 0)
        return VStack(alignment: .leading, spacing: 0) {
            OfficeSection(mode == "roster-error"
                ? CheinCopy(zh: "本场名册", en: "This session's roster")
                : rosterHeading(total)
            ) {
                Button { clubPush(office, page: "club-customers", leaving: $leaving) } label: {
                    HStack(spacing: CheinSpace.xsSpace) {
                        OfficeText(copy: CheinCopy(zh: "全部客户", en: "All customers"), style: .footnote, weight: .semibold)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(ClubPressStyle())
            }
            OfficeBanner(copy: CheinCopy(zh: "签到更正仅限活动开始至结束后 48 小时，本场可更正时段：12月13日 19:30 – 12月15日 22:30", en: "Check-in corrections are only allowed from the event start until 48 hours after it ends; correctable window for this session: Dec 13, 19:30 – Dec 15, 22:30"), symbol: "clock", tint: CheinColor.warning)
                .padding(.bottom, CheinSpace.side)
            ScrollView(.horizontal) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(rosterTabs, id: \.0) { key, label in
                        let n = roster[key]?.count ?? 0
                        CheinChip(chipText(key, label, n), isOn: tab == key) { tab = key }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.side)
            if mode == "roster-error" {
                OfficeInlineError(
                    title: CheinCopy(zh: "名册加载失败", en: "Couldn't load roster"),
                    detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    action: { mode = "normal" }
                )
            } else if list.isEmpty {
                OfficeCard {
                    OfficeText(copy: CheinCopy(zh: "这一段暂时没有成员", en: "No members in this segment yet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            } else {
                OfficeCard {
                    ForEach(list) { person in
                        HStack(spacing: CheinSpace.side) {
                            OfficeMark(name: person.name.text(lang))
                            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                OfficeText(copy: person.name, style: .subhead, weight: .medium)
                                OfficeText(
                                    copy: tab == "waitlist" ? (person.wait ?? CheinCopy(zh: "", en: "")) : (person.phone.zh.isEmpty ? CheinCopy(zh: "未留号码", en: "No number left") : person.phone),
                                    style: .caption,
                                    color: CheinColor.textTertiary
                                )
                            }
                            Spacer(minLength: 0)
                            if !person.phone.zh.isEmpty {
                                OfficeIconButton(systemName: "phone", label: callLabel(person), tint: CheinColor.success) {
                                    phone = person
                                }
                            }
                            if tab != "waitlist" {
                                if markingID == person.id {
                                    ProgressView()
                                        .tint(CheinColor.textPrimary)
                                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                } else {
                                    OfficeMiniButton(
                                        title: tab == "arrived" ? CheinCopy(zh: "更正未到", en: "Correction not arrived").text(lang) : CheinCopy(zh: "标记到场", en: "Mark as arrived").text(lang),
                                        prominent: tab != "arrived",
                                        enabled: mode != "cancelled" && markingID == nil
                                    ) { beginMark(person) }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinSpace.side)
                    }
                }
            }
        }
        .animation(CheinMotion.push, value: markingID)
    }

    private func formFields(topic: TopicChoice, editingNow: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Group {
            OfficeFieldLabel(title: CheinCopy(zh: "主题", en: "Themes"), required: true)
                .padding(.horizontal, CheinSpace.side)
            if editingNow {
                HStack {
                    OfficeText(copy: topic.name, style: .body)
                    Spacer(minLength: CheinSpace.side)
                    OfficeText(copy: CheinCopy(zh: "已锁定", en: "Locked"), style: .caption, color: CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
            } else {
                Button { sheet = .topic } label: {
                    HStack {
                        OfficeText(copy: topic.label, style: .body)
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(ClubPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
            OfficeText(copy: topic.facts, style: .caption, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
            if let pay = topic.pay {
                OfficeText(copy: pay, style: .caption, color: CheinColor.warning)
                    .padding(.horizontal, CheinSpace.side)
            }
            }
            Group {
            OfficeFieldLabel(title: CheinCopy(zh: "重复方式", en: "Repeat pattern"), required: true)
                .padding(.horizontal, CheinSpace.side)
            recurSegment
            if recur != .custom {
                OfficeFieldLabel(title: CheinCopy(zh: "首次日期", en: "First date"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                Button {
                    pickIndex = -1
                    draftDate = startDate
                    sheet = .date
                } label: {
                    pickerLabel(startDate)
                }
                .buttonStyle(ClubPressStyle())
            }
            if recur == .weekly {
                OfficeFieldLabel(title: CheinCopy(zh: "场次数", en: "Session count"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.side) {
                    TextField(CheinCopy(zh: "1–64", en: "1–64").text(lang), text: $count)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .accessibilityLabel(Text(CheinCopy(zh: "场次数", en: "Session count").text(lang)))
                    OfficeMiniButton(title: "−", prominent: false) { stepCount(-1) }
                        .accessibilityLabel(Text(CheinCopy(zh: "减少", en: "Reduce").text(lang)))
                    OfficeMiniButton(title: "+", prominent: false) { stepCount(1) }
                        .accessibilityLabel(Text(CheinCopy(zh: "增加", en: "Increase").text(lang)))
                }
                .padding(.horizontal, CheinSpace.side)
            }
            if recur == .custom {
                OfficeFieldLabel(title: CheinCopy(zh: "日期清单", en: "Date list"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                ForEach(Array(customDates.enumerated()), id: \.offset) { index, day in
                    HStack(spacing: CheinSpace.side) {
                        Button {
                            pickIndex = index
                            draftDate = day
                            sheet = .date
                        } label: { pickerLabel(day) }
                        .buttonStyle(ClubPressStyle())
                        Button {
                            guard customDates.count > 1 else { return }
                            customDates.remove(at: index)
                        } label: {
                            Text(CheinCopy(zh: "移除", en: "Remove").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                                .opacity(customDates.count > 1 ? 1 : 0.4)
                        }
                        .buttonStyle(ClubPressStyle())
                        .disabled(customDates.count <= 1)
                        .accessibilityLabel(Text(CheinCopy(zh: "移除 \(day)", en: "Remove \(day)").text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                Button {
                    if customDates.count >= 64 {
                        office.report(CheinCopy(zh: "最多 64 个日期", en: "Up to 64 dates"), .warning)
                        return
                    }
                    let pool = dates
                    let next = pool[min(pool.count - 1, customDates.count * 7)]
                    customDates.append(next)
                } label: {
                    HStack(spacing: CheinSpace.xsSpace) {
                        Image(systemName: "plus")
                            .font(.chein(.footnote, weight: .semibold))
                        Text(CheinCopy(zh: "添加日期", en: "Add date").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(ClubPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
            }
            Group {
            OfficeFieldLabel(
                title: CheinCopy(zh: "集合时刻", en: "Meetup time"),
                required: true,
                hint: CheinCopy(zh: "集合前 24 小时停止退款", en: "Refunds stop 24 hours before meetup")
            )
            .padding(.horizontal, CheinSpace.side)
            Button {
                let parts = time.split(separator: ":")
                draftHour = parts.first.map(String.init) ?? "19"
                draftMinute = parts.last.map(String.init) ?? "30"
                sheet = .time
            } label: { pickerLabel(time) }
                .buttonStyle(ClubPressStyle())
            if !editingNow {
                OfficeFieldLabel(title: CheinCopy(zh: "默认负责人", en: "Default owner"))
                    .padding(.horizontal, CheinSpace.side)
                Button { sheet = .lead } label: { pickerLabel(leads[lead].text(lang)) }
                    .buttonStyle(ClubPressStyle())
                OfficeSection(CheinCopy(zh: "容量与候补", en: "Capacity & waitlist"))
                if topic.tickets <= 1 {
                    OfficeFieldLabel(title: CheinCopy(zh: "容量（可选）", en: "Capacity (optional)"))
                        .padding(.horizontal, CheinSpace.side)
                    TextField(CheinCopy(zh: "沿用票种", en: "Reuse ticket types").text(lang), text: $capacity)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(Text(CheinCopy(zh: "容量", en: "Capacity").text(lang)))
                }
                OfficeCard {
                    HStack {
                        OfficeText(copy: CheinCopy(zh: "满员后开启候补", en: "Waitlist opens when full"), style: .body)
                        Spacer(minLength: CheinSpace.side)
                        Toggle("", isOn: $waitlist)
                            .labelsHidden()
                            .tint(CheinColor.primaryFill)
                            .animation(CheinMotion.glass, value: waitlist)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .accessibilityLabel(Text(CheinCopy(zh: "满员后开启候补", en: "Waitlist opens when full").text(lang)))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                if waitlist {
                    OfficeFieldLabel(title: CheinCopy(zh: "候补认领时长", en: "Waitlist claim time"), required: true, hint: offerHint)
                        .padding(.horizontal, CheinSpace.side)
                    TextField(CheinCopy(zh: "5 分钟 – 1 天", en: "5 min – 1 天").text(lang), text: $offer)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(Text(CheinCopy(zh: "候补认领时长（分钟）", en: "Waitlist claim time (minutes)").text(lang)))
                }
                submitButton(
                    title: CheinCopy(zh: "创建系列场次", en: "Create series sessions"),
                    busy: CheinCopy(zh: "正在创建…", en: "Creating…"),
                    create: true
                )
            } else {
                submitButton(
                    title: CheinCopy(zh: "保存未来场次", en: "Save future sessions"),
                    busy: CheinCopy(zh: "正在更新…", en: "Updating…"),
                    create: false
                )
            }
            }
        }
    }

    private func submitButton(title: CheinCopy, busy: CheinCopy, create: Bool) -> some View {
        Group {
            if submitting {
                HStack(spacing: CheinSpace.side) {
                    Text(busy.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    ProgressView()
                        .tint(CheinColor.primaryText)
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .accessibilityLabel(Text(busy.text(lang)))
            } else {
                CheinButton(title.text(lang)) { submit(create: create) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func choiceRow(title: String, subtitle: String? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        let mark = selected ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
        return Button(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                    Text(title)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: CheinSpace.side)
                Text(mark.text(lang))
                    .font(.chein(.footnote, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(ClubPressStyle())
    }

    private func pickerLabel(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Image(systemName: "chevron.up.chevron.down")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }

    private var offerHint: CheinCopy {
        let n = Int(offer) ?? 0
        guard n > 0 else { return CheinCopy(zh: "", en: "") }
        if n % 60 == 0 {
            let hours = n / 60
            return CheinCopy(zh: "\(hours) 小时", en: "\(hours) h")
        }
        return CheinCopy(zh: "\(n) 分钟", en: "\(n) min")
    }

    private var formMissing: CheinCopy? {
        if recur == .weekly {
            let n = Int(count) ?? 0
            if !(n >= 1 && n <= 64) {
                return CheinCopy(zh: "每周场次数需为 1–64", en: "Sessions per week must be 1-64")
            }
        }
        if !capacity.isEmpty {
            let n = Int(capacity) ?? 0
            if !(n >= 1 && n <= 10000) {
                return CheinCopy(zh: "容量需为 1–10000", en: "Capacity must be 1–10000")
            }
        }
        if waitlist {
            let n = Int(offer) ?? 0
            if !(n >= 5 && n <= 1440) {
                return CheinCopy(zh: "候补窗口需为 5–1440 分钟", en: "Waitlist window must be 5–1440 minutes")
            }
        }
        return nil
    }

    private func stepCount(_ delta: Int) {
        let n = min(64, max(1, (Int(count) ?? 0) + delta))
        count = String(n)
    }

    private func seriesTitle(topic: TopicChoice, recur: Recur) -> CheinCopy {
        let zh = "\(topic.name.zh) · \(recur.copy.zh)"
        let en: String
        switch zh {
        case "外滩夜行 · 霓虹拾光 · 每周": en = "Bund Night Walk · Neon Glow · Weekly"
        case "外滩夜行 · 霓虹拾光 · 单次": en = "Bund Night Walk· Neon Glow· Single use"
        case "外滩夜行 · 霓虹拾光 · 自定义日期": en = "Bund Night Walk· Neon Glow· Custom dates"
        case "苏州河夜航 · 每周": en = "Suzhou Creek night cruise· Weekly"
        case "苏州河夜航 · 单次": en = "Suzhou Creek night cruise· Single use"
        case "苏州河夜航 · 自定义日期": en = "Suzhou Creek night cruise · custom dates"
        default: en = "\(topic.name.en)· \(recur.copy.en)"
        }
        return CheinCopy(zh: zh, en: en)
    }

    private func rosterHeading(_ total: Int) -> CheinCopy {
        if total == 4 {
            return CheinCopy(zh: "本场名册 · 4 人", en: "This session's roster· 4 人")
        }
        return CheinCopy(zh: "本场名册 · \(total) 人", en: "This session's roster· \(total) 人")
    }

    private func chipText(_ key: String, _ label: CheinCopy, _ n: Int) -> String {
        switch (key, n) {
        case ("registered", 3): return CheinCopy(zh: "已报名 3", en: "Signed up 3").text(lang)
        case ("waitlist", 2): return CheinCopy(zh: "候补 2", en: "Waitlist 2").text(lang)
        case ("arrived", 1): return CheinCopy(zh: "已到场 1", en: "Arrived 1").text(lang)
        default: return n > 0 ? "\(label.text(lang)) \(n)" : label.text(lang)
        }
    }

    private func occurrenceToast(_ occ: Occurrence) -> CheinCopy {
        switch occ.when.zh {
        case "12月6日 周六 19:30":
            return CheinCopy(zh: "12月6日 周六 19:30 · 已锁定", en: "Dec 6 Sat 19:30· Locked")
        case "12月13日 周六 19:30":
            return CheinCopy(zh: "12月13日 周六 19:30 · 可编辑", en: "Dec 13 Sat 19:30· Editable")
        case "12月20日 周六 19:30":
            return CheinCopy(zh: "12月20日 周六 19:30 · 可编辑", en: "Dec 20 Sat 19:30· Editable")
        case "11月29日 周六 19:30":
            return CheinCopy(zh: "11月29日 周六 19:30 · 本场已取消", en: "Nov 29 Sat 19:30· This session canceled")
        case "12月14日 周日 20:00":
            return CheinCopy(zh: "12月14日 周日 20:00 · 可编辑", en: "Dec 14 Sun 20:00· Editable")
        default:
            return CheinCopy(zh: "\(occ.when.zh) · \(occ.badge.zh)", en: "\(occ.when.en)· \(occ.badge.en)")
        }
    }

    private func phoneTitle(_ person: Person) -> CheinCopy {
        switch person.name.zh {
        case "林夏": return CheinCopy(zh: "联系 林夏", en: "Contact Lin Xia")
        case "阿柚": return CheinCopy(zh: "联系 阿柚", en: "Contact Ayou")
        case "小鹿": return CheinCopy(zh: "联系 小鹿", en: "Contact Xiao Lu")
        default: return CheinCopy(zh: "联系 \(person.name.zh)", en: "Contact \(person.name.en)")
        }
    }

    private func dialLabel(_ person: Person) -> CheinCopy {
        switch person.phone.zh {
        case "138****5621": return CheinCopy(zh: "呼叫 138****5621", en: "Call 138****5621")
        case "139****0218": return CheinCopy(zh: "呼叫 139****0218", en: "Call 139****0218")
        case "186****3321": return CheinCopy(zh: "呼叫 186****3321", en: "Call 186****3321")
        default: return CheinCopy(zh: "呼叫 \(person.phone.zh)", en: "Call \(person.phone.en)")
        }
    }

    private func callLabel(_ person: Person) -> CheinCopy {
        switch person.name.zh {
        case "林夏": return CheinCopy(zh: "拨打 林夏 的电话", en: "Call Lin Xia")
        case "阿柚": return CheinCopy(zh: "拨打 阿柚 的电话", en: "Call Ayou ’s phone")
        case "小鹿": return CheinCopy(zh: "拨打 小鹿 的电话", en: "Call Xiao Lu ’s phone")
        default: return CheinCopy(zh: "拨打 \(person.name.zh) 的电话", en: "Call \(person.name.en) ’s phone")
        }
    }

    private func beginEdit(_ item: Series) {
        editingID = item.id
        topicIndex = item.id == "s2" ? 1 : 0
        recur = item.id == "s2" ? .custom : .weekly
        mode = "editing"
        office.report(CheinCopy(zh: "已载入系列，修改只影响明天及之后的场次", en: "Series loaded; edits only affect tomorrow's and later sessions"), .success)
    }

    private func beginMark(_ person: Person) {
        guard markingID == nil, mode != "cancelled" else { return }
        markingID = person.id
    }

    private func markToast(_ name: CheinCopy, arrived: Bool) -> CheinCopy {
        if arrived {
            switch name.zh {
            case "林夏": return CheinCopy(zh: "已标记 林夏 到场", en: "Marked Lin Xia On site")
            case "阿柚": return CheinCopy(zh: "已标记 阿柚 到场", en: "Marked Ayou On site")
            case "周一一": return CheinCopy(zh: "已标记 周一一 到场", en: "Marked Mon Mon On site")
            default: return CheinCopy(zh: "已标记 \(name.zh) 到场", en: "Marked \(name.en) On site")
            }
        }
        switch name.zh {
        case "小鹿": return CheinCopy(zh: "已更正 小鹿 为未到", en: "Corrected Xiao Lu Marked as not arrived")
        default: return CheinCopy(zh: "已更正 \(name.zh) 为未到", en: "Corrected \(name.en) Marked as not arrived")
        }
    }

    private func applyMark(_ id: Int) {
        let from = tab
        let to = from == "arrived" ? "noShow" : "arrived"
        guard var source = roster[from], let index = source.firstIndex(where: { $0.id == id }) else { return }
        let moved = source.remove(at: index)
        roster[from] = source
        var dest = roster[to] ?? []
        dest.insert(moved, at: 0)
        roster[to] = dest
        office.report(markToast(moved.name, arrived: to == "arrived"), .success)
    }

    private var recurSegment: some View {
        HStack(spacing: 0) {
            ForEach(Recur.allCases, id: \.rawValue) { item in
                Button {
                    recur = item
                } label: {
                    Text(item.copy.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(recur == item ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.xsSpace)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background {
                            if recur == item {
                                Capsule().fill(CheinColor.primaryFill)
                            }
                        }
                }
                .buttonStyle(ClubPressStyle())
                .accessibilityAddTraits(recur == item ? .isSelected : [])
            }
        }
        .padding(CheinRadius.xs)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.glass, value: recur)
        .cheinHaptic(.selection, trigger: recur)
    }

    private func sessionWhen(_ iso: String, _ clock: String) -> CheinCopy {
        let parts = iso.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]), (1...12).contains(month) else {
            return CheinCopy(zh: "\(iso) \(clock)", en: "\(iso) \(clock)")
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月\(day)日 \(clock)", en: "\(months[month - 1]) \(day) \(clock)")
    }

    private func submit(create: Bool) {
        if let missing = formMissing {
            office.report(missing, .warning)
            return
        }
        submitting = true
        _ = create
    }

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .topic:
            OfficeSheet(title: CheinCopy(zh: "主题", en: "Themes"), onClose: { sheet = nil }) {
                ForEach(Array(topics.enumerated()), id: \.offset) { index, topic in
                    choiceRow(title: topic.label.text(lang), subtitle: topic.facts.text(lang), selected: index == topicIndex) {
                        topicIndex = index
                        sheet = nil
                    }
                }
            }
        case .lead:
            OfficeSheet(title: CheinCopy(zh: "默认负责人", en: "Default owner"), onClose: { sheet = nil }) {
                ForEach(Array(leads.enumerated()), id: \.offset) { index, item in
                    choiceRow(title: item.text(lang), selected: index == lead) {
                        lead = index
                        sheet = nil
                    }
                }
            }
        case .date:
            OfficeSheet(title: CheinCopy(zh: "选择日期", en: "Choose a date"), onClose: { sheet = nil }) {
                OpsWheel(items: dates, selection: $draftDate)
                CheinButton(CheinCopy(zh: "确定", en: "OK").text(lang)) {
                    if pickIndex < 0 {
                        startDate = draftDate
                    } else if customDates.indices.contains(pickIndex) {
                        customDates[pickIndex] = draftDate
                    }
                    sheet = nil
                }
            }
        case .time:
            OfficeSheet(title: CheinCopy(zh: "集合时刻", en: "Meetup time"), onClose: { sheet = nil }) {
                let hours = (0..<24).map { String(format: "%02d", $0) }
                let minutes = stride(from: 0, through: 55, by: 5).map { String(format: "%02d", $0) }
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    OpsWheel(items: hours, selection: $draftHour)
                    OpsWheel(items: minutes, selection: $draftMinute)
                }
                CheinButton(CheinCopy(zh: "确定", en: "OK").text(lang)) {
                    time = "\(draftHour):\(draftMinute)"
                    sheet = nil
                }
            }
        case .cancel:
            OfficeSheet(
                title: CheinCopy(zh: "确认取消本场？", en: "Cancel this session?"),
                isComplete: cancelReady,
                missing: CheinCopy(zh: "取消原因 2–255 字必填", en: "Cancellation reason required, 2–255 characters"),
                showsConfirm: true,
                onConfirm: confirmCancel,
                onClose: { sheet = nil }
            ) {
                OfficeText(copy: CheinCopy(zh: "会下架本场、处理退款并终止候补。已核销的部分不退。", en: "This unpublishes the session, processes refunds and ends the waitlist. Redeemed portions aren't refunded."), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                TextField(CheinCopy(zh: "取消原因（2–255 字，会随通知发给已报名的人）", en: "Cancellation reason (2–255 characters, sent with the notice to people who signed up)").text(lang), text: $cancelReason, axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityLabel(Text(CheinCopy(zh: "取消原因", en: "Cancellation reason").text(lang)))
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "再想想", en: "Not now").text(lang), kind: .secondary) { sheet = nil }
                    OfficeDangerButton(title: CheinCopy(zh: "取消本场", en: "Cancel this session").text(lang), action: confirmCancel)
                }
            }
        }
    }

    private var cancelReady: Bool {
        cancelReason.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    private func confirmCancel() {
        guard cancelReady else {
            office.report(CheinCopy(zh: "取消原因 2–255 字必填", en: "Cancellation reason required, 2–255 characters"), .warning)
            return
        }
        sheet = nil
        office.report(CheinCopy(zh: "正在提交取消…", en: "Submitting cancellation…"), .success)
        cancelling = true
    }
}

private struct OpsWheel: View {
    let items: [String]
    @Binding var selection: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(items, id: \.self) { item in
                        Button {
                            selection = item
                        } label: {
                            Text(item)
                                .font(.chein(.title3, weight: selection == item ? .semibold : .regular))
                                .foregroundStyle(selection == item ? CheinColor.textPrimary : CheinColor.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(selection == item ? CheinColor.secondaryFill : CheinColor.ground.opacity(0), in: CheinRadius.continuous(CheinRadius.xs))
                        }
                        .buttonStyle(ClubPressStyle())
                        .id(item)
                    }
                }
            }
            .frame(maxHeight: CheinSpace.rowHeight * 3 + CheinSpace.side)
            .onAppear {
                proxy.scrollTo(selection, anchor: .center)
            }
            .onChange(of: selection) { _, new in
                withAnimation(CheinMotion.glass) {
                    proxy.scrollTo(new, anchor: .center)
                }
            }
        }
        .cheinHaptic(.selection, trigger: selection)
    }
}

#Preview("club-event-ops") {
    OfficeStateGallery(states: ["normal", "hub", "editing", "cancelled", "cancel-failed", "roster-error", "series-error", "topics-error", "empty", "loading", "error", "offline", "no-permission", "missing-param"]) {
        EventOpsScreen(state: $0)
    }
}
