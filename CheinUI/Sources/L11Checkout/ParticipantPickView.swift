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
                CheinButton(t("确认（已选 \(store.picked.count)/\(store.need)）", "Confirm (selected \(store.picked.count)/\(store.need))")) {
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
                    Text(t(
                        "已选满 \(store.need) 位参与人，取消一位后可换人",
                        "Selection full \(store.need) participants; cancel one to swap in someone else"
                    ))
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
                            .frame(height: 1)
                            .padding(.leading, CheinSpace.rowHeight)
                    }
                    HStack(spacing: CheinRadius.s) {
                        Button {
                            store.toggleParticipant(person.id, lang: lang)
                        } label: {
                            HStack(spacing: CheinRadius.s) {
                                L11Radio(isOn: store.picked.contains(person.id))
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    Text(person.name)
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(person.phone)
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: CheinRadius.xs)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(store.picked.contains(person.id) ? .isSelected : [])
                        Button {
                            store.beginEditParticipant(person.id)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textTertiary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t("编辑\(person.name)", "Edit \(person.name)"))
                    }
                    .padding(.leading, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            L11Pill(title: t("新增参与人信息", "Add participant info"), systemImage: "plus", kind: .secondary) {
                store.beginAddParticipant()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            Text(t("参与人信息仅用于报名核验，只会提供给你报名的活动主办方。", "Attendee info is used only for sign-up verification and shared only with the host of the event you sign up for."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side * 2)
                .padding(.top, CheinRadius.s)
        }
    }

    private var needLine: String {
        let count = store.picked.count
        if store.need == 1 {
            return t("本单需要 1 位参与人 · 已选 \(count)", "This order needs 1 participant · Selected \(count)")
        }
        return t("本单需要 \(store.need) 位参与人 · 已选 \(count)", "This order needs \(store.need) participants · Selected \(count)")
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11ParticipantForm: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center) {
                    Text(store.editingID == nil ? t("新增参与人", "Add participant") : t("编辑参与人", "Edit participants"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.s)
                    CheinGlassClose { store.sheet = nil }
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(t("姓名", "Name"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(
                        t("与证件一致的姓名", "Name matching your ID"),
                        text: Binding(get: { store.formName }, set: { store.formName = String($0.prefix(20)) })
                    )
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(t("手机号", "Phone number"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(
                        t("11 位手机号", "11-digit phone number"),
                        text: Binding(get: { store.formPhone }, set: { store.formPhone = String($0.filter(\.isNumber).prefix(11)) })
                    )
                }
                HStack {
                    Spacer()
                    CheinFormConfirm(isComplete: store.participantFormComplete, missing: store.participantMissing(lang: lang)) {
                        store.saveParticipant(lang: lang)
                    }
                    Spacer()
                }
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

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

#Preview("Participants") {
    L11CheckoutRoot(pageID: "participant-pick", state: "normal")
}

#Preview("Participants full") {
    L11CheckoutRoot(pageID: "participant-pick", state: "max")
        .environment(\.cheinLang, .en)
}

#Preview("Participants empty") {
    L11CheckoutRoot(pageID: "participant-pick", state: "empty")
}
