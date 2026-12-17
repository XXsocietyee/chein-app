import CheinRoute
import SwiftUI
import CheinAssets
import CheinDesign

// Prototype: proto/pages/topic-template/topic.js · topic-merchant-apply (maErrors, maCal, maPics, sheets poi/cal/time,
// actions ma-poi / ma-slot / ma-day / ma-range-ok / ma-add / ma-del / ma-submit).

fileprivate enum L18TpmApplySheet: String, Identifiable {
    case poi, cal, time
    var id: String { rawValue }
}

fileprivate struct L18TpmPhoto: Identifiable, Equatable {
    var id: Int
    /// Picked from the prototype's `PHOTO_POOL` by how many photos were already there.
    var path: String
}

struct TopicMerchantApplyScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var live: String
    @State private var place: Int?
    @State private var rule = ""
    @State private var photos: [L18TpmPhoto] = []
    @State private var photoSeed = 0
    @State private var startDay: Int?
    @State private var endDay: Int?
    @State private var slot: Int?
    @State private var limit = ""
    @State private var touched = false
    @State private var toast: L18TpmToastItem?
    @State private var opened: String?
    @State private var sheet: L18TpmApplySheet?
    @State private var calA: Int?
    @State private var calB: Int?
    @State private var editing: Bool
    @State private var removedIndex: Int?
    @State private var removedPhoto: L18TpmPhoto?
    @State private var deleteTick = 0
    @State private var pickTick = 0
    @State private var doneTick = 0
    @State private var pastTitle = false
    @State private var checkShown = false
    @State private var pushed: L18Route?

    /// `PHOTO_POOL` in topic.js.
    private static let photoPool: [String] = [
        "topic-template/covers/topic-fe-tea.jpg",
        "topic-template/covers/topic-fe-craft.jpg",
        "topic-template/covers/topic-fe-coffee.jpg",
        "topic-template/covers/topic-fe-style.jpg",
        "topic-template/covers/topic-old-movie.jpg"
    ]

    private static let places: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road")),
        (CheinCopy(zh: "音乐厅南广场", en: "Concert hall south plaza"), CheinCopy(zh: "延安东路 523 号南侧", en: "South side of 523 Yan'an East Road")),
        (CheinCopy(zh: "大世界茶室", en: "Great World tea room"), CheinCopy(zh: "西藏南路 1 号 2 楼", en: "1 Xizang South Road, 2nd floor"))
    ]

    private static let slots: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "全天", en: "All day"), CheinCopy(zh: "营业时间内均可接待", en: "Available throughout business hours")),
        (CheinCopy(zh: "10:00 至 18:00", en: "10:00 to 18:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window")),
        (CheinCopy(zh: "14:00 至 22:00", en: "14:00 to 22:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window")),
        (CheinCopy(zh: "18:00 至 23:00", en: "18:00 to 23:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window"))
    ]

    private static let topicTitle = CheinCopy(zh: "老建筑年份线索", en: "Old Building Date Hunt")
    private static let chapterTitle = CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished clock tower")
    private static let node = CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall")

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        let edit = L18TpmApplyEdit.requested
        _editing = State(initialValue: edit)
        if edit { L18TpmApplyEdit.requested = false }
    }

    // MARK: validation (maErrors)

    private func problem(_ key: String) -> CheinCopy? {
        switch key {
        case "address":
            return place == nil ? CheinCopy(zh: "请选择承接地点", en: "Choose a hosting location") : nil
        case "rule":
            return rule.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? CheinCopy(zh: "请填写承接说明", en: "Enter a hosting note") : nil
        case "pic":
            return photos.isEmpty ? CheinCopy(zh: "请上传至少 1 张现场照片", en: "Upload at least 1 on-site photo") : nil
        default:
            return startDay == nil || endDay == nil ? CheinCopy(zh: "请选择可配合日期", en: "Choose your available dates") : nil
        }
    }

    private var firstProblem: CheinCopy? {
        ["address", "rule", "pic", "range"].lazy.compactMap { problem($0) }.first
    }

    private func shown(_ key: String) -> CheinCopy? { touched ? problem(key) : nil }

    private var busy: Bool { live == "submitting" }
    private var isForm: Bool { live == "normal" || live == "submitting" }

    private var navTitle: CheinCopy {
        switch live {
        case "success": CheinCopy(zh: "提交成功", en: "Submitted")
        case "review": CheinCopy(zh: "修改已保存", en: "Changes saved")
        default: editing ? CheinCopy(zh: "修改报名", en: "Edit sign-up") : CheinCopy(zh: "商家报名", en: "Merchant sign-up")
        }
    }

    private var submitTitle: CheinCopy {
        editing ? CheinCopy(zh: "保存修改", en: "Save changes") : CheinCopy(zh: "提交报名", en: "Submit sign-up")
    }

    var body: some View {
        ZStack(alignment: .top) {
            CheinAmbientGround().ignoresSafeArea()
            VStack(spacing: 0) {
                L18TpmNav(title: pastTitle ? navTitle : nil, solid: pastTitle, onBack: goBack)
                    .padding(.top, -6)
                content
            }
        }
        .l18Stage(item: $sheet, kind: { _ in .fitted }) { sheetBody($0) }
        .l18TpmToast($toast, bottom: isForm ? CheinSpace.cta + CheinSpace.sectionTop : CheinSpace.sectionTop, onUndo: undoDelete)
        .l18SwipeBack(enabled: sheet == nil && pushed == nil) { goBack() }
        .onChange(of: state) { _, next in
            withAnimation(CheinMotion.pop) { live = next }
            if L18TpmApplyEdit.requested {
                editing = true
                L18TpmApplyEdit.requested = false
            }
        }
        .onChange(of: live) { _, next in
            if next != "success" && next != "review" { checkShown = false }
        }
        .onChange(of: rule) { _, next in
            if next.count > 500 { rule = String(next.prefix(500)) }
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            guard !Task.isCancelled, live == "submitting" else { return }
            withAnimation(CheinMotion.pop) { live = editing ? "review" : "success" }
            doneTick += 1
        }
        .cheinHaptic(.success, trigger: doneTick)
        .cheinHaptic(.medium, trigger: deleteTick)
        .cheinHaptic(.selection, trigger: pickTick)
        .accessibilityIdentifier(opened ?? "topic-merchant-apply")
        .task {
            // Live: the page's own gate (L18MerchantGate) instead of the sample topic.
            guard state == "normal", CheinData.resolve(L18PublishData.self) != nil else { return }
            live = "loading"
            if let next = await L18MerchantGate.liveState(page: "topic-merchant-apply", initial: state) { live = next }
        }
        .l18Push($pushed)
    }

    private var pageTitle: some View {
        L18Label(copy: navTitle, style: .largeTitle, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
            .accessibilityAddTraits(.isHeader)
            .onGeometryChange(for: Bool.self) { proxy in
                proxy.frame(in: .scrollView).maxY < 0
            } action: { pastTitle = $0 }
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch live {
        case "success", "review":
            success
                .transition(.l18TpmInsert)
        case "loading", "error", "signed-out", "missing-param", "not-merchant":
            ScrollView {
                pageTitle
                stateContent
                    .padding(.top, live == "loading" ? 0 : -(CheinSpace.sectionTop + CheinRadius.s))
            }
            .scrollDisabled(live == "loading")
        default:
            form
        }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch live {
        case "loading":
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<4, id: \.self) { _ in
                    L18TpmSkeletonBlock(height: CheinSpace.rowHeight * 1.5, radius: CheinRadius.m)
                }
            }
            .padding(CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CheinCopy(zh: "报名信息加载中", en: "Loading sign-up info").text(lang))
        case "error":
            L18TpmStateBox(
                icon: "exclamationmark.triangle",
                title: CheinCopy(zh: "报名信息加载失败", en: "Couldn't load sign-up info"),
                detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                action: L18Copy.retry,
                busyRetry: true,
                onAction: { withAnimation(CheinMotion.pop) { live = "normal" } }
            )
        case "signed-out":
            L18TpmStateBox(
                icon: "person",
                title: CheinCopy(zh: "登录后填写报名", en: "Log in to fill out sign-up"),
                detail: CheinCopy(zh: "登录商家账号后即可报名承接章节", en: "Log in with a merchant account to sign up to host chapters"),
                action: L18TpmCopy.login,
                onAction: { open("login") }
            )
        case "missing-param":
            L18TpmStateBox(
                icon: "info.circle",
                title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                detail: CheinCopy(zh: "缺少承接章节参数", en: "Host chapter parameter is missing"),
                action: L18TpmCopy.back,
                onAction: { goBack() }
            )
        case "not-merchant":
            L18TpmStateBox(
                icon: "storefront",
                title: CheinCopy(zh: "当前身份不能提交商家报名", en: "Your current role can't submit merchant sign-ups"),
                detail: CheinCopy(zh: "成为城瘾商家后，才能承接主题章节、接待玩家到店", en: "Only Chein merchants can take theme chapters and host players in store"),
                action: CheinCopy(zh: "了解成为商家", en: "Learn about becoming a merchant"),
                secondary: L18TpmCopy.back,
                onAction: {
                    open("merchant-intro")
                },
                onSecondary: { goBack() }
            )
        default:
            EmptyView()
        }
    }

    private var success: some View {
        let edit = live == "review"
        return ScrollView {
            pageTitle
            VStack(spacing: CheinRadius.s - 2) {
                ZStack {
                    Circle().fill(CheinColor.success.opacity(0.16))
                    Image(systemName: "checkmark")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.success)
                }
                .frame(width: CheinSpace.rowHeight + CheinRadius.s + 2, height: CheinSpace.rowHeight + CheinRadius.s + 2)
                .scaleEffect(checkShown ? 1 : 0.6)
                .opacity(checkShown ? 1 : 0)
                .accessibilityHidden(true)
                L18Label(copy: edit ? CheinCopy(zh: "修改已保存", en: "Changes saved") : CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), style: .title2, weight: .bold, align: .center)
                L18Label(copy: edit ? CheinCopy(zh: "已重新提交审核", en: "Resubmitted for review") : CheinCopy(zh: "主理人确认后生效，预计 1–3 天", en: "Takes effect after the club manager confirms, usually 1–3 days"), style: .subhead, color: CheinColor.textSecondary, align: .center)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L18Label(copy: Self.topicTitle, style: .body, weight: .semibold)
                    L18TpmWrap(spacing: CheinRadius.s - 2) {
                        L18Label(copy: Self.chapterTitle, style: .footnote, color: CheinColor.textTertiary)
                        L18Label(copy: Self.node, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.top, CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.top, CheinSpace.rowHeight - 2)
            .padding(.bottom, CheinSpace.side + 4)
            .accessibilityElement(children: .combine)
            VStack(spacing: CheinRadius.s) {
                CheinButton(CheinCopy(zh: "查看承接进度", en: "View hosting progress").text(lang)) {
                    open("topic-merchant-info")
                }
                if edit {
                    CheinButton(CheinCopy(zh: "返回商家首页", en: "Back to merchant home").text(lang), kind: .secondary) {
                        open("my-projects")
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            withAnimation(CheinMotion.pop) { checkShown = true }
        }
    }

    // MARK: form

    private var form: some View {
        ScrollView {
            pageTitle
            VStack(alignment: .leading, spacing: 0) {
                target
                    .padding(.top, CheinRadius.xs / 2)
                    .padding(.bottom, CheinRadius.s)
                groupTitle(CheinCopy(zh: "你的门店", en: "Your store"), top: CheinRadius.xs / 2)
                shopCard
                    .padding(.bottom, CheinRadius.s)
                card {
                    pickRow(
                        CheinCopy(zh: "承接地点", en: "Taker location"),
                        value: place.map { Self.places[$0].0 },
                        placeholder: CheinCopy(zh: "点击选择承接地点", en: "Tap to choose a hosting location"),
                        error: shown("address"),
                        required: true,
                        icon: "chevron.right",
                        top: false
                    ) { sheet = .poi }
                }
                card { ruleRow }
                card { photoRow }
                groupTitle(CheinCopy(zh: "可配合的时间", en: "Times you're available"), top: CheinSpace.side + 2)
                card {
                    pickRow(
                        CheinCopy(zh: "可配合日期", en: "Available dates"),
                        value: dateValue,
                        placeholder: CheinCopy(zh: "点击选择日期区间", en: "Tap to choose a date range"),
                        error: shown("range"),
                        required: true,
                        icon: "calendar",
                        top: false
                    ) {
                        calA = startDay
                        calB = endDay
                        sheet = .cal
                    }
                    .accessibilityLabel(CheinCopy(zh: "选择可配合日期区间", en: "Choose an available date range").text(lang))
                    pickRow(
                        CheinCopy(zh: "每日可接待时段", en: "Daily capacity window"),
                        value: slot.map { Self.slots[$0].0 },
                        placeholder: CheinCopy(zh: "点击选择时段", en: "Tap to choose a time slot"),
                        error: nil,
                        optional: CheinCopy(zh: "选填", en: "Optional"),
                        icon: "chevron.right",
                        top: true
                    ) { sheet = .time }
                    rowShell(CheinCopy(zh: "限定人数", en: "Limited spots"), required: false, optional: nil, error: nil, top: true) {
                        TextField(CheinCopy(zh: "不填则不限", en: "Leave blank for no limit").text(lang), text: $limit)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum - CheinRadius.s)
                            .disabled(busy)
                            .accessibilityLabel(CheinCopy(zh: "限定人数", en: "Limited spots").text(lang))
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                    }
                }
            }
            .padding(.bottom, CheinSpace.side)
            .animation(CheinMotion.glass, value: touched)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            L18TpmBar {
                if busy {
                    L18TpmBusyPill(label: submitTitle)
                } else {
                    CheinButton(submitTitle.text(lang), haptic: firstProblem == nil ? .success : .warning) {
                        if let reason = firstProblem {
                            withAnimation(CheinMotion.glass) { touched = true }
                            report(reason)
                        } else {
                            withAnimation(CheinMotion.glass) { live = "submitting" }
                        }
                    }
                    .accessibilityHint(Text(firstProblem?.text(lang) ?? ""))
                }
            }
        }
    }

    private var target: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L18Label(copy: CheinCopy(zh: "承接标的", en: "Taker subject"), style: .caption, color: CheinColor.warning)
                .tracking(1)
            L18Label(copy: Self.node, style: .title3, weight: .bold)
            L18Label(copy: CheinCopy(zh: "\(Self.topicTitle.zh) · \(Self.chapterTitle.zh)", en: "\(Self.topicTitle.en) · \(Self.chapterTitle.en)"), style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(.vertical, CheinRadius.s + 2)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [CheinColor.warning.opacity(0.16), CheinColor.warning.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: CheinRadius.continuous(CheinRadius.m)
        )
        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.warning.opacity(0.3), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var shopCard: some View {
        Button {
            open("poi-detail", params: ["name": "大世界茶室"])
        } label: {
            HStack(spacing: CheinRadius.s) {
                CheinPicture("topic-template/covers/topic-fe-tea.jpg")
                    .frame(width: CheinSpace.rowHeight + 2, height: CheinSpace.rowHeight + 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18Label(copy: CheinCopy(zh: "营业时间 10:00–22:00", en: "Business hours 10:00–22:00"), style: .caption, color: CheinColor.textTertiary)
                    L18Label(copy: CheinCopy(zh: "大世界茶室", en: "Great World tea room"), style: .subhead)
                    L18Label(copy: CheinCopy(zh: "西藏南路 1 号 2 楼", en: "1 Xizang South Road, 2nd floor"), style: .caption, color: CheinColor.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CheinRadius.s)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .padding(.horizontal, CheinSpace.side)
    }

    private var ruleRow: some View {
        rowShell(CheinCopy(zh: "承接说明", en: "Taker notes"), required: true, optional: nil, error: shown("rule"), top: false) {
            TextField(
                CheinCopy(zh: "填写可用空间、接待安全条件、拍摄许可、现场可配置物料", en: "Enter available space, hosting safety conditions, filming permits, and on-site materials").text(lang),
                text: $rule,
                axis: .vertical
            )
            .font(.chein(.subhead))
            .foregroundStyle(shown("rule") == nil ? CheinColor.textPrimary : CheinColor.destructive)
            .lineLimit(4...12)
            .lineSpacing(CheinRadius.xs / 2)
            .disabled(busy)
            .accessibilityLabel(CheinCopy(zh: "承接说明", en: "Taker notes").text(lang))
            Text("\(rule.count)/500")
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .contentTransition(.numericText())
        }
    }

    private var photoRow: some View {
        rowShell(CheinCopy(zh: "承接图片", en: "Taker images"), required: true, optional: nil, error: shown("pic"), top: false) {
            if photos.isEmpty {
                Button(action: addPhoto) {
                    VStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "plus")
                            .font(.chein(.body, weight: .semibold))
                        L18Label(copy: CheinCopy(zh: "上传现场照片", en: "Upload on-site photos"), style: .footnote, align: .center)
                        L18Label(copy: CheinCopy(zh: "5:3 横图，1–9 张", en: "5:3 landscape, 1–9 photos"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinSpace.side + 4)
                    .overlay {
                        CheinRadius.continuous(CheinRadius.s)
                            .strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                    }
                    .contentShape(CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(L18PressStyle(scale: 0.98))
                .disabled(busy)
                .accessibilityLabel(CheinCopy(zh: "上传现场照片", en: "Upload on-site photos").text(lang))
                .transition(.opacity)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                        photoTile(photo, index: index)
                            .transition(.l18TpmInsert)
                    }
                    if photos.count < 9 {
                        Button(action: addPhoto) {
                            CheinRadius.continuous(CheinRadius.xs)
                                .fill(CheinColor.textPrimary.opacity(0.06))
                                .aspectRatio(5 / 3, contentMode: .fit)
                                .overlay {
                                    VStack(spacing: CheinRadius.xs / 4) {
                                        Image(systemName: "plus").font(.chein(.title3))
                                        L18Label(copy: CheinCopy(zh: "添加照片", en: "Add photo"), style: .caption, color: CheinColor.textSecondary, align: .center)
                                    }
                                    .foregroundStyle(CheinColor.textSecondary)
                                }
                                .contentShape(CheinRadius.continuous(CheinRadius.xs))
                        }
                        .buttonStyle(L18PressStyle(scale: 0.96))
                        .disabled(busy)
                        .accessibilityLabel(CheinCopy(zh: "添加场地照片", en: "Add venue photos").text(lang))
                    }
                }
            }
        }
        .animation(CheinMotion.pop, value: photos)
    }

    private func photoTile(_ photo: L18TpmPhoto, index: Int) -> some View {
        return ZStack(alignment: .topTrailing) {
            Color.clear
                .aspectRatio(5 / 3, contentMode: .fit)
                .overlay { CheinPicture(photo.path) }
                .clipShape(CheinRadius.continuous(CheinRadius.xs))
            Button {
                deletePhoto(photo)
            } label: {
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                    .background(CheinColor.ground.opacity(0.6), in: Circle())
                    .padding(CheinRadius.xs / 2 - 1)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle(scale: 0.88))
            .disabled(busy)
            .accessibilityLabel(Text(lang == .en ? "Delete venue photo \(index + 1)" : "删除场地照片 \(index + 1)"))
        }
    }

    private var dateValue: CheinCopy? {
        guard let startDay, let endDay else { return nil }
        let start = String(format: "2026-12-%02d", startDay)
        let end = String(format: "2026-12-%02d", endDay)
        return CheinCopy(zh: "\(start)  至  \(end)", en: "\(start)  to  \(end)")
    }

    // MARK: rows

    private func groupTitle(_ copy: CheinCopy, top: CGFloat) -> some View {
        L18Label(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.xs - 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func card<C: View>(@ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            inner()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private func rowShell<C: View>(_ title: CheinCopy, required: Bool, optional: CheinCopy?, error: CheinCopy?, top: Bool, @ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                if required {
                    L18Req(copy: title, style: .footnote)
                } else {
                    L18Label(copy: title, style: .footnote, color: CheinColor.textSecondary)
                }
                if let optional {
                    L18Label(copy: optional, style: .caption, color: CheinColor.textTertiary)
                }
            }
            inner()
            if let error {
                L18Label(copy: error, style: .caption, color: CheinColor.destructive)
                    .transition(.opacity.combined(with: .offset(y: -CheinRadius.xs / 2)))
            }
        }
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            if top { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
        }
    }

    private func pickRow(
        _ title: CheinCopy,
        value: CheinCopy?,
        placeholder: CheinCopy,
        error: CheinCopy?,
        required: Bool = false,
        optional: CheinCopy? = nil,
        icon: String,
        top: Bool,
        go: @escaping () -> Void
    ) -> some View {
        Button {
            go()
        } label: {
            rowShell(title, required: required, optional: optional, error: error, top: top) {
                HStack {
                    L18Label(
                        copy: value ?? placeholder,
                        style: .subhead,
                        color: error != nil ? CheinColor.destructive : (value == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
                    )
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: icon)
                        .font(.chein(icon == "calendar" ? .subhead : .caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CheinSpace.titleToContent)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .disabled(busy)
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ kind: L18TpmApplySheet) -> some View {
        switch kind {
        case .poi:
            sheetFrame(CheinCopy(zh: "选择承接地点", en: "Choose a hosting location")) {
                ForEach(Self.places.indices, id: \.self) { index in
                    // The prototype's poi list carries no check mark (only the time list does).
                    option(icon: "mappin", title: Self.places[index].0, sub: Self.places[index].1, on: false) {
                        pickTick += 1
                        place = index
                        sheet = nil
                    }
                }
            }
        case .time:
            sheetFrame(CheinCopy(zh: "可配合时间", en: "Available times")) {
                ForEach(Self.slots.indices, id: \.self) { index in
                    option(icon: "clock", title: Self.slots[index].0, sub: Self.slots[index].1, on: slot == index) {
                        pickTick += 1
                        slot = index
                        sheet = nil
                    }
                }
            }
        case .cal:
            sheetFrame(CheinCopy(zh: "选择可配合日期", en: "Choose available dates")) {
                calendar
            }
        }
    }

    private func sheetFrame<C: View>(_ title: CheinCopy, @ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L18SheetHeader(title: title, onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.s + 2)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                inner()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .l18Sheet(full: false)
    }

    private func option(icon: String, title: CheinCopy, sub: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: icon)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: sub, style: .caption, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if on {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, CheinRadius.s - 2)
            .padding(.horizontal, CheinRadius.xs)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var calSummary: CheinCopy {
        if let calA, let calB {
            return CheinCopy(zh: "12月\(calA)日 至 12月\(calB)日", en: "Dec \(calA) to Dec \(calB)")
        }
        if let calA {
            return CheinCopy(zh: "12月\(calA)日 起", en: "From Dec \(calA)")
        }
        return CheinCopy(zh: "先选开始日期", en: "Pick a start date first")
    }

    private var calendar: some View {
        let weeks = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
        let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs / 2), count: 7)
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack {
                L18Label(copy: CheinCopy(zh: "2026年12月", en: "December 2026"), style: .body, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: calSummary, style: .footnote, color: CheinColor.textTertiary, align: .trailing)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, CheinRadius.xs / 2)
            .padding(.bottom, CheinRadius.xs / 2)
            LazyVGrid(columns: columns, spacing: CheinRadius.xs / 2) {
                ForEach(weeks.indices, id: \.self) { index in
                    Text(weeks[index])
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinRadius.xs / 2)
                        .accessibilityHidden(true)
                }
                ForEach(0..<2, id: \.self) { _ in
                    Color.clear.frame(height: 1)
                }
                ForEach(1...31, id: \.self) { day in
                    dayCell(day)
                }
            }
            L18GateButton(
                title: CheinCopy(zh: "确定", en: "OK"),
                ready: calA != nil && calB != nil,
                missing: calA == nil ? CheinCopy(zh: "先选开始日期", en: "Pick a start date first") : CheinCopy(zh: "请选择结束日期", en: "Choose an end date"),
                action: {
                    startDay = calA
                    endDay = calB
                    sheet = nil
                },
                onMissing: { report($0) }
            )
            .padding(.top, CheinRadius.s + 2)
        }
        .animation(CheinMotion.glass, value: calA)
        .animation(CheinMotion.glass, value: calB)
    }

    private func dayCell(_ day: Int) -> some View {
        let disabled = day < 11
        let edge = day == calA || day == calB
        var inside = false
        if let calA, let calB { inside = day > calA && day < calB }
        return Button {
            tapDay(day)
        } label: {
            Text("\(day)")
                .font(.chein(.subhead, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(edge ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background {
                    if edge {
                        Capsule().fill(CheinColor.primaryFill)
                    } else if inside {
                        CheinRadius.continuous(CheinRadius.xs).fill(CheinColor.textPrimary.opacity(0.12))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle(scale: 0.9))
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .accessibilityLabel(Text(lang == .en ? "December \(day)" : "12月\(day)日"))
        .accessibilityAddTraits(edge ? .isSelected : [])
    }

    private func tapDay(_ day: Int) {
        pickTick += 1
        if calA == nil || calB != nil {
            calA = day
            calB = nil
        } else if let start = calA, day < start {
            calA = day
        } else {
            calB = day
        }
    }

    // MARK: actions

    private func addPhoto() {
        let next = L18TpmPhoto(id: photoSeed, path: Self.photoPool[photos.count % Self.photoPool.count])
        photoSeed += 1
        withAnimation(CheinMotion.pop) { photos.append(next) }
    }

    /// The prototype removes the tile straight away; here it slides out and the toast offers 4 s to undo.
    private func deletePhoto(_ photo: L18TpmPhoto) {
        guard let index = photos.firstIndex(of: photo) else { return }
        removedIndex = index
        removedPhoto = photo
        deleteTick += 1
        withAnimation(CheinMotion.glass) { _ = photos.remove(at: index) }
        toast = L18TpmToastItem(copy: CheinCopy(zh: "已删除场地照片 \(index + 1)", en: "Deleted venue photo \(index + 1)"), undo: true)
    }

    private func undoDelete() {
        guard let photo = removedPhoto, let index = removedIndex else { return }
        withAnimation(CheinMotion.pop) { photos.insert(photo, at: min(index, photos.count)) }
        removedPhoto = nil
        removedIndex = nil
    }

    private func goBack() {
        opened = "back"
        l18Leave(popAction, dismiss)
    }

    private func report(_ copy: CheinCopy) { toast = L18TpmToastItem(copy: copy) }

    /// Pushes the page the prototype wires with `data-push` (this lane's or another lane's).
    private func open(_ pageID: String, params: [String: String] = [:]) {
        opened = CheinLink.to(pageID)
        pushed = L18Route(pageID, params: params)
    }
}

#Preview("topic-merchant-info") {
    TopicMerchantInfoScreen(state: "normal")
}

#Preview("topic-merchant-apply") {
    TopicMerchantApplyScreen(state: "normal")
}
