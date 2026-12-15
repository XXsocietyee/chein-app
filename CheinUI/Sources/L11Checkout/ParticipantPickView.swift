import SwiftUI
import CheinDesign

struct ParticipantPickView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @State private var reloading = false

    private var state: String { store.participantState }
    private var showsList: Bool {
        (state == "normal" || state == "max") && store.participants.isEmpty == false
    }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton(kind: .list)
            } else if state == "error" {
                L11Status(
                    systemImage: "exclamationmark.triangle",
                    title: t("参与人信息加载失败", "Couldn't load attendee info"),
                    detail: t("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                    actionTitle: t("重试", "Retry"),
                    busy: reloading,
                    action: {
                        guard reloading == false else { return }
                        reloading = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(900))
                            reloading = false
                            store.participantState = "normal"
                        }
                    }
                )
            } else if state == "empty" || store.participants.isEmpty {
                emptyState
            } else if state == "normal" || state == "max" {
                list
            } else {
                list
            }
        }
        .safeAreaInset(edge: .bottom) {
            if showsList {
                CheinButton(confirmTitle) {
                    store.confirmParticipantPage(lang: lang)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinSpace.sectionTop)
                .background(
                    LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .center)
                )
            }
        }
        .l11Nav(title: t("参与人信息", "Attendee info"), back: { store.pop() }, trailing: { plus })
        .onAppear {
            guard store.openFormOnAppear else { return }
            store.openFormOnAppear = false
            store.beginAddParticipant()
        }
    }

    private var emptyState: some View {
        L11Status(
            systemImage: "person",
            title: t("还没有参与人信息", "No participant info yet"),
            detail: t("报名活动需要参与人的姓名和手机号", "Signing up requires the participant's name and phone number"),
            actionTitle: t("新增参与人信息", "Add participant info"),
            action: { store.beginAddParticipant() }
        )
    }

    private var plus: some View {
        L11GlassIcon(systemImage: "plus", label: t("新增", "Add")) {
            store.beginAddParticipant()
        }
    }

    private var list: some View {
        let full = store.need > 1 && store.picked.count >= store.need
        return VStack(alignment: .leading, spacing: 0) {
            if full {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    Image(systemName: "info.circle")
                        .font(.chein(.body))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    Text(fullBanner)
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.accent)
                .padding(.horizontal, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            } else {
                Text(needLine)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side * 2)
                    .padding(.top, CheinSpace.sectionTop)
            }
            L11Card {
                ForEach(Array(store.participants.enumerated()), id: \.element.id) { index, person in
                    if index > 0 {
                        Rectangle()
                            .fill(CheinColor.textTertiary.opacity(0.35))
                            .frame(height: 0.5)
                            .padding(.leading, 50)
                    }
                    HStack(spacing: CheinRadius.s) {
                        Button {
                            store.toggleParticipant(person.id, lang: lang)
                        } label: {
                            HStack(spacing: CheinRadius.s) {
                                // Prototype: 22 pt radio laid out flush (its 44 pt hit area overhangs by 11 pt).
                                L11Radio(isOn: store.picked.contains(person.id))
                                    .padding(.horizontal, -11)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(person.name)
                                        .font(.chein(.subhead, weight: .medium))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(person.phone)
                                        .font(.chein(.footnote))
                                        .monospacedDigit()
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: CheinRadius.xs)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L11PressStyle())
                        .accessibilityAddTraits(store.picked.contains(person.id) ? .isSelected : [])
                        Button {
                            store.beginEditParticipant(person.id)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textTertiary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L11PressStyle())
                        .accessibilityLabel(editLabel(person.name))
                    }
                    .padding(.leading, CheinSpace.side)
                    .padding(.trailing, CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .l11Stagger(index, step: 0.04)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            L11Pill(title: t("新增参与人信息", "Add participant info"), systemImage: "plus", kind: .secondary) {
                store.beginAddParticipant()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            Text(t("参与人信息仅用于报名核验，只会提供给你报名的活动主办方。", "Attendee info is used only for sign-up verification and shared only with the host of the event you sign up for."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, 7)
        }
    }

    private var needLine: String {
        let count = store.picked.count
        switch (store.need, count) {
        case (1, 1):
            return t("本单需要 1 位参与人 · 已选 1", "This order needs 1 participant · Selected 1")
        case (2, 0):
            return t("本单需要 2 位参与人 · 已选 0", "This order needs 2 participants · Selected 0")
        case (2, 2):
            return t("本单需要 2 位参与人 · 已选 2", "This order needs 2 participants · Selected 2")
        case (1, _):
            return t("本单需要 1 位参与人 · 已选 \(count)", "This order needs 1 participant · Selected \(count)")
        default:
            return t("本单需要 \(store.need) 位参与人 · 已选 \(count)", "This order needs \(store.need) participants · Selected \(count)")
        }
    }

    private var fullBanner: String {
        return t("已选满 \(store.need) 位参与人，取消一位后可换人", "All \(store.need) attendees selected. Deselect one to swap someone in")
    }

    private var confirmTitle: String {
        switch (store.picked.count, store.need) {
        case (0, 2): t("确认（已选 0/2）", "Confirm (selected 0/2)")
        case (1, 2): t("确认（已选 1/2）", "Confirm (selected 1/2)")
        case (2, 2): t("确认（已选 2/2）", "Confirm (selected 2/2)")
        case (1, 1): t("确认（已选 1/1）", "Confirm (selected 1/1)")
        default: t("确认（已选 \(store.picked.count)/\(store.need)）", "Confirm (selected \(store.picked.count)/\(store.need))")
        }
    }

    private func editLabel(_ name: String) -> String {
        switch name {
        case "林野": t("编辑林野", "Edit Lin Ye")
        case "阿柚": t("编辑阿柚", "Edit A-You")
        case "小满": t("编辑小满", "Edit Xiao Man")
        default: t("编辑\(name)", "Edit \(name)")
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11ParticipantForm: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @State private var tried = false
    @State private var nameShake = 0
    @State private var phoneShake = 0

    private var nameError: String? {
        guard tried, store.formName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return t("请填写姓名", "Enter your name")
    }

    private var phoneError: String? {
        guard tried else { return nil }
        let digits = store.formPhone.replacingOccurrences(of: " ", with: "")
        if digits.count == 11, digits.first == "1", digits.allSatisfy(\.isNumber) { return nil }
        return t("请输入 11 位手机号", "Enter an 11-digit phone number")
    }

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ZStack {
                    Text(store.editingID == nil ? t("新增参与人", "Add participant") : t("编辑参与人", "Edit participants"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinHit.minimum)
                    HStack {
                        CheinGlassClose { store.sheet = nil }
                        Spacer()
                        CheinFormConfirm(isComplete: true, missing: "", action: save)
                    }
                }
                .l11SheetHeader()
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(t("姓名", "Name"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(
                        t("与证件一致的姓名", "Name matching your ID"),
                        text: Binding(get: { store.formName }, set: { store.formName = String($0.prefix(20)) })
                    )
                    .textContentType(.name)
                    .overlay { fieldStroke(nameError != nil) }
                    .l11Shake(nameShake)
                    fieldHint(nameError)
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(t("手机号", "Phone number"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(
                        t("11 位手机号", "11-digit phone number"),
                        text: Binding(get: { store.formPhone }, set: { store.formPhone = String($0.filter(\.isNumber).prefix(11)) })
                    )
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .overlay { fieldStroke(phoneError != nil) }
                    .l11Shake(phoneShake)
                    fieldHint(phoneError)
                }
                CheinButton(t("保存", "Save")) { save() }
                if store.editingID != nil {
                    L11Pill(title: t("删除参与人", "Remove attendee"), kind: .destructive) {
                        store.dialog = .deleteParticipant
                        store.pulse(.warning)
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func save() {
        guard store.participantFormComplete else {
            tried = true
            if nameError != nil { nameShake += 1 }
            if phoneError != nil { phoneShake += 1 }
            store.pulse(.warning)
            return
        }
        store.saveParticipant(lang: lang)
    }

    private func fieldStroke(_ on: Bool) -> some View {
        CheinRadius.continuous(CheinRadius.m)
            .strokeBorder(on ? CheinColor.destructive : Color.clear, lineWidth: 1.5)
            .animation(CheinMotion.press, value: on)
            .allowsHitTesting(false)
    }

    /// The prototype keeps a one-line hint slot under every field so the form never jumps.
    private func fieldHint(_ error: String?) -> some View {
        Text(error ?? " ")
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(error == nil)
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

#Preview("Participants") {
    L11CheckoutRoot(pageID: "participant-pick", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Participants full") {
    L11CheckoutRoot(pageID: "participant-pick", state: "max")
        .l11CheckoutPreview(true)
        .environment(\.cheinLang, .en)
}

#Preview("Participants empty") {
    L11CheckoutRoot(pageID: "participant-pick", state: "empty")
        .l11CheckoutPreview(true)
}
