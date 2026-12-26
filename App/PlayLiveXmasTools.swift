import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// One tree of a hunt run, as the run's own read has it.
struct PlayLiveTree: Identifiable, Equatable {
    let id: Int
    /// 1-based place in the server's order.
    let number: Int
    /// The name before 「 · 」; nil while the server gives none.
    let name: String?
    let address: String?
    /// The player's photo of this tree, else the stop's own picture.
    let picture: URL?
    let lit: Bool
    let locked: Bool
}

/// The Christmas hunt on the live play page. The server says it: the look of the run's read is 星尘 · 圣诞, the same rule
/// as `PlayExperienceView.xmasFinale`. Everything here comes from the read the page already holds; nothing is asked.
enum PlayLiveXmasHunt {
    static func isOn(_ snapshot: PlaySnapshot) -> Bool {
        snapshot.result.themeFacts.look?.isXmas == true
    }

    /// The run's trees: the stops the player may see, without the stop that only asks which ghost to follow
    /// (`PlayXmasFinale` leaves it off the card too).
    static func trees(_ snapshot: PlaySnapshot) -> [PlayLiveTree] {
        let choice = PlayXmasFinale.badgeStops(snapshot.result.nodes).choice
        return snapshot.visibleNodes.filter { $0.id != choice }.enumerated().map { index, node in
            let stopPicture = node.imgHidden == true ? nil : node.imageURL?.components(separatedBy: ",").first
            let place = node.addressHidden == true ? nil : node.address?.trimmingCharacters(in: .whitespacesAndNewlines)
            return PlayLiveTree(id: node.id, number: index + 1, name: node.playerName.map { PlayXmasFinale.shortName($0) },
                                address: place?.isEmpty == false ? place : nil,
                                picture: PlayThemeServerFacts.coverURL(node.photoURL) ?? PlayThemeServerFacts.coverURL(stopPicture),
                                lit: snapshot.isDone(node), locked: snapshot.isLocked(node))
        }
    }

    /// The first tree in the server's order that is open and not lit.
    static func next(_ trees: [PlayLiveTree]) -> PlayLiveTree? {
        trees.first { !$0.lit && !$0.locked }
    }
}

@MainActor enum PlayLiveXmasWords {
    static let book = CheinCopy(zh: "树册", en: "Tree book")
    static let next = CheinCopy(zh: "下一棵", en: "Next tree")
    static let open = CheinCopy(zh: "去这一棵", en: "Go to this tree")
    static let lit = CheinCopy(zh: "已点亮", en: "Lit")
    static let notLit = CheinCopy(zh: "未点亮", en: "Not lit")
    static let locked = CheinCopy(zh: "未解锁", en: "Locked")
    static let allLit = CheinCopy(zh: "这条路线的树都点亮了", en: "Every tree on this route is lit")
    static let waiting = CheinCopy(zh: "完成当前站点后，下一棵树才会解锁", en: "Finish the current stop to unlock the next tree")

    static func count(_ trees: [PlayLiveTree]) -> CheinCopy {
        let lit = trees.filter(\.lit).count
        return CheinCopy(zh: "\(lit) / \(trees.count) 棵已点亮", en: "\(lit) of \(trees.count) \(trees.count == 1 ? "tree" : "trees") lit")
    }

    static func name(_ tree: PlayLiveTree) -> CheinCopy {
        tree.name.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "第 \(tree.number) 棵", en: "Tree \(tree.number)")
    }

    static func state(_ tree: PlayLiveTree) -> CheinCopy {
        tree.lit ? lit : (tree.locked ? locked : notLit)
    }
}

/// 树册: this run's trees, lit or not, and the next one. A tree opens its own stop on the live page, where the existing
/// stop sheet arrives, answers or says why it is locked. The city collection of journey-xmas (`L05XmsBookSheet`) lists a
/// whole city and does not know which tree is lit, so it cannot stand here.
@MainActor struct PlayLiveTreeBookPage: View {
    let model: PlayExperienceCoordinator
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Closes the tools sheet, then opens that stop.
    @Environment(\.l19OpenStop) private var openStop

    private var trees: [PlayLiveTree] { model.snapshot.map(PlayLiveXmasHunt.trees) ?? [] }

    var body: some View {
        let trees = self.trees
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                line(PlayLiveXmasWords.count(trees), style: .footnote, color: CheinColor.textSecondary)
                    .accessibilityIdentifier("play.live.trees.count")
                upNext(trees)
                LazyVGrid(columns: columns, alignment: .leading, spacing: CheinSpace.cardGap) {
                    ForEach(trees) { tree in tile(tree) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
        }
        .background(CheinColor.settingsGround)
        .navigationTitle(Text(verbatim: PlayLiveXmasWords.book.text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.trees")
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 3)
    }

    @ViewBuilder private func upNext(_ trees: [PlayLiveTree]) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let next = PlayLiveXmasHunt.next(trees) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    line(PlayLiveXmasWords.next, style: .footnote, color: CheinColor.textSecondary)
                    line(PlayLiveXmasWords.name(next), style: .title3, weight: .semibold)
                    if let address = next.address {
                        line(CheinCopy(zh: address, en: address), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
                if let openStop {
                    CheinButton(PlayLiveXmasWords.open.text(lang), haptic: .light, identifier: "play.live.trees.next") { openStop(next.id) }
                }
            } else {
                line(trees.allSatisfy(\.lit) ? PlayLiveXmasWords.allLit : PlayLiveXmasWords.waiting, style: .body)
                    .accessibilityIdentifier("play.live.trees.none")
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func tile(_ tree: PlayLiveTree) -> some View {
        Button { openStop?(tree.id) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                picture(tree)
                line(PlayLiveXmasWords.name(tree), style: .footnote, weight: .semibold)
                Label {
                    line(PlayLiveXmasWords.state(tree), style: .caption, color: CheinColor.textSecondary)
                } icon: {
                    Image(systemName: tree.lit ? "checkmark.circle.fill" : (tree.locked ? "lock.fill" : "circle"))
                        .font(.chein(.caption))
                        .foregroundStyle(tree.lit ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card))
        .disabled(openStop == nil)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("play.live.tree")
    }

    /// A lit tree in its own colours; the others in grey.
    private func picture(_ tree: PlayLiveTree) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                CYAsyncImage(url: tree.picture) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    CheinColor.raised.overlay {
                        Image(systemName: "tree").font(.chein(.title3)).foregroundStyle(CheinColor.textSecondary)
                    }
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .saturation(tree.lit ? 1 : 0)
            .opacity(tree.lit ? 1 : 0.6)
            .accessibilityHidden(true)
    }

    private func line(_ copy: CheinCopy, style: CheinTextStyle, weight: Font.Weight? = nil, color: Color = CheinColor.textPrimary) -> some View {
        Text(verbatim: copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}
