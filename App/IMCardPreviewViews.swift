import SwiftUI
import MapKit

/// Live chat route/signup line (`num.n(totalMileage) km · num.n(locationCount) 个点`).
/// A real 0 is painted; a null, undefined or blank side is left out (QA-114), never an em dash.
enum IMChatRouteCountLine {
    static let missing = "—"

    static func text(mileage: Double?, stops: Int?) -> String {
        line(mileage: mileage, stops: stops.map { Double($0) })
    }

    static func text(extraJSON: String?) -> String {
        let pair = payload(extraJSON)
        return line(mileage: pair.mileage, stops: pair.stops)
    }

    /// QA-114: a missing side drops its segment ("— km · — 个点" was a placeholder); empty when both are missing.
    private static func line(mileage: Double?, stops: Double?) -> String {
        var parts: [String] = []
        let km = paint(mileage), count = paint(stops)
        if km != missing { parts.append("\(km) km") }
        if count != missing { parts.append("\(count) 个点") }
        return parts.joined(separator: " · ")
    }

    static func paint(_ value: Double?) -> String {
        guard let value, value.isFinite else { return missing }
        if value == 0 { return "0" }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 8
        return formatter.string(from: NSNumber(value: value)) ?? missing
    }

    private static func payload(_ extraJSON: String?) -> (mileage: Double?, stops: Double?) {
        guard let extraJSON,
              let data = extraJSON.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (nil, nil)
        }
        return (finite(object["totalMileage"]), finite(object["locationCount"]))
    }

    private static func finite(_ value: Any?) -> Double? {
        if value == nil || value is NSNull { return nil }
        if let text = value as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let number = Double(trimmed), number.isFinite else { return nil }
            return number
        }
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }
}

/// Mini-program im/chat `fetchTopics`: a route/signup card carries only a topic ID
/// and its display is read fresh from `/api/topic/info-to-user` (TopicReading.topicDetail).
/// A missing mileage or point count stays in the line as an em dash. A real 0 stays 0.
/// Unlike the source, a failed read is not reported as 已下架: only a successful
/// read proves anything, so failure shows an unavailable state with retry.
@MainActor struct IMRouteCardPreview: View {
    let topicID: Int
    let isSignup: Bool
    let reader: any TopicReading
    @State private var detail: TopicDetail?
    @State private var failed = false
    @State private var loading = false
    @State private var loadedScope: UUID?
    var body: some View {
        Group {
            if let detail, loadedScope == reader.scope {
                VStack(alignment: .leading) {
                    if isSignup {
                        Label {
                            Text("im.card.signupFlag")
                        } icon: {
                            Image(systemName: "checkmark.seal").foregroundStyle(CYColor.successText)
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    Color.clear
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .overlay {
                            if let url = coverURL(detail) {
                                CYAsyncImage(url: url) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        // MP im/chat/index.wxml:92: no cover shows `/images/cover-route.svg`.
                                        MPAsset.BannerCover.coverRoute.resizable().scaledToFill()
                                    }
                                }
                            } else {
                                MPAsset.BannerCover.coverRoute.resizable().scaledToFill()
                            }
                        }
                        .clipped()
                        .accessibilityHidden(true)
                    Text(verbatim: displayName(detail.name))
                        .font(.headline)
                    let stats = IMChatRouteCountLine.text(mileage: detail.totalMileage, stops: detail.locationCount)
                    if !stats.isEmpty {
                        Text(verbatim: stats)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("im.card.route.stats")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("im.card.route.loaded")
            } else if failed {
                ContentUnavailableView {
                    Label("im.card.routeUnavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    EmptyView()
                } actions: { CYStateActions {
                    Button("messaging.retry") { Task { await load() } }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("im.card.route.retry")
                } }
                .disabled(loading)
                .accessibilityIdentifier("im.card.route.unavailable")
            } else {
                HStack {
                    Text("im.card.routeLoading")
                        .foregroundStyle(.secondary)
                    Spacer()
                    ProgressView()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("im.card.route.loading")
            }
        }
        .task(id: reader.scope) { await load() }
    }
    private func displayName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : name
    }
    /// HTTPS cover only. Anything else falls back to the MP route cover.
    private func coverURL(_ detail: TopicDetail) -> URL? {
        let candidates = [detail.imageURL].compactMap { $0 } + detail.images
        for raw in candidates {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https" else { continue }
            return url
        }
        return nil
    }
    private func load() async {
        guard reader.isConfigured, !loading else { failed = !reader.isConfigured; return }
        let scope = reader.scope
        loading = true; failed = false
        defer { loading = false }
        do {
            let value = try await reader.topicDetail(id: topicID)
            guard !Task.isCancelled, reader.scope == scope, value.id == topicID else { return }
            detail = value; loadedScope = scope
        } catch {
            guard !Task.isCancelled, reader.scope == scope else { return }
            detail = nil; failed = true
        }
    }
}

/// Mini-program `onLocationTap` opens an in-app map at the card's coordinates.
/// iOS shows a static MapKit preview; no device location is requested or shown.
struct IMLocationCardMap: View {
    let title: String?
    let latitude: Double
    let longitude: Double
    var body: some View {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        VStack(alignment: .leading) {
            Color.clear
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                .overlay {
                    Map(initialPosition: .region(CYMapRegion.region(center: coordinate, span: 0.01))) {
                        Marker(title ?? "", coordinate: coordinate)
                    }
                    .mapStyle(.standard)
                    .accessibilityHidden(true)
                }
                .clipped()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("im.card.locationMap"))
                .accessibilityIdentifier("im.card.locationMap")
            Text(verbatim: trimmed.isEmpty ? "—" : trimmed)
                .font(.headline)
                .foregroundStyle(.primary)
        }
    }
}
