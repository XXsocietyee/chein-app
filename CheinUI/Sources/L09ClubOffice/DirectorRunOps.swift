import CheinDesign
import CheinRoute
import SwiftUI

/// 场次控制 on the live console (H4 进行中 / 已暂停): the shared-run operations the server offers this person
/// (暂停 / 恢复 / 中止 / 取消本局, 确认到达, 工作人员指导完成, 改到备用站点) and 默认结局收尾. Data from
/// `L09DirectorRunOps`; hidden when the provider has none, the read says this session has no shared run, or nothing is
/// offered. Each operation is a form, then a system confirmation, then one request; the button is off while it runs.
/// A lost answer says so, reads the run again and stays locked until that read came back.
struct L09DirRunSection: View {
    let ops: L09DirectorRunOps
    let activityID: Int
    /// The console's own write is open (sending or lost): nothing here may be sent meanwhile.
    let consoleLocked: Bool
    /// Reads the console again after an answer.
    let onAnswered: () async -> Void

    private enum Sheet: Identifiable, Equatable {
        case action(L09DirRunAction)
        case fallback

        var id: String {
            switch self {
            case .action(let action): action.rawValue
            case .fallback: "fallback"
            }
        }
    }

    /// nil while the first read runs.
    @State private var read: L09DirRunRead?
    @State private var reading = false
    @State private var busy = false
    /// After a lost answer, until a read of the run came back.
    @State private var locked = false
    @State private var sheet: Sheet?
    @State private var draft: [String: String] = [:]
    @State private var fallbackReason = ""
    @State private var formLine: CheinCopy?
    @State private var confirming = false
    @State private var sentTick = 0

    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var blocked: Bool { busy || locked || consoleLocked }

    var body: some View {
        Group {
            switch read {
            case nil:
                loadingRow
            case .failed?:
                VStack(alignment: .leading, spacing: 0) {
                    L09DirSection(title: CheinCopy(zh: "场次控制", en: "Run control"))
                    OfficeInlineError(title: CheinCopy(zh: "场次控制读取失败", en: "Couldn't load run control"),
                                      actionTitle: CheinCopy(zh: "重新读取", en: "Reload"), busy: reading,
                                      action: { Task { @MainActor in _ = await load() } })
                }
            case .unavailable?:
                EmptyView()
            case .ready(let desk)?:
                if !desk.isEmpty { section(desk) }
            }
        }
        .task(id: activityID) { _ = await load() }
        .clubSheet(item: $sheet, kind: { (_: Sheet) -> CheinPresentationKind in .tall }) { (item: Sheet) in
            form(item)
        }
        .cheinHaptic(.medium, trigger: sentTick)
    }

    // MARK: Reads and writes

    /// Nil when a read was already under way.
    @discardableResult
    private func load() async -> L09DirRunRead? {
        guard !reading else { return nil }
        reading = true
        let next: L09DirRunRead = await ops.l09RunRead(activityID: activityID)
        reading = false
        withAnimation(CheinMotion.push) { read = next }
        if case .ready = next { locked = false }
        return next
    }

    private func send(_ item: Sheet) {
        guard !blocked else { return }
        busy = true
        formLine = nil
        sentTick += 1
        let snapshot: [String: String] = draft
        let reason: String = fallbackReason
        Task { @MainActor in
            let outcome: L09DirRunOutcome
            switch item {
            case .action(let action): outcome = await ops.l09RunSend(activityID: activityID, action: action, draft: snapshot)
            case .fallback: outcome = await ops.l09FallbackSend(activityID: activityID, reason: reason)
            }
            busy = false
            if case .invalid(let invalid) = outcome {
                formLine = L09DirRunPlan.invalidLine(invalid)
                return
            }
            let lost: Bool = L09DirRunPlan.locks(outcome)
            if lost { locked = true }
            let line: (CheinCopy, CheinHaptic)? = L09DirRunPlan.report(outcome, fallback: item == .fallback)
            if L09DirRunPlan.closesForm(outcome) || lost {
                sheet = nil
                draft = [:]
                fallbackReason = ""
                // A lost answer is said once the read below came back.
                if let line, !lost { office.report(line.0, line.1) }
            } else {
                // The form stays open with what was entered; its line says why.
                formLine = line?.0
            }
            await onAnswered()
            let next: L09DirRunRead? = await load()
            if lost {
                let after: (CheinCopy, CheinHaptic) = L09DirRunPlan.reread(next)
                office.report(after.0, after.1)
            }
        }
    }

    // MARK: Section

    private var loadingRow: some View {
        HStack(spacing: CheinSpace.side) {
            ProgressView()
            OfficeText(copy: CheinCopy(zh: "正在读取场次控制", en: "Loading run control"), style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func section(_ desk: L09DirRunDesk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L09DirSection(title: CheinCopy(zh: "场次控制", en: "Run control"))
            if let status = L09DirRunPlan.statusLine(desk.status) {
                OfficeText(copy: status, style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            if locked {
                // At accessibility sizes the reload goes under the line.
                let layout: AnyLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
                    : AnyLayout(HStackLayout(spacing: CheinSpace.side))
                layout {
                    OfficeText(copy: CheinCopy(zh: "结果未确认", en: "Outcome unknown"), style: .subhead, weight: .semibold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(CheinCopy(zh: "重新读取", en: "Reload").text(lang)) { Task { @MainActor in _ = await load() } }
                        .buttonStyle(CheinButtonStyle(.secondary))
                        .frame(minHeight: CheinHit.minimum)
                        .disabled(reading)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                .accessibilityElement(children: .combine)
            }
            OfficeCard {
                ForEach(desk.actions) { action in
                    OfficeLine(title: L09DirRunPlan.title(action).text(lang),
                               titleColor: L09DirRunPlan.destructive(action) ? CheinColor.destructive : CheinColor.textPrimary,
                               action: blocked ? nil : { open(.action(action)) })
                        .opacity(blocked ? 0.4 : 1)
                }
                if desk.fallback {
                    OfficeLine(title: CheinCopy(zh: "默认结局收尾", en: "End with default ending").text(lang),
                               titleColor: CheinColor.destructive,
                               action: blocked ? nil : { open(.fallback) })
                        .opacity(blocked ? 0.4 : 1)
                }
            }
        }
    }

    private func open(_ item: Sheet) {
        guard !blocked else { return }
        draft = [:]
        fallbackReason = ""
        formLine = nil
        sheet = item
    }

    // MARK: Forms

    @ViewBuilder private func form(_ item: Sheet) -> some View {
        switch item {
        case .action(let action): actionForm(action)
        case .fallback: fallbackForm
        }
    }

    private func actionForm(_ action: L09DirRunAction) -> some View {
        let fields: [L09DirRunField] = ops.l09RunFields(activityID: activityID, action: action, draft: draft)
        let ready: Bool = !fields.isEmpty && L09DirRunPlan.complete(fields, draft: draft)
        return OfficeTallSheet(title: L09DirRunPlan.title(action)) {
            ForEach(fields) { field in
                fieldView(field)
            }
            if let formLine {
                OfficeText(copy: formLine, style: .footnote, color: CheinColor.destructive)
            }
        } dock: {
            CheinButton(busy ? CheinCopy(zh: "正在发送", en: "Sending").text(lang) : CheinCopy(zh: "继续", en: "Continue").text(lang),
                        enabled: ready && !blocked, haptic: .light) {
                confirming = true
            }
        }
        .confirmationDialog(L09DirRunPlan.confirmTitle(action).text(lang), isPresented: $confirming, titleVisibility: .visible) {
            let role: ButtonRole? = L09DirRunPlan.destructive(action) ? ButtonRole.destructive : nil
            Button(L09DirRunPlan.title(action).text(lang), role: role) {
                send(.action(action))
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(L09DirRunPlan.confirmMessage(action).text(lang))
        }
    }

    /// 默认结局收尾: the reason (1–500 characters), then a confirmation that names the result.
    private var fallbackForm: some View {
        let reason: String = fallbackReason.trimmingCharacters(in: .whitespacesAndNewlines)
        return OfficeTallSheet(title: CheinCopy(zh: "默认结局收尾", en: "End with default ending")) {
            CheinTextField(CheinCopy(zh: "收尾原因", en: "Reason").text(lang), text: $fallbackReason,
                           limit: L09DirRunPlan.fallbackLimit, multiline: true, submitLabel: .done)
            if let formLine {
                OfficeText(copy: formLine, style: .footnote, color: CheinColor.destructive)
            }
        } dock: {
            CheinButton(busy ? CheinCopy(zh: "正在发送", en: "Sending").text(lang) : CheinCopy(zh: "继续", en: "Continue").text(lang),
                        enabled: L09DirRunPlan.fallbackReasonValid(fallbackReason) && !blocked, haptic: .light) {
                confirming = true
            }
        }
        .confirmationDialog(CheinCopy(zh: "按默认结局结束本场？", en: "End this session with the default ending?").text(lang),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button(CheinCopy(zh: "结束本场", en: "End session").text(lang), role: .destructive) { send(.fallback) }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "所有队伍按默认结局收尾，此操作不可撤销。原因：\(reason)",
                           en: "Every team ends with the default ending. This can't be undone. Reason: \(reason)").text(lang))
        }
    }

    @ViewBuilder private func fieldView(_ field: L09DirRunField) -> some View {
        let title: CheinCopy = L09DirRunPlan.fieldTitle(field.prompt)
        switch field.kind {
        case .text(let multiline):
            CheinTextField(title.text(lang), text: binding(field), limit: field.limit, multiline: multiline, submitLabel: .done)
        case .choice(let options):
            VStack(alignment: .leading, spacing: 0) {
                L09DirGroupTitle(copy: title, inset: false)
                OfficeWrap(spacing: OfficeFilterChip.spacing) {
                    ForEach(options) { option in
                        let on: Bool = draft[field.id] == option.id
                        OfficeFilterChip(L09DirRunPlan.choiceTitle(option, field: field.id).text(lang), isOn: on) {
                            // A second tap clears the choice (确认对象 is optional beside 任务).
                            draft[field.id] = on ? "" : option.id
                            formLine = nil
                        }
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        case .toggle:
            Toggle(isOn: Binding<Bool>(get: { draft[field.id] == "true" },
                                       set: { (value: Bool) in draft[field.id] = value ? "true" : ""; formLine = nil })) {
                OfficeText(copy: title, style: .body)
            }
            .tint(CheinColor.textPrimary)
            .frame(minHeight: CheinHit.minimum)
        }
    }

    private func binding(_ field: L09DirRunField) -> Binding<String> {
        Binding<String>(get: { draft[field.id] ?? "" },
                        set: { (value: String) in
                            draft[field.id] = String(value.prefix(field.limit))
                            formLine = nil
                        })
    }
}
