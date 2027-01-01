import CheinDesign
import SRCore
import SRStory
import SwiftUI
#if canImport(MapKit) && canImport(UIKit)
import MapKit
#endif

/// The chapter lead only points the way. The stop has a separate arrival action.
public struct StoryStopCard: View {
    private let stop: StoryStop, distance: String?, map: AnyView?, cued: Bool, lead: Bool
    private let onOpen: () -> Void, onMap: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.storyStopDetail) private var detail
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var gate = StoryTapGate()
    @State private var feedback = 0

    public init(stop: StoryStop, distance: String?, map: AnyView?, cued: Bool, lead: Bool = false,
                onOpen: @escaping () -> Void, onMap: @escaping () -> Void) {
        self.stop = stop; self.distance = distance; self.map = map; self.cued = cued
        self.lead = lead; self.onOpen = onOpen; self.onMap = onMap
    }

    public var body: some View {
        if let face = StoryStopFace(state: stop.state, delivery: detail.delivery) {
            let paint = StoryStopPaint(skin.base)
            let showMap = face.kind != .locked && !detail.anywhere && (detail.pin != nil || map != nil)
            VStack(alignment: .leading, spacing: 0) {
                if showMap {
                    Group {
                        if let map { map }
                        #if canImport(MapKit) && canImport(UIKit)
                        if map == nil, let pin = detail.pin { StoryStopSnapshot(pin: pin).id([pin.latitude, pin.longitude]) }
                        #endif
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: StoryStopLayout.mapHeight)
                    .clipped().allowsHitTesting(false).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(StoryStopCopy.next.text(lang)).font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(paint.quiet))
                    Text(verbatim: detail.place ?? stop.name).font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    if showMap, StoryStartMode(detail.runStartMode) != .desk {
                        // 定位可能晚于首帧。为步行时间保留同一行，章首地图也不把正文往下推。
                        let walk = detail.walk ?? distance ?? ""
                        Text(verbatim: lang == .en ? "60 min walk" : "走过去 60 分钟")
                            .fixedSize(horizontal: false, vertical: true)
                            .hidden().accessibilityHidden(true)
                            .overlay(alignment: .leading) {
                                if !walk.isEmpty { Text(verbatim: walk).fixedSize(horizontal: false, vertical: true) }
                            }
                            .font(.body)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { actions(face, map: showMap, compact: true) }
                        VStack(spacing: 12) { actions(face, map: showMap, compact: false) }
                    }
                }
                .foregroundStyle(Color(paint.title))
                .padding(StoryStopLayout.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background {
                if opaque { skin.ground }
                Color(paint.fill)
                if let wash = paint.wash { Color(wash) }
            }
            .clipShape(RoundedRectangle(cornerRadius: StoryStopSurface.of(skin.look).radius, style: .continuous))
            .transition(.opacity)
            .animation(reduced ? nil : .easeOut(duration: 0.2), value: face.kind)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(lead ? "story.chapter.destination" : "story.stop.destination")
            .sensoryFeedback(.selection, trigger: feedback)
        }
    }

    @ViewBuilder private func actions(_ face: StoryStopFace, map: Bool, compact: Bool) -> some View {
        if map {
            Button {
                feedback += 1
                onMap()
            } label: {
                buttonTitle(StoryStopCopy.way.text(lang), primary: false, compact: compact)
            }
            .buttonStyle(.cheinRow)
            .accessibilityIdentifier("story.stop.location")
        }
        if !lead {
            if face.canOpen {
                Button {
                    guard gate.pass(at: ProcessInfo.processInfo.systemUptime) else { return }
                    feedback += 1
                    onOpen()
                } label: {
                    buttonTitle(label(face), primary: true, compact: compact)
                }
                .buttonStyle(.cheinRow)
                .accessibilityIdentifier("story.stop.open")
                .accessibilitySortPriority(cued ? 1 : 0)
            } else {
                Label(label(face), systemImage: face.symbol)
                    .fixedSize(horizontal: compact, vertical: true)
                    .frame(minHeight: 52)
            }
        }
    }

    private func buttonTitle(_ title: String, primary: Bool, compact: Bool) -> some View {
        Text(verbatim: title).font(.body.weight(.semibold))
            .fixedSize(horizontal: compact, vertical: true)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(primary ? skin.ground : skin.ink)
            .background(primary ? skin.ink : skin.ink.opacity(0.1), in: Capsule())
            .contentShape(Capsule())
    }

    private func label(_ face: StoryStopFace) -> String {
        switch face.kind {
        case .open: (detail.anywhere ? StoryStopCopy.start : StoryStopCopy.arrived).text(lang)
        case .arrived: StoryStopCopy.goOn.text(lang)
        case .checking: StoryStopCopy.checking.text(lang)
        case .waiting: StoryStopCopy.waiting.text(lang)
        case .failed: StoryStopCopy.retry.text(lang)
        case .locked: face.reason ?? StoryStopCopy.locked.text(lang)
        }
    }
}

#if canImport(MapKit) && canImport(UIKit)
/// A still Apple Maps image, centred on the supplied stop. No user tracking or gestures.
private struct StoryStopSnapshot: View {
    let pin: StoryGeo
    @State private var image: UIImage?
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().transition(.opacity)
                    Image(systemName: "mappin.circle.fill").font(.title)
                        .symbolRenderingMode(.palette).foregroundStyle(.white, .red)
                } else if failed {
                    Image(systemName: "map").font(.title)
                } else {
                    ProgressView()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(reduced ? nil : .easeIn(duration: 0.2), value: image != nil)
            .task(id: "\(geo.size)|\(scheme)|\(phase)") {
                // Snapshotting needs the destination only. A hosted view can be
                // inactive during navigation or when no scene is attached.
                guard phase != .background, geo.size.width > 0, geo.size.height > 0 else { return }
                failed = false
                let options = MKMapSnapshotter.Options()
                options.size = geo.size
                options.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude),
                                                    latitudinalMeters: 450, longitudinalMeters: 450)
                options.traitCollection = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
                let snapshotter = MKMapSnapshotter(options: options)
                let snapshot = try? await snapshotter.start()
                guard !Task.isCancelled else { return }
                if let snapshot { image = snapshot.image }
                else { failed = true }
            }
        }
    }
}
#endif
