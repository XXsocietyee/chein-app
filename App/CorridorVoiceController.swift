import Foundation
import CoreLocation
import AVFoundation
import UIKit

/// r17-L10 #11 + #15 for the native app, same behaviour as the mini program play page:
/// - Foreground only (owner decision D2): `startUpdatingLocation` while the scene is active and navigation is on;
///   `allowsBackgroundLocationUpdates` is never set, no background mode is declared, nothing runs when locked.
/// - Never requests or expands permission: it only uses an existing When-In-Use / Always authorization.
/// - Screen stays awake during navigation (`isIdleTimerDisabled`, the native `keepAwake('walk')`).
/// - Route voice queues behind story narration (`narrationBusy`), ducks other audio with
///   AVAudioSession `.playback` / `.spokenAudio` / `.duckOthers`, and deactivates when finished.
/// - Subtitles use the Cast name and colour; cast moments come only from server facts.
@MainActor final class CorridorVoiceController: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    struct Cue: Equatable { let speaker: String; let colorHex: String; let text: String; let ai: Bool }
    struct Station: Equatable { let id: String; let latitude: Double; let longitude: Double; let done: Bool }

    @Published private(set) var cue: Cue?
    @Published private(set) var moment: CastMoment?
    @Published private(set) var momentAnswered = false
    /// The one in-app "sound" switch; off = subtitles only.
    var soundOn = true
    var look: CastMomentLook = .stardust
    var cast: [CastMember] = []
    var narrationBusy: () -> Bool = { false }
    var stations: () -> [Station] = { [] }
    var targetNodeID: () -> String = { "" }
    var progress: () -> Double? = { nil }
    var persistFired: (Set<String>) -> Void = { _ in }
    /// `/api/play/companionLine?event=` (JourneyContentService.companionLine); nil = reactions off.
    var fetchLine: ((CastMomentEvent, Int?, String?) async -> CompanionLine?)?

    private var engine: CorridorVoiceEngine
    private var reactions = CastMomentReactionState()
    private var lastMomentAt = -Double.infinity
    private var start: (lat: Double, lng: Double)?
    private var manager: CLLocationManager?
    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private var cueTask: Task<Void, Never>?
    private var cueHeldByAudio = false
    private let clock = ContinuousClock()
    private let origin = ContinuousClock.now

    init(beats: [CorridorBeat], fired: Set<String> = []) { engine = CorridorVoiceEngine(beats: beats, fired: fired); super.init() }

    private var now: TimeInterval { let d = origin.duration(to: clock.now).components; return Double(d.seconds) + Double(d.attoseconds) / 1e18 }
    private var authorized: Bool {
        guard CLLocationManager.locationServicesEnabled() else { return false }
        let status = manager?.authorizationStatus ?? CLLocationManager().authorizationStatus
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }

    /// Navigation on + scene active. Safe to call repeatedly.
    func startNavigation() {
        guard UIApplication.shared.applicationState == .active, authorized else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        guard manager == nil else { return }
        let m = CLLocationManager()
        m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyBest; m.distanceFilter = 5
        m.activityType = .fitness; m.pausesLocationUpdatesAutomatically = true
        manager = m
        m.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { m.startUpdatingHeading() }
    }

    /// Navigation off, arrival, or the scene left the foreground.
    func stopNavigation() {
        manager?.stopUpdatingLocation(); manager?.stopUpdatingHeading(); manager?.delegate = nil; manager = nil
        UIApplication.shared.isIdleTimerDisabled = false
        stopAudio()
    }

    private var heading: Double?
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard self.manager === manager, newHeading.headingAccuracy >= 0 else { return }
        heading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard self.manager === manager else { return }
        if !authorized { stopNavigation() }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied { stopNavigation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard self.manager === manager, let loc = locations.last else { return }
        guard UIApplication.shared.applicationState == .active else { stopNavigation(); return }
        let lat = loc.coordinate.latitude, lng = loc.coordinate.longitude, t = now
        let all = stations()
        react(lat: lat, lng: lng, stations: all, at: t)
        let fix = CorridorFix(latitude: lat, longitude: lng, heading: loc.course >= 0 ? loc.course : heading,
                              accuracy: loc.horizontalAccuracy >= 0 ? loc.horizontalAccuracy : nil, progress: progress(), now: t,
                              targetNodeID: targetNodeID(), doneNodeIDs: Set(all.filter(\.done).map(\.id)), busy: narrationBusy())
        guard let hit = engine.update(fix) else { return }
        persistFired(engine.firedIDs)
        show(hit)
    }

    private func show(_ hit: CorridorHit) {
        let member = cast.first { $0.id == hit.beat.castID }
        cueTask?.cancel(); cueHeldByAudio = false
        if !hit.text.isEmpty {
            cue = Cue(speaker: member?.name ?? hit.beat.speaker, colorHex: member?.color ?? "", text: hit.text, ai: hit.beat.aiVoice)
            let hold = CorridorVoiceEngine.cueDuration(hit.text)
            cueTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(hold))
                guard let self, !Task.isCancelled, !self.cueHeldByAudio else { return }
                self.cue = nil
            }
        }
        if soundOn, let url = URL(string: hit.beat.audioURL), url.scheme == "https" {
            play(url) { [weak self] in
                guard let self else { return }
                if self.cueHeldByAudio { self.cueHeldByAudio = false; self.cue = nil }
            }
            cueHeldByAudio = !hit.text.isEmpty
        }
    }

    func dismissCue() { cueTask?.cancel(); cueHeldByAudio = false; cue = nil }

    // MARK: cast moments (#15)
    private func react(lat: Double, lng: Double, stations all: [Station], at t: TimeInterval) {
        guard fetchLine != nil, let target = all.first(where: { $0.id == targetNodeID() }) ?? all.first(where: { !$0.done }) else { return }
        if start == nil { start = (lat, lng) }
        let previous = all.last(where: \.done).map { (lat: $0.latitude, lng: $0.longitude) } ?? start
        let event = CastMomentRules.reaction(&reactions, latitude: lat, longitude: lng,
            target: .init(id: target.id, latitude: target.latitude, longitude: target.longitude, done: target.done), from: previous, now: t)
        if let event { requestMoment(event, nodeID: Int(target.id)) }
    }
    /// Server facts from the play screen: `answerWrong` count, station `trustChanged`.
    func answeredWrong(count: Int, nodeID: Int?) { if let e = CastMomentRules.wrongEvent(count: count) { requestMoment(e, nodeID: nodeID) } }
    func trustChanged(_ castIDs: [String], nodeID: Int?) { if let first = castIDs.first { requestMoment(.trust, nodeID: nodeID, castID: first) } }

    private func requestMoment(_ event: CastMomentEvent, nodeID: Int?, castID: String? = nil) {
        guard let fetchLine, now - lastMomentAt >= CastMomentRules.globalGap else { return }
        lastMomentAt = now
        Task { [weak self] in
            guard let line = await fetchLine(event, nodeID, castID), let self else { return }
            self.present(line)
        }
    }
    /// Also used for the 50 % / 90 % companion line when it names a cast member.
    func present(_ line: CompanionLine) {
        let m = CastMoment(line: line, cast: cast, look: look)
        moment = m; momentAnswered = false
        guard m.kind == .message else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            if self?.moment == m { self?.moment = nil }
        }
    }
    func answerMoment() {
        guard let m = moment, !momentAnswered else { return }
        momentAnswered = true
        if soundOn, let url = URL(string: m.audioURL), url.scheme == "https" {
            play(url) { [weak self] in self?.moment = nil }
        } else {
            Task { [weak self] in try? await Task.sleep(for: .seconds(CorridorVoiceEngine.cueDuration(m.text))); if self?.moment == m { self?.moment = nil } }
        }
    }
    func dismissMoment() { moment = nil }

    // MARK: audio
    private func play(_ url: URL, onEnd: @escaping () -> Void) {
        stopAudio()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch { onEnd(); return }
        let item = AVPlayerItem(url: url), p = AVPlayer(playerItem: item)
        player = p
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.stopAudio(); onEnd() }
        }
        p.play()
    }
    private func stopAudio() {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        guard let p = player else { return }
        p.pause(); player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
