import SwiftUI
import CheinDesign

/// One saved person for the live choice. `phone` is already masked by the caller.
public struct L11LivePerson: Identifiable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let phone: String?

    public init(id: Int, name: String, phone: String?) {
        self.id = id
        self.name = name
        self.phone = phone
    }
}

/// What the live participant read says.
public enum L11LivePickPhase: Equatable, Sendable {
    case loading, failed, ready
}

/// The approved `participant-pick` page (proto zzz-r2-1219f.js `participant-pick`, native `ParticipantPickView`) for
/// the live sign-up: radio rows, `本单需要 1 位 · 已选 n`, 新增参与人, the privacy line and 确认 · n/1. One person per
/// sign-up. The choice applies only on 确认 (`onConfirm`); every read and write stays with the caller.
public struct L11LiveParticipantPick: View {
    @Environment(\.cheinLang) private var lang
    private let phase: L11LivePickPhase
    private let people: [L11LivePerson]
    /// The flow's current choice; the page follows it (a person just added is selected by the flow).
    private let selectedID: Int?
    private let stale: Bool
    private let onConfirm: (Int) -> Void
    private let onAdd: (() -> Void)?
    private let onManage: (() -> Void)?
    private let onRetry: () -> Void
    @State private var picked: Int?
    /// Native audit 1224 #20: counts the moments a row becomes the chosen one, for the kit's selection tick.
    @State private var pickTick = 0

    public init(phase: L11LivePickPhase, people: [L11LivePerson], selectedID: Int?, stale: Bool = false,
                onConfirm: @escaping (Int) -> Void, onAdd: (() -> Void)?, onManage: (() -> Void)?,
                onRetry: @escaping () -> Void) {
        self.phase = phase
        self.people = people
        self.selectedID = selectedID
        self.stale = stale
        self.onConfirm = onConfirm
        self.onAdd = onAdd
        self.onManage = onManage
        self.onRetry = onRetry
        _picked = State(initialValue: Self.kept(selectedID, in: people))
    }

    /// The choice only while that person is still listed; a removed person leaves nothing picked (确认 is off).
    static func kept(_ id: Int?, in people: [L11LivePerson]) -> Int? {
        guard let id, people.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    /// The list changed: keep the mark, else take the flow's choice if it arrived before its person was listed
    /// (新增参与人). A removed person is gone from both, so the mark clears (ui-3 12-24).
    static func afterListChange(picked: Int?, selected: Int?, people: [L11LivePerson]) -> Int? {
        kept(picked, in: people) ?? kept(selected, in: people)
    }

    public var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
        }
        // ui-3 review 12-24 point 2: follow the flow's new selection (新增参与人 selects the new person), and drop a
        // person who is no longer listed (removed in 管理参与人) so 确认 cannot confirm someone who is gone.
        .onChange(of: selectedID) { _, next in picked = Self.kept(next, in: people) }
        .onChange(of: people) { _, next in picked = Self.afterListChange(picked: picked, selected: selectedID, people: next) }
        // #20: one selection tick when a row becomes chosen, through the kit so 触感反馈 off is obeyed.
        .onChange(of: picked) { _, now in if now != nil { pickTick += 1 } }
        .cheinHaptic(.selection, trigger: pickTick)
        .navigationTitle(t("参与人", "Participant info"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if let onAdd {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onAdd) {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(Text(t("新增参与人", "Add participant")))
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            L11Skeleton(kind: .list)
        case .failed:
            L11Status(systemImage: "wifi.slash", title: t("参与人加载失败", "Couldn’t load participant info"),
                      detail: t("检查网络后重试", "Check your connection and try again"),
                      actionTitle: t("重试", "Try again"), action: onRetry)
        case .ready:
            if people.isEmpty {
                L11Status(systemImage: "person.fill", title: t("还没有参与人", "No participant info yet"),
                          actionTitle: onAdd == nil ? nil : t("新增参与人", "Add participant"), action: onAdd)
            } else {
                list
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if stale {
                L11StatusRow(symbol: "arrow.clockwise", title: t("参与人信息暂未更新", "Participant info not updated"),
                             value: t("重试", "Retry"), action: onRetry)
                    .padding(.top, 8)
            }
            CheinPaperList {
                ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                    row(person, index: index)
                }
            }
            .padding(.top, 8)
            foot(t("本单需要 1 位 · 已选 \(picked == nil ? 0 : 1)", "1 needed · \(picked == nil ? 0 : 1) picked"))
            if onAdd != nil || onManage != nil {
                CheinPaperList {
                    if let onAdd {
                        CheinPaperRow(t("新增参与人", "Add participant"), titleWeight: .semibold, action: onAdd) {
                            CheinPaperLeadIcon("plus")
                        }
                    }
                    if let onManage {
                        CheinPaperRow(t("管理参与人", "Manage participant info"), separator: onAdd == nil ? nil : 70,
                                      titleWeight: .semibold, action: onManage) {
                            CheinPaperLeadIcon("person.2")
                        }
                    }
                }
            }
            foot(t("仅提供给本场主办方核验", "Only shared with this event’s organizer"))
            L11DockButton(title: t("确认 · \(picked == nil ? 0 : 1)/1", "Confirm · \(picked == nil ? 0 : 1)/1"),
                          enabled: picked != nil) {
                if let picked { onConfirm(picked) }
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.top, 32)
            .padding(.bottom, 16)
        }
    }

    private func row(_ person: L11LivePerson, index: Int) -> some View {
        let selected = picked == person.id
        return Button {
            picked = person.id
        } label: {
            HStack(spacing: 14) {
                L11PaperRadio(isOn: selected)
                VStack(alignment: .leading, spacing: 3) {
                    Text(person.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let phone = person.phone, !phone.isEmpty {
                        Text(phone)
                            .font(.chein(.subhead))
                            .monospacedDigit()
                            .foregroundStyle(CheinPaper.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("registration.participantSheet.row.\(person.id)")
        .overlay(alignment: .top) {
            if index > 0 { CheinPaperHairline(inset: 54) }
        }
    }

    private func foot(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinPaperMetric.side + 4)
            .padding(.top, 8)
            .padding(.bottom, 12)
    }

    private func t(_ zh: String, _ en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}
