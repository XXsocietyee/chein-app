import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// cloud-1209 roam-pages: MP pages/play/index.wxml `hud2-line` (文档二 L5 A4). The second HUD line of a route with
// character attributes: the avatar and the first three attributes, 正在读取属性 while the card reads, and
// 属性暂时没有读到 (tap to retry) when it cannot be read. Tapping a loaded line opens 我的角色 (the character card).
// It reads the same `api/play/character` card the character page reads; nothing is written.

/// The host's character card read for a topic (`AppSession.characterCardReadback` in the play scope). Nil hides the line.
typealias PlayHUDCharacterCardFactory = @MainActor (_ topicID: Int) -> CharacterCardReadback?

private struct PlayHUDCharacterCardKey: EnvironmentKey {
    static let defaultValue: PlayHUDCharacterCardFactory? = nil
}

extension EnvironmentValues {
    var playHUDCharacterCard: PlayHUDCharacterCardFactory? {
        get { self[PlayHUDCharacterCardKey.self] }
        set { self[PlayHUDCharacterCardKey.self] = newValue }
    }
}

@MainActor struct PlayHUDCharacterLine: View {
    let topicID: Int
    @Environment(\.playHUDCharacterCard) private var makeCard
    @State private var card: CharacterCardReadback?
    /// The host could not open a card read (not approved, signed out): MP has no `hudChar`, so the line is hidden.
    @State private var unavailable = false
    @State private var showsCard = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    private enum LineState: Equatable {
        case loading
        case ready([CharacterCardAttribute])
        case failed
    }

    private var state: LineState {
        guard let card else { return .loading }
        switch card.pageModel.phase {
        case .loading:
            return .loading
        case .ready:
            guard let loaded = card.cardIfCurrent(), !loaded.attributes.isEmpty else { return .failed }
            return .ready(Array(loaded.attributes.prefix(3)))
        case .empty, .error, .unknown:
            return .failed
        }
    }

    var body: some View {
        if makeCard != nil, !unavailable {
            let current = state
            Button {
                switch current {
                case .failed: Task { await reload() }
                case .ready: showsCard = true
                case .loading: break
                }
            } label: {
                line(current)
            }
            .buttonStyle(.cyPressable)
            .disabled(current == .loading)
            .accessibilityLabel(Text(current == .failed ? "playHUD.character.failed.a11y" : "playHUD.character.title"))
            // The label names the button; the attributes on it are its value.
            .accessibilityValue(Text(verbatim: spoken(current)))
            .accessibilityIdentifier("playHUD.character")
            .cyAnimation(CYMotion.smooth, value: current)
            .task(id: topicID) { await reload() }
            .cySheet(isPresented: $showsCard) {
                NavigationStack {
                    MPParityDestination(route: .screen(page: "subpackageMember/character/index", query: ["topicId": String(topicID)]))
                }
                .cySheet(detents: [.large])
            }
        }
    }

    @ViewBuilder private func line(_ current: LineState) -> some View {
        // Largest text: one attribute under the other, so none is cut.
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))
        layout {
            switch current {
            case .ready(let attributes):
                Image(systemName: "person.crop.circle.fill")
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                ForEach(attributes) { attribute in stat(attribute) }
            case .loading:
                Text("playHUD.character.loading").foregroundStyle(CYDS.Tone.text2)
            case .failed:
                Text("playHUD.character.failed").foregroundStyle(CYDS.Tone.text2)
            }
        }
        .cyText(.label)
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, large ? CYDS.Space.x2 : 0)
        .frame(minHeight: CYDS.Size.touch)
        .cyGlass(in: RoundedRectangle(cornerRadius: large ? CYDS.Radius.card : CYDS.Size.touch / 2, style: .continuous))
    }

    private func spoken(_ current: LineState) -> String {
        guard case .ready(let attributes) = current else { return "" }
        return appJoinedList(attributes.map { "\($0.label) \($0.value)" }, locale: locale)
    }

    /// MP `hud2-stat`: label + number, label + stars, or label + bar, by the attribute's `displayType`.
    @ViewBuilder private func stat(_ attribute: CharacterCardAttribute) -> some View {
        HStack(spacing: CYDS.Space.x1) {
            Text(verbatim: attribute.label).foregroundStyle(CYDS.Tone.text)
            switch attribute.displayType {
            case "bar" where attribute.max > attribute.min:
                ProgressView(value: Double(attribute.value - attribute.min), total: Double(attribute.max - attribute.min))
                    .frame(width: 32)
                    .accessibilityHidden(true)
            case "stars" where attribute.max > 0 && attribute.max <= 5:
                HStack(spacing: 1) {
                    ForEach(0..<attribute.max, id: \.self) { index in
                        Image(systemName: index < attribute.value ? "star.fill" : "star")
                            .imageScale(.small)
                    }
                }
                .foregroundStyle(CYColor.ratingStar)
                .accessibilityHidden(true)
            default:
                Text(verbatim: String(attribute.value)).monospacedDigit().foregroundStyle(CYDS.Tone.text)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: attribute.label))
        .accessibilityValue(Text(verbatim: String(attribute.value)))
    }

    private func reload() async {
        if card == nil {
            guard let made = makeCard?(topicID) else { unavailable = true; return }
            card = made
        }
        await card?.load()
    }
}
