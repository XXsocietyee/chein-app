import SwiftUI

/// MP `play-stage.wxml` 玩法开始弹窗 (`openKitStart` in `utils/play-stage-pops.js`, shell copy from `game-shell.js`): before a
/// story-stream game opens — 第N站 · chapter, the station cover, the game title, one lead line, the bound place
/// (· 已到), then 开始. Natively a pushed page whose 开始 opens the stop. The MP 嵌入故事流 / 全屏 choice is not shown:
/// this app plays every game full screen (the MP also omits it when only one way exists).
struct PlayKitStartFacts: Equatable {
    let station: String
    let chapter: String?
    let title: String
    let lead: String?
    let place: String?
    let arrived: Bool

    /// MP `stationHead` / `stationTitle` / `storyLead`.
    static func make(node: PlayNode, snapshot: PlaySnapshot, locale: Locale) -> PlayKitStartFacts {
        let index = (snapshot.visibleNodes.firstIndex { $0.id == node.id } ?? -1) + 1
        let station = index > 0 ? appLocalized("playKitStart.station \(index)", locale: locale) : (node.name ?? "")
        let chapter = snapshot.result.chapters.first { $0.id == node.chapterID }?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (node.gameTitle?.isEmpty == false ? node.gameTitle : node.name) ?? ""
        let same = [node.gameTitle, node.name].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        let lead = [node.hookText, node.description].compactMap { raw -> String? in
            guard let line = firstSentence(raw), !same.contains(line) else { return nil }
            return line
        }.first
        let place = node.name.flatMap { name -> String? in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty || trimmed == title || title.contains(trimmed) || trimmed.contains(title) ? nil : trimmed
        }
        return PlayKitStartFacts(station: station, chapter: chapter?.isEmpty == false && chapter != station ? chapter : nil,
                                 title: title, lead: lead, place: place, arrived: node.arrived == true || node.done == true)
    }

    static func firstSentence(_ raw: String?) -> String? {
        let text = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let end = text.firstIndex(where: { "。！？!?\n".contains($0) }) {
            let line = String(text[...end]).trimmingCharacters(in: .whitespacesAndNewlines)
            return line.isEmpty ? nil : line
        }
        return text
    }
}

@MainActor struct PlayKitStartView<Destination: View>: View {
    let facts: PlayKitStartFacts
    let cover: PlayStationImage
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        List {
            Section {
                PlayStationArtwork(image: cover, title: facts.title)
                    .listRowInsets(EdgeInsets())
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    Text(verbatim: facts.title).cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if let lead = facts.lead { Text(verbatim: lead).cyText(.body).foregroundStyle(CYColor.textSecondary) }
                    if let place = facts.place {
                        Label {
                            Text(verbatim: facts.arrived ? place + " · " + appLocalized("playKitStart.arrived", locale: .current) : place)
                        } icon: { Image(systemName: "mappin.and.ellipse") }
                        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .padding(.vertical, CYSpacing.xs)
            }
        }
        .safeAreaInset(edge: .bottom) {
            NavigationLink { destination() } label: {
                Text("playKitStart.start").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, CYSpacing.lg)
            .padding(.bottom, CYSpacing.md)
            .accessibilityIdentifier("playKitStart.start")
        }
        .navigationTitle(Text(verbatim: facts.chapter.map { facts.station + " · " + $0 } ?? facts.station))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("playKitStart")
    }
}
