import SwiftUI
import MapKit

/// Live chat location card (`chengyinhub-xcx` `subpackageB/pages/im/chat/index.wxml`):
/// pin, name, address when present, and 导航过去. One tap opens Maps the way
/// `onLocationTap` calls `openAddress` (`wx.openLocation`), and only when the
/// coordinate is one Maps can open.
struct IMStaticLocationCardView: View {
    let place: IMStaticLocation
    @Environment(\.locale) private var locale

    private var placeTitle: String {
        place.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `accessibility-label="导航到{{name || '共享位置'}}"`.
    private var spokenPlace: String {
        let name = placeTitle
        if !name.isEmpty { return name }
        return ChannelCopy.text("共享位置", "Shared place", locale: locale)
    }

    private var canOpen: Bool {
        let coordinate = CLLocationCoordinate2D(latitude: place.lat, longitude: place.lng)
        guard CLLocationCoordinate2DIsValid(coordinate) else { return false }
        if place.lat == 0, place.lng == 0 { return false }
        return abs(place.lat) <= 90 && abs(place.lng) <= 180
    }

    var body: some View {
        Button(action: openInMaps) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: CYSpacing.md) {
                    Image(systemName: "mappin")
                        .resizable()
                        .scaledToFit()
                        .frame(width: CYSpacing.xxl, height: CYSpacing.xxl)
                        .foregroundStyle(CYColor.infoText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(verbatim: placeTitle)
                            .cyText(.cardTitle, weight: .bold)
                            .foregroundStyle(CYColor.textPrimary)
                            .lineLimit(1)
                        if !place.address.isEmpty {
                            Text(verbatim: place.address)
                                .cyText(.label)
                                .foregroundStyle(CYColor.textTertiary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(CYSpacing.md)

                Text("im.card.navigate")
                    .cyText(.label, weight: .bold)
                    .foregroundStyle(CYColor.infoText)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .padding(.horizontal, CYSpacing.md)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(CYColor.borderSubtle)
                            .frame(height: 1)
                    }
            }
            // Live `.rcard` width is 480rpx (240pt on a 375pt screen).
            .frame(maxWidth: 240)
        }
        .buttonStyle(.plain)
        .background(CYColor.bgElevated)
        .clipShape(.rect(cornerRadius: CYRadius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("roam.live.addressSearch.navigateTo \(spokenPlace)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("im.locationCard.navigate")
        .privacySensitive()
    }

    private func openInMaps() {
        guard canOpen else { return }
        let item = MKMapItem(placemark: MKPlacemark(
            coordinate: CLLocationCoordinate2D(latitude: place.lat, longitude: place.lng)))
        let name = placeTitle
        if !name.isEmpty { item.name = name }
        item.openInMaps(launchOptions: nil)
    }
}
