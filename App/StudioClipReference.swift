import Foundation

/// An exact declaration revision, never a storage location or an access grant.
struct StudioClipReference: Decodable, Hashable, Sendable {
    let type: String
    let id: Int
    let version: Int
    let receipt: String

    var key: String { "\(type.lowercased()):\(id):\(version):\(receipt)" }

    private init?(type: String, id: Int, version: Int, receipt: String) {
        guard type == "AUDIO" || type == "VIDEO", id > 0, version >= 0,
              receipt.utf8.count == 64,
              receipt.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
        self.type = type
        self.id = id
        self.version = version
        self.receipt = receipt
    }

    init?(key: String) {
        guard (74...110).contains(key.utf8.count) else { return nil }
        let parts = key.split(separator: ":", maxSplits: 3, omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == "audio" || parts[0] == "video",
              let id = Int(parts[1]), let version = Int(parts[2]) else { return nil }
        self.init(type: parts[0].uppercased(), id: id, version: version, receipt: String(parts[3]))
        guard self.key.utf8.elementsEqual(key.utf8) else { return nil }
    }

    private enum Field: String, CodingKey {
        case type, id, version, receipt, unknown
        init?(stringValue: String) { self = Field(rawValue: stringValue) ?? .unknown }
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Field.self)
        guard !fields.allKeys.contains(.unknown),
              let value = try Self(type: fields.decode(String.self, forKey: .type),
                                   id: fields.decode(Int.self, forKey: .id),
                                   version: fields.decode(Int.self, forKey: .version),
                                   receipt: fields.decode(String.self, forKey: .receipt)) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "Invalid studio clip reference"))
        }
        self = value
    }
}

#if DEBUG
import SwiftUI

@MainActor struct StudioClipPicker: View {
    let current: () -> Bool
    let fetch: () async throws -> [StudioClipReference]
    @Binding var key: String

    // Keep the original login check even if the parent later supplies a different, valid session.
    private struct Batch {
        let id = UUID()
        let current: () -> Bool
        let fetch: () async throws -> [StudioClipReference]
        var items: [StudioClipReference]?
    }

    @Environment(\.scenePhase) private var phase
    @State private var batch: Batch?
    @State private var failed = false
    private var active: Bool { phase == .active && current() }
    private var valid: Bool { active && (batch?.current() ?? true) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if valid {
                if !key.isEmpty {
                    HStack {
                        if let selected = StudioClipReference(key: key) {
                            label(selected)
                        } else {
                            Text("本场片段引用无效")
                        }
                        Spacer()
                        Button("移除本场片段") {
                            guard valid else { return }
                            clear()
                            key = ""
                        }
                    }
                }
                if let batch, batch.items == nil {
                    HStack {
                        ProgressView()
                        Button("取消加载") { clear() }
                    }
                } else {
                    Button("刷新我的已审音视频") {
                        guard active else { return }
                        failed = false
                        batch = Batch(current: current, fetch: fetch)
                    }
                    .accessibilityIdentifier("studio.clip.refresh")
                    if failed {
                        Text("暂时无法读取片段，请稍后重试。").foregroundStyle(.secondary)
                    } else if let batch, let items = batch.items {
                        if items.isEmpty {
                            Text("暂无可选的已审音视频。").foregroundStyle(.secondary)
                        } else {
                            ForEach(items, id: \.id) { item in
                                Button {
                                    guard active, self.batch?.id == batch.id, batch.current() else { return }
                                    key = item.key
                                    clear()
                                } label: {
                                    HStack {
                                        label(item)
                                        if key == item.key { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                            Button("收起列表") { clear() }
                        }
                    }
                }
            }
        }
        .buttonStyle(.borderless)
        .privacySensitive()
        .task(id: batch?.id) { if let batch { await load(batch) } }
        .onChange(of: valid) { _, valid in if !valid { clear() } }
        .onChange(of: key) { _, _ in clear() }
        .onDisappear { clear() }
    }

    private func label(_ item: StudioClipReference) -> some View {
        HStack {
            if item.type == "VIDEO" { Label("视频", systemImage: "film") }
            else { Label("音频", systemImage: "waveform") }
            Text(verbatim: "#\(item.id) · v\(item.version)").monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func load(_ request: Batch) async {
        guard active, request.current(), !Task.isCancelled else { return }
        do {
            let items = try await request.fetch()
            guard batch?.id == request.id else { return }
            guard active, request.current(), !Task.isCancelled else { clear(); return }
            guard items.count <= 50, Set(items.map(\.id)).count == items.count else {
                clear()
                failed = true
                return
            }
            batch?.items = items
        } catch {
            guard batch?.id == request.id else { return }
            clear()
            failed = active && request.current() && !Task.isCancelled && !(error is CancellationError)
        }
    }

    private func clear() {
        batch = nil
        failed = false
    }
}
#endif
