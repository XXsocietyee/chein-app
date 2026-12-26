import CheinRoute
import PhotosUI
import SwiftUI
import CheinAssets
import CheinDesign

/// Merchant side, always light (OWNER-DECISIONS #12): `CheinColor` is the light merchant palette in this file.
private typealias CheinColor = L18TpmInk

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
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    @State private var live: String
    @State private var signInResume: String?
    /// The form as it opened (empty, or the registration being edited): leaving asks 放弃修改？ once it differs.
    @State private var baseline: String?
    @State private var askLeave = false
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
    /// Range ends keyed `yyyymmdd` (`L18TpmMonth`), so a live range may span months.
    @State private var calA: Int?
    @State private var calB: Int?
    /// The month the calendar sheet shows, and the first selectable day (prototype: 2026-12-11; live: today).
    @State private var calMonth: L18TpmMonth = .prototype
    @State private var calMin: Int = L18TpmMonth.prototypeMin
    @State private var calFirst: L18TpmMonth = .prototype
    @State private var calLive = false
    @State private var editing: Bool
    @State private var removedIndex: Int?
    @State private var removedPhoto: L18TpmPhoto?
    @State private var deleteTick = 0
    @State private var pickTick = 0
    @State private var doneTick = 0
    @State private var checkShown = false
    @State private var pushed: L18Route?
    /// Live: the topic / chapter / node this sign-up is for and the merchant's store (`l18MerchantApplyTarget`).
    @State private var liveTarget: L18MerchantApplyTarget?
    /// Live 修改报名: the registration being edited (`params.registrationId`); nil for a new sign-up.
    @State private var liveEditID: Int?
    @State private var photoPicking = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var photoUploading = false
    private let params: [String: String]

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

    init(state: String, params: [String: String] = [:]) {
        #if DEBUG
        // `@live` (host-states.txt): the signed-in app's own view with scripted answers.
        let start: (state: String, params: [String: String]) = L18LiveSample.install(pageID: "topic-merchant-apply", state: state, params: params) ?? (state, params)
        #else
        let start: (state: String, params: [String: String]) = (state, params)
        #endif
        self.state = start.state
        self.params = start.params
        _live = State(initialValue: start.state == "normal" && CheinData.resolve(L18PublishData.self) != nil ? "loading" : start.state)
        let edit = L18TpmApplyEdit.requested
        _editing = State(initialValue: edit)
        if edit { L18TpmApplyEdit.requested = false }
    }

    private var liveData: L18PublishData? { CheinData.resolve(L18PublishData.self) }

    private var topicTitleCopy: CheinCopy {
        guard let liveTarget else { return Self.topicTitle }
        return CheinCopy(zh: liveTarget.topicTitle, en: liveTarget.topicTitle)
    }

    private var chapterTitleCopy: CheinCopy {
        guard let liveTarget else { return Self.chapterTitle }
        return CheinCopy(zh: liveTarget.chapterTitle, en: liveTarget.chapterTitle)
    }

    private var nodeCopy: CheinCopy {
        guard let liveTarget else { return Self.node }
        let name: String = liveTarget.nodeName.isEmpty ? "本站" : liveTarget.nodeName
        return CheinCopy(zh: name, en: liveTarget.nodeName.isEmpty ? "This stop" : name)
    }

    /// 承接地点 choices: the live store + node address, or the prototype list.
    private var placeRows: [(CheinCopy, CheinCopy)] {
        guard let liveTarget else { return Self.places }
        return liveTarget.places.map { (CheinCopy(zh: $0.name, en: $0.name), CheinCopy(zh: $0.address, en: $0.address)) }
    }

    /// 可配合时间 rows → wire `cooperateDate` (`HH:mm-HH:mm`; 全天 sends nothing).
    private static let slotWire: [String] = ["", "10:00-18:00", "14:00-22:00", "18:00-23:00"]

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
            // 修改报名 keeps the registered dates (the server's; not editable here).
            return liveEditID == nil && (startDay == nil || endDay == nil) ? CheinCopy(zh: "请选择可配合日期", en: "Choose your available dates") : nil
        }
    }

    private var firstProblem: CheinCopy? {
        ["address", "rule", "pic", "range"].lazy.compactMap { problem($0) }.first
    }

    private func shown(_ key: String) -> CheinCopy? { touched ? problem(key) : nil }

    private var busy: Bool { live == "submitting" }
    private var isForm: Bool { live == "normal" || live == "submitting" }

    /// Place, note, photos, dates, slot and limit as one value.
    private var signature: String {
        let photoPaths: String = photos.map { (photo: L18TpmPhoto) -> String in photo.path }.joined(separator: ",")
        let parts: [String] = [String(place ?? -1), rule, photoPaths, String(startDay ?? -1), String(endDay ?? -1),
                               String(slot ?? -1), limit]
        return parts.joined(separator: "\u{1F}")
    }

    /// Something was entered and not sent: the back asks first and the edge swipe is off.
    private var dirty: Bool {
        guard isForm, let baseline else { return false }
        return signature != baseline
    }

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
            CheinColor.ground.ignoresSafeArea()
            content
        }
        .l18TpmNav(navTitle, large: true, onBack: goBack)
        // Typed work is never lost without a question: while the form differs from how it opened, the system back
        // gives way to one that asks 放弃修改？; an untouched form keeps the system back and the swipe.
        .navigationBarBackButtonHidden(dirty)
        .toolbar {
            if dirty && hasSystemBack {
                ToolbarItem(placement: .l18Lead) { CheinBackButton(action: goBack) }
            }
        }
        .cheinAlert(
            CheinCopy(zh: "放弃修改？", en: "Discard changes?").text(lang),
            isPresented: $askLeave,
            actions: [CheinPopupAction(CheinCopy(zh: "放弃", en: "Discard").text(lang), role: .destructive) { leave() }],
            cancel: CheinCopy(zh: "继续编辑", en: "Keep editing").text(lang)
        )
        .onAppear { if isForm && baseline == nil { baseline = signature } }
        .onChange(of: isForm) { _, now in if now && baseline == nil { baseline = signature } }
        .l18Stage(item: $sheet, kind: { _ in .fitted }) { sheetBody($0) }
        .l18TpmToast($toast, bottom: isForm ? CheinSpace.cta + CheinSpace.sectionTop : CheinSpace.sectionTop, onUndo: undoDelete)
        .l18SwipeGuard(sheet == nil && pushed == nil && !dirty)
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
        .cheinResumesAfterSignIn($signInResume) { next in
            live = next
            // Another account may have signed in: its own target is read (back from login nothing is read again).
            // A loaded 修改报名 form keeps what was typed; the server refuses another account's registration.
            if Self.readsAfterSignIn(state: state, live: liveData != nil, editing: editing, loaded: liveTarget != nil) {
                Task { @MainActor in await loadLive() }
            }
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            if let data = liveData, let liveTarget {
                await submitLive(data, target: liveTarget)
                return
            }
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
            // Live: the page's own gate (L18MerchantGate), then the sign-up target. Back from a pushed page (承接进度,
            // login) a loaded target is not read again: the form keeps what was typed, a sent sign-up stays sent.
            guard Self.readsOnAppear(state: state, live: liveData != nil, loaded: liveTarget != nil) else { return }
            await loadLive()
        }
        .l18Push($pushed)
        .photosPicker(isPresented: $photoPicking, selection: $photoItems, maxSelectionCount: max(1, 9 - photos.count), matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            photoItems = []
            Task { @MainActor in await uploadLivePhotos(items) }
        }
        .l18TpmMerchant()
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
                stateContent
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
            // Prototype r2: R.skeleton('list') under the 商家报名 large title.
            L18R2Skeleton(kind: .list)
        case "error":
            // Prototype r2: R.error() — 加载失败 / 检查网络后重试 / 重试.
            L18Cuv.error {
                if liveData != nil, state == "normal" {
                    Task { @MainActor in await loadLive() }
                } else {
                    withAnimation(CheinMotion.pop) { live = "normal" }
                }
            }
        case "signed-out":
            L18Cuv.signedOut { open("login") }
        case "missing-param":
            L18Cuv(
                icon: "link",
                title: CheinCopy(zh: "链接已失效", en: "This link no longer works"),
                button: CheinCopy(zh: "回到承接邀请", en: "Back to invitation")
            ) {
                // Back to this topic's invitation: the link's topic goes with it (no id: the page says so itself).
                let topicID: Int = L18MerchantGate.l18ID(params, "topicId", "topic", "id")
                open("topic-merchant-info", params: topicID > 0 ? ["topicId": String(topicID)] : [:])
            }
        case "not-merchant":
            L18Cuv(
                icon: "storefront.fill",
                title: CheinCopy(zh: "商家账号才能报名", en: "Merchant accounts only"),
                detail: CheinCopy(zh: "成为城瘾商家后可承接章节", en: "Become a merchant to host chapters"),
                button: CheinCopy(zh: "了解成为商家", en: "Become a merchant")
            ) { open("merchant-intro") }
        default:
            EmptyView()
        }
    }

    private var success: some View {
        let edit = live == "review"
        return ScrollView {
            VStack(spacing: CheinRadius.s - 2) {
                // r2 success: the 承 seal stamps in.
                CheinSeal("承", size: 72, rotation: -6)
                    .padding(.bottom, CheinRadius.xs)
                .scaleEffect(checkShown ? 1 : 0.6)
                .opacity(checkShown ? 1 : 0)
                .accessibilityHidden(true)
                L18TpmLabel(copy: edit ? CheinCopy(zh: "修改已保存", en: "Changes saved") : CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), style: .title2, weight: .bold, align: .center)
                L18TpmLabel(copy: edit ? CheinCopy(zh: "已重新提交审核", en: "Resubmitted for review") : CheinCopy(zh: "主理人确认后生效，预计 1–3 天", en: "Takes effect after the host confirms, usually 1–3 days"), style: .subhead, color: CheinColor.textSecondary, align: .center)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L18TpmLabel(copy: topicTitleCopy, style: .body, weight: .semibold)
                    L18TpmWrap(spacing: CheinRadius.s - 2) {
                        L18TpmLabel(copy: chapterTitleCopy, style: .footnote, color: CheinColor.textTertiary)
                        L18TpmLabel(copy: nodeCopy, style: .footnote, color: CheinColor.textTertiary)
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
                CheinCapsuleButton(CheinCopy(zh: "查看承接进度", en: "View hosting progress").text(lang)) {
                    if let liveTarget {
                        open("topic-merchant-info", params: ["topicId": String(liveTarget.topicID)])
                    } else {
                        open("topic-merchant-info")
                    }
                }
                if edit {
                    CheinCapsuleButton(CheinCopy(zh: "返回商家首页", en: "Back to merchant home").text(lang), kind: .secondary) {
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
            VStack(alignment: .leading, spacing: 0) {
                // r2 form: target + store as one group, then 承接内容 (地点 / 说明 / 照片) as one group.
                L18TpmGroup {
                    target
                    L18TpmRule(inset: CheinSpace.side + 40 + CheinRadius.s)
                    shopCard
                }
                .padding(.top, CheinRadius.xs / 2)
                groupTitle(CheinCopy(zh: "承接内容", en: "What you host"), top: CheinSpace.side + 2)
                card {
                    pickRow(
                        CheinCopy(zh: "承接地点", en: "Hosting place"),
                        value: place.flatMap { $0 < placeRows.count ? placeRows[$0].0 : nil },
                        placeholder: CheinCopy(zh: "选择", en: "Choose"),
                        error: shown("address"),
                        required: true,
                        icon: "chevron.right",
                        top: false,
                        inline: true
                    ) { sheet = .poi }
                    ruleRow
                    photoRow
                }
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
                        if liveEditID != nil {
                            report(CheinCopy(zh: "修改报名时不能更改日期，如需调整请联系主办方", en: "Dates can't be changed when editing. Contact the organizer to adjust them"))
                            return
                        }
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
            HStack {
                if busy {
                    L18TpmBusyPill(label: submitTitle)
                } else {
                    // Success plays only once the server has answered (`doneTick`); the tap itself is a plain press.
                    CheinCapsuleButton(submitTitle.text(lang), haptic: firstProblem == nil ? .medium : .warning) {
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
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs)
            .cheinBottomFade(overlapping: CheinRadius.s)
        }
    }

    /// r2 target row: the chapter's picture, the stop, then topic · chapter.
    private var target: some View {
        HStack(spacing: CheinRadius.s) {
            if liveTarget == nil {
                CheinPicture(TopicMerchantInfoScreen.chapterCover)
                    .frame(width: 40, height: 40)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs + 2))
                    .accessibilityHidden(true)
            } else {
                L18TpmRowIcon(system: "flag.fill")
            }
            VStack(alignment: .leading, spacing: 2) {
                L18TpmLabel(copy: nodeCopy, style: .body, weight: .semibold)
                L18TpmLabel(copy: L18MerchantLine.join(topicTitleCopy, chapterTitleCopy), style: .subhead, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight + 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var shopCard: some View {
        if let liveTarget {
            if let shop = liveTarget.shop {
                liveShopCard(shop, hours: liveTarget.shopHours, cover: liveTarget.shopCoverURL)
            } else {
                L18TpmLabel(copy: CheinCopy(zh: "还没有门店资料，可在商家中心补充", en: "No store profile yet. Add one in the merchant center."), style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            }
        } else {
            prototypeShopCard
        }
    }

    private func liveShopCard(_ shop: L18MerchantPlace, hours: String, cover: String) -> some View {
        shopRow(
            picture: cover,
            name: CheinCopy(zh: shop.name, en: shop.name),
            line: CheinCopy(
                zh: [shop.address, hours].filter { !$0.isEmpty }.joined(separator: " · "),
                en: [shop.address, hours].filter { !$0.isEmpty }.joined(separator: " · ")
            ),
            chevron: false
        )
    }

    private var prototypeShopCard: some View {
        Button {
            open("poi-detail", params: ["name": "大世界茶室"])
        } label: {
            shopRow(
                picture: "topic-template/covers/topic-fe-tea.jpg",
                name: CheinCopy(zh: "大世界茶室", en: "Great World tea room"),
                line: CheinCopy(zh: "西藏南路 1 号 2 楼 · 10:00–22:00", en: "1 Xizang South Rd, 2F · 10:00–22:00"),
                chevron: true
            )
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
    }

    /// r2 store row: picture, store name, address · hours.
    private func shopRow(picture: String, name: CheinCopy, line: CheinCopy, chevron: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            L18LivePicture(path: picture)
                .frame(width: 40, height: 40)
                .clipShape(CheinRadius.continuous(CheinRadius.xs + 2))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L18TpmLabel(copy: name, style: .body, weight: .semibold)
                L18TpmLabel(copy: line, style: .subhead, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight + 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var ruleRow: some View {
        rowShell(CheinCopy(zh: "承接说明", en: "Hosting notes"), required: true, optional: nil, error: shown("rule"), top: true) {
            TextField(
                CheinCopy(zh: "承接说明", en: "Hosting notes").text(lang),
                text: $rule,
                prompt: Text(CheinCopy(zh: "空间、安全条件、拍摄许可、物料", en: "Space, safety, filming permits, materials").text(lang))
                    .foregroundStyle(CheinColor.placeholder),
                axis: .vertical
            )
            .font(.chein(.body))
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
        rowShell(CheinCopy(zh: "现场照片", en: "On-site photos"), required: true, optional: nil, error: shown("pic"), top: true) {
            if photos.isEmpty {
                Button(action: addPhoto) {
                    VStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "plus")
                            .font(.chein(.body, weight: .semibold))
                        L18TpmLabel(copy: CheinCopy(zh: "上传现场照片", en: "Upload on-site photos"), style: .footnote, align: .center)
                        L18TpmLabel(copy: CheinCopy(zh: "5:3 横图，1–9 张", en: "5:3 landscape, 1–9 photos"), style: .caption, color: CheinColor.textTertiary, align: .center)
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
                                        L18TpmLabel(copy: CheinCopy(zh: "添加照片", en: "Add photo"), style: .caption, color: CheinColor.textSecondary, align: .center)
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
                .overlay { L18LivePicture(path: photo.path) }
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
        let start: String = L18TpmMonth.wire(startDay)
        let end: String = L18TpmMonth.wire(endDay)
        return CheinCopy(zh: "\(start)  至  \(end)", en: "\(start)  to  \(end)")
    }

    // MARK: rows

    private func groupTitle(_ copy: CheinCopy, top: CGFloat) -> some View {
        // 12-20 reference: group labels sit on the 16 pt margin in the secondary ink.
        L18TpmLabel(copy: copy, style: .footnote, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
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
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private func rowShell<C: View>(_ title: CheinCopy, required: Bool, optional: CheinCopy?, error: CheinCopy?, top: Bool, @ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs - 2) {
                if required {
                    L18TpmReq(copy: title, style: .body, weight: .medium, color: CheinColor.textPrimary)
                } else {
                    L18TpmLabel(copy: title, style: .body, weight: .medium)
                }
                if let optional {
                    L18TpmLabel(copy: optional, style: .caption, color: CheinColor.textTertiary)
                }
            }
            inner()
            if let error {
                L18TpmLabel(copy: error, style: .caption, color: CheinColor.destructive)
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
        inline: Bool = false,
        go: @escaping () -> Void
    ) -> some View {
        Button {
            go()
        } label: {
            if inline {
                inlinePick(title, value: value, placeholder: placeholder, error: error, required: required, top: top)
            } else {
                rowShell(title, required: required, optional: optional, error: error, top: top) {
                    HStack {
                        L18TpmLabel(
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
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .disabled(busy)
    }

    /// r2 `.r2a-fr` picker row: title left, value (or 选择) and a chevron right.
    private func inlinePick(_ title: CheinCopy, value: CheinCopy?, placeholder: CheinCopy, error: CheinCopy?, required: Bool, top: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            HStack(spacing: CheinRadius.xs) {
                if required {
                    L18TpmReq(copy: title, style: .body, weight: .medium, color: CheinColor.textPrimary)
                } else {
                    L18TpmLabel(copy: title, style: .body, weight: .medium)
                }
                Spacer(minLength: CheinSpace.side)
                L18TpmLabel(
                    copy: value ?? placeholder,
                    style: .body,
                    color: error != nil ? CheinColor.destructive : (value == nil ? CheinColor.textSecondary : CheinColor.textPrimary),
                    align: .trailing
                )
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            if let error {
                L18TpmLabel(copy: error, style: .caption, color: CheinColor.destructive)
                    .transition(.opacity)
            }
        }
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight - 2, alignment: .leading)
        .overlay(alignment: .top) {
            if top { L18TpmRule(inset: 0) }
        }
        .contentShape(Rectangle())
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ kind: L18TpmApplySheet) -> some View {
        switch kind {
        case .poi:
            sheetFrame(CheinCopy(zh: "选择承接地点", en: "Choose a hosting location")) {
                ForEach(placeRows.indices, id: \.self) { index in
                    // The prototype's poi list carries no check mark (only the time list does).
                    option(icon: "mappin", title: placeRows[index].0, sub: placeRows[index].1, on: false) {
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
            L18TpmSheetHeader(title: title, onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.s + 2)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                inner()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .l18Sheet(full: false)
        .l18TpmSheetGround()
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
                    L18TpmLabel(copy: title, style: .body, weight: .semibold)
                    L18TpmLabel(copy: sub, style: .caption, color: CheinColor.textTertiary)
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
            let a = L18TpmMonth.short(calA)
            let b = L18TpmMonth.short(calB)
            return CheinCopy(zh: "\(a.zh) 至 \(b.zh)", en: "\(a.en) to \(b.en)")
        }
        if let calA {
            let a = L18TpmMonth.short(calA)
            return CheinCopy(zh: "\(a.zh) 起", en: "From \(a.en)")
        }
        return CheinCopy(zh: "先选开始日期", en: "Pick a start date first")
    }

    private var calendar: some View {
        let weeks = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
        let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs / 2), count: 7)
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack {
                if calMonth != calFirst {
                    monthStep("chevron.left", -1)
                }
                L18TpmLabel(copy: CheinCopy(zh: calMonth.title.zh, en: calMonth.title.en), style: .body, weight: .semibold)
                if liveTarget != nil, calFirst.distance(to: calMonth) < L18TpmMonth.liveSpan {
                    monthStep("chevron.right", 1)
                }
                Spacer(minLength: CheinSpace.side)
                L18TpmLabel(copy: calSummary, style: .footnote, color: CheinColor.textTertiary, align: .trailing)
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
                ForEach(0..<calMonth.leading, id: \.self) { _ in
                    Color.clear.frame(height: 1)
                }
                ForEach(1...calMonth.count, id: \.self) { day in
                    dayCell(calMonth.key(day))
                }
            }
            L18TpmGateButton(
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

    /// Live: page the calendar one month (not before the current month, at most `liveSpan` ahead).
    private func monthStep(_ symbol: String, _ delta: Int) -> some View {
        Button {
            pickTick += 1
            withAnimation(CheinMotion.glass) { calMonth = calMonth.shifted(delta) }
        } label: {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle(scale: 0.9))
        .accessibilityLabel(Text(delta < 0 ? (lang == .en ? "Previous month" : "上个月") : (lang == .en ? "Next month" : "下个月")))
    }

    /// `day` is a `yyyymmdd` key (`L18TpmMonth.key`).
    private func dayCell(_ day: Int) -> some View {
        let disabled = day < calMin
        let label = L18TpmMonth.short(day)
        let edge = day == calA || day == calB
        var inside = false
        if let calA, let calB { inside = day > calA && day < calB }
        return Button {
            tapDay(day)
        } label: {
            Text("\(day % 100)")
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
        .accessibilityLabel(Text(lang == .en ? label.en : label.zh))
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
        if liveData != nil, liveTarget != nil {
            // Live: the real photo picker, then the merchant photo upload (MP chooseImage → uploadOSS).
            guard !photoUploading, photos.count < 9 else { return }
            photoPicking = true
            return
        }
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

    // MARK: live data (L18PublishData)

    private func loadLive() async {
        guard let data = liveData else { return }
        live = "loading"
        guard let gate = await L18MerchantGate.liveState(page: "topic-merchant-apply", initial: state, params: params) else { return }
        guard gate == "load" else {
            live = gate
            return
        }
        let registrationID: Int = L18MerchantGate.l18ID(params, "registrationId")
        if registrationID > 0 {
            await loadLiveEdit(data, registrationID: registrationID)
            return
        }
        let topicID: Int = L18MerchantGate.l18ID(params, "topicId", "topic", "id")
        let nodeID: Int = L18MerchantGate.l18ID(params, "nodeId", "node")
        let result: CheinLoad<L18MerchantApplyTarget> = await data.l18MerchantApplyTarget(topicID: topicID, nodeID: nodeID)
        switch result {
        case .loaded(let target):
            liveTarget = target
            // Live dates are real: the calendar opens on today's month and nothing before today is selectable.
            if !calLive {
                calLive = true
                calFirst = L18TpmMonth.current()
                calMonth = calFirst
                calMin = L18TpmMonth.todayKey()
                if let startDay, startDay < calMin { self.startDay = nil; endDay = nil }
            }
            if let place, place >= target.places.count { self.place = nil }
            // A sign-up without `registrationId` is always a new one (修改报名 goes through `loadLiveEdit`).
            editing = false
            liveEditID = nil
            withAnimation(CheinMotion.pop) { live = "normal" }
        case .empty:
            liveTarget = nil
            live = "missing-param"
        case .failed:
            liveTarget = nil
            live = "error"
        default:
            break
        }
    }

    /// 修改报名: the registration's own values become the form (place first, note, photos, limit, read-only dates).
    private func loadLiveEdit(_ data: L18PublishData, registrationID: Int) async {
        let result: CheinLoad<L18MerchantEditSeed> = await data.l18MerchantEditSeed(registrationID: registrationID)
        switch result {
        case .loaded(let seed):
            liveTarget = seed.target
            liveEditID = seed.registrationID
            editing = true
            calLive = true
            place = seed.target.places.isEmpty ? nil : 0
            rule = String(seed.note.prefix(500))
            var tiles: [L18TpmPhoto] = []
            for url in seed.photoURLs.prefix(9) {
                tiles.append(L18TpmPhoto(id: photoSeed, path: url))
                photoSeed += 1
            }
            photos = tiles
            limit = seed.limit
            startDay = L18TpmMonth.key(wire: seed.startDay)
            endDay = L18TpmMonth.key(wire: seed.endDay)
            withAnimation(CheinMotion.pop) { live = "normal" }
        case .empty:
            liveTarget = nil
            live = "missing-param"
        case .failed:
            liveTarget = nil
            live = "error"
        default:
            break
        }
    }

    /// Uploads the picked photos in order; each uploaded URL becomes a tile.
    private func uploadLivePhotos(_ items: [PhotosPickerItem]) async {
        guard let data = liveData, !photoUploading else { return }
        photoUploading = true
        var failed: Int = 0
        var message: String?
        for item in items {
            guard photos.count < 9 else { break }
            let raw: Data? = try? await item.loadTransferable(type: Data.self)
            guard let raw, !raw.isEmpty else {
                failed += 1
                continue
            }
            let result: L18CoverUploadResult = await data.l18UploadImage(raw, use: .merchantPhoto)
            switch result {
            case .uploaded(let url):
                let next = L18TpmPhoto(id: photoSeed, path: url)
                photoSeed += 1
                withAnimation(CheinMotion.pop) { photos.append(next) }
            case .signedOut:
                photoUploading = false
                signInResume = "normal"
                live = "signed-out"
                return
            case .failed(let text):
                failed += 1
                if message == nil { message = text }
            case .unavailable, .locked:
                failed += 1
            }
        }
        photoUploading = false
        if failed > 0 {
            report(L18Reason.words(message, else: CheinCopy(zh: "上传失败", en: "Upload failed")))
        } else {
            pickTick += 1
        }
    }

    private func submitLive(_ data: L18PublishData, target: L18MerchantApplyTarget) async {
        if let editID = liveEditID {
            await submitLiveEdit(data, target: target, registrationID: editID)
            return
        }
        guard let index = place, index < target.places.count, let startDay, let endDay else {
            live = "normal"
            return
        }
        let slotIndex: Int = slot ?? 0
        let draft = L18MerchantApplyDraft(
            topicID: target.topicID,
            nodeID: target.nodeID,
            place: target.places[index],
            note: rule.trimmingCharacters(in: .whitespacesAndNewlines),
            photoURLs: photos.map(\.path).filter { $0.hasPrefix("http") },
            startDay: L18TpmMonth.wire(startDay),
            endDay: L18TpmMonth.wire(endDay),
            cooperateDate: slotIndex < Self.slotWire.count ? Self.slotWire[slotIndex] : "",
            limit: limit.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let result: L18MerchantApplyResult = await data.l18SubmitMerchantApply(draft)
        guard live == "submitting" else { return }
        switch result {
        case .submitted:
            // The success screen says it; no server sentence on top.
            withAnimation(CheinMotion.pop) { live = "success" }
            doneTick += 1
        case .signedOut:
            signInResume = "normal"
            live = "signed-out"
        case .invalid(let message), .failed(let message):
            withAnimation(CheinMotion.pop) { live = "normal" }
            report(L18Reason.words(message, else: CheinCopy(zh: "报名没有提交成功，请稍后重试", en: "The sign-up didn't go through. Try again later")))
        case .unknown:
            withAnimation(CheinMotion.pop) { live = "normal" }
            report(CheinCopy(zh: "报名结果未确认，请稍后在承接进度里查看，不要重复提交", en: "The sign-up result isn't confirmed yet. Check hosting progress later instead of resubmitting"))
        }
    }

    /// 保存修改 → `l18SubmitMerchantEdit` (`.updateRegistration`); success shows the prototype's 审核中 (`review`) state.
    private func submitLiveEdit(_ data: L18PublishData, target: L18MerchantApplyTarget, registrationID: Int) async {
        guard let index = place, index < target.places.count else {
            live = "normal"
            return
        }
        let draft = L18MerchantApplyDraft(
            topicID: target.topicID,
            nodeID: target.nodeID,
            place: target.places[index],
            note: rule.trimmingCharacters(in: .whitespacesAndNewlines),
            photoURLs: photos.map(\.path).filter { $0.hasPrefix("http") },
            startDay: startDay.map { L18TpmMonth.wire($0) } ?? "",
            endDay: endDay.map { L18TpmMonth.wire($0) } ?? "",
            cooperateDate: "",
            limit: limit.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let result: L18MerchantApplyResult = await data.l18SubmitMerchantEdit(registrationID: registrationID, draft: draft)
        guard live == "submitting" else { return }
        switch result {
        case .submitted:
            withAnimation(CheinMotion.pop) { live = "review" }
            doneTick += 1
        case .signedOut:
            signInResume = "normal"
            live = "signed-out"
        case .invalid(let message), .failed(let message):
            withAnimation(CheinMotion.pop) { live = "normal" }
            report(L18Reason.words(message, else: CheinCopy(zh: "修改没有保存成功，请稍后重试", en: "The changes weren't saved. Try again later")))
        case .unknown:
            withAnimation(CheinMotion.pop) { live = "normal" }
            report(CheinCopy(zh: "修改结果未确认，请稍后在承接进度里查看，不要重复提交", en: "The result isn't confirmed yet. Check hosting progress later instead of resubmitting"))
        }
    }

    /// The page reads its gate and target when it first appears, and again only while none is loaded.
    static func readsOnAppear(state: String, live: Bool, loaded: Bool) -> Bool {
        state == "normal" && live && !loaded
    }

    /// After a sign-in the target is read again, except over a loaded 修改报名 form: that read replaces its fields.
    static func readsAfterSignIn(state: String, live: Bool, editing: Bool, loaded: Bool) -> Bool {
        state == "normal" && live && !(editing && loaded)
    }

    private func goBack() {
        if dirty {
            askLeave = true
            return
        }
        leave()
    }

    private func leave() {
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

/// `topic · chapter` with a missing side left out (never a leftover dot).
enum L18MerchantLine {
    static func join(_ a: CheinCopy, _ b: CheinCopy) -> CheinCopy {
        func line(_ parts: [String]) -> String {
            parts.map { (part: String) -> String in part.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { (part: String) -> Bool in !part.isEmpty }
                .joined(separator: " · ")
        }
        return CheinCopy(zh: line([a.zh, b.zh]), en: line([a.en, b.en]))
    }
}
