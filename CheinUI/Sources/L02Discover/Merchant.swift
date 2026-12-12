import SwiftUI
import CheinDesign

struct L02MerchantIntro: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var draft = L02MerchantDraft()
    @State private var mode = ""
    @State private var sheet: Sheet?
    @State private var dialog: Dialog?
    @State private var share = false

    private enum Sheet: String, Identifiable {
        case industry, hours, place, claim, license
        var id: String { rawValue }
    }

    private struct Dialog: Identifiable {
        let id = UUID()
        let title: CheinCopy
        let message: CheinCopy
        let confirm: CheinCopy
        let next: String
        var effect = ""
    }

    private var live: String { mode.isEmpty ? state : mode }
    private var step: Int {
        switch live {
        case "step1": return 1
        case "step2": return 2
        case "step3": return 3
        case "step4", "submitting", "failed": return 4
        default: return 0
        }
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    bar
                    content
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if let sheet { sheetView(sheet) }
            if let dialog {
                L02ConfirmCard(
                    title: dialog.title.text(lang),
                    message: dialog.message.text(lang),
                    confirm: dialog.confirm.text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    onConfirm: {
                        let effect = dialog.effect
                        let next = dialog.next
                        self.dialog = nil
                        if effect == "delete-license" {
                            draft.license = false
                            session.say(CheinCopy(zh: "已删除营业执照", en: "Business license removed"), lang)
                        } else if effect == "open-merchant" {
                            session.say(CheinCopy(zh: "正在打开商家端", en: "Opening the merchant app"), lang)
                        } else if next != live {
                            if next == "applied" { draft.fill() }
                            mode = next
                        }
                    },
                    onCancel: { self.dialog = nil }
                )
            }
            if share {
                L02SharePanel(onClose: { share = false }) { outcome in
                    share = false
                    session.say(outcome, lang)
                }
            }
        }
        .l02Screen()
        .onAppear {
            if mode.isEmpty { mode = state }
            draft.prepare(for: state)
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if live == "submitting" { mode = "success" }
        }
    }

    private var bar: some View {
        HStack {
            if live != "normal" {
                CheinBackButton {
                    if step > 1 { mode = "step\(step - 1)" } else { session.pop() }
                }
            }
            Spacer()
            if live == "normal" {
                L02IconButton(system: "square.and.arrow.up", label: L02Copy.share) { share = true }
            }
            if step > 0 {
                Text(CheinCopy(zh: "\(step) / 4", en: "\(step) / 4").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            L02Skeleton()
            L02Skeleton()
            Text(CheinCopy(zh: "正在确认申请资格", en: "Confirming request eligibility").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
        case "error":
            L02StateBox(
                title: CheinCopy(zh: "暂时无法确认申请状态", en: "Can't confirm request status right now").text(lang),
                detail: CheinCopy(zh: "网络没连上，检查后重新检查", en: "No connection. Check and try again").text(lang),
                action: { mode = "normal" },
                actionTitle: CheinCopy(zh: "重新检查", en: "Recheck").text(lang)
            )
        case "signed-out":
            L02StateBox(
                title: CheinCopy(zh: "登录后申请商家入驻", en: "Log in to apply as a merchant").text(lang),
                detail: CheinCopy(zh: "入驻后你的店会出现在附近玩家的地图和主题里", en: "Once you join, your shop appears on nearby players’ maps and in themes.").text(lang),
                action: { session.open("login") },
                actionTitle: L02Copy.login.text(lang)
            )
        case "normal":
            intro
        case "success":
            success
        case "applied", "rejected", "approved", "has-clubs":
            status
        default:
            wizard
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(L02MerchantCopy.industries.prefix(4)) { item in
                    Text(String(item.zh.prefix(1)))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.sealInk, in: Circle())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "把你的店\n放进玩家的路线里", en: "Put your shop\non players' routes").text(lang))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "开始入驻", en: "Get started").text(lang)) {
                draft.blank()
                mode = "step1"
            }
            .padding(.horizontal, CheinSpace.side)
            L02TextButton(title: CheinCopy(zh: "门店已在城瘾上线？认领已有门店", en: "Store already on Chein? Claim an existing store").text(lang)) {
                sheet = .claim
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var wizard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(CheinCopy(zh: "商家入驻", en: "Merchant sign-up").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(1...4, id: \.self) { index in
                    Capsule().fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(height: CheinRadius.xs)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            Text(L02MerchantCopy.heads[step - 1].text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            if step < 4 {
                Text(CheinCopy(zh: "标 * 的是必填", en: "Fields marked * are required").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
            }
            if step == 1 { step1 }
            if step == 2 { step2 }
            if step == 3 { step3 }
            if step == 4 { step4 }
            if live == "failed" {
                L02Banner(text: CheinCopy(zh: "申请暂未提交。网络中断，资料已保留，点「重新提交」再试一次。", en: "Application not submitted. Network lost. Your details are saved — tap Resubmit to try again.").text(lang))
            }
            if !draft.can(step), live != "submitting" {
                Text(CheinCopy(zh: "填完带 * 的项目就能继续", en: "Fill every required field to continue").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .padding(.horizontal, CheinSpace.side)
                CheinFormConfirm(isComplete: false, missing: draft.missing(step, lang)) {}
                    .frame(maxWidth: .infinity)
            } else if live != "submitting" {
                CheinButton(step == 4 ? (live == "failed" ? CheinCopy(zh: "重新提交", en: "Resubmit").text(lang) : CheinCopy(zh: "提交申请", en: "Submit request").text(lang)) : CheinCopy(zh: "继续", en: "Continue").text(lang)) {
                    mode = step == 4 ? "submitting" : "step\(step + 1)"
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                Text(CheinCopy(zh: "正在提交", en: "Submitting").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var step1: some View {
        VStack(spacing: CheinSpace.cardGap) {
            CheinField(CheinCopy(zh: "店铺名称 *", en: "Shop name *").text(lang), text: $draft.name)
            Button { sheet = .industry } label: {
                CheinRow(CheinCopy(zh: "行业类型 *", en: "Industry *").text(lang), value: draft.industryText(lang)) {}
            }
            .buttonStyle(.plain)
            CheinField(CheinCopy(zh: "联系电话 *", en: "Phone *").text(lang), text: $draft.phone)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var step2: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Button { sheet = .place } label: {
                CheinRow(CheinCopy(zh: "店铺地址 *", en: "Shop address *").text(lang), value: draft.address.isEmpty ? CheinCopy(zh: "点击选择位置", en: "Choose a location").text(lang) : draft.address) {}
            }
            .buttonStyle(.plain)
            Button { sheet = .hours } label: {
                CheinRow(CheinCopy(zh: "经营时间 *", en: "Opening hours *").text(lang), value: draft.hoursText(lang).isEmpty ? CheinCopy(zh: "点击设置营业日与时段", en: "Set days and hours").text(lang) : draft.hoursText(lang)) {}
            }
            .buttonStyle(.plain)
            CheinField(CheinCopy(zh: "店铺介绍", en: "Shop description").text(lang), text: $draft.desc)
            Text("\(draft.desc.count) / 200")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var step3: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(CheinCopy(zh: "营业执照 *", en: "Business license *").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
            Button { sheet = .license } label: {
                ZStack {
                    CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs, dash: [CheinSpace.cardGap]))
                    if draft.uploading {
                        Text(CheinCopy(zh: "正在上传", en: "Uploading").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    } else {
                        Image(systemName: draft.license ? "checkmark" : "plus")
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
            }
            .buttonStyle(.plain)
            .disabled(draft.uploading)
            Text(CheinCopy(zh: "请拍摄完整、清晰的营业执照正本或副本，信息需与店铺名称一致。", en: "Photograph the full license (original or copy). Details must match the shop name.").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            Text(CheinCopy(zh: "品牌形象图（选填）", en: "Brand photos (optional)").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(0..<draft.brandCount, id: \.self) { _ in
                    CheinColor.surface.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                }
                if draft.brandCount < 6 {
                    Button {
                        guard draft.brandCount < 6 else { return }
                        draft.uploading = true
                        Task {
                            try? await Task.sleep(nanoseconds: L02Timing.toast)
                            draft.brandCount += 1
                            draft.uploading = false
                            session.say(CheinCopy(zh: "已上传", en: "Uploaded"), lang)
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(CheinCopy(zh: "最多 6 张，会展示在你的据点页顶部。", en: "Up to 6 photos, shown at the top of your spot page.").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var step4: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            previewRow(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.name)
            previewRow(CheinCopy(zh: "行业类型", en: "Industry"), draft.industryText(lang))
            previewRow(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
            previewRow(CheinCopy(zh: "店铺地址", en: "Shop address"), draft.address)
            previewRow(CheinCopy(zh: "营业时间", en: "Hours"), draft.hoursText(lang))
            previewRow(CheinCopy(zh: "店铺介绍", en: "Shop description"), draft.desc)
            Text(CheinCopy(zh: "经营者实名", en: "Owner verification").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            CheinField(CheinCopy(zh: "真实姓名 *", en: "Real name *").text(lang), text: $draft.realName)
            CheinField(CheinCopy(zh: "身份证号 *", en: "ID number *").text(lang), text: $draft.idCard)
            Button {
                draft.consent.toggle()
            } label: {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Image(systemName: draft.consent ? "checkmark.circle.fill" : "circle")
                        .font(.chein(.title3))
                        .foregroundStyle(draft.consent ? CheinColor.accent : CheinColor.textSecondary)
                    Text(CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .multilineTextAlignment(.leading)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func previewRow(_ key: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Text(key.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinSpace.rowHeight, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var success: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "checkmark.circle.fill")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.success)
                .frame(maxWidth: .infinity)
            Text(CheinCopy(zh: "你的申请已提交", en: "Application submitted").text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity)
            Text(CheinCopy(zh: "资料初审一般 1–3 个工作日，结果会出现在通知中心", en: "First review takes 1–3 business days; results appear in Notifications").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            timeline([
                (CheinCopy(zh: "提交申请", en: "Submit request"), CheinCopy(zh: "已提交", en: "Submitted"), true),
                (CheinCopy(zh: "资料初审", en: "Initial review of info"), CheinCopy(zh: "审核团队审核中", en: "The team is reviewing"), false),
                (CheinCopy(zh: "资质核验", en: "Verification"), CheinCopy(zh: "等待上一步完成", en: "Waiting on the previous step"), false),
                (CheinCopy(zh: "审核结果", en: "Review result"), CheinCopy(zh: "等待上一步完成", en: "Waiting on the previous step"), false)
            ])
            CheinButton(CheinCopy(zh: "返回首页", en: "Back to home").text(lang)) { session.open("home") }
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var status: some View {
        let rejected = live == "rejected"
        let approved = live == "approved"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if live == "has-clubs" {
                Text(CheinCopy(zh: "主理人身份处理", en: "Club manager handover").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Text(CheinCopy(zh: "商家账号生效前，须完成俱乐部移交", en: "Hand over your clubs before the merchant account goes live").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(CheinCopy(zh: "仅已生效的俱乐部可移交", en: "Only active clubs can be handed over").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    CheinRow(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club").text(lang), subtitle: CheinCopy(zh: "已生效", en: "In effect").text(lang)) {
                        session.open("club-detail")
                    }
                    CheinRow(CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club").text(lang), subtitle: CheinCopy(zh: "审核中，还不能移交", en: "Still in review, so it can’t be handed over").text(lang))
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
            Text(CheinCopy(zh: rejected ? "审核未通过" : approved ? "已入驻" : "审核中", en: rejected ? "Didn't pass" : approved ? "Approved" : "Under review").text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
            Text(rejected
                 ? CheinCopy(zh: "营业执照照片不清晰，无法核对统一社会信用代码。请重新拍摄完整、清晰的执照后再提交。", en: "The license photo is unclear and the unified credit code can't be verified. Retake a complete, clear photo and resubmit.").text(lang)
                 : approved
                 ? CheinCopy(zh: "你的店已出现在附近玩家的地图上，日常经营请到城瘾商家端完成。", en: "Your shop is now on nearby players' maps. Run day-to-day business in the Chein merchant app.").text(lang)
                 : CheinCopy(zh: "审核团队正在核对你的资料，结果会通过通知告诉你。", en: "Our team is checking your details. We'll notify you of the result.").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            previewRow(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.name)
                .padding(.horizontal, CheinSpace.side)
            previewRow(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
                .padding(.horizontal, CheinSpace.side)
            previewRow(CheinCopy(zh: "店铺地址", en: "Shop address"), draft.address)
                .padding(.horizontal, CheinSpace.side)
            timeline([
                (CheinCopy(zh: "提交申请", en: "Submit request"), CheinCopy(zh: "12月11日 21:04", en: "Dec 11 21:04"), true),
                (CheinCopy(zh: "资料初审", en: "Initial review of info"), approved || rejected ? CheinCopy(zh: "已完成", en: "Done") : CheinCopy(zh: "审核团队审核中", en: "The team is reviewing"), approved || rejected),
                (CheinCopy(zh: "审核结果", en: "Review result"), rejected ? CheinCopy(zh: "未通过 · 12月12日 10:20", en: "Didn't pass · Dec 12 10:20") : approved ? CheinCopy(zh: "已通过 · 12月12日 10:20", en: "Approved · Dec 12 10:20") : CheinCopy(zh: "等待审核完成", en: "Waiting for review"), approved)
            ])
            if rejected {
                CheinButton(CheinCopy(zh: "重新申请", en: "Reapply").text(lang)) {
                    draft.blank()
                    mode = "step1"
                }
                .padding(.horizontal, CheinSpace.side)
            } else if approved {
                CheinButton(CheinCopy(zh: "进入经营台", en: "Open dashboard").text(lang)) {
                    dialog = Dialog(
                        title: CheinCopy(zh: "打开城瘾商家端？", en: "Open Chein for Merchants?"),
                        message: CheinCopy(zh: "经营台在商家端里使用，玩家端只展示你的据点。", en: "The dashboard lives in the merchant app; players only see your spot."),
                        confirm: CheinCopy(zh: "打开", en: "Open"),
                        next: live,
                        effect: "open-merchant"
                    )
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                CheinButton(L02Copy.back.text(lang), kind: .secondary) { session.pop() }
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func timeline(_ rows: [(CheinCopy, CheinCopy, Bool)]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Circle()
                        .fill(row.2 ? CheinColor.success : CheinColor.secondaryFill)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                        .padding(.top, CheinSpace.cardGap)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(row.0.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Text(row.1.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private func sheetView(_ kind: Sheet) -> some View {
        switch kind {
        case .industry:
            L02Cover(
                title: CheinCopy(zh: "行业类型", en: "Industry").text(lang),
                confirm: { sheet = nil },
                confirmReady: !draft.industry.isEmpty,
                missing: CheinCopy(zh: "请选择行业类型", en: "Pick an industry").text(lang),
                onClose: { sheet = nil }
            ) {
                Text(CheinCopy(zh: "最多选 5 个，第一个会作为主要类型", en: "Pick up to 5; the first is the main type").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .padding(.horizontal, CheinSpace.side)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                    ForEach(L02MerchantCopy.industries) { item in
                        L02ChipButton(title: item.text(lang), isOn: draft.industry.contains(item.zh)) {
                            if draft.industry.contains(item.zh) {
                                draft.industry.removeAll { $0 == item.zh }
                            } else if draft.industry.count >= 5 {
                                session.say(CheinCopy(zh: "最多选 5 个", en: "Pick up to 5"), lang)
                            } else {
                                draft.industry.append(item.zh)
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
        case .hours:
            L02Cover(
                title: CheinCopy(zh: "设置经营时间", en: "Set opening hours").text(lang),
                confirm: {
                    if !draft.days.contains(true) {
                        session.say(CheinCopy(zh: "至少选择一个经营日", en: "Pick at least one open day"), lang)
                        return
                    }
                    if draft.end <= draft.start {
                        session.say(CheinCopy(zh: "结束时间需晚于开始时间", en: "End time must be after start time"), lang)
                        return
                    }
                    draft.hoursSet = true
                    sheet = nil
                },
                confirmReady: draft.days.contains(true) && draft.end > draft.start,
                missing: draft.days.contains(true) ? CheinCopy(zh: "结束时间需晚于开始时间", en: "End time must be after start time").text(lang) : CheinCopy(zh: "至少选择一个经营日", en: "Pick at least one open day").text(lang),
                onClose: { sheet = nil }
            ) {
                Text(CheinCopy(zh: "经营日", en: "Open days").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(L02MerchantCopy.days.enumerated()), id: \.offset) { index, day in
                        L02ChipButton(title: day.text(lang), isOn: draft.days[index]) {
                            draft.days[index].toggle()
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                Text(CheinCopy(zh: "营业时段", en: "Hours").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(["08:00", "09:00", "10:00"], id: \.self) { value in
                        L02ChipButton(title: value, isOn: draft.start == value) { draft.start = value }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(["18:00", "21:00", "22:00"], id: \.self) { value in
                        L02ChipButton(title: value, isOn: draft.end == value) { draft.end = value }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        case .place:
            L02Cover(title: CheinCopy(zh: "选择店铺位置", en: "Choose the store location").text(lang), onClose: { sheet = nil }) {
                let places: [(CheinCopy, CheinCopy)] = [
                    (.init(zh: "河畔咖啡", en: "Riverside Coffee"), .init(zh: "静安区南苏州路 1247 号", en: "1247 South Suzhou Road, Jing'an District")),
                    (.init(zh: "河畔咖啡（北苏州路店）", en: "Riverside Coffee (North Suzhou Rd)"), .init(zh: "虹口区北苏州路 400 号", en: "400 North Suzhou Road, Hongkou")),
                    (.init(zh: "南苏州路 1247 号", en: "1247 South Suzhou Road"), .init(zh: "上海市静安区南苏州路", en: "South Suzhou Road, Jing'an, Shanghai"))
                ]
                ForEach(Array(places.enumerated()), id: \.offset) { _, place in
                    CheinRow(place.0.text(lang), subtitle: place.1.text(lang)) {
                        draft.address = place.1.text(lang)
                        sheet = nil
                    }
                }
            }
        case .claim:
            L02Cover(title: CheinCopy(zh: "认领已有门店", en: "Claim an existing store").text(lang), onClose: { sheet = nil }) {
                CheinRow(CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee").text(lang), subtitle: CheinCopy(zh: "静安区南苏州路 1247 号 · 已有 128 位玩家到访", en: "1247 South Suzhou Road, Jing'an · 128 players have visited").text(lang)) {
                    sheet = nil
                    dialog = Dialog(
                        title: CheinCopy(zh: "认领「河畔咖啡」？", en: "Claim \"Riverside Cafe\"?"),
                        message: CheinCopy(zh: "提交后需上传营业执照，审核通过即可管理这家门店。", en: "After submitting, upload your business license. Once approved, you can manage this store."),
                        confirm: CheinCopy(zh: "去认领", en: "Claim"),
                        next: "applied"
                    )
                }
                CheinRow(CheinCopy(zh: "梧桐书房", en: "Plane Tree Study").text(lang), subtitle: CheinCopy(zh: "徐汇区武康路 99 号 · 已有 56 位玩家到访", en: "99 Wukang Road, Xuhui · 56 players have visited").text(lang)) {
                    sheet = nil
                    dialog = Dialog(
                        title: CheinCopy(zh: "认领「梧桐书房」？", en: "Claim \"Plane Tree Study\"?"),
                        message: CheinCopy(zh: "提交后需上传营业执照，审核通过即可管理这家门店。", en: "After submitting, upload your business license. Once approved, you can manage this store."),
                        confirm: CheinCopy(zh: "去认领", en: "Claim"),
                        next: "applied"
                    )
                }
                Text(CheinCopy(zh: "找不到你的店？关闭后点「开始入驻」新建。", en: "Can't find your shop? Close this and tap “Start sign-up” to create it.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .padding(CheinSpace.side)
            }
        case .license:
            L02Menu(
                title: CheinCopy(zh: "营业执照", en: "Business license").text(lang),
                rows: [
                    (CheinCopy(zh: "拍照", en: "Take photo").text(lang), false, { uploadLicense() }),
                    (CheinCopy(zh: "从相册选择", en: "Choose from Photos").text(lang), false, { uploadLicense() }),
                    (L02Copy.delete.text(lang), true, { confirmDeleteLicense() })
                ],
                onClose: { sheet = nil }
            )
        }
    }

    private func uploadLicense() {
        sheet = nil
        draft.uploading = true
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            draft.license = true
            draft.uploading = false
            session.say(CheinCopy(zh: "已上传", en: "Uploaded"), lang)
        }
    }

    private func confirmDeleteLicense() {
        sheet = nil
        dialog = Dialog(
            title: CheinCopy(zh: "删除营业执照？", en: "Delete the business license?"),
            message: CheinCopy(zh: "删除后需要重新上传才能继续。", en: "You’ll need to upload it again before you can continue."),
            confirm: L02Copy.delete,
            next: live,
            effect: "delete-license"
        )
    }
}

final class L02MerchantDraft: ObservableObject {
    @Published var name = ""
    @Published var industry: [String] = []
    @Published var phone = ""
    @Published var address = ""
    @Published var days = [true, true, true, true, true, false, false]
    @Published var start = "09:00"
    @Published var end = "21:00"
    @Published var hoursSet = false
    @Published var desc = ""
    @Published var license = false
    @Published var brandCount = 0
    @Published var realName = ""
    @Published var idCard = ""
    @Published var consent = false
    @Published var uploading = false

    func blank() {
        name = ""; industry = []; phone = ""; address = ""
        days = [true, true, true, true, true, false, false]
        start = "09:00"; end = "21:00"; hoursSet = false; desc = ""
        license = false; brandCount = 0; realName = ""; idCard = ""; consent = false
    }

    func prepare(for state: String) {
        let filled: Set<String> = ["step2", "step3", "step4", "submitting", "failed", "success", "applied", "rejected", "approved", "has-clubs"]
        if filled.contains(state), name.isEmpty { fill() }
    }

    func fill() {
        name = "河畔咖啡"
        industry = ["咖啡", "烘焙甜品"]
        phone = "13800000000"
        address = "静安区南苏州路 1247 号（四行仓库对面，河边第二个门）"
        days = [true, true, true, true, true, true, true]
        start = "08:00"; end = "22:00"; hoursSet = true
        desc = "苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。"
        license = true
        brandCount = 2
        realName = "林野"
        idCard = "310101199001011234"
        consent = true
    }

    func industryText(_ lang: CheinLang) -> String {
        industry.map { key in
            L02MerchantCopy.industries.first { $0.zh == key }?.text(lang) ?? key
        }.joined(separator: lang == .en ? ", " : "、")
    }

    func hoursText(_ lang: CheinLang) -> String {
        guard hoursSet else { return "" }
        let on = days.enumerated().compactMap { $0.element ? $0.offset : nil }
        let label: String
        if on.count == 7 {
            label = CheinCopy(zh: "每天", en: "Every day").text(lang)
        } else if on == [0, 1, 2, 3, 4] {
            label = CheinCopy(zh: "周一至周五", en: "Mon–Fri").text(lang)
        } else {
            let names = on.map { L02MerchantCopy.days[$0].text(lang) }
            label = (lang == .en ? "" : "周") + names.joined(separator: lang == .en ? " " : "、")
        }
        return "\(label) \(start)–\(end)"
    }

    func can(_ step: Int) -> Bool { missing(step, .zh).isEmpty }

    func missing(_ step: Int, _ lang: CheinLang) -> String {
        switch step {
        case 1:
            if name.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写店铺名称", en: "Enter the shop name").text(lang) }
            if industry.isEmpty { return CheinCopy(zh: "请选择行业类型", en: "Pick an industry").text(lang) }
            let digits = phone.filter(\.isNumber)
            if digits.isEmpty { return CheinCopy(zh: "请填写联系电话", en: "Enter a phone number").text(lang) }
            if digits.count != 11 || !digits.hasPrefix("1") { return CheinCopy(zh: "手机号格式不对，应为 11 位", en: "Invalid phone number: use 11 digits").text(lang) }
        case 2:
            if address.isEmpty { return CheinCopy(zh: "请选择店铺地址", en: "Pick the shop address").text(lang) }
            if !hoursSet { return CheinCopy(zh: "请设置经营时间", en: "Set opening hours").text(lang) }
        case 3:
            if !license { return CheinCopy(zh: "请上传营业执照", en: "Upload your business license").text(lang) }
        case 4:
            if realName.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写真实姓名", en: "Enter your real name").text(lang) }
            if !validID { return CheinCopy(zh: idCard.isEmpty ? "请填写身份证号" : "身份证号应为 18 位", en: idCard.isEmpty ? "Enter your ID number" : "The ID number should be 18 characters").text(lang) }
            if !consent { return CheinCopy(zh: "请先勾选同意", en: "Check the box to agree first").text(lang) }
        default:
            break
        }
        return ""
    }

    private var validID: Bool {
        let value = idCard.trimmingCharacters(in: .whitespaces)
        guard value.count == 18 else { return false }
        let head = value.dropLast()
        let last = value.last!
        return head.allSatisfy(\.isNumber) && (last.isNumber || last == "X" || last == "x")
    }
}

extension CheinCopy: Identifiable {
    public var id: String { zh + en }
}
