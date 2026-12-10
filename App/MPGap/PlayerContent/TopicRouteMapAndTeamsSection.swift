import MapKit
import SwiftUI

/// `PC-B-1-5`: Topic route tab map, progress bar, nearby team summary & free-explore merchant cards.
public struct TopicRouteMapAndTeamsSection: View {
    public let pins: [TopicRouteNodePin]
    public let completedCount: Int
    public let totalCount: Int
    public let isFreeExplore: Bool
    public let teams: [TopicRouteTeamSummary]
    public let merchantCards: [TopicFreeExploreMerchantCard]
    public var onSelectPin: (TopicRouteNodePin) -> Void = { _ in }
    public var onOpenAllTeams: () -> Void = {}
    /// Nil: the cards are read-only rows (no dead button when the host has no opener).
    public var onSelectMerchant: ((TopicFreeExploreMerchantCard) -> Void)? = nil
    @State private var selectedPinID: String?

    public init(
        pins: [TopicRouteNodePin],
        completedCount: Int,
        totalCount: Int,
        isFreeExplore: Bool,
        teams: [TopicRouteTeamSummary] = [],
        merchantCards: [TopicFreeExploreMerchantCard] = [],
        onSelectPin: @escaping (TopicRouteNodePin) -> Void = { _ in },
        onOpenAllTeams: @escaping () -> Void = {},
        onSelectMerchant: ((TopicFreeExploreMerchantCard) -> Void)? = nil
    ) {
        self.pins = pins
        self.completedCount = completedCount
        self.totalCount = totalCount
        self.isFreeExplore = isFreeExplore
        self.teams = teams
        self.merchantCards = merchantCards
        self.onSelectPin = onSelectPin
        self.onOpenAllTeams = onOpenAllTeams
        self.onSelectMerchant = onSelectMerchant
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if totalCount > 0 {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    LabeledContent {
                        Text("\(completedCount)/\(totalCount)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(completedCount)) \(Int(totalCount))"))
                            .monospacedDigit()
                    } label: {
                        Text("topicRoute.progress.title")
                    }
                    // MP `cy-route-progress`: one pass of the fill when it first comes on screen, a pop at each stop.
                    CYRouteProgress(done: completedCount, total: totalCount, free: isFreeExplore)
                }
            }

            if !pins.isEmpty {
                // R10-PC-B-N8: system `Marker`s numbered in route order (green when done); a tap selects the marker and
                // hands the pin to the host, which opens it in Maps.
                Map(selection: $selectedPinID) {
                    if !isFreeExplore && pins.count >= 2 {
                        MapPolyline(coordinates: pins.map {
                            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                        })
                        .stroke(CYColor.brand, lineWidth: 3)
                    }
                    ForEach(pins) { pin in
                        Marker(pin.name, monogram: Text(verbatim: "\(pin.sequence)"),
                               coordinate: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude))
                            .tint(pin.isCompleted ? Color.green : CYColor.brand)
                            .tag(pin.id)
                    }
                }
                .onChange(of: selectedPinID) { _, id in
                    guard let id, let pin = pins.first(where: { $0.id == id }) else { return }
                    onSelectPin(pin)
                    selectedPinID = nil
                }
                .mapControls {
                    MapCompass()
                }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    if !isFreeExplore && pins.count >= 2 {
                        Text("topicRoute.map.straightLineBadge")
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, CYDS.Space.x3)
                            .padding(.vertical, CYDS.Space.x1)
                            .cyGlass(in: Capsule())
                            .padding(CYDS.Space.x2)
                            .allowsHitTesting(false)
                            .accessibilityIdentifier("topic.route.map.straightLineBadge")
                    }
                }
            }

            if !teams.isEmpty {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    HStack {
                        Text("topicRoute.teams.title")
                            .font(.headline)
                        Spacer()
                        Button("topicRoute.teams.viewAll", action: onOpenAllTeams)
                            .buttonStyle(.cy(.text, fullWidth: false))
                    }
                    ForEach(teams) { team in
                        HStack {
                            Text(team.name)
                            Spacer()
                            Text("\(team.memberCount) 人")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            if team.missingCount > 0 {
                                Text("还差 \(team.missingCount) 人")
                                    .monospacedDigit()
                                    .foregroundStyle(.tint)
                            }
                        }
                        .font(.subheadline)
                    }
                }
            }

            if isFreeExplore && !merchantCards.isEmpty {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    Text("topicRoute.merchants.title")
                        .font(.headline)
                    ForEach(merchantCards) { card in
                        if let onSelectMerchant {
                            Button {
                                onSelectMerchant(card)
                            } label: {
                                HStack(spacing: CYSpacing.sm) {
                                    merchantCardText(card)
                                    Spacer()
                                    Image(systemName: "chevron.forward")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            merchantCardText(card)
                                .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    private func merchantCardText(_ card: TopicFreeExploreMerchantCard) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            Text(card.merchantName)
                .foregroundStyle(.primary)
            if let perk = card.perkTitle, !perk.isEmpty {
                Text(perk)
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            if let addr = card.address, !addr.isEmpty {
                Text(addr)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
