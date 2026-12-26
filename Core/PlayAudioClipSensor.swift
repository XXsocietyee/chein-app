import Foundation
import Observation

/// Configuration for the backend `audio_clip` sensor task (`minDurationSec` in 1...60).
public struct PlayAudioClipConfiguration: Equatable {
    public let minDurationSeconds: Int

    public init(minDurationSeconds: Int) throws {
        guard (1...60).contains(minDurationSeconds) else { throw PlayExperienceError.invalidAction }
        self.minDurationSeconds = minDurationSeconds
    }

    public init(raw: PlayWireValue) throws {
        guard let duration = raw["minDurationSec"].tolerantInteger else { throw PlayExperienceError.invalidAction }
        try self.init(minDurationSeconds: duration)
    }
}

/// Recorded audio artifact ready for OSS upload and `/api/play/sensor-result` submission.
public struct PlayRecordedAudioClip: Equatable {
    public let bytes: Data
    public let mimeType: String
    public let durationSeconds: Int

    public init(bytes: Data, mimeType: String, durationSeconds: Int) throws {
        guard !bytes.isEmpty, bytes.count <= 20 * 1024 * 1024, (1...60).contains(durationSeconds) else {
            throw PlayExperienceError.invalidAction
        }
        self.bytes = bytes
        self.mimeType = mimeType
        self.durationSeconds = durationSeconds
    }
}

@MainActor public protocol PlayAudioClipCapturing: AnyObject {
    func startRecording(onInterruption: @escaping () -> Void) async throws
    func stopRecording() async throws -> PlayRecordedAudioClip
    func cancelRecording()
}

/// Pure-Foundation state machine driving an `audio_clip` sensor challenge capture + upload.
@Observable @MainActor public final class PlayAudioClipModel {
    public enum Phase: String, Equatable {
        case idle, recording, uploading, completed, failed
    }

    public let configuration: PlayAudioClipConfiguration
    public private(set) var phase: Phase = .idle
    public private(set) var elapsedSeconds: Int = 0
    /// The recording while it is not on the server yet. In memory only, never in a file. Dropped once the upload is
    /// accepted, by `reset()` (delete, or leaving the page), by a new recording, and when the session is over.
    public private(set) var recordedClip: PlayRecordedAudioClip?
    public private(set) var uploadedURL: String?
    public private(set) var failureReason: String?

    private let capturer: any PlayAudioClipCapturing
    private var timerTask: Task<Void, Never>?
    /// Changes with every new recording and every reset: a late upload answer cannot touch what came after it.
    private var attempt = 0

    public init(configuration: PlayAudioClipConfiguration, capturer: any PlayAudioClipCapturing) {
        self.configuration = configuration
        self.capturer = capturer
    }

    public var meetsMinimumDuration: Bool {
        (recordedClip?.durationSeconds ?? elapsedSeconds) >= configuration.minDurationSeconds
    }

    /// The upload failed and the recording is still here: `resend` sends it again.
    public var canResend: Bool { phase == .failed && recordedClip != nil }

    public var sourcePayload: [String: PlayWireValue]? {
        guard phase == .completed,
              elapsedSeconds >= configuration.minDurationSeconds,
              elapsedSeconds <= 60,
              let url = uploadedURL,
              PlayExperienceService.validHTTPS(url) else { return nil }
        return [
            "durationSec": .int(elapsedSeconds),
            "mediaUrl": .string(url),
        ]
    }

    public func start() async {
        guard phase == .idle || phase == .failed else { return }
        attempt += 1
        elapsedSeconds = 0
        recordedClip = nil
        uploadedURL = nil
        failureReason = nil
        do {
            try await capturer.startRecording { [weak self] in
                Task { @MainActor [weak self] in
                    self?.handleInterruption()
                }
            }
            phase = .recording
            startTimer()
        } catch {
            capturer.cancelRecording()
            phase = .failed
            failureReason = error.localizedDescription
        }
    }

    /// Exposed for deterministic unit-test timing progression without real clock sleeps.
    public func advanceElapsed(to seconds: Int) {
        guard phase == .recording else { return }
        elapsedSeconds = max(0, min(60, seconds))
    }

    public func stopAndUpload(using upload: @escaping (Data, String) async throws -> String) async {
        guard phase == .recording else { return }
        timerTask?.cancel()
        timerTask = nil
        let current = attempt
        do {
            let clip = try await capturer.stopRecording()
            guard attempt == current else { return }
            elapsedSeconds = clip.durationSeconds
            guard clip.durationSeconds >= configuration.minDurationSeconds else {
                phase = .failed
                failureReason = "duration_below_minimum"
                return
            }
            recordedClip = clip
        } catch {
            guard attempt == current else { return }
            capturer.cancelRecording()
            phase = .failed
            failureReason = error.localizedDescription
            return
        }
        await send(using: upload)
    }

    /// Sends the kept recording again. Nothing is recorded anew.
    public func resend(using upload: @escaping (Data, String) async throws -> String) async {
        guard canResend else { return }
        await send(using: upload)
    }

    private func send(using upload: @escaping (Data, String) async throws -> String) async {
        guard let clip = recordedClip else { return }
        let current = attempt
        phase = .uploading
        failureReason = nil
        do {
            let url = try await upload(clip.bytes, clip.mimeType)
            guard attempt == current else { return }
            guard PlayExperienceService.validHTTPS(url) else {
                phase = .failed
                failureReason = "invalid_media_url"
                return
            }
            uploadedURL = url
            recordedClip = nil
            phase = .completed
        } catch {
            guard attempt == current else { return }
            // Signed out, another account or another run: this recording has no owner here any more.
            let refusal = error as? PlayExperienceError
            if refusal == .unauthorized || refusal == .staleSession { recordedClip = nil }
            phase = .failed
            failureReason = error.localizedDescription
        }
    }

    public func reset() {
        attempt += 1
        timerTask?.cancel()
        timerTask = nil
        capturer.cancelRecording()
        phase = .idle
        elapsedSeconds = 0
        recordedClip = nil
        uploadedURL = nil
        failureReason = nil
    }

    private func handleInterruption() {
        guard phase == .recording else { return }
        timerTask?.cancel()
        timerTask = nil
        capturer.cancelRecording()
        phase = .failed
        failureReason = "interrupted"
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self, self.phase == .recording else { return }
                if self.elapsedSeconds < 60 {
                    self.elapsedSeconds += 1
                }
            }
        }
    }
}
