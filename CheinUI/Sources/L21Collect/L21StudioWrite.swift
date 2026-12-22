import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - sc-make (L21Studio): two sentences
//
// The object on light ground, turned with a finger; the name (20) and the story (120) typed right under it like in a
// letter; the count only near the limit. 一直都在 / 这几天 / 这几点. Everything is kept as a draft on the phone.
// After the server's price / offer rule the sentence it hit is marked until it is edited.

struct L21StudioWrite: View {
    @ObservedObject var flow: L21StudioFlow
    var focus: FocusState<L21StudioPage.Field?>.Binding
    let state: String
    let send: () -> Void

    @Environment(\.cheinLang) private var lang
    /// Fields opened for editing after their marked sentence was tapped.
    @State private var editing: Set<L21StudioFlow.TextKind> = []
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                reason
                model
                    .frame(height: 230)
                if let marks = marks(.name) {
                    markedButton(.name, marks, font: .chein(.largeTitle, weight: .bold), label: t("名字，有一句要改", "Name; one part has to change"))
                } else {
                    TextField("", text: text(\.name), prompt: Text(t("它叫什么", "What is it called")))
                        .font(.chein(.largeTitle, weight: .bold))
                        .multilineTextAlignment(.center)
                        .textFieldStyle(.plain)
                        .foregroundStyle(L21StudioInk.ink)
                        .focused(focus, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focus.wrappedValue = .story }
                        .accessibilityLabel(Text(t("名字", "Name")))
                }
                count(flow.draft.name, limit: L21StudioText.nameLimit)
                story
                count(flow.draft.story, limit: L21StudioText.storyLimit)
                CheinSegmentedChoice(t("什么时候能找到", "When people can find it"), selection: kind, options: [
                    (L21StudioWhen.Kind.always, t("一直都在", "Always")),
                    (L21StudioWhen.Kind.days, t("这几天", "These days")),
                    (L21StudioWhen.Kind.hours, t("这几点", "These hours"))
                ])
                .padding(.top, 8)
                when
                    .padding(.top, 12)
                if let note = flow.note {
                    Text(note)
                        .font(.chein(.footnote))
                        .foregroundStyle(L21StudioInk.soft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        // Never cut while a word is being composed (pinyin): a field is cut to the server's length when it is left.
        .onChange(of: focus.wrappedValue) { old, _ in
            switch old {
            case .name: flow.clip(.name)
            case .story: flow.clip(.story)
            case .hint: flow.clip(.hint)
            case nil: break
            }
        }
        .cheinFormDock {
            CheinCapsuleButton(t("交去审核", "Send for review"), isLoading: flow.busy || state == "f-loading") { send() }
                .disabled(!flow.canSend || state == "f-loading")
        }
    }

    // MARK: pieces

    @ViewBuilder private var reason: some View {
        if state == "rejected" || flow.state == "f-error" {
            VStack(alignment: .leading, spacing: 2) {
                Text(state != "rejected" && flow.hasMarks ? t("改一下标出来的那句", "Change the marked sentence") : t("没通过", "Sent back"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(L21StudioInk.ink)
                Text(state == "rejected" ? (flow.item?.reviewReason ?? "") : (flow.textRejected ?? ""))
                    .font(.chein(.subhead))
                    .foregroundStyle(L21StudioInk.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var model: some View {
        if let file = flow.draft.model {
            L21StudioModelView(file: L21StudioFiles.url(for: file.relativePath), label: t("模型，可以转", "The model; it turns"))
        } else if flow.draft.modelAssetID != nil {
            L21StudioModelView(file: nil, label: t("已交的模型", "The model already sent"))
        } else if CheinData.samplesAllowed {
            L21StudioModelView(file: nil, label: t("模型，可以转", "The model; it turns"))
        } else {
            VStack(spacing: 8) {
                Text(t("还没有模型", "No model yet"))
                    .font(.chein(.subhead))
                    .foregroundStyle(L21StudioInk.soft)
                Button(flow.canScan ? t("去扫", "Scan it") : t("选择文件", "Choose a file")) {
                    flow.state = flow.canScan ? "intro" : "no-lidar"
                }
                .buttonStyle(.cheinPrimary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The marked sentences of a field the server's answer was about, until the person taps to edit it.
    private func marks(_ field: L21StudioFlow.TextKind) -> [Range<String.Index>]? {
        let found = flow.flagged(field)
        return found.isEmpty || editing.contains(field) ? nil : found
    }

    private func markedButton(_ field: L21StudioFlow.TextKind, _ ranges: [Range<String.Index>], font: Font, label: String) -> some View {
        Button {
            editing.insert(field)
            switch field {
            case .name: focus.wrappedValue = .name
            case .story: focus.wrappedValue = .story
            case .hint: focus.wrappedValue = .hint
            }
        } label: {
            Text(marked(flow.text(field), ranges))
                .font(font)
                .foregroundStyle(L21StudioInk.ink)
                .multilineTextAlignment(field == .hint ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: field == .hint ? .leading : .center)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(flow.text(field)))
        .accessibilityHint(Text(t("轻点修改", "Tap to edit")))
    }

    @ViewBuilder private var story: some View {
        if let marks = marks(.story) {
            markedButton(.story, marks, font: .chein(.body), label: t("它的故事，有一句要改", "Its story; one sentence has to change"))
                .padding(.horizontal, 14)
                .padding(.top, 8)
        } else {
            TextField("", text: text(\.story), prompt: Text(t("它是怎么来的", "How it came to be")), axis: .vertical)
                .font(.chein(.body))
                .lineLimit(2...8)
                .multilineTextAlignment(.center)
                .textFieldStyle(.plain)
                .foregroundStyle(L21StudioInk.ink)
                .focused(focus, equals: .story)
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .accessibilityLabel(Text(t("它的故事", "Its story")))
        }
    }

    /// The flagged sentences on a grey mark with a line under them (not colour alone).
    private func marked(_ text: String, _ ranges: [Range<String.Index>]) -> AttributedString {
        var out = AttributedString(text)
        for range in ranges {
            guard let lower = AttributedString.Index(range.lowerBound, within: out),
                  let upper = AttributedString.Index(range.upperBound, within: out) else { continue }
            out[lower..<upper][AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self] = L21StudioInk.mark
            out[lower..<upper][AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self] = .single
        }
        return out
    }

    @ViewBuilder private func count(_ text: String, limit: Int) -> some View {
        if let left = L21StudioText.remaining(text, limit: limit) {
            Text(left >= 0 ? t("还能写 \(left) 字", "\(left) left") : t("多了 \(-left) 字", "\(-left) too many"))
                .font(.chein(.footnote).monospacedDigit())
                .foregroundStyle(L21StudioInk.soft)
                .padding(.top, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    // MARK: when

    private var kind: Binding<L21StudioWhen.Kind> {
        Binding(get: { flow.draft.when.kind }, set: { flow.draft.when.kind = $0; flow.save() })
    }

    @ViewBuilder private var when: some View {
        switch flow.draft.when.kind {
        case .always:
            Text(t("开着门就能找到", "Found whenever you are open"))
                .font(.chein(.subhead))
                .foregroundStyle(L21StudioInk.soft)
                .padding(.top, 14)
        case .days:
            days
        case .hours:
            hours
        }
    }

    private var days: some View {
        VStack(spacing: 6) {
            Grid(horizontalSpacing: 9) {
                GridRow {
                    dayCard(t("从", "From"), day: \.from)
                    dayCard(t("到", "To"), day: \.to)
                }
            }
            Text(daysLine)
                .font(.chein(.footnote, weight: flow.draft.when.issue(now: flow.now(), zone: flow.zone) == nil ? .regular : .semibold))
                .foregroundStyle(flow.draft.when.issue(now: flow.now(), zone: flow.zone) == nil ? L21StudioInk.soft : L21StudioInk.ink)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var daysLine: String {
        switch flow.draft.when.issue(now: flow.now(), zone: flow.zone) {
        case .endBeforeStart: return t("结束不能早于开始", "The end can't be before the start")
        case .tooLong: return t("最长 \(L21StudioWhen.maxDays) 天", "\(L21StudioWhen.maxDays) days at most")
        case .over: return t("这几天已经过了", "These days are over")
        default: return t("\(flow.draft.when.dayCount) 天", "\(flow.draft.when.dayCount) days")
        }
    }

    private func dayCard(_ label: String, day: WritableKeyPath<L21StudioWhen, L21StudioDay>) -> some View {
        let zone = flow.zone
        let binding = Binding<Date>(
            get: { flow.draft.when[keyPath: day].start(in: zone) ?? flow.now() },
            set: { flow.draft.when[keyPath: day] = L21StudioDay($0, in: zone); flow.save() }
        )
        return VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.chein(.footnote))
                .foregroundStyle(L21StudioInk.soft)
            DatePicker(label, selection: binding, displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
                .environment(\.timeZone, zone)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var hours: some View {
        VStack(spacing: 8) {
            L21StudioHours(from: Binding(get: { flow.draft.when.fromHour }, set: { flow.draft.when.fromHour = $0; flow.save() }),
                           to: Binding(get: { flow.draft.when.toHour }, set: { flow.draft.when.toHour = $0; flow.save() }))
            if flow.draft.when.issue(now: flow.now(), zone: flow.zone) == .sameHour {
                Text(t("开始和结束不能相同", "Start and end can't be the same"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L21StudioInk.ink)
            }
            Group {
                if let marks = marks(.hint) {
                    markedButton(.hint, marks, font: .chein(.body), label: t("给玩家的提示，有一句要改", "Hint for players; one part has to change"))
                } else {
                    TextField("", text: hintText, prompt: Text(t("给玩家一句提示", "One hint for players")), axis: .vertical)
                        .font(.chein(.body))
                        .lineLimit(1...3)
                        .textFieldStyle(.plain)
                        .foregroundStyle(L21StudioInk.ink)
                        .focused(focus, equals: .hint)
                        .accessibilityLabel(Text(t("给玩家的提示", "Hint for players")))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(L21StudioInk.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            count(flow.draft.when.hint, limit: L21StudioText.hintLimit)
        }
    }

    private var hintText: Binding<String> {
        Binding(get: { flow.draft.when.hint }, set: {
            flow.draft.when.hint = $0.replacingOccurrences(of: "\n", with: " ")
            flow.clearTextFlag()
            flow.save()
        })
    }

    /// The text as typed (cut to the server's length only when the field is left); the name stays on one line.
    private func text(_ field: WritableKeyPath<L21StudioDraft, String>) -> Binding<String> {
        Binding(get: { flow.draft[keyPath: field] }, set: { value in
            flow.draft[keyPath: field] = field == \L21StudioDraft.name ? value.replacingOccurrences(of: "\n", with: "") : value
            flow.clearTextFlag()
            flow.save()
        })
    }
}

// MARK: - 这几点: a 24-hour line with two ends; it may pass midnight

struct L21StudioHours: View {
    @Binding var from: Int
    @Binding var to: Int
    @Environment(\.cheinLang) private var lang
    @State private var width: CGFloat = 1

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    nonisolated static func clock(_ hour: Int) -> String { "\(hour):00" }

    nonisolated static func label(from: Int, to: Int, english: Bool) -> String {
        if from < to { return english ? "\(clock(from)) to \(clock(to))" : "\(clock(from)) 到 \(clock(to))" }
        return english ? "\(clock(from)) to \(clock(to)) next day" : "\(clock(from)) 到 次日 \(clock(to))"
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(Self.label(from: from, to: to, english: lang == .en))
                .font(.chein(.title3, weight: .bold).monospacedDigit())
                .foregroundStyle(L21StudioInk.ink)
                .accessibilityAddTraits(.updatesFrequently)
            ZStack(alignment: .leading) {
                Canvas { context, size in
                    let y = size.height / 2
                    func x(_ hour: Int) -> CGFloat { CGFloat(hour) / 24 * size.width }
                    func line(_ a: CGFloat, _ b: CGFloat, _ color: Color) {
                        var path = Path()
                        path.move(to: CGPoint(x: a, y: y))
                        path.addLine(to: CGPoint(x: b, y: y))
                        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    }
                    line(0, size.width, L21StudioInk.track)
                    if from < to {
                        line(x(from), x(to), L21StudioInk.ink)
                    } else {
                        line(x(from), size.width, L21StudioInk.ink)
                        line(0, x(to), L21StudioInk.ink)
                    }
                }
                handle($from, range: 0...23, label: t("从几点", "From"))
                handle($to, range: 1...24, label: t("到几点", "Until"))
            }
            .frame(minHeight: 44)
            .coordinateSpace(NamedCoordinateSpace.named("l21-hours"))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max($0, 1) }
            .padding(.horizontal, 22)
        }
        .cheinHaptic(.selection, trigger: from)
        .cheinHaptic(.selection, trigger: to)
    }

    private func handle(_ value: Binding<Int>, range: ClosedRange<Int>, label: String) -> some View {
        Circle()
            .fill(Color.white)
            .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
            .frame(width: 28, height: 28)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .offset(x: CGFloat(value.wrappedValue) / 24 * width - 22)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: NamedCoordinateSpace.named("l21-hours"))
                    .onChanged { drag in
                        let hour = Int((drag.location.x / width * 24).rounded())
                        value.wrappedValue = min(max(hour, range.lowerBound), range.upperBound)
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(Self.clock(value.wrappedValue)))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value.wrappedValue = min(value.wrappedValue + 1, range.upperBound)
                case .decrement: value.wrappedValue = max(value.wrappedValue - 1, range.lowerBound)
                @unknown default: break
                }
            }
    }
}
