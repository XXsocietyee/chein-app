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

/// The trees the player may see now.
struct PlayLiveTreeList: Equatable {
    let rows: [PlayLiveTree]
    /// False while the route may still have a tree the player has not found: then no total and no 「都点亮了」 is said.
    let whole: Bool
    var isEmpty: Bool { rows.isEmpty }
}

/// The Christmas hunt on the live play page. The server says it: the look of the run's read is 星尘 · 圣诞, the same rule
/// as `PlayExperienceView.xmasFinale`. Everything here comes from the read the page already holds; nothing is asked.
enum PlayLiveXmasHunt {
    static func isOn(_ snapshot: PlaySnapshot) -> Bool {
        snapshot.result.themeFacts.look?.isXmas == true
    }

    /// The run's trees: the stops the player may see, without the stop that only asks which ghost to follow
    /// (`PlayXmasFinale` leaves it off the card too).
    static func trees(_ snapshot: PlaySnapshot) -> PlayLiveTreeList {
        let choice = PlayXmasFinale.badgeStops(snapshot.result.nodes).choice
        let rows: [PlayLiveTree] = snapshot.visibleNodes.filter { $0.id != choice }.enumerated().map { index, node in
            let stopPicture = node.imgHidden == true ? nil : node.imageURL?.components(separatedBy: ",").first
            let place = node.addressHidden == true ? nil : node.address?.trimmingCharacters(in: .whitespacesAndNewlines)
            return PlayLiveTree(id: node.id, number: index + 1, name: node.playerName.map { PlayXmasFinale.shortName($0) },
                                address: place?.isEmpty == false ? place : nil,
                                picture: PlayThemeServerFacts.coverURL(node.photoURL) ?? PlayThemeServerFacts.coverURL(stopPicture),
                                lit: snapshot.isDone(node), locked: snapshot.isLocked(node))
        }
        return PlayLiveTreeList(rows: rows, whole: showsWholeRoute(snapshot))
    }

    /// A route with branches lists only the stops found so far (`PlaySnapshot.visibleNodes`), and any route may hide one.
    private static func showsWholeRoute(_ snapshot: PlaySnapshot) -> Bool {
        if snapshot.availability == .completed { return true }
        return snapshot.route?.isBranch != true && snapshot.visibleNodes.count == snapshot.result.nodes.count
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
    static let foundLit = CheinCopy(zh: "已找到的树都点亮了", en: "Every tree found so far is lit")
    static let unavailable = CheinCopy(zh: "暂时无法查看树册", en: "Tree book unavailable")
    static let waiting = CheinCopy(zh: "完成当前站点后，下一棵树才会解锁", en: "Finish the current stop to unlock the next tree")

    static let card = CheinCopy(zh: "圣诞卡", en: "Christmas card")
    static let cardDetail = CheinCopy(zh: "把这一路的树拼成一张卡", en: "The trees of this route on one card")

    static func count(_ trees: PlayLiveTreeList) -> CheinCopy {
        let lit = trees.rows.filter(\.lit).count, all = trees.rows.count
        guard trees.whole else { return CheinCopy(zh: "已点亮 \(lit) 棵", en: "\(lit) \(lit == 1 ? "tree" : "trees") lit") }
        return CheinCopy(zh: "\(lit) / \(all) 棵已点亮", en: "\(lit) of \(all) \(all == 1 ? "tree" : "trees") lit")
    }

    /// Nothing to go to: every tree lit, or the next one still locked.
    static func none(_ trees: PlayLiveTreeList) -> CheinCopy {
        guard trees.rows.allSatisfy(\.lit) else { return waiting }
        return trees.whole ? allLit : foundLit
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

    /// nil when the play can no longer be read (signed out, or refused by the server) while this page is open.
    private var trees: PlayLiveTreeList? { model.snapshot.map(PlayLiveXmasHunt.trees) }

    var body: some View {
        Group {
            if let trees, !trees.isEmpty {
                book(trees)
            } else {
                ContentUnavailableView(PlayLiveXmasWords.unavailable.text(lang), systemImage: "tree")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityIdentifier("play.live.trees.unavailable")
            }
        }
        .background(CheinColor.settingsGround)
        .navigationTitle(Text(verbatim: PlayLiveXmasWords.book.text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.trees")
    }

    private func book(_ trees: PlayLiveTreeList) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                line(PlayLiveXmasWords.count(trees), style: .footnote, color: CheinColor.textSecondary)
                    .accessibilityIdentifier("play.live.trees.count")
                upNext(trees)
                LazyVGrid(columns: columns, alignment: .leading, spacing: CheinSpace.cardGap) {
                    ForEach(trees.rows) { tree in tile(tree) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 3)
    }

    @ViewBuilder private func upNext(_ trees: PlayLiveTreeList) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let next = PlayLiveXmasHunt.next(trees.rows) {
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
                line(PlayLiveXmasWords.none(trees), style: .body)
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

extension PlayLiveXmasHunt {
    /// The finale of a completed hunt run, as `PlayExperienceView.xmasFinale` makes it, from the stops the player saw.
    /// The member's box and the stored number are the older page's own, so a run keeps one card on both pages.
    @MainActor static func finale(_ snapshot: PlaySnapshot, member: String?) -> PlayLiveXmasFinale? {
        let result = snapshot.result
        guard isOn(snapshot), snapshot.availability == .completed,
              let run = NR2XmasCardRun(member: member, topicID: result.topicID, sessionID: snapshot.route?.sessionID) else { return nil }
        return PlayLiveXmasFinale(id: run, finale: PlayXmasFinale.make(
            topicID: result.topicID, topicName: result.topicName, nodes: snapshot.visibleNodes, stored: NR2XmasCardMemory.shared.card(run)))
    }
}

struct PlayLiveXmasFinale: Identifiable {
    /// The member's run in `NR2XmasCardMemory`.
    let id: NR2XmasCardRun
    let finale: PlayXmasFinale
}

/// 圣诞卡 on the finish page: one row that opens the existing finale (`NR2XmasFinaleView`: garland, then the card).
/// The finale's own replay button stays off here: it starts a new run without the live page reading it, and 再玩一次
/// belongs to the finish page.
@MainActor struct PlayLiveXmasCardRow: View {
    let model: PlayExperienceCoordinator
    @Environment(\.cheinLang) private var lang
    @State private var shown: PlayLiveXmasFinale?

    var body: some View {
        CheinRow(PlayLiveXmasWords.card.text(lang), subtitle: PlayLiveXmasWords.cardDetail.text(lang)) { open() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityIdentifier("play.finish.xmasCard")
            .cyFullScreenCover(item: $shown) { run in
                NR2XmasFinaleView(finale: run.finale, elapsedText: elapsed, onClose: { shown = nil })
            }
    }

    /// Made once per tap and kept before it shows, so the number and the claim code never change under the player.
    private func open() {
        guard let run = model.snapshot.flatMap({ PlayLiveXmasHunt.finale($0, member: model.soundMember) }) else { return }
        NR2XmasCardMemory.shared.save(run.id, finale: run.finale)
        shown = run
    }

    private var elapsed: String? {
        model.clock.elapsedSeconds > 0 ? PlayRunElapsedText.format(model.clock.elapsedSeconds) : nil
    }
}
