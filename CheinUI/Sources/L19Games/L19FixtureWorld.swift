import CheinDesign
import Foundation

/// The gameplay test fixture (`handoff/fixtures/gameplay-fixture-1220.json`, the prototype's exported `window.Proto.data`)
/// as the data source for the L19 pages: themes (chapters, blocks, stations, looks) plus the raw ticket / order / play
/// records for testers. Debug only: CheinHost decodes it at launch, and the app does under `--fixture-world`.
/// Release builds never install it (and never bundle the file: `tools/generate_project.py` excludes it from Release).
public enum L19FixtureWorld {
    /// The decoded fixture themes, or nil when no fixture is installed (the lane keeps its built-in samples).
    nonisolated(unsafe) static private(set) var themes: [L19Theme]?
    /// `data.tickets` / `data.orders` / `data.play` as decoded, for testers and other lanes' fixtures.
    nonisolated(unsafe) public private(set) static var tickets: [[String: String]] = []
    nonisolated(unsafe) public private(set) static var orders: [[String: String]] = []
    nonisolated(unsafe) public private(set) static var activePlayTitle: String?
    /// The installed fixture's theme ids, in fixture order (empty when none is installed).
    public static var themeIDs: [String] { themes?.map(\.id) ?? [] }
    /// The 25 playkit keys the fixture covers.
    nonisolated(unsafe) public private(set) static var kits: [String] = []

    /// True once a fixture is installed (Debug only; always false in Release).
    public static var active: Bool {
        #if DEBUG
        return themes != nil
        #else
        return false
        #endif
    }

    /// Whether this launch asked for the fixture world (`--fixture-world`). Release: always false.
    public static var launchRequested: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("--fixture-world")
        #else
        return false
        #endif
    }

    /// QA-290: the live app was launched with `--fixture-world` and the fixture is installed (Debug only; false in
    /// Release). CheinHost installs the fixture without the argument, and unit tests never pass it, so neither sees true.
    public static var opensPages: Bool {
        #if DEBUG
        return active && launchRequested
        #else
        return false
        #endif
    }

    /// QA-290: the one check every gameplay redirect and preview gate shares. True only for a page hosted in the live
    /// app's frame (`hosted`: `cheinSessionPage != nil`) while `fixture` is on; such a page renders its own native view
    /// instead of redirecting to the live list it borrows. `fixture` defaults to `opensPages`; tests pass it explicitly.
    public static func opensNative(hosted: Bool, fixture: Bool = opensPages) -> Bool {
        #if DEBUG
        return hosted && fixture
        #else
        return false
        #endif
    }

    /// Finds `gameplay-fixture-1220.json` in `bundle` and installs it. Returns false when it is missing or malformed.
    @discardableResult
    public static func installFromBundle(_ bundle: Bundle = .main) -> Bool {
        #if DEBUG
        let name = "gameplay-fixture-1220"
        guard let url = bundle.url(forResource: name, withExtension: "json")
            ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "DebugFixtures"),
            let data = try? Data(contentsOf: url) else { return false }
        return (try? install(json: data)) != nil
        #else
        return false
        #endif
    }

    /// Decodes the fixture and makes its themes the lane's themes. Release: a no-op.
    public static func install(json: Data) throws {
        #if DEBUG
        let file = try JSONDecoder().decode(L19FixtureFile.self, from: json)
        let decoded = file.data.gpThemes.map { raw in
            raw.theme(builtIn: L19Content.builtInThemes.first { $0.id == raw.id })
        }
        themes = decoded.isEmpty ? nil : decoded
        tickets = file.data.tickets ?? []
        orders = file.data.orders ?? []
        activePlayTitle = file.data.play?.active?.title
        kits = file.kits ?? []
        #endif
    }

    #if DEBUG
    /// Tests only (Debug): removes an installed fixture so it cannot leak into other tests.
    static func reset() {
        themes = nil
        tickets = []
        orders = []
        activePlayTitle = nil
        kits = []
    }
    #endif
}

// MARK: - The fixture's JSON shape

private struct L19FixtureFile: Decodable {
    let kits: [String]?
    let data: L19FixtureData
}

private struct L19FixtureData: Decodable {
    let gpThemes: [L19FixtureTheme]
    let tickets: [[String: String]]?
    let orders: [[String: String]]?
    let play: L19FixturePlay?

    enum CodingKeys: String, CodingKey { case gpThemes, tickets, orders, play }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gpThemes = try c.decode([L19FixtureTheme].self, forKey: .gpThemes)
        tickets = (try? c.decode([L19FixtureLoose].self, forKey: .tickets))?.map(\.strings)
        orders = (try? c.decode([L19FixtureLoose].self, forKey: .orders))?.map(\.strings)
        play = try? c.decode(L19FixturePlay.self, forKey: .play)
    }
}

private struct L19FixturePlay: Decodable {
    struct Active: Decodable { let title: String? }
    let active: Active?
}

/// A record whose scalar fields are kept as strings (numbers and booleans are printed).
private struct L19FixtureLoose: Decodable {
    let strings: [String: String]

    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        var out: [String: String] = [:]
        for key in c.allKeys {
            if let s = try? c.decode(String.self, forKey: key) { out[key.stringValue] = s }
            else if let i = try? c.decode(Int.self, forKey: key) { out[key.stringValue] = String(i) }
            else if let d = try? c.decode(Double.self, forKey: key) { out[key.stringValue] = String(d) }
            else if let b = try? c.decode(Bool.self, forKey: key) { out[key.stringValue] = b ? "true" : "false" }
        }
        strings = out
    }
}

private struct L19FixtureLook: Decodable {
    let style: String?
    let palette: String?
    let font: String?
}

private struct L19FixtureBlock: Decodable {
    let k: String
    let text: String?
    let id: String?
    let alt: String?
    let who: String?
}

private struct L19FixtureChapter: Decodable {
    let id: L19FixtureID
    let name: String
    let desc: String?
    let end: Bool?
    let blocks: [L19FixtureBlock]
}

private struct L19FixtureNode: Decodable {
    let num: Int
    let name: String
    let addr: String?
    let story: String?
    let pass: String?
    let hints: [String]?
    let chapter: L19FixtureID
}

/// Ids arrive as strings or numbers.
private struct L19FixtureID: Decodable {
    let value: String
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { value = s } else { value = String(try c.decode(Int.self)) }
    }
}

private struct L19FixtureTheme: Decodable {
    let id: String
    let name: String
    let subtitle: String?
    let city: String?
    let mins: Int?
    let km: Double?
    let look: L19FixtureLook?
    let chapters: [L19FixtureChapter]
    let nodes: [String: L19FixtureNode]

    enum CodingKeys: String, CodingKey { case id, name, subtitle, city, mins, km, look, chapters, nodes }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(L19FixtureID.self, forKey: .id).value
        name = try c.decode(String.self, forKey: .name)
        subtitle = try? c.decode(String.self, forKey: .subtitle)
        city = try? c.decode(String.self, forKey: .city)
        mins = try? c.decode(Int.self, forKey: .mins)
        km = try? c.decode(Double.self, forKey: .km)
        look = try? c.decode(L19FixtureLook.self, forKey: .look)
        chapters = try c.decode([L19FixtureChapter].self, forKey: .chapters)
        nodes = try c.decode([String: L19FixtureNode].self, forKey: .nodes)
    }

    /// The fixture is zh only; English comes from the built-in theme with the same id when its zh text is the same.
    func theme(builtIn: L19Theme?) -> L19Theme {
        func copy(_ zh: String, _ known: CheinCopy?) -> CheinCopy {
            if let known, known.zh == zh { return known }
            return CheinCopy(zh: zh, en: known?.en ?? zh)
        }
        let fam = (look?.style ?? "STARDUST").lowercased()
        let family = L19LookTable.families.contains { $0.0 == fam } ? fam : "stardust"
        let palette = look?.palette ?? L19LookTable.defaultPalette(family)
        let font = look?.font ?? "hand"
        let stops = nodes.map { key, node -> L19Stop in
            let known = builtIn?.stops.first { $0.id == key }
            let hints = (node.hints ?? []).enumerated().map { i, h in copy(h, known.flatMap { i < $0.hints.count ? $0.hints[i] : nil }) }
            return L19Stop(
                id: key, number: node.num, chapterID: node.chapter.value,
                name: copy(node.name, known?.name), address: copy(node.addr ?? "", known?.address),
                story: copy(node.story ?? "", known?.story), passed: copy(node.pass ?? "", known?.passed), hints: hints
            )
        }.sorted { $0.number < $1.number }
        let chapters = self.chapters.map { ch -> L19Chapter in
            let known = builtIn?.chapters.first { $0.id == ch.id.value }
            let blocks = ch.blocks.enumerated().compactMap { i, b -> L19Block? in
                let knownBlock = known.flatMap { i < $0.blocks.count ? $0.blocks[i] : nil }
                switch b.k {
                case "text":
                    if case .text(let t)? = knownBlock { return .text(copy(b.text ?? "", t)) }
                    return .text(copy(b.text ?? "", nil))
                case "node":
                    return b.id.map { .node($0) }
                case "image":
                    if case .image(let t)? = knownBlock { return .image(copy(b.alt ?? "", t)) }
                    return .image(copy(b.alt ?? "", nil))
                case "optional", "aside":
                    if case .aside(let w, let t)? = knownBlock { return .aside(who: copy(b.who ?? "", w), text: copy(b.text ?? "", t)) }
                    return .aside(who: copy(b.who ?? "", nil), text: copy(b.text ?? "", nil))
                default:
                    return nil
                }
            }
            return L19Chapter(id: ch.id.value, name: copy(ch.name, known?.name), detail: copy(ch.desc ?? "", known?.detail), isEnding: ch.end ?? false, blocks: blocks)
        }
        let km = km.map { String(format: "%.2f", $0) } ?? builtIn?.kilometers ?? "0"
        return L19Theme(
            id: id, name: copy(name, builtIn?.name), subtitle: copy(subtitle ?? "", builtIn?.subtitle), city: copy(city ?? "", builtIn?.city),
            minutes: mins ?? builtIn?.minutes ?? 0, kilometers: km, family: family, palette: palette, font: font,
            live: builtIn?.live ?? 0, chapters: chapters, stops: stops
        )
    }
}

// MARK: - Launch look (`--look themeN` / `--look fam.pal.font.tN`)

/// A look picked at launch: CheinHost `--look` (and the app's DEBUG `--look`). `themeN` opens theme N in its own look;
/// `fam.pal.font.tN` opens theme N in that explicit family / palette / font (optionally `.bg.size` after it).
public struct L19LaunchLook: Equatable {
    public let themeIndex: Int
    let look: L19Look?

    /// Parses a `--look` value; nil when it is not one of the two forms.
    public static func parse(_ raw: String) -> L19LaunchLook? {
        let value = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if value.hasPrefix("theme"), let n = Int(value.dropFirst("theme".count)), n >= 0 {
            return L19LaunchLook(themeIndex: n, look: nil)
        }
        let parts = value.split(separator: ".").map(String.init)
        guard parts.count >= 3 else { return nil }
        let family = parts[0], palette = parts[1], font = parts[2]
        guard L19LookTable.families.contains(where: { $0.0 == family }),
              L19LookTable.palettes(for: family).contains(where: { $0.0 == palette }),
              L19LookTable.fonts.contains(where: { $0.0 == font }) else { return nil }
        var index = 0
        var background = "auto"
        var size = 17
        for part in parts.dropFirst(3) {
            if part.hasPrefix("t"), let n = Int(part.dropFirst()) { index = n }
            else if L19LookTable.backgrounds.contains(where: { $0.0 == part }) { background = part }
            else if let n = Int(part), (14...22).contains(n) { size = n }
        }
        return L19LaunchLook(themeIndex: index, look: L19Look(family: family, palette: palette, font: font, background: background, size: size, reduceMotion: false))
    }

    /// Set once at launch by the host before the first page is drawn.
    nonisolated(unsafe) public static var current: L19LaunchLook?

    /// Reads `--look <value>` from the process arguments (Debug only).
    public static func installFromArguments(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        #if DEBUG
        guard let i = arguments.firstIndex(of: "--look"), i + 1 < arguments.count else { return }
        current = parse(arguments[i + 1])
        #endif
    }
}
