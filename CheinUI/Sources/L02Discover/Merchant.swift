import SwiftUI
import CheinDesign

struct L02MerchantIntro: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var draft = L02MerchantDraft()
    @State private var mode = ""
    @State private var sheet: Sheet?
    @State private var brandEdit: Int?
    @State private var dialog: Dialog?
    @State private var placeQuery = ""
    @State private var claimQuery = ""
    @State private var hoursTried = false
    @State private var sealHit = 0

    private enum Sheet: String, Identifiable {
        case industry, hours, place, claim, license, brand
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
                .padding(.bottom, CheinSpace.sectionTop * 2)
            }
            if let sheet {
                if sheet == .license || sheet == .brand {
                    sheetView(sheet)
                        .l02Pop(onDismiss: { self.sheet = nil })
                        .transition(.scale.combined(with: .opacity))
                } else {
                    sheetView(sheet)
                        .l02Sheet(sunk: dialog != nil, onDismiss: { self.sheet = nil })
                        .transition(.move(edge: .bottom))
                }
            }
            if let dialog {
                L02ConfirmCard(
                    title: dialog.title.l02(lang),
                    message: dialog.message.l02(lang),
                    confirm: dialog.confirm.l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: {
                        let effect = dialog.effect
                        let next = dialog.next
                        self.dialog = nil
                        if effect == "open-merchant" {
                            session.say(CheinCopy(zh: "正在打开商家端", en: "Opening merchant app"), lang)
                        } else if effect == "drop-license" {
                            draft.license = false
                            session.say(L02Copy.deleted, lang)
                        } else if effect == "drop-brand" {
                            if let index = brandEdit, draft.brandCount > index {
                                draft.brandCount -= 1
                            }
                            session.say(L02Copy.deleted, lang)
                        } else if next == "applied" {
                            draft.fill()
                            mode = next
                        } else if next != live {
                            mode = next
                        }
                    },
                    onCancel: { self.dialog = nil }
                )
                .l02Pop(onDismiss: { self.dialog = nil })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.sheet, value: sheet?.id)
        .animation(CheinMotion.pop, value: dialog?.title.zh)
        .animation(CheinMotion.pop, value: sheet == .license || sheet == .brand)
        .l02Screen()
        .l02EdgeBack { session.pop() }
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

    @ViewBuilder
    private var bar: some View {
        if live == "normal" {
            EmptyView()
        } else {
            barRow
        }
    }

    private var barRow: some View {
        HStack {
            CheinBackButton { session.pop() }
            Spacer(minLength: CheinSpace.side)
            if live == "success" {
                Text(CheinCopy(zh: "提交成功", en: "Submitted").l02(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
            } else if ["applied", "rejected", "approved", "has-clubs"].contains(live) {
                Text(CheinCopy(zh: "审核状态", en: "Review status").l02(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
            }
            Spacer(minLength: CheinSpace.side)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            L02Skeleton()
            L02Skeleton()
            L02Skeleton()
            Text(CheinCopy(zh: "正在确认申请资格", en: "Confirming request eligibility").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
        case "error":
            L02StateBox(
                title: CheinCopy(zh: "暂时无法确认申请状态", en: "Can't confirm request status right now").l02(lang),
                detail: CheinCopy(zh: "网络没连上，检查后重新检查", en: "No connection. Check and try again").l02(lang),
                action: { mode = "normal" },
                actionTitle: CheinCopy(zh: "重新检查", en: "Recheck").l02(lang)
            )
        case "signed-out":
            L02StateBox(
                title: CheinCopy(zh: "登录后申请商家入驻", en: "Log in to apply as a merchant").l02(lang),
                detail: CheinCopy(zh: "入驻后你的店会出现在附近玩家的地图和主题里", en: "Once you join, your shop appears on nearby players' maps and in themes").l02(lang),
                action: { session.open(CheinLink.to("login")) },
                actionTitle: L02Copy.login.l02(lang)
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
        ZStack(alignment: .top) {
            ShopStreet()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel(Text(CheinCopy(zh: "一条街上的几家小店，玩家沿路线依次盖印", en: "A few shops on one street — players stamp each along the route").l02(lang)))
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.55), CheinColor.ground.opacity(0.05), CheinColor.ground.opacity(0.2), CheinColor.ground],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                HStack {
                    CheinBackButton { session.pop() }
                    Spacer(minLength: CheinSpace.side)
                }
                Text(CheinCopy(zh: "把你的店\n放进玩家的路线里", en: "Put your shop\non players' routes").l02(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .padding(.top, CheinSpace.rowHeight)
                Spacer(minLength: CheinSpace.rowHeight * 2)
                CheinButton(CheinCopy(zh: "开始入驻", en: "Get started").l02(lang)) {
                    draft.blank()
                    mode = "step1"
                }
                Button {
                    claimQuery = ""
                    sheet = .claim
                } label: {
                    Text(CheinCopy(zh: "门店已在城瘾上线？认领已有门店", en: "Store already on Chein? Claim an existing store").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L02SearchPressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .frame(minHeight: CheinSpace.rowHeight * 14)
        .onAppear { sealHit += 1 }
        .cheinHaptic(.heavy, trigger: sealHit)
    }

    private var wizard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Text(CheinCopy(zh: "商家入驻", en: "Merchant sign-up").l02(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                Text(CheinCopy(zh: "\(step) / 4", en: "\(step) / 4").l02(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(1...4, id: \.self) { index in
                    Capsule().fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(height: CheinRadius.xs)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "商家入驻，第 \(step) 步，共 4 步，\(L02MerchantCopy.steps[step - 1].zh)", en: "Merchant sign-up, step \(step) of 4, \(L02MerchantCopy.steps[step - 1].en)").l02(lang)))
            Text(L02MerchantCopy.heads[step - 1].l02(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            if step < 4 {
                requiredLegend
            }
            Group {
            if step == 1 { step1 }
            if step == 2 { step2 }
            if step == 3 { step3 }
            if step == 4 { step4 }
            if live == "failed" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(CheinCopy(zh: "申请暂未提交", en: "Application not submitted").l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(CheinCopy(zh: "网络中断，资料已保留，点「重新提交」再试一次。", en: "Network lost. Your details are saved — tap “Resubmit” to try again.").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
            }
            if step < 4, draft.gap(step) != nil, live != "submitting" {
                Text(CheinCopy(zh: "填完带 * 的项目就能继续", en: "Fill in the fields marked * to continue").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .frame(maxWidth: .infinity)
            }
            if live == "submitting" {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            } else {
                let ready = draft.gap(step) == nil
                Button {
                    if let gap = draft.gap(step) {
                        draft.reveal = true
                        session.say(gap, lang)
                    } else {
                        draft.reveal = false
                        mode = step == 4 ? "submitting" : "step\(step + 1)"
                    }
                } label: {
                    Text(step == 4 ? (live == "failed" ? CheinCopy(zh: "重新提交", en: "Resubmit").l02(lang) : CheinCopy(zh: "提交申请", en: "Submit request").l02(lang)) : CheinCopy(zh: "继续", en: "Continue").l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .opacity(ready ? 1 : 0.45)
                }
                .buttonStyle(L02SearchPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var step1: some View {
        VStack(spacing: 0) {
            textRow("name", CheinCopy(zh: "店铺名称", en: "Shop name"), CheinCopy(zh: "品牌名称", en: "Brand name"), text: $draft.name)
            Button { sheet = .industry } label: {
                valueRow("industry", CheinCopy(zh: "行业类型", en: "Industry"), draft.industry.isEmpty ? CheinCopy(zh: "选择行业", en: "Choose industry").l02(lang) : draft.industryText(lang), placeholder: draft.industry.isEmpty)
            }
            .buttonStyle(L02SearchPressStyle())
            textRow("phone", CheinCopy(zh: "联系电话", en: "Phone"), CheinCopy(zh: "11位手机号", en: "11-digit mobile number"), text: $draft.phone)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var step2: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: 0) {
                Button {
                    placeQuery = ""
                    sheet = .place
                } label: {
                    valueRow("address", CheinCopy(zh: "店铺地址", en: "Shop address"), draft.address.isEmpty ? CheinCopy(zh: "点击选择位置", en: "Tap to choose a location").l02(lang) : draft.address, placeholder: draft.address.isEmpty)
                }
                .buttonStyle(L02SearchPressStyle())
                Button {
                    hoursTried = false
                    sheet = .hours
                } label: {
                    valueRow("hours", CheinCopy(zh: "经营时间", en: "Opening hours"), draft.hoursText(lang).isEmpty ? CheinCopy(zh: "点击设置营业日与时段", en: "Tap to set open days and hours").l02(lang) : draft.hoursText(lang), placeholder: !draft.hoursSet)
                }
                .buttonStyle(L02SearchPressStyle())
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            Text(CheinCopy(zh: "店铺介绍", en: "Shop description").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                TextField(CheinCopy(zh: "介绍你的品牌、特色产品或服务，让用户快速了解你。", en: "Introduce your brand, signature products or services so users get to know you quickly.").l02(lang), text: Binding(get: { draft.desc }, set: { draft.desc = String($0.prefix(200)) }), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(CheinSpace.side)
                Text("\(draft.desc.count) / 200")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var step3: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                labeled(CheinCopy(zh: "营业执照", en: "Business license"), required: true)
                Spacer(minLength: CheinSpace.side)
                Button { sheet = .license } label: {
                    ZStack {
                        if draft.uploading == "license" {
                            ProgressView()
                        } else if draft.license {
                            Image(systemName: "checkmark")
                                .font(.chein(.title2, weight: .bold))
                                .foregroundStyle(CheinColor.success)
                        } else {
                            Image(systemName: "plus")
                                .font(.chein(.title2, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                    .frame(width: CheinSpace.rowHeight + CheinSpace.sectionTop, height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                    .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
                    .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1.5, dash: [6])))
                }
                .buttonStyle(L02SearchPressStyle())
                .disabled(draft.uploading == "license")
                .accessibilityLabel(Text(draft.license ? CheinCopy(zh: "营业执照，长按更换或删除", en: "Business license, long-press to replace or delete").l02(lang) : CheinCopy(zh: "上传营业执照，必填", en: "Upload business license (required)").l02(lang)))
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            if let error = draft.issue("license", lang) { errorLine(error) }
            Text(CheinCopy(zh: "请拍摄完整、清晰的营业执照正本或副本，信息需与店铺名称一致。", en: "Photograph the full license (original or copy). Details must match the shop name.").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            Text(CheinCopy(zh: "品牌形象图（选填）", en: "Brand photos (optional)").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                ForEach(0..<draft.brandCount, id: \.self) { index in
                    Button {
                        brandEdit = index
                        sheet = .brand
                    } label: {
                        ZStack {
                            CheinColor.secondaryFill
                            Image(systemName: "photo")
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight + CheinSpace.side)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L02SearchPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "品牌形象图 \(index + 1)", en: "Brand photo \(index + 1)").l02(lang)))
                }
                if draft.uploading == "brand" {
                    ProgressView().frame(minHeight: CheinSpace.rowHeight)
                }
                if draft.brandCount < 6 {
                    Button {
                        brandEdit = nil
                        sheet = .brand
                    } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L02SearchPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "添加品牌形象图", en: "Add a brand photo").l02(lang)))
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            Text(CheinCopy(zh: "最多 6 张，会展示在你的据点页顶部。", en: "Up to 6 photos, shown at the top of your spot page.").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var step4: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: 0) {
                previewRow(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.name)
                previewRow(CheinCopy(zh: "行业类型", en: "Industry"), draft.industryText(lang))
                previewRow(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
                previewRow(CheinCopy(zh: "店铺地址", en: "Shop address"), draft.address)
                previewRow(CheinCopy(zh: "营业时间", en: "Business hours"), draft.hoursText(lang))
                previewRow(CheinCopy(zh: "店铺介绍", en: "Shop description"), draft.desc)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            if draft.license {
                Text(CheinCopy(zh: "营业执照", en: "Business license").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                ZStack {
                    CheinColor.secondaryFill
                    Image(systemName: "checkmark.seal")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.success)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .accessibilityLabel(Text(CheinCopy(zh: "营业执照", en: "Business license").l02(lang)))
            }
            if draft.brandCount > 0 {
                Text(CheinCopy(zh: "品牌形象图", en: "Brand photos").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(0..<draft.brandCount, id: \.self) { _ in
                        CheinColor.secondaryFill
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                }
            }
            Text(CheinCopy(zh: "经营者实名", en: "Owner verification").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            VStack(spacing: 0) {
                textRow("realName", CheinCopy(zh: "真实姓名", en: "Real name"), CheinCopy(zh: "与身份证一致", en: "Matches your ID card"), text: $draft.realName)
                textRow("idCard", CheinCopy(zh: "身份证号", en: "ID number"), CheinCopy(zh: "18 位", en: "18 digits"), text: $draft.idCard)
            }
            Button { draft.consent.toggle(); draft.reveal = false } label: {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Image(systemName: draft.consent ? "checkmark.circle.fill" : "circle")
                        .font(.chein(.title3))
                        .foregroundStyle(draft.consent ? CheinColor.accent : CheinColor.textSecondary)
                    Text(CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                        .multilineTextAlignment(.leading)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L02SearchPressStyle())
            if let error = draft.issue("consent", lang) { errorLine(error) }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func textRow(_ key: String, _ label: CheinCopy, _ placeholder: CheinCopy, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                labeled(label, required: true)
                TextField(placeholder.l02(lang), text: text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.trailing)
            }
            if let error = draft.issue(key, lang) { errorLine(error) }
        }
        .padding(CheinSpace.side)
    }

    private func valueRow(_ key: String, _ label: CheinCopy, _ value: String, placeholder: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                labeled(label, required: true)
                Text(L02ProtoEnglish.line(value, lang))
                    .font(.chein(.body))
                    .foregroundStyle(placeholder ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .l02Wrap()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinHit.minimum)
            if let error = draft.issue(key, lang) { errorLine(error) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.cardGap)
        .contentShape(Rectangle())
    }

    private func labeled(_ label: CheinCopy, required: Bool) -> some View {
        HStack(spacing: 2) {
            Text(label.l02(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if required {
                Text("*")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.destructive)
                    .accessibilityLabel(Text(CheinCopy(zh: "必填", en: "Required").l02(lang)))
            }
        }
        .frame(minWidth: 84, alignment: .leading)
    }

    private func errorLine(_ text: String) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "exclamationmark.triangle")
            Text(text).l02Wrap()
        }
        .font(.chein(.footnote))
        .foregroundStyle(CheinColor.destructive)
    }

    private func previewRow(_ key: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Text(key.l02(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value.isEmpty ? "—" : L02ProtoEnglish.line(value, lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var success: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinSpace.side) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.success)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                    .background(CheinColor.success.opacity(0.16), in: Circle())
                    .l02PopIn()
                Text(CheinCopy(zh: "你的申请已提交", en: "Application submitted").l02(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .multilineTextAlignment(.center)
                Text(CheinCopy(zh: "资料初审一般 1–3 个工作日，结果会出现在通知中心", en: "First review takes 1–3 business days; results appear in Notifications").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: 0) {
                previewRow(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.name)
                previewRow(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            timeline([
                (CheinCopy(zh: "提交申请", en: "Submit request"), CheinCopy(zh: "已提交", en: "Submitted"), "done"),
                (CheinCopy(zh: "资料初审", en: "Initial review of info"), CheinCopy(zh: "审核团队审核中", en: "Under review"), "cur"),
                (CheinCopy(zh: "资质核验", en: "Verification"), CheinCopy(zh: "等待上一步完成", en: "Waiting for the previous step"), ""),
                (CheinCopy(zh: "审核结果", en: "Review result"), CheinCopy(zh: "等待上一步完成", en: "Waiting for the previous step"), "")
            ])
            CheinButton(CheinCopy(zh: "返回首页", en: "Back to home").l02(lang)) {
                let home = CheinLink.to("home")
                session.open(home == "home" ? CheinLink.to("home-feed") : home)
            }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var status: some View {
        let kind = live == "has-clubs" ? "applied" : live
        let rejected = kind == "rejected"
        let approved = kind == "approved"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if live == "has-clubs" { handover }
            Text(CheinCopy(zh: "商家入驻申请", en: "Merchant application").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(CheinCopy(zh: rejected ? "未通过" : approved ? "已通过" : "审核中", en: rejected ? "Didn't pass" : approved ? "Approved" : "Under review").l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(rejected ? CheinColor.destructive : approved ? CheinColor.success : CheinColor.warning)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.sectionTop)
                    .background((rejected ? CheinColor.destructive : approved ? CheinColor.success : CheinColor.warning).opacity(0.16), in: Capsule())
                Text(rejected
                     ? CheinCopy(zh: "营业执照照片不清晰，无法核对统一社会信用代码。请重新拍摄完整、清晰的执照后再提交。", en: "The license photo is unclear and the unified credit code can't be verified. Retake a complete, clear photo and resubmit.").l02(lang)
                     : approved
                     ? CheinCopy(zh: "你的店已出现在附近玩家的地图上，日常经营请到城瘾商家端完成。", en: "Your shop is now on nearby players' maps. Run day-to-day business in the Chein merchant app.").l02(lang)
                     : CheinCopy(zh: "审核团队正在核对你的资料，结果会通过通知告诉你。", en: "Our team is checking your details. We'll notify you of the result.").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            VStack(spacing: 0) {
                previewRow(CheinCopy(zh: "店铺名称", en: "Shop name"), draft.name)
                previewRow(CheinCopy(zh: "联系电话", en: "Phone"), draft.phone)
                previewRow(CheinCopy(zh: "店铺地址", en: "Shop address"), draft.address)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            timeline([
                (CheinCopy(zh: "提交申请", en: "Submit request"), CheinCopy(zh: "12月11日 21:04", en: "Dec 11, 21:04"), "done"),
                (CheinCopy(zh: "资料初审", en: "Initial review of info"), approved || rejected ? CheinCopy(zh: "已完成", en: "Completed") : CheinCopy(zh: "审核团队审核中", en: "Under review"), approved || rejected ? "done" : "cur"),
                (CheinCopy(zh: "审核结果", en: "Review result"), rejected ? CheinCopy(zh: "未通过 · 12月12日 10:20", en: "Didn't pass · Dec 12, 10:20") : approved ? CheinCopy(zh: "已通过 · 12月12日 10:20", en: "Approved · Dec 12 10:20") : CheinCopy(zh: "等待审核完成", en: "Waiting for review"), rejected ? "bad" : approved ? "done" : "")
            ])
            if rejected {
                CheinButton(CheinCopy(zh: "重新申请", en: "Reapply").l02(lang)) {
                    draft.blank()
                    mode = "step1"
                }
                .padding(.horizontal, CheinSpace.side)
            } else if approved {
                CheinButton(CheinCopy(zh: "进入经营台", en: "Open dashboard").l02(lang)) {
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
                CheinButton(L02Copy.back.l02(lang)) { session.pop() }
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var handover: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(CheinCopy(zh: "主理人身份处理", en: "Club manager handover").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(CheinCopy(zh: "商家账号生效前，须完成俱乐部移交", en: "Hand over your clubs before the merchant account goes live").l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "仅已生效的俱乐部可移交", en: "Only active clubs can be handed over").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club").l02(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Text(CheinCopy(zh: "已生效", en: "In effect").l02(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.success)
                    }
                    Spacer(minLength: CheinSpace.side)
                    L02Pill(title: CheinCopy(zh: "前往移交", en: "Hand over").l02(lang), filled: false) {
                        session.open(CheinLink.to("club-detail"))
                    }
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club").l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(CheinCopy(zh: "审核中", en: "Under review").l02(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func timeline(_ rows: [(CheinCopy, CheinCopy, String)]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Circle()
                        .fill(row.2 == "done" ? CheinColor.success : row.2 == "cur" ? CheinColor.warning : row.2 == "bad" ? CheinColor.destructive : CheinColor.secondaryFill)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                        .padding(.top, CheinSpace.cardGap)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(row.0.l02(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                        Text(row.1.l02(lang))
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
                title: CheinCopy(zh: "行业类型", en: "Industry").l02(lang),
                confirm: { sheet = nil },
                confirmReady: !draft.industry.isEmpty,
                missing: CheinCopy(zh: "请选择行业类型", en: "Pick an industry").l02(lang),
                onClose: { sheet = nil }
            ) {
                Text(CheinCopy(zh: "最多选 5 个，第一个会作为主要类型", en: "Pick up to 5; the first is the main type").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .padding(.horizontal, CheinSpace.side)
                L02SearchFlow(spacing: CheinSpace.cardGap) {
                    ForEach(L02MerchantCopy.industries) { item in
                        L02ChipButton(title: item.l02(lang), isOn: draft.industry.contains(item.zh)) {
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
                CheinButton(L02Copy.confirm.l02(lang)) { sheet = nil }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
            }
        case .hours:
            L02Cover(
                title: CheinCopy(zh: "设置经营时间", en: "Set opening hours").l02(lang),
                confirm: { finishHours() },
                confirmReady: hoursReady,
                missing: hoursMissing.l02(lang),
                onClose: { sheet = nil }
            ) {
                requiredCaption(CheinCopy(zh: "经营日", en: "Open days"))
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(L02MerchantCopy.days.enumerated()), id: \.offset) { index, day in
                        Button {
                            draft.days[index].toggle()
                        } label: {
                            Text(day.l02(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(draft.days[index] ? CheinColor.primaryFill : CheinColor.textPrimary)
                                .l02Wrap()
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .background(draft.days[index] ? CheinColor.accent : CheinColor.secondaryFill, in: Circle())
                        }
                        .buttonStyle(L02SearchPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: ["周一", "周二", "周三", "周四", "周五", "周六", "周日"][index], en: day.en).l02(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                requiredCaption(CheinCopy(zh: "营业时段", en: "Hours"))
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    timeField(CheinCopy(zh: "开始时间", en: "Start time"), text: $draft.start)
                    Text(CheinCopy(zh: "至", en: "to").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                        .padding(.top, CheinSpace.sectionTop)
                    timeField(CheinCopy(zh: "结束时间", en: "End time"), text: $draft.end)
                }
                .padding(.horizontal, CheinSpace.side)
                if hoursTried, !hoursReady {
                    Text(hoursMissing.l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                        .l02Wrap()
                        .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(CheinCopy(zh: "完成", en: "Done").l02(lang)) { finishHours() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    .opacity(hoursReady ? 1 : 0.45)
            }
        case .place:
            L02Cover(title: CheinCopy(zh: "选择店铺位置", en: "Choose the store location").l02(lang), onClose: { sheet = nil }) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                    TextField(CheinCopy(zh: "搜索地址或店名", en: "Search address or shop").l02(lang), text: $placeQuery)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
                .padding(CheinSpace.side)
                let places: [(CheinCopy, CheinCopy)] = [
                    (.init(zh: "河畔咖啡", en: "Riverside Coffee"), .init(zh: "静安区南苏州路 1247 号", en: "1247 South Suzhou Road, Jing'an")),
                    (.init(zh: "河畔咖啡（北苏州路店）", en: "Riverside Coffee (North Suzhou Rd)"), .init(zh: "虹口区北苏州路 400 号", en: "400 North Suzhou Road, Hongkou")),
                    (.init(zh: "南苏州路 1247 号", en: "1247 South Suzhou Road"), .init(zh: "上海市静安区南苏州路", en: "South Suzhou Road, Jing'an, Shanghai"))
                ]
                let q = placeQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                let shown = places.filter { q.isEmpty || $0.0.zh.contains(q) || $0.0.en.localizedCaseInsensitiveContains(q) || $0.1.zh.contains(q) || $0.1.en.localizedCaseInsensitiveContains(q) }
                ForEach(Array(shown.enumerated()), id: \.offset) { _, place in
                    Button {
                        draft.address = place.1.l02(lang)
                        sheet = nil
                    } label: {
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            Image(systemName: "mappin")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                Text(place.0.l02(lang))
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .l02Wrap()
                                Text(place.1.l02(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L02SearchPressStyle())
                }
            }
        case .claim:
            L02Cover(title: CheinCopy(zh: "认领已有门店", en: "Claim an existing store").l02(lang), onClose: { sheet = nil }) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textSecondary)
                    TextField(CheinCopy(zh: "搜索门店名称", en: "Search store name").l02(lang), text: $claimQuery)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
                .padding(CheinSpace.side)
                let stores: [(CheinCopy, CheinCopy, CheinCopy)] = [
                    (.init(zh: "河畔咖啡", en: "Riverside Coffee"), .init(zh: "静安区南苏州路 1247 号 · 已有 128 位玩家到访", en: "1247 Nan Suzhou Rd, Jing'an · 128 players visited"), .init(zh: "认领「河畔咖啡」？", en: "Claim \"Riverside Cafe\"?")),
                    (.init(zh: "梧桐书房", en: "Plane Tree Study"), .init(zh: "徐汇区武康路 99 号 · 已有 56 位玩家到访", en: "99 Wukang Rd, Xuhui · 56 players visited"), .init(zh: "认领「梧桐书房」？", en: "Claim \"Plane Tree Study\"?"))
                ]
                let q = claimQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                let shown = stores.filter { q.isEmpty || $0.0.l02(lang).localizedCaseInsensitiveContains(q) }
                ForEach(Array(shown.enumerated()), id: \.offset) { _, store in
                    CheinRow(store.0.l02(lang), subtitle: store.1.l02(lang)) {
                        sheet = nil
                        dialog = Dialog(
                            title: store.2,
                            message: CheinCopy(zh: "提交后需上传营业执照，审核通过即可管理这家门店。", en: "After submitting, upload your business license. Once approved, you can manage this store."),
                            confirm: CheinCopy(zh: "去认领", en: "Claim"),
                            next: "applied"
                        )
                    }
                }
                Text(CheinCopy(zh: "找不到你的店？关闭后点「开始入驻」新建。", en: "Can't find your shop? Close this and tap “Start sign-up” to create it.").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .padding(CheinSpace.side)
            }
        case .license:
            L02Menu(
                title: CheinCopy(zh: "营业执照", en: "Business license").l02(lang),
                rows: licenseRows,
                onClose: { sheet = nil }
            )
        case .brand:
            L02Menu(
                title: CheinCopy(zh: "品牌形象图", en: "Brand photos").l02(lang),
                rows: brandRows,
                onClose: { sheet = nil }
            )
        }
    }

    private var licenseRows: [(String, Bool, () -> Void)] {
        var rows: [(String, Bool, () -> Void)] = [
            (CheinCopy(zh: "拍照", en: "Take photo").l02(lang), false, { upload("license") }),
            (CheinCopy(zh: "从相册选择", en: "Choose from Photos").l02(lang), false, { upload("license") })
        ]
        if draft.license {
            rows.append((L02Copy.delete.l02(lang), true, {
                sheet = nil
                dialog = Dialog(
                    title: CheinCopy(zh: "删除营业执照？", en: "Delete the business license?"),
                    message: CheinCopy(zh: "删除后需重新上传。", en: "You will need to upload it again."),
                    confirm: L02Copy.delete,
                    next: live,
                    effect: "drop-license"
                )
            }))
        }
        return rows
    }

    private var brandRows: [(String, Bool, () -> Void)] {
        var rows: [(String, Bool, () -> Void)] = [
            (CheinCopy(zh: "拍照", en: "Take photo").l02(lang), false, { upload("brand") }),
            (CheinCopy(zh: "从相册选择", en: "Choose from Photos").l02(lang), false, { upload("brand") })
        ]
        if brandEdit != nil {
            rows.append((L02Copy.delete.l02(lang), true, {
                sheet = nil
                dialog = Dialog(
                    title: CheinCopy(zh: "删除品牌形象图？", en: "Delete this brand photo?"),
                    message: CheinCopy(zh: "删除后可再添加。", en: "You can add another photo afterward."),
                    confirm: L02Copy.delete,
                    next: live,
                    effect: "drop-brand"
                )
            }))
        }
        return rows
    }

    private var requiredLegend: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            if lang == .en {
                Text("*").foregroundStyle(CheinColor.destructive)
                Text("Required").foregroundStyle(CheinColor.textTertiary)
            } else {
                Text("标").foregroundStyle(CheinColor.textTertiary)
                Text("*").foregroundStyle(CheinColor.destructive)
                Text("的是必填").foregroundStyle(CheinColor.textTertiary)
            }
        }
        .font(.chein(.footnote))
        .l02Wrap()
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "* Required" : "标 * 的是必填"))
    }

    private func requiredCaption(_ title: CheinCopy) -> some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            Text(title.l02(lang))
                .foregroundStyle(CheinColor.textTertiary)
            Text("*")
                .foregroundStyle(CheinColor.destructive)
        }
        .font(.chein(.footnote))
        .padding(.horizontal, CheinSpace.side)
    }

    private func timeField(_ title: CheinCopy, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(title.l02(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            TextField("09:00", text: text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hoursReady: Bool {
        draft.days.contains(true) && draft.end > draft.start && !draft.start.isEmpty && !draft.end.isEmpty
    }

    private var hoursMissing: CheinCopy {
        draft.days.contains(true)
            ? CheinCopy(zh: "结束时间需晚于开始时间", en: "End time must be after start time")
            : CheinCopy(zh: "至少选择一个经营日", en: "Pick at least one open day")
    }

    private func finishHours() {
        guard hoursReady else {
            hoursTried = true
            session.say(hoursMissing, lang)
            return
        }
        draft.hoursSet = true
        hoursTried = false
        sheet = nil
    }

    private func upload(_ kind: String) {
        sheet = nil
        draft.uploading = kind
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if kind == "license" {
                draft.license = true
            } else if let index = brandEdit, index < draft.brandCount {
                // replacing keeps the count
            } else if draft.brandCount < 6 {
                draft.brandCount += 1
            }
            draft.uploading = ""
            session.say(CheinCopy(zh: "已上传", en: "Uploaded"), lang)
        }
    }
}

private struct ShopStreet: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(CheinColor.warning.opacity(0.9))
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(CheinSpace.sectionTop)
            HStack(alignment: .bottom, spacing: CheinSpace.cardGap) {
                shop(CheinColor.sealInk, "咖")
                shop(CheinColor.warning, "书")
                shop(CheinColor.accent, "茶")
                shop(CheinColor.success, "花")
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            HStack(spacing: CheinSpace.sectionTop) {
                seal
                seal
                seal
            }
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func shop(_ color: Color, _ mark: String) -> some View {
        VStack(spacing: 0) {
            Text(mark)
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(color)
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .background(CheinColor.primaryFill, in: Circle())
            Capsule().fill(color).frame(height: CheinSpace.side)
            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight)
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(CheinColor.ground)
                        .frame(width: CheinSpace.side, height: CheinSpace.sectionTop)
                }
        }
        .frame(maxWidth: .infinity)
    }

    private var seal: some View {
        Text("印")
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(CheinColor.primaryFill)
            .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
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
    @Published var uploading = ""
    @Published var reveal = false

    func blank() {
        name = ""; industry = []; phone = ""; address = ""
        days = [true, true, true, true, true, false, false]
        start = "09:00"; end = "21:00"; hoursSet = false; desc = ""
        license = false; brandCount = 0; realName = ""; idCard = ""; consent = false
        reveal = false
    }

    func prepare(for state: String) {
        let filled: Set<String> = ["step2", "step3", "step4", "submitting", "failed", "success", "applied", "rejected", "approved", "has-clubs"]
        if state == "normal" || state == "step1" {
            if name.isEmpty == false, state == "normal" { blank() }
        }
        if filled.contains(state), name.isEmpty { fill() }
    }

    func fill() {
        name = "河畔咖啡"
        industry = ["咖啡", "烘焙甜品"]
        phone = "138 0000 0000"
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
            L02MerchantCopy.industries.first { $0.zh == key }?.l02(lang) ?? key
        }.joined(separator: lang == .en ? ", " : "、")
    }

    func hoursText(_ lang: CheinLang) -> String {
        guard hoursSet else { return "" }
        let on = days.enumerated().compactMap { $0.element ? $0.offset : nil }
        let label: String
        if on.count == 7 {
            label = CheinCopy(zh: "每天", en: "Every day").l02(lang)
        } else if on == [0, 1, 2, 3, 4] {
            label = CheinCopy(zh: "周一至周五", en: "Mon–Fri").l02(lang)
        } else {
            label = on.map { L02MerchantCopy.days[$0].l02(lang) }.joined(separator: lang == .en ? " " : "、")
        }
        return "\(label) \(start)–\(end)"
    }

    func gap(_ step: Int) -> CheinCopy? {
        switch step {
        case 1:
            if name.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写店铺名称", en: "Enter the shop name") }
            if industry.isEmpty { return CheinCopy(zh: "请选择行业类型", en: "Pick an industry") }
            let digits = phone.filter(\.isNumber)
            if digits.isEmpty { return CheinCopy(zh: "请填写联系电话", en: "Enter a phone number") }
            if digits.count != 11 || !digits.hasPrefix("1") { return CheinCopy(zh: "手机号格式不对，应为 11 位", en: "Invalid phone number: use 11 digits") }
        case 2:
            if address.isEmpty { return CheinCopy(zh: "请选择店铺地址", en: "Pick the shop address") }
            if !hoursSet { return CheinCopy(zh: "请设置经营时间", en: "Set opening hours") }
        case 3:
            if !license { return CheinCopy(zh: "请上传营业执照", en: "Upload your business license") }
        case 4:
            if realName.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") }
            if !validID { return CheinCopy(zh: idCard.isEmpty ? "请填写身份证号" : "身份证号应为 18 位", en: idCard.isEmpty ? "Enter your ID number" : "ID number must be 18 digits") }
            if !consent { return CheinCopy(zh: "请先勾选同意", en: "Check the box to agree first") }
        default:
            break
        }
        return nil
    }

    func issue(_ key: String, _ lang: CheinLang) -> String? {
        guard reveal, let gap = gap(stepFor(key)) else { return nil }
        let keys = ["name", "industry", "phone", "address", "hours", "license", "realName", "idCard", "consent"]
        guard keys.contains(key) else { return nil }
        let current = keys.first { fieldFails($0) }
        return current == key ? gap.l02(lang) : nil
    }

    private func stepFor(_ key: String) -> Int {
        switch key {
        case "name", "industry", "phone": return 1
        case "address", "hours": return 2
        case "license": return 3
        default: return 4
        }
    }

    private func fieldFails(_ key: String) -> Bool {
        switch key {
        case "name": return name.trimmingCharacters(in: .whitespaces).isEmpty
        case "industry": return industry.isEmpty
        case "phone":
            let digits = phone.filter(\.isNumber)
            return digits.count != 11 || !digits.hasPrefix("1")
        case "address": return address.isEmpty
        case "hours": return !hoursSet
        case "license": return !license
        case "realName": return realName.trimmingCharacters(in: .whitespaces).isEmpty
        case "idCard": return !validID
        case "consent": return !consent
        default: return false
        }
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
