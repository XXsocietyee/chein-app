import SwiftUI

/// P44 (coordinator sweep 11-28 20:40, `en-d2-me`): 我的 is the player's trophy shelf. Between the identity card's action
/// row and the 项目 / 帖文 / 成就 / 关于 tabs: a 记录 row of three tiles (distance walked, walks, stamps) and a 徽章 row
/// (earned badges in colour, then the next locked one greyed with its unlock condition, "See all"). Every MP section
/// stays where it was; the 我的资产 balance stays inside 项目. No new endpoint: the same reads as the 成就 tab's passport
/// overview (saved roam records, the stamp album, the badge wall).
struct MemberRecordsValues: Equatable {
    /// nil = unreadable (em dash). No saved walk is a known 0.
    var kilometers: Double?
    var walks: Int?
    var stamps: Int?
    var isAllZero: Bool { kilometers == 0 && walks == 0 && (stamps ?? 0) == 0 }
}

/// One object in the 徽章 row; drawn with the badge wall's artwork so a badge looks the same everywhere (P5 / P24).
struct MemberRecordsBadge: Identifiable, Equatable {
    let id: String
    let name: String
    let iconURL: String
    let locked: Bool
    /// The locked badge's unlock condition (MP `unlockHint`); nil when the server sent none.
    let hint: String?

    init(id: String, name: String, iconURL: String, locked: Bool, hint: String? = nil) {
        self.id = id
        self.name = name
        self.iconURL = iconURL
        self.locked = locked
        self.hint = hint
    }

    /// Earned identities (server order), then medals, capped at `limit`; then the first locked identity as the next goal.
    static func row(from wall: ProfileBadgeWall, limit: Int = 8) -> [MemberRecordsBadge] {
        var lit: [MemberRecordsBadge] = []
        for (index, badge) in wall.identities.enumerated() where badge.unlocked {
            lit.append(MemberRecordsBadge(id: "identity.\(index)", name: badge.badgeName, iconURL: badge.iconURL, locked: false))
        }
        for (index, medal) in (wall.medals ?? []).enumerated() {
            lit.append(MemberRecordsBadge(id: "medal.\(index)", name: medal.medalName, iconURL: medal.medalImage, locked: false))
        }
        var row = Array(lit.prefix(limit))
        if let nextIndex = wall.identities.firstIndex(where: { !$0.unlocked }) {
            let next = wall.identities[nextIndex]
            let hint = next.unlockHint.trimmingCharacters(in: .whitespacesAndNewlines)
            row.append(MemberRecordsBadge(id: "locked.\(nextIndex)", name: next.badgeName, iconURL: next.iconURL, locked: true,
                                          hint: hint.isEmpty ? nil : hint))
        }
        return row
    }
}

/// Loads the values and hosts `MemberRecordsContent`. Any failed read leaves that value unknown, never an invented 0.
@MainActor struct MemberRecordsSection: View {
    let roam: any RoamExperienceReading
    var album: (any RoamExperienceReading)? = nil
    var badgeWall: (any ProfileReading)? = nil
    var refreshToken = 0
    var onOpenStamps: (() -> Void)? = nil
    var onOpenBadges: (() -> Void)? = nil
    var onStartExplore: (() -> Void)? = nil
    @State private var values = MemberRecordsValues()
    @State private var badges: [MemberRecordsBadge]?
    @State private var badgeCollected: Int?
    @State private var badgeTotal: Int?
    private struct LoadKey: Equatable { var roam: ObjectIdentifier; var album: ObjectIdentifier?; var wall: ObjectIdentifier?; var refresh: Int }

    var body: some View {
        MemberRecordsContent(values: values, badges: badges, badgeCollected: badgeCollected, badgeTotal: badgeTotal,
                             onOpenStamps: onOpenStamps, onOpenBadges: onOpenBadges, onStartExplore: onStartExplore)
            .task(id: LoadKey(roam: ObjectIdentifier(roam), album: album.map { ObjectIdentifier($0) },
                              wall: badgeWall.map { ObjectIdentifier($0) }, refresh: refreshToken)) {
                loadLocal()
                await loadStamps()
                await loadBadges()
            }
    }

    private func loadLocal() {
        guard let records = try? roam.history(), let summary = try? RoamPassportSummary(records: records) else {
            values.kilometers = nil
            values.walks = nil
            values.stamps = nil
            return
        }
        values.kilometers = summary.knownKilometers
        values.walks = summary.trips
        values.stamps = records.reduce(0) { $0 + $1.photos.count }
    }

    /// The stamp album total (same request as the album page) replaces the device count when the account has it.
    private func loadStamps() async {
        guard let album, album.isConfigured else { return }
        guard let page = try? await album.album(page: 1, pageSize: PassportStampGrid.slots), !Task.isCancelled else { return }
        values.stamps = page.total
    }

    private func loadBadges() async {
        guard let badgeWall, badgeWall.isConfigured,
              let wall = try? await badgeWall.profileBadges(), !Task.isCancelled else {
            badges = nil
            badgeCollected = nil
            badgeTotal = nil
            return
        }
        let summary = ObjectBadgeWallSummary(wall: wall)
        badges = MemberRecordsBadge.row(from: wall)
        badgeCollected = summary.total > 0 ? summary.unlocked : nil
        badgeTotal = summary.total > 0 ? summary.total : nil
    }
}

/// Pure presentation so the `d2-me` fixture renders the same rows.
@MainActor struct MemberRecordsContent: View {
    let values: MemberRecordsValues
    /// nil = unknown (row hidden); empty = known none (the row reads as the empty line).
    var badges: [MemberRecordsBadge]? = nil
    var badgeCollected: Int? = nil
    var badgeTotal: Int? = nil
    var onOpenStamps: (() -> Void)? = nil
    var onOpenBadges: (() -> Void)? = nil
    var onStartExplore: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            tiles
            if values.isAllZero {
                emptyLine
            }
            if let badges {
                badgeRow(badges)
            }
        } header: {
            Text("member.records.title")
        }
    }

    private var tiles: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            tile(Text(verbatim: distanceText), label: "member.records.distance", id: "account.records.distance")
            tile(Text(verbatim: countText(values.walks)), label: "member.records.walks", id: "account.records.walks")
            if let onOpenStamps {
                Button(action: onOpenStamps) {
                    tile(Text(verbatim: countText(values.stamps)), label: "passport.stamps.title", id: "account.records.stamps")
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
            } else {
                tile(Text(verbatim: countText(values.stamps)), label: "passport.stamps.title", id: "account.records.stamps")
            }
        }
        .padding(.vertical, 4)
    }

    private func tile(_ value: Text, label: LocalizedStringKey, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            value
                .cyText(.numericTitle)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.numericText())
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    /// P44: empty records read "0" plus one line that says how to start, never a blank.
    private var emptyLine: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("member.records.empty")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let onStartExplore {
                Button("member.records.empty.action", action: onStartExplore)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("account.records.start")
            }
        }
    }

    @ViewBuilder private func badgeRow(_ badges: [MemberRecordsBadge]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("passport.badges.title").font(.headline)
                if let badgeCollected, let badgeTotal {
                    Text("passport.stamps.count \(badgeCollected) \(badgeTotal)")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if let onOpenBadges {
                    Button("passport.stamps.seeAll", action: onOpenBadges)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("account.records.badges.all")
                }
            }
            if badges.isEmpty {
                Text("member.records.badges.empty")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if badges.count <= 4 && !typeSize.isAccessibilitySize {
                    // P44: up to four tiles share the row width, so the next locked badge and its
                    // condition are fully visible instead of cut at the scroll edge.
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(badges) { badge in
                            badgeObject(badge, fillsWidth: true)
                        }
                    }
                } else {
                    // Plain HStack (at most 9 badges): a LazyHStack takes its height from the first tiles and
                    // clipped two-line English names ("Market Regular") and the locked badge's hint.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(badges) { badge in
                                badgeObject(badge, fillsWidth: false)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("account.records.badges")
    }

    @ViewBuilder private func badgeObject(_ badge: MemberRecordsBadge, fillsWidth: Bool) -> some View {
        let side: CGFloat = typeSize.isAccessibilitySize ? 64 : 48
        let tileWidth: CGFloat = typeSize.isAccessibilitySize ? 112 : 80
        let minWidth: CGFloat = fillsWidth ? 0 : tileWidth
        let maxWidth: CGFloat = fillsWidth ? .infinity : tileWidth
        let hintLines: Int = (typeSize.isAccessibilitySize || fillsWidth) ? 3 : 2
        let label = VStack(spacing: 4) {
            ObjectBadgeTileArtwork(url: badge.iconURL, locked: badge.locked)
                .frame(width: side, height: side)
            Group {
                if badge.name.isEmpty { Text("growth.badge.unnamed") } else { Text(verbatim: badge.name) }
            }
            .font(.caption)
            .foregroundStyle(badge.locked ? .secondary : .primary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            if let hint = badge.hint {
                Text(verbatim: hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : hintLines)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minWidth: minWidth, maxWidth: maxWidth, alignment: .top)
        if let onOpenBadges {
            Button(action: onOpenBadges) { label.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityValue(badge.locked ? Text("member.records.badge.locked") : Text(verbatim: ""))
                .accessibilityIdentifier("account.records.badge.\(badge.id)")
        } else {
            label
                .accessibilityElement(children: .combine)
                .accessibilityValue(badge.locked ? Text("member.records.badge.locked") : Text(verbatim: ""))
                .accessibilityIdentifier("account.records.badge.\(badge.id)")
        }
    }

    /// Locale units (km in zh, mi in en-US) like the roam components; unknown is an em dash.
    private var distanceText: String {
        guard let kilometers = values.kilometers else { return RoamPassportSummary.unknownText }
        let measurement = Measurement(value: kilometers, unit: UnitLength.kilometers)
        return measurement.formatted(.measurement(width: .abbreviated, usage: .road).locale(locale))
    }

    private func countText(_ value: Int?) -> String {
        guard let value else { return RoamPassportSummary.unknownText }
        return value.formatted(.number.locale(locale))
    }
}
