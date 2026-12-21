import SwiftUI
import CheinDesign
import CheinRoute

/// No audio, file paths, upload receipts or account identifiers cross into the draft.
@MainActor public protocol L18TopicVoiceProviding: AnyObject {
    func makeTopicVoice(current: @escaping () -> Bool) -> any L18TopicVoiceDevice
}

public enum L18TopicVoiceAction: Equatable {
    case speak(String), record, replay
}

public enum L18TopicVoiceEvent: Equatable {
    case starting, speaking, recording, playing, stopped, recorded(milliseconds: Int)
    case permissionNeeded, authorized, unavailable, interrupted, tooShort
}

@MainActor public protocol L18TopicVoiceDevice: AnyObject {
    func start(_ action: L18TopicVoiceAction, receive: @escaping (L18TopicVoiceEvent) -> Void)
    func finishRecording()
    func cancel(erase: Bool)
}

@MainActor final class L18TopicVoiceTrial: ObservableObject {
    @Published private(set) var status = L18TopicVoiceEvent.stopped
    @Published private(set) var duration: Int?
    private var device: (any L18TopicVoiceDevice)?
    private var generation = UUID()

    var running: Bool {
        switch status {
        case .starting, .recording, .speaking, .playing: return true
        default: return false
        }
    }

    func start(_ action: L18TopicVoiceAction, provider: (any L18TopicVoiceProviding)?, current: @escaping () -> Bool) {
        guard current() else { clear(); return }
        guard !running, action != .record || duration == nil, action != .replay || duration != nil else { return }
        guard let provider else { status = .unavailable; return }
        if device == nil { device = provider.makeTopicVoice(current: current) }
        let id = UUID()
        generation = id
        status = .starting
        device?.start(action) { [weak self] event in
            guard let self, self.generation == id else { return }
            guard current() else { self.clear(); return }
            self.status = event
            if case .recorded(let ms) = event { self.duration = ms }
            if !self.running { self.generation = UUID() }
        }
    }

    func stop() {
        if status == .recording {
            device?.finishRecording()
        } else {
            generation = UUID()
            device?.cancel(erase: false)
            status = .stopped
        }
    }

    func clear() {
        generation = UUID()
        device?.cancel(erase: true)
        device = nil
        status = .stopped
        duration = nil
    }
}

@MainActor struct L18TopicVoiceControls: View {
    let text: String
    let notebook: L18TopicNotebook?
    let visible: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var phase
    @StateObject private var trial = L18TopicVoiceTrial()
    @State private var confirming = false

    private var active: Bool { visible && phase == .active && notebook?.current() == true }
    private func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18Label(copy: c("功能测试 · 待 UI 设计。试录只供本机回放，关闭面板或离开前台即清除，不进草稿或审核。", "Test controls · UI pending. Recordings stay on this device until you close this panel or leave the app. Excluded from drafts and review."), style: .caption, color: CheinColor.textSecondary)
            if notebook == nil {
                L18Label(copy: c("当前账号无法试录，登录后请重新打开编辑器。", "Sign in and reopen the editor to try recording."), style: .footnote, color: CheinColor.textSecondary)
            } else if trial.running {
                L18TopicEdPill(title: trial.status == .recording ? c("停止录音", "Stop recording") :
                    (trial.status == .starting ? c("取消", "Cancel") : c("停止试听", "Stop")), small: true) { trial.stop() }
            } else {
                HStack(spacing: CheinRadius.xs) {
                    L18TopicEdPill(title: c("试听", "Preview"), small: true) {
                        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        start(.speak(line.isEmpty ? c("你好，欢迎进入这段故事。", "Welcome to the story.").text(lang) : String(line.prefix(300))))
                    }
                    if trial.duration == nil {
                        L18TopicEdPill(title: c("用自己的声音录", "Record your voice"), small: true) { confirming = true }
                    }
                }
                if let duration = trial.duration {
                    HStack(spacing: CheinRadius.xs) {
                        L18TopicEdPill(title: c("回放试录 · \((duration + 999) / 1000) 秒", "Replay · \((duration + 999) / 1000)s"), small: true) { start(.replay) }
                        L18TopicEdPill(title: c("删除试录", "Delete take"), small: true) { trial.clear() }
                    }
                }
                if let notice { L18Label(copy: notice, style: .footnote, color: CheinColor.textSecondary) }
            }
        }
        .privacySensitive()
        .disabled(!active)
        .confirmationDialog(c("使用麦克风试录？", "Record a local take?").text(lang), isPresented: $confirming, titleVisibility: .visible) {
            Button(c("开始试录", "Start recording").text(lang)) { start(.record) }
            Button(L18Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(c("最长 60 秒，仅在当前面板回放。不会上传、保存到草稿或随主题送审。首次授权后请再点一次试录。", "Up to 60 seconds for playback here. No upload, draft storage or submission. After first granting permission, tap Record again.").text(lang))
        }
        .onChange(of: active) { _, value in if !value { clear() } }
        .onDisappear { clear() }
    }

    private func clear() {
        confirming = false
        trial.clear()
    }

    private func start(_ action: L18TopicVoiceAction) {
        guard active, let notebook else { return }
        let provider = CheinData.resolve(L18PublishData.self) as? any L18TopicVoiceProviding
        trial.start(action, provider: provider, current: notebook.current)
    }

    private var notice: CheinCopy? {
        switch trial.status {
        case .permissionNeeded: return c("麦克风未授权。请在系统设置中允许后重试。", "Allow microphone access in Settings and try again.")
        case .authorized: return c("麦克风已授权，请再次点按试录。", "Access granted. Tap again to record.")
        case .tooShort: return c("录音太短，请至少录半秒。", "Record at least half a second.")
        case .interrupted: return c("音频已中断，请重试。", "Audio was interrupted. Try again.")
        case .unavailable: return c("音频不可用，请检查设备或稍后重试。", "Audio unavailable. Check your device or try again.")
        default: return nil
        }
    }
}
