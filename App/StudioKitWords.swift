import SwiftUI
import CheinDesign
import Foundation

enum StudioKitWordsKind: String, CaseIterable {
    case qa
    case trueFalse
    case branch
    case predict
    case profile
    case estimate
    case typeIn
    case note
    case diyName

    init?(board: StudioKitBoard) {
        guard let kind = Self(rawValue: board.kind),
              kind.cardCount.contains(board.cards.count),
              board.cards.allSatisfy({ card in
                  !card.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && card.rangeOfCharacter(from: .newlines) == nil
              }) else {
            return nil
        }
        self = kind
    }

    private var cardCount: ClosedRange<Int> {
        switch self {
        case .qa, .predict:
            return 2...8
        case .trueFalse:
            return 2...2
        case .branch:
            return 2...4
        case .profile:
            return 2...6
        case .estimate:
            return 1...1
        case .typeIn, .note, .diyName:
            return 0...0
        }
    }

    var acceptsSelection: Bool {
        switch self {
        case .qa, .trueFalse, .branch, .predict, .profile:
            return true
        case .estimate, .typeIn, .note, .diyName:
            return false
        }
    }

    var characterLimit: Int? {
        switch self {
        case .typeIn:
            return 80
        case .note:
            return 160
        case .diyName:
            return 12
        default:
            return nil
        }
    }

    func trimmedInput(_ input: String) -> String {
        let text = self == .typeIn
            ? input.precomposedStringWithCanonicalMapping
                .replacingOccurrences(of: "\u{a0}", with: " ")
                .replacingOccurrences(of: "\u{2007}", with: " ")
                .replacingOccurrences(of: "\u{202f}", with: " ")
            : input
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func normalizedInput(_ input: String) -> String? {
        switch self {
        case .estimate:
            guard !input.isEmpty,
                  input.utf8.allSatisfy({ (48...57).contains($0) }),
                  let value = Int(input),
                  (0...999_999).contains(value) else {
                return nil
            }
            return String(value)

        case .typeIn, .note, .diyName:
            guard let limit = characterLimit else { return nil }

            if self != .note,
               input.rangeOfCharacter(from: .newlines) != nil {
                return nil
            }

            let trimmed = trimmedInput(input)
            guard !trimmed.isEmpty else { return nil }
            if self == .typeIn {
                guard trimmed.unicodeScalars.count <= limit,
                      !trimmed.unicodeScalars.contains(where: {
                          $0.value == 124 || CharacterSet.controlCharacters.contains($0)
                      }) else {
                    return nil
                }
            } else if trimmed.count > limit {
                return nil
            }
            return trimmed

        case .qa, .trueFalse, .branch, .predict, .profile:
            return nil
        }
    }
}

enum StudioKitWordsStage: Equatable {
    case editing
    case predictionLocked
    case reviewing
}

struct StudioKitWordsDraft {
    private(set) var selectedIndex: Int?
    private(set) var profileIndex = 0
    private(set) var stage: StudioKitWordsStage = .editing

    var input = "" {
        didSet {
            if input != oldValue, stage == .reviewing {
                stage = .editing
            }
        }
    }

    mutating func select(_ index: Int, on board: StudioKitBoard) {
        guard stage == .editing,
              let kind = StudioKitWordsKind(board: board),
              kind.acceptsSelection,
              board.cards.indices.contains(index) else {
            return
        }

        if kind == .profile, index != profileIndex {
            return
        }

        selectedIndex = index
    }

    mutating func showProfile(_ index: Int, on board: StudioKitBoard) {
        guard stage == .editing,
              StudioKitWordsKind(board: board) == .profile,
              board.cards.indices.contains(index),
              index != profileIndex else {
            return
        }

        profileIndex = index
        selectedIndex = nil
    }

    mutating func lockPrediction(on board: StudioKitBoard) {
        guard stage == .editing,
              StudioKitWordsKind(board: board) == .predict,
              let selectedIndex,
              board.cards.indices.contains(selectedIndex) else {
            return
        }

        stage = .predictionLocked
    }

    mutating func beginReview(on board: StudioKitBoard) {
        guard stage == .editing,
              let kind = StudioKitWordsKind(board: board),
              kind == .note || kind == .diyName,
              kind.normalizedInput(input) != nil else {
            return
        }

        stage = .reviewing
    }

    mutating func resumeEditing() {
        stage = .editing
    }

    mutating func clear() {
        self = StudioKitWordsDraft()
    }

    func submission(for board: StudioKitBoard) -> [String]? {
        guard let kind = StudioKitWordsKind(board: board) else {
            return nil
        }

        switch kind {
        case .qa, .trueFalse, .branch, .predict, .profile:
            guard let selectedIndex,
                  board.cards.indices.contains(selectedIndex) else {
                return nil
            }

            if kind == .predict {
                guard stage == .predictionLocked else { return nil }
            } else {
                guard stage == .editing else { return nil }
            }

            if kind == .profile, selectedIndex != profileIndex {
                return nil
            }

            return [String(selectedIndex)]

        case .estimate, .typeIn:
            guard stage == .editing,
                  let value = kind.normalizedInput(input) else {
                return nil
            }
            return [value]

        case .note:
            guard stage == .reviewing,
                  kind.normalizedInput(input) != nil else {
                return nil
            }
            return ["sealed"]

        case .diyName:
            guard stage == .reviewing,
                  kind.normalizedInput(input) != nil else {
                return nil
            }
            return ["named"]
        }
    }
}

/// The channel may defer a teammate's scene change. No entered text leaves this view.
struct StudioKitInputKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = nextValue() || value }
}

@MainActor
struct StudioKitWords: View {
    let board: StudioKitBoard
    let submit: ([String]) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var draft = StudioKitWordsDraft()
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let kind = StudioKitWordsKind(board: board) {
                content(for: kind)
            } else {
                invalidBoard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if inputFocused {
                    Spacer()
                    Button("完成") {
                        inputFocused = false
                    }
                }
            }
        }
        .opacity(scenePhase == .active ? 1 : 0)
        .preference(key: StudioKitInputKey.self, value: inputFocused || !draft.input.isEmpty)
        .studioKitSelection(draft.selectedIndex.map(StudioKitSelection.choice)) { saved in
            guard case .choice(let index) = saved, draft.selectedIndex == nil else { return }
            draft.showProfile(index, on: board)
            draft.select(index, on: board)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, board.kind == "note" || board.kind == "diyName" {
                inputFocused = false
                draft.clear()
            }
        }
        .onDisappear {
            inputFocused = false
            draft.clear()
        }
    }

    @ViewBuilder
    private func content(for kind: StudioKitWordsKind) -> some View {
        switch kind {
        case .qa:
            Text("选择一个答案")
                .font(.headline)
            choiceList(for: .qa)
            submissionButton("确认答案")

        case .trueFalse:
            judgmentContent

        case .branch:
            branchContent

        case .predict:
            predictionContent

        case .profile:
            profileContent

        case .estimate:
            if let unit = board.cards.first {
                estimateContent(unit: unit)
            } else {
                invalidBoard
            }

        case .typeIn:
            textEditor(for: .typeIn)
            submissionButton("提交短答")

        case .note, .diyName:
            privateTextContent(for: kind)
        }
    }

    private var invalidBoard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("暂时无法作答", systemImage: "exclamationmark.triangle")
                .font(.headline)

            Text("题目数据不完整或格式有误，请返回后重新打开这道题。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func choiceList(for kind: StudioKitWordsKind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(board.cards.indices, id: \.self) { index in
                choiceButton(index: index, kind: kind)
            }
        }
    }

    @ViewBuilder
    private func choiceButton(
        index: Int,
        kind: StudioKitWordsKind
    ) -> some View {
        if board.cards.indices.contains(index) {
            let selected = draft.selectedIndex == index
            let card = board.cards[index]

            Button {
                draft.select(index, on: board)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: selected
                          ? "checkmark.circle.fill"
                          : "circle")
                        .foregroundStyle(
                            selected ? CheinColor.accent : Color.secondary
                        )
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        if kind == .branch {
                            Text("路线 \(index + 1)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(verbatim: card)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .background(
                    selected
                        ? CheinColor.accent.opacity(0.12)
                        : Color.secondary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(
                            selected ? CheinColor.accent : Color.clear,
                            lineWidth: 2
                        )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                Text(verbatim: choiceAccessibilityLabel(
                    kind: kind,
                    index: index,
                    card: card
                ))
            )
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    private func choiceAccessibilityLabel(
        kind: StudioKitWordsKind,
        index: Int,
        card: String
    ) -> String {
        let prefix: String

        switch kind {
        case .branch:
            prefix = "路线"
        case .predict:
            prefix = "预测选项"
        default:
            prefix = "选项"
        }

        return "\(prefix) \(index + 1)，\(card)"
    }

    private var judgmentContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("你认同哪一条判断？")
                .font(.headline)

            ForEach(board.cards.indices, id: \.self) { index in
                let selected = draft.selectedIndex == index

                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: board.cards[index])
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        draft.select(index, on: board)
                    } label: {
                        Label(
                            selected ? "已认同" : "认同这条判断",
                            systemImage: selected
                                ? "checkmark.circle.fill"
                                : "hand.thumbsup"
                        )
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.cheinSecondary)
                    .accessibilityLabel(
                        Text(verbatim: "认同判断 \(index + 1)，\(board.cards[index])")
                    )
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                .padding(14)
                .background(
                    selected
                        ? CheinColor.accent.opacity(0.12)
                        : Color.secondary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 14)
                )
            }

            submissionButton("确认判断")
        }
    }

    private var branchContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("选择接下来的行动")
                .font(.headline)

            Text("确认后，故事将根据你的选择继续。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ForEach(board.cards.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    choiceButton(index: index, kind: .branch)

                    if draft.selectedIndex == index {
                        submissionButton("确认走这条路线")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var predictionContent: some View {
        if draft.stage == .predictionLocked {
            VStack(alignment: .leading, spacing: 12) {
                Label("预测已锁定", systemImage: "lock.fill")
                    .font(.headline)

                Text("你的选择已隐藏，尚未发送。发送后再查看结果。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                submissionButton("发送预测")

                Button("解锁并重新选择") {
                    draft.resumeEditing()
                }
                .buttonStyle(.cheinSecondary)
                .controlSize(.large)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("先做出你的预测")
                    .font(.headline)

                Text("选择后先锁定，再由你决定何时发送。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                choiceList(for: .predict)
                    .privacySensitive()

                Button {
                    draft.lockPrediction(on: board)
                } label: {
                    Label("锁定我的预测", systemImage: "lock")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.cheinPrimary)
                .controlSize(.large)
                .disabled(draft.selectedIndex == nil)
            }
        }
    }

    @ViewBuilder
    private var profileContent: some View {
        if board.cards.indices.contains(draft.profileIndex) {
            let index = draft.profileIndex
            let selected = draft.selectedIndex == index

            VStack(alignment: .leading, spacing: 14) {
                Text("选择要代入的身份")
                    .font(.headline)

                Text("这些都是故事里的虚构身份，无需提供个人信息。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 14) {
                    Label(
                        "身份卡 \(index + 1) / \(board.cards.count)",
                        systemImage: "person.crop.rectangle"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                    Text(verbatim: board.cards[index])
                        .font(.title3.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        draft.select(index, on: board)
                    } label: {
                        Label(
                            selected ? "已选择这张身份卡" : "代入这个身份",
                            systemImage: selected
                                ? "checkmark.circle.fill"
                                : "person.crop.circle"
                        )
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.cheinSecondary)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    selected
                        ? CheinColor.accent.opacity(0.12)
                        : Color.secondary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 16)
                )

                HStack(spacing: 12) {
                    Button {
                        draft.showProfile(index - 1, on: board)
                    } label: {
                        Label("上一张", systemImage: "chevron.left")
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .disabled(index == 0)

                    Button {
                        draft.showProfile(index + 1, on: board)
                    } label: {
                        Label("下一张", systemImage: "chevron.right")
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .disabled(index >= board.cards.count - 1)
                }
                .buttonStyle(.cheinSecondary)

                if selected {
                    Text("切换身份卡会取消当前选择。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                submissionButton("确认以此身份继续")
            }
        } else {
            invalidBoard
        }
    }

    private func estimateContent(unit: String) -> some View {
        let normalized = StudioKitWordsKind.estimate.normalizedInput(draft.input)

        return VStack(alignment: .leading, spacing: 12) {
            Text("输入你的估计值")
                .font(.headline)

            Text(verbatim: "单位：\(unit)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            TextField("请输入整数", text: $draft.input)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                .font(.title3.monospacedDigit())
                .focused($inputFocused)
                .submitLabel(.done)
                .onSubmit {
                    inputFocused = false
                }
                .accessibilityLabel(Text(verbatim: "估计值，单位为\(unit)"))

            if let normalized {
                Text(verbatim: "确认数值：\(normalized) \(unit)")
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            } else if draft.input.isEmpty {
                Text("可输入 0 至 999999 的整数。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                validationMessage("请输入 0 至 999999 的整数，仅使用数字 0 至 9。")
            }

            submissionButton("确认估计值")
        }
    }

    @ViewBuilder
    private func privateTextContent(for kind: StudioKitWordsKind) -> some View {
        if draft.stage == .reviewing,
           let value = kind.normalizedInput(draft.input) {
            VStack(alignment: .leading, spacing: 14) {
                if kind == .note {
                    Label("回看短笺", systemImage: "envelope.open")
                        .font(.headline)

                    Text(verbatim: value)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 14)
                        )
                        .privacySensitive()

                    Text("封存时只提交封存标记，短笺内容不会发送。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("确认故事名牌")
                        .font(.headline)

                    VStack(spacing: 10) {
                        Image(systemName: "tag.fill")
                            .font(.title2)
                            .foregroundStyle(CheinColor.accent)
                            .accessibilityHidden(true)

                        Text(verbatim: value)
                            .font(.title2.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(
                        CheinColor.accent.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 16)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(CheinColor.accent.opacity(0.5))
                    }
                    .privacySensitive()

                    Text("上交时只提交命名标记，代号内容不会发送。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Button("返回修改") {
                    draft.resumeEditing()
                }
                .buttonStyle(.cheinSecondary)
                .controlSize(.large)

                submissionButton(kind == .note ? "确认封存短笺" : "确认上交名牌")
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                textEditor(for: kind)

                Button {
                    inputFocused = false
                    draft.beginReview(on: board)
                } label: {
                    Label(
                        kind == .note ? "回看短笺" : "生成名牌",
                        systemImage: kind == .note ? "envelope.open" : "tag"
                    )
                    .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.cheinPrimary)
                .controlSize(.large)
                .disabled(kind.normalizedInput(draft.input) == nil)
            }
        }
    }

    @ViewBuilder
    private func textEditor(for kind: StudioKitWordsKind) -> some View {
        if let limit = kind.characterLimit {
            let trimmed = kind.trimmedInput(draft.input)
            let count = kind == .typeIn ? trimmed.unicodeScalars.count : trimmed.count

            VStack(alignment: .leading, spacing: 10) {
                Text(editorTitle(for: kind))
                    .font(.headline)

                if kind == .note || kind == .diyName {
                    Text(
                        kind == .note
                            ? "请写一段虚构的短笺。内容只在本页保留，离开即清空。"
                            : "为故事里的对象取一个虚构代号，请勿填写真实姓名或联系方式。"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                Group {
                    if kind == .note {
                        TextField(
                            "写下你的短笺",
                            text: $draft.input,
                            axis: .vertical
                        )
                        .lineLimit(4...8)
                    } else {
                        TextField(
                            kind == .typeIn ? "输入短答" : "输入虚构代号",
                            text: $draft.input
                        )
                        .submitLabel(.done)
                        .onSubmit {
                            inputFocused = false
                        }
                    }
                }
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .focused($inputFocused)
                .privacySensitive()
                .accessibilityLabel(Text(editorTitle(for: kind)))

                Text("\(count) / \(limit) 字")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(
                        count > limit ? Color.red : Color.secondary
                    )
                    .accessibilityLabel(
                        Text("已输入 \(count) 字，最多 \(limit) 字")
                    )

                if !draft.input.isEmpty {
                    if kind != .note,
                       draft.input.rangeOfCharacter(from: .newlines) != nil {
                        validationMessage("请删除换行，使用单行文字。")
                    } else if count == 0 {
                        validationMessage("内容不能只有空白。")
                    } else if count > limit {
                        validationMessage("已超出字数限制，请删减后再继续。")
                    } else if kind == .typeIn, kind.normalizedInput(draft.input) == nil {
                        validationMessage("请删除竖线或不可见的控制字符。")
                    }
                }
            }
        }
    }

    private func editorTitle(for kind: StudioKitWordsKind) -> String {
        switch kind {
        case .typeIn:
            return "填写短答"
        case .note:
            return "写一封短笺"
        case .diyName:
            return "取一个故事代号"
        default:
            return "输入内容"
        }
    }

    private func validationMessage(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func submissionButton(_ title: String) -> some View {
        Button {
            guard let payload = draft.submission(for: board) else {
                return
            }

            inputFocused = false
            submit(payload)
        } label: {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.cheinPrimary)
        .controlSize(.large)
        .disabled(draft.submission(for: board) == nil)
    }
}
