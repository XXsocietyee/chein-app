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
    }

    private enum ActiveSheet: String, Identifiable {
        case phone
        var id: String { rawValue }
    }

    @State private var mode: String
    @State private var editing: Bool
    @State private var tags: [CheinCopy]
    @State private var remark: String
    @State private var draftTags: [CheinCopy]
    @State private var draftRemark: String
    @State private var tagDraft = ""
    @State private var saveError = false
    @State private var saving = false
    @State private var sheet: ActiveSheet?
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    private let person: ClubCustomer
    private let records: [Record] = [
        Record(id: "1", day: "31", month: CheinCopy(zh: "8月", en: "Aug"), title: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), status: CheinCopy(zh: "已核销", en: "Redeemed"), tone: CheinColor.success),
        Record(id: "2", day: "12", month: CheinCopy(zh: "8月", en: "Aug"), title: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), status: CheinCopy(zh: "已退款", en: "Refunded"), tone: CheinColor.destructive),
        Record(id: "3", day: "28", month: CheinCopy(zh: "7月", en: "Jul"), title: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"), status: CheinCopy(zh: "待核销", en: "Awaiting redemption"), tone: CheinColor.warning)
    ]

    init(state: String, memberId: Int = 41) {
        let person = ClubFixtures.customer(memberId: memberId)
        self.person = person
        _mode = State(initialValue: state)
        let startEditing = state == "editing" || state == "save-failed"
        _editing = State(initialValue: startEditing)
        _tags = State(initialValue: person.tags)
        _remark = State(initialValue: person.remark.zh)
        _draftTags = State(initialValue: person.tags)
        _draftRemark = State(initialValue: person.remark.zh)
        _saveError = State(initialValue: state == "save-failed")
    }

    var body: some View {
        OfficePage(title: person.name, navTitle: CheinCopy(zh: "客户", en: "Customer")) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载客户详情", en: "Loading customer details"))
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "当前身份不能查看客户", en: "Your current role can't view customers"),
                    detail: CheinCopy(zh: "请联系主理人调整角色权限，或返回客户列表", en: "Contact the club manager to adjust role permissions, or go back to the customer list"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "refused":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "客户详情加载失败", en: "Couldn't load customer details"),
                    detail: CheinCopy(zh: "网络异常，稍后再试一次", en: "Network error. Try again in a bit"),
                    actionTitle: CheinCopy(zh: "重试加载", en: "Retry loading"),
                    action: { mode = "normal" }
                )
            default:
                bodyContent
            }
        }
        .sheet(item: $sheet) { _ in
            OfficeSheet(title: CheinCopy(zh: "联系 \(person.name.zh)", en: "Contact \(person.name.en)"), onClose: { sheet = nil }) {
                CheinButton(CheinCopy(zh: "呼叫 \(person.phone.zh)", en: "Call \(person.phone.en)").text(lang)) {
                    sheet = nil
                    office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                }
                CheinButton(CheinCopy(zh: "复制号码", en: "Copy number").text(lang), kind: .secondary) {
                    OfficePasteboard.copy(person.phone.zh)
                    sheet = nil
                    office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
                }
            }
            .officeFullSheet()
        }
        .task(id: saving) {
            guard saving else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, saving else { return }
            tags = draftTags
            remark = draftRemark.trimmingCharacters(in: .whitespacesAndNewlines)
            editing = false
            saveError = false
            saving = false
            mode = "normal"
            office.report(CheinCopy(zh: "已保存", en: "Saved"), .success)
        }
    }

    private var bodyContent: some View {
        let locked = mode == "no-amount"
        let shownRecords = mode == "no-records" ? [] : records
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                OfficeText(copy: person.name, style: .largeTitle, weight: .bold)
                Spacer(minLength: CheinSpace.side)
                OfficeMark(name: person.name.text(lang), diameter: CheinSpace.fieldHeight)
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeText(
                copy: CheinCopy(
                    zh: "最近互动 \(person.day.replacingOccurrences(of: "-", with: "月"))日" + (remark.isEmpty ? "" : " · \(remark)"),
                    en: "Recent interactions \(person.day)" + (remark.isEmpty ? "" : " · \(remark)")
                ),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                OfficeText(copy: CheinCopy(zh: "累计实付", en: "Total paid"), style: .caption, color: CheinColor.textTertiary)
                if locked {
                    OfficeText(copy: CheinCopy(zh: "无查看权限", en: "No view permission"), style: .title3, weight: .semibold, color: CheinColor.textTertiary)
                } else {
                    Text("¥1,280.00")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)

            HStack(spacing: CheinSpace.side) {
                OfficeText(copy: person.phone, style: .subhead, color: CheinColor.textSecondary)
                if person.showsCall {
                    OfficeIconButton(
                        systemName: "phone.fill",
                        label: CheinCopy(zh: "拨打 \(person.name.zh) 的电话", en: "Call \(person.name.en)"),
                        tint: CheinColor.success,
                        action: { sheet = .phone }
                    )
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            OfficeSection(CheinCopy(zh: "客户概览", en: "Customer overview"))
            HStack(spacing: CheinSpace.side) {
                OfficeStat(value: "\(person.verified)", label: CheinCopy(zh: "到店次数", en: "Store visits").text(lang))
                OfficeStat(value: "\(person.pending)", label: CheinCopy(zh: "待核销", en: "Awaiting redemption").text(lang))
                OfficeStat(value: "1", label: CheinCopy(zh: "已退款", en: "Refunded").text(lang))
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeSection(CheinCopy(zh: "参与记录", en: "Participation history"))
            if shownRecords.isEmpty {
                OfficeCard {
                    OfficeText(copy: CheinCopy(zh: "暂无参与记录", en: "No participation records yet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            } else {
                VStack(spacing: CheinSpace.side) {
                    ForEach(shownRecords) { record in
                        Button {
                            office.open(CheinLink.to("topic-detail"))
                        } label: {
                            HStack(alignment: .center, spacing: CheinSpace.side) {
                                VStack(spacing: CheinSpace.xsSpace) {
                                    Text(record.day)
                                        .font(.chein(.title2, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                    OfficeText(copy: record.month, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                                }
                                .frame(minWidth: CheinSpace.hit)
                                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                    OfficeText(copy: record.title, style: .subhead, weight: .medium)
                                    HStack(spacing: CheinSpace.xsSpace) {
                                        Text(record.status.text(lang))
                                            .font(.chein(.footnote))
                                            .foregroundStyle(record.tone)
                                        OfficeText(copy: CheinCopy(zh: "· 查看活动", en: "· View event"), style: .footnote, color: CheinColor.textTertiary)
                                    }
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "查看活动 \(record.title.zh)", en: "View event \(record.title.en)").text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }

            OfficeSection(editing ? CheinCopy(zh: "编辑标签与备注", en: "Edit tags and notes") : CheinCopy(zh: "标签与备注", en: "Tags and notes")) {
                if editing {
                    Button {
                        editing = false
                        saveError = false
                        draftTags = tags
                        draftRemark = remark
                    } label: {
                        OfficeText(copy: CheinCopy(zh: "取消", en: "Cancel"), style: .body, weight: .medium)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "取消编辑标签与备注", en: "Cancel editing tags and notes").text(lang)))
                }
            }

            if editing {
                editor
            } else {
                OfficeCard {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        if !tags.isEmpty {
                            tagWrap(tags, removable: false)
                        }
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            OfficeText(
                                copy: remark.isEmpty
                                    ? CheinCopy(zh: "还没有备注", en: "No notes yet")
                                    : CheinCopy(zh: "备注：\(remark)", en: "Note: \(remark)"),
                                style: .subhead,
                                color: remark.isEmpty ? CheinColor.textTertiary : CheinColor.textSecondary
                            )
                            Spacer(minLength: CheinSpace.side)
                            OfficeMiniButton(title: CheinCopy(zh: "编辑", en: "Edit").text(lang), prominent: false) {
                                draftTags = tags
                                draftRemark = remark
                                saveError = false
                                editing = true
                                mode = "editing"
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "编辑标签与备注", en: "Edit tags and notes").text(lang)))
                        }
                    }
                    .padding(CheinSpace.side)
                }
            }
        }
    }

    private var editor: some View {
        OfficeCard {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if !draftTags.isEmpty {
                    tagWrap(draftTags, removable: true)
                }
                HStack(spacing: CheinSpace.side) {
                    TextField(CheinCopy(zh: "加个标签，例如：常客", en: "Add a tag, e.g. Regular").text(lang), text: $tagDraft)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                        .accessibilityLabel(Text(CheinCopy(zh: "新标签", en: "New tag").text(lang)))
                    OfficeMiniButton(title: CheinCopy(zh: "添加", en: "Add").text(lang)) { addTag() }
                }
                TextField(
                    CheinCopy(zh: "备注：口味偏好、常带谁、下次要留意什么", en: "Note: taste preferences, who they usually bring, what to watch for next time").text(lang),
                    text: $draftRemark,
                    axis: .vertical
                )
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(CheinCopy(zh: "备注", en: "Note").text(lang)))
                OfficeText(
                    copy: CheinCopy(zh: "\(draftRemark.count)/200", en: "\(draftRemark.count)/200"),
                    style: .caption,
                    color: CheinColor.textTertiary,
                    alignment: .trailing
                )
                .frame(maxWidth: .infinity, alignment: .trailing)
                if saveError {
                    OfficeInlineError(
                        title: CheinCopy(zh: "标签与备注没保存成功", en: "Couldn't save tags and notes. Try again."),
                        detail: CheinCopy(zh: "标签与备注没保存成功，请重试", en: "Couldn't save tags and notes. Try again."),
                        actionTitle: CheinCopy(zh: "重试保存", en: "Retry saving"),
                        action: save
                    )
                }
                CheinButton(saving ? CheinCopy(zh: "正在保存…", en: "Saving…").text(lang) : CheinCopy(zh: "保存", en: "Save").text(lang), enabled: !saving, action: save)
            }
            .padding(CheinSpace.side)
        }
    }

    private func tagWrap(_ items: [CheinCopy], removable: Bool) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: CheinSpace.side) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, tag in
                if removable {
                    Button {
                        draftTags.remove(at: index)
                    } label: {
                        Text(tag.text(lang) + " ×")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "移除标签 \(tag.zh)", en: "Remove tag \(tag.en)").text(lang)))
                } else {
                    Text(tag.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
            }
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
        if !draftTags.contains(where: { $0.zh == value }) {
            draftTags.append(CheinCopy(zh: value, en: value))
        }
        tagDraft = ""
    }

    private func save() {
        if draftRemark.count > 200 {
            office.report(CheinCopy(zh: "备注最多 200 字", en: "Notes up to 200 characters"), .warning)
            return
        }
        saving = true
    }
}

#Preview("club-customer-detail") {
    OfficeStateGallery(states: ["normal", "no-amount", "no-records", "editing", "save-failed", "loading", "no-permission", "refused", "error"]) {
        CustomerDetailScreen(state: $0)
    }
}
