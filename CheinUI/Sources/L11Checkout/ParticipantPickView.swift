import SwiftUI
import CheinDesign

struct ParticipantPickView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    private var state: String { store.participantState }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if state == "error" {
                L11Status(
                    systemImage: "wifi.exclamationmark",
                    title: t("参与人信息加载失败", "Couldn't load attendee info"),
                    actionTitle: t("重新读取", "Reload"),
                    action: { store.participantState = "normal" }
                )
            } else if state == "empty" || store.participants.isEmpty {
                L11Status(
                    systemImage: "person",
                    title: t("还没有参与人信息", "No participant info yet"),
                    detail: t("报名活动需要参与人的姓名和手机号", "Signing up requires the participant's name and phone number"),
                    actionTitle: t("新增参与人信息", "Add participant info"),
                    action: { store.beginAddParticipant() }
                )
            } else {
                list
            }
        }
        .safeAreaInset(edge: .bottom) {
            if state == "loading" || state == "error" || state == "empty" || store.participants.isEmpty {
                EmptyView()
            } else {
                L11Pill(title: t("确认（已选 \(store.picked.count)/\(store.need)）", "Confirm (selected \(store.picked.count)/\(store.need))")) {
                    store.confirmParticipantPage(lang: lang)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .background(.ultraThinMaterial)
            }
        }
        .l11Nav(title: t("参与人信息", "Attendee info"), back: { store.pop() }, trailing: { plus })
        .onAppear {
            guard store.openFormOnAppear else { return }
            store.openFormOnAppear = false
            store.beginAddParticipant()
        }
    }

    @ViewBuilder
    private var plus: some View {
        if state == "loading" || state == "error" {
            EmptyView()
        } else {
            L11GlassIcon(systemImage: "plus", label: t("新增", "Add")) {
                store.beginAddParticipant()
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.need > 1 && store.picked.count >= store.need {
                Text(t("已选满 \(store.need) 位参与人，取消一位后可换人", "Selection full: \(store.need) participants; cancel one to swap in someone else"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
            } else {
                Text(t("本单需要 \(store.need) 位参与人 · 已选 \(store.picked.count)", "This order needs \(store.need) participants · Selected \(store.picked.count)"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
            }
            L11Card {
                ForEach(store.participants, id: \.id) { person in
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
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: CheinRadius.xs)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(store.picked.contains(person.id) ? .isSelected : .isButton)
                        Button {
                            store.beginEditParticipant(person.id)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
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
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}
