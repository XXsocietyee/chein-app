import SwiftUI

/// Native r2 story flow, S4/S5: the route page as Apple Books "Now Reading".
/// Cover and title, a ProgressView, one prominent Continue, the chapter list with
/// done / current / locked states, then the cast row. Reads only the snapshot the
/// play coordinator already holds; it makes no request of its own.
@MainActor struct NR2StoryRouteSections: View {
    let snapshot: PlaySnapshot
    var coverURL: URL? = nil
    var aiGenerated = false
    var cast: [CastMember] = []
    /// Chapters that have a story document and an unlocked stop (the reader can open them).
    let readableChapterIDs: Set<Int>
    let openChapter: (Int) -> Void
    var openCast: (() -> Void)? = nil
    /// 出发前 (mini-program `_introBrief`): only for a topic with a look, before any chapter is done.
    var brief: PlayDepartureBrief? = nil
    /// 看路线，出发: opens the route fly-over, which then opens the first chapter. Nil keeps the plain start.
    var onFly: (() -> Void)? = nil
    @State private var showsGreet = false

    private var rows: [PlayChapterPickRow] { PlayChapterPickRow.rows(snapshot) }
    private var currentChapterID: Int? { NR2StoryRoute.currentChapterID(rows: rows, readable: readableChapterIDs) }

    var body: some View {
        let rows = self.rows
        let current = self.currentChapterID
        let done = rows.filter { $0.state == .completed }.count
        Section {
            if let coverURL {
                CYAsyncImage(url: coverURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color(uiColor: .secondarySystemFill)
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipped()
                .listRowInsets(EdgeInsets())
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: NR2StoryRoute.title(snapshot.result.topicName))
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("play.titleCard")
                let line = PlayThemeIntro.line(snapshot.result.topicDescription)
                if !line.isEmpty {
                    Text(verbatim: line).font(.subheadline).foregroundStyle(.secondary)
                }
                if aiGenerated {
                    Label("play.nr2.route.aigc", systemImage: "sparkles")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("play.titleCard.aigc")
                }
            }
            if let brief, done == 0 {
                NR2DepartureBriefRows(brief: brief, onGreet: brief.guide == nil ? nil : { showsGreet = true })
            }
            if !rows.isEmpty {
                ProgressView(value: Double(done), total: Double(rows.count)) {
                    Text("play.nr2.route.progress")
                } currentValueLabel: {
                    Text("play.nr2.route.progressValue \(done) \(rows.count)").monospacedDigit()
                }
                .accessibilityIdentifier("play.nr2.route.progress")
            }
            if let current {
                Button {
                    if done == 0, brief != nil, let onFly { onFly() } else { openChapter(current) }
                } label: {
                    Text(done == 0 ? (brief != nil && onFly != nil ? "play.brief.fly" : "play.nr2.route.start") : "play.nr2.route.continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("play.titleCard.start")
            }
        }
        .alert(Text(verbatim: brief?.guide ?? ""), isPresented: $showsGreet) {
            Button("play.brief.greet.ok", role: .cancel) {}
        } message: {
            Text(verbatim: brief?.guideLine ?? "")
        }
        if !rows.isEmpty {
            Section {
                ForEach(rows) { row in
                    let readable = readableChapterIDs.contains(row.id)
                    Button { openChapter(row.id) } label: {
                        LabeledContent {
                            Text("play.nr2.route.stops \(row.nodeCount)").monospacedDigit()
                        } label: {
                            Label {
                                Text(verbatim: NR2StoryRoute.title(row.title))
                            } icon: {
                                Image(systemName: NR2StoryRoute.symbol(row.state, current: row.id == current))
                                    .foregroundStyle(row.state == .locked ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                            }
                        }
                    }
                    .foregroundStyle(row.state == .locked || !readable ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
                    .disabled(row.state == .locked || !readable)
                    .accessibilityValue(Text(LocalizedStringKey(NR2StoryRoute.stateKey(row.state, current: row.id == current))))
                    .accessibilityIdentifier("chapterStory.open.\(row.id)")
                }
            } header: {
                Text("play.nr2.route.chapters")
            }
        }
        if !cast.isEmpty {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(cast) { member in
                            NR2CastColumn {
                                NR2CastAvatar(member: member, size: 44)
                                Text(verbatim: member.name).font(.caption).lineLimit(1)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.vertical, 4)
                }
                if let openCast {
                    Button("play.nr2.route.castAll", action: openCast)
                        .accessibilityIdentifier("play.nr2.route.castAll")
                }
            } header: {
                Text("play.nr2.route.cast")
            }
        }
    }
}

/// Pure rules for the route page. Same chapter states as the r1 chapter picker.
enum NR2StoryRoute {
    /// The first chapter that is neither done nor locked and can be read; else the last readable one.
    static func currentChapterID(rows: [PlayChapterPickRow], readable: Set<Int>) -> Int? {
        if let open = rows.first(where: { $0.state == .open && readable.contains($0.id) }) { return open.id }
        return rows.last(where: { $0.state != .locked && readable.contains($0.id) })?.id
    }
    static func symbol(_ state: PlayChapterPickRow.State, current: Bool) -> String {
        switch state {
        case .completed: return "checkmark.circle.fill"
        case .locked: return "lock"
        case .open: return current ? "circle.inset.filled" : "circle"
        }
    }
    static func stateKey(_ state: PlayChapterPickRow.State, current: Bool) -> String {
        switch state {
        case .completed: return "play.nr2.route.state.done"
        case .locked: return "play.nr2.route.state.locked"
        case .open: return current ? "play.nr2.route.state.current" : "play.nr2.route.state.open"
        }
    }
    static func title(_ name: String?) -> String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "—" : trimmed
    }
}

/// Cast avatar on system chrome: the member's https picture, else the system person glyph.
/// `media-asset:N` avatars need the retained reader; the r1 `CastAvatar` keeps doing that inside the cast card.
@MainActor struct NR2CastAvatar: View {
    let member: CastMember
    var size: CGFloat = 32
    private var url: URL? {
        guard let raw = member.avatarURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.lowercased().hasPrefix("https://") else { return nil }
        return URL(string: raw)
    }
    var body: some View {
        Group {
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { placeholder }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
    private var placeholder: some View {
        Image(systemName: "person.crop.circle.fill")
            .resizable().scaledToFit()
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

/// One cast column in the horizontal rail: 64 pt at the default size, wider with Dynamic Type so the name is not cut to
/// a couple of letters at AX sizes (the rail scrolls, so a wider column costs nothing).
private struct NR2CastColumn<Content: View>: View {
    @ScaledMetric(relativeTo: .caption) private var width: CGFloat = 64
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 6) {
            content
        }
        .frame(width: width)
    }
}

/// 出发前 rows (prototype `brief__meta` / `brief__pov` / `brief__first`): kicker, readings, viewpoints,
/// first stop and the guide button. Rows only for readings that exist.
@MainActor struct NR2DepartureBriefRows: View {
    let brief: PlayDepartureBrief
    var onGreet: (() -> Void)? = nil
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(kicker).font(.caption).foregroundStyle(.secondary).textCase(nil)
                .accessibilityIdentifier("play.brief.kicker")
            if !brief.stats.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 20) {
                    ForEach(brief.stats, id: \.unit) { stat in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: stat.value).font(.title3.bold()).monospacedDigit()
                            Text(LocalizedStringKey("play.brief.unit." + Self.unitKey(stat.unit))).font(.caption).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .accessibilityIdentifier("play.brief.stats")
            }
            if !brief.povs.isEmpty {
                Text("play.brief.povs \(brief.povs.count) \(brief.povs.joined(separator: " · "))")
                    .font(.subheadline)
                    .accessibilityIdentifier("play.brief.povs")
            }
            if !brief.firstName.isEmpty {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("play.brief.first \(brief.firstName)").font(.subheadline.weight(.semibold))
                        if !brief.firstAddress.isEmpty {
                            Text(verbatim: brief.firstAddress).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(.tint)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("play.brief.first")
            }
            if let guide = brief.guide, let onGreet {
                Button(action: onGreet) { Text("play.brief.greet \(guide)") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("play.brief.greet")
            }
        }
        .padding(.vertical, 4)
    }

    private var kicker: String {
        let when = appLocalized(String.LocalizationValue("play.brief.when." + brief.when.rawValue), locale: locale)
        let head = appLocalized("play.brief.kicker \(when)", locale: locale)
        return brief.city.map { head + " · " + $0 } ?? head
    }

    static func unitKey(_ unit: PlayDepartureBrief.Unit) -> String {
        switch unit {
        case .minutes: return "minutes"
        case .kilometres: return "km"
        case .stops: return "stops"
        case .year: return "year"
        }
    }
}
