import SwiftUI
import PhotosUI
import SceneKit
import UniformTypeIdentifiers
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 参与方式 → 扫码 → 扫完回复, the 显形 station. MP pages/publish/temp/index.wxml:112-123 (inline row) and
/// :1836-1886 (扫完回复 sheet), index.js `scanKinds` / `scanArModes` / `uploadScanModel` / `clearScanModel`,
/// r5-editor.js `toggleScanReply` / `saveScanSheet`. The keys written are the mini-program's, so the player AR
/// (`CameraKits` → `PlayKitSpatialRevealView`) plays what is authored here.

// MARK: - Upload channel

/// The signed-in session's creator media upload (`api/common/uploadOSS` and the media review status).
@MainActor struct TemplateScanMediaSource {
    let uploader: TemplateScanMediaUploader
    let transport: any HTTPTransport
    let token: () -> String?

    func upload(_ data: Data, kind: TemplateScanMediaUploader.Kind) async throws -> TemplateScanMediaUploader.Outcome {
        let request = try uploader.uploadRequest(data, kind: kind, token: token())
        let (body, status) = try await transport.send(request)
        return try TemplateScanMediaUploader.parseUpload(body, status: status)
    }
    func status(_ assetID: String, retry: Bool = false) async throws -> TemplateScanMediaUploader.Outcome {
        let request = try uploader.statusRequest(assetID: assetID, retry: retry, token: token())
        let (body, status) = try await transport.send(request)
        return try TemplateScanMediaUploader.parseStatus(body, status: status, assetID: assetID)
    }
}

private struct TemplateScanMediaSourceKey: EnvironmentKey {
    static let defaultValue: TemplateScanMediaSource? = nil
}

extension EnvironmentValues {
    /// nil (signed out / no region / design fixture) keeps the upload rows disabled.
    var templateScanMediaSource: TemplateScanMediaSource? {
        get { self[TemplateScanMediaSourceKey.self] }
        set { self[TemplateScanMediaSourceKey.self] = newValue }
    }
}

extension AppSession {
    func makeTemplateScanMediaSource() -> TemplateScanMediaSource? {
        guard let configuration = regionalConfiguration?.apiConfiguration else { return nil }
        return .init(uploader: .init(baseURL: configuration.baseURL), transport: runtimeHTTPTransport,
                     token: { [weak self] in self?.currentRetainedImageCredentials?.token })
    }
}

/// A message under an upload row: our own copy, or the server's words as sent.
enum TemplateScanMessage: Equatable {
    case key(String), server(String)
    var text: Text {
        switch self {
        case .key(let key): return Text(LocalizedStringKey(key))
        case .server(let words): return Text(verbatim: words)
        }
    }
    static func failure(_ error: Error) -> TemplateScanMessage {
        switch error as? TemplateScanMediaUploader.Failure {
        case .rejected(let words)?: return words.map { .server($0) } ?? .key("scanAR.upload.failed")
        case .oversize?: return .key(TemplateScanAR.FileIssue.oversize.labelKey)
        case .wrongType?: return .key(TemplateScanAR.FileIssue.type.labelKey)
        case .notSignedIn?: return .key("scanAR.upload.signIn")
        default: return .key("scanAR.upload.failed")
        }
    }
}

// MARK: - Draft edits

extension TemplateAuthoringModel {
    var scanFields: [String: TemplateAuthoringJSON] { draft.advanced.value["scan"]?.object ?? [:] }
    func scanText(_ field: String) -> String { draft.advanced.text("scan", field) }
    func editScan(media: Bool = false, _ edit: (inout [String: TemplateAuthoringJSON]) -> Void) {
        guard canEdit else { return }
        if media { mediaReferencesWillChange() }
        var next = draft
        var scan = next.advanced.value["scan"]?.object ?? TemplateAdvancedDraft.defaults["scan"]?.object ?? [:]
        edit(&scan)
        next.advanced.value["scan"] = .object(scan)
        draft = next
        changed()
    }
    /// MP `pickScanKind`. AR only lives on 显形 (MP normalize: "换到别的回复形态,这个作者动作本身就让 AR 失效"),
    /// so another kind turns AR off and drops the model with it.
    func pickScanKind(_ kind: String) {
        editScan(media: kind != "OVERLAY" && !scanText("modelUrl").isEmpty) { scan in
            scan["kind"] = .string(kind)
            if kind != "OVERLAY" { scan["arMode"] = .string("NONE"); scan["modelUrl"] = .string("") }
        }
    }
    /// MP `pickScanArMode`; 不开 has no space to put a model in (MP normalize voids it).
    func pickScanARMode(_ mode: String) {
        editScan(media: mode == "NONE" && !scanText("modelUrl").isEmpty) { scan in
            scan["arMode"] = .string(mode)
            if mode == "NONE" { scan["modelUrl"] = .string("") }
        }
    }
}

/// MP `scanKinds` / `scanArModes`: key stored, label + one-line description shown.
enum TemplateScanChoices {
    struct Choice: Identifiable { let id: String; let icon: String; var label: String { "scanAR." + kind + "." + id }; var sub: String { label + ".sub" }; let kind: String }
    static let kinds: [Choice] = [
        .init(id: "TEXT", icon: "text.alignleft", kind: "kind"), .init(id: "VOICE", icon: "play.circle", kind: "kind"),
        .init(id: "IMAGE", icon: "photo", kind: "kind"), .init(id: "OVERLAY", icon: "camera.viewfinder", kind: "kind"),
    ]
    static let arModes: [Choice] = [
        .init(id: "NONE", icon: "square.on.square", kind: "arMode"), .init(id: "PLANE", icon: "square.3.layers.3d.down.right", kind: "arMode"),
        .init(id: "MARKER", icon: "viewfinder", kind: "arMode"),
    ]
}

// MARK: - Inline (参与方式 card)

/// Under 扫完回复: what to reply with; 文字 is the inline text, any other kind is a row into the 扫完回复 sheet.
@MainActor struct TemplateScanReplyInline: View {
    @ObservedObject var model: TemplateAuthoringModel
    @Environment(\.templateScanMediaSource) private var source
    @State private var sheet: TemplateScanSheetSession?

    private var kind: String { model.scanFields["kind"]?.string ?? "TEXT" }

    private var kindBinding: Binding<String> {
        Binding(get: { kind }, set: { next in
            guard next != kind else { return }
            let before = model.draft.advanced.value["scan"]
            model.pickScanKind(next)
            if next != "TEXT" { sheet = .init(snapshot: before) }
        })
    }
    private var replyText: Binding<String> {
        Binding(get: { model.scanText("reply") }, set: { text in model.editScan { $0["reply"] = .string(String(text.prefix(200))) } })
    }
    /// MP r5-editor.js `scanSummary`.
    private var summary: Text {
        switch kind {
        case "VOICE": return Text("scanAR.summary.voice")
        case "IMAGE": return Text("scanAR.summary.image")
        default:
            let reply = model.scanText("reply").trimmingCharacters(in: .whitespacesAndNewlines)
            return reply.isEmpty ? Text("scanAR.summary.empty") : Text(verbatim: reply)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Picker(selection: kindBinding) {
                ForEach(TemplateScanChoices.kinds) { choice in Text(LocalizedStringKey(choice.label)).tag(choice.id) }
            } label: {
                Text("scanAR.kind.title")
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("scanAR.kindPicker")
            if kind == "TEXT" {
                // MP temp/index.wxml:116: placeholder 例如 欢迎来到老城茶馆, aria-label 扫完回复的内容.
                TextField(text: replyText, prompt: Text("templateAuthor.prompt.scanReply"), axis: .vertical) {
                    Text("templateAuthor.round4.scanReplyPrompt")
                }
                .lineLimit(2...6)
                .accessibilityIdentifier("templateAuthor.scanReply.text")
            } else {
                Button { sheet = .init(snapshot: model.draft.advanced.value["scan"]) } label: {
                    HStack(spacing: CYDS.Space.x3) {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text("scanAR.row.title \(Text(LocalizedStringKey("scanAR.kind." + kind)))")
                                .cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                            summary.cyText(.caption).foregroundStyle(CYDS.Tone.text2).lineLimit(1)
                        }
                        Spacer(minLength: CYDS.Space.x2)
                        HStack(spacing: CYDS.Space.x1) {
                            Text("scanAR.row.configure").cyText(.caption, weight: .semibold)
                            Image(systemName: "chevron.right").cyText(.micro, weight: .semibold)
                        }
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minHeight: CYDS.Size.chip)
                        .background(CYDS.Tone.raised, in: Capsule())
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("scanAR.row.a11y"))
                .accessibilityIdentifier("scanAR.row")
            }
        }
        .cySheet(item: $sheet) { session in
            TemplateScanReplySheet(model: model, snapshot: session.snapshot, close: { sheet = nil })
                .environment(\.templateScanMediaSource, source)
        }
    }
}

struct TemplateScanSheetSession: Identifiable {
    let id = UUID()
    let snapshot: TemplateAuthoringJSON?
}

// MARK: - 扫完回复 sheet (type D: form → tall sheet)

@MainActor struct TemplateScanReplySheet: View {
    @ObservedObject var model: TemplateAuthoringModel
    let snapshot: TemplateAuthoringJSON?
    let close: () -> Void
    @State private var issue: TemplateScanAR.Issue?
    @State private var confirmExit = false

    private var dirty: Bool { model.draft.advanced.value["scan"] != snapshot }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CYPopCloseButton(action: attemptClose).accessibilityIdentifier("scanAR.sheet.close")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text("scanAR.sheet.title").cyText(.pageTitle).foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    if let issue {
                        Label { Text(LocalizedStringKey(issue.labelKey)) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                            .cyText(.meta).foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("scanAR.sheet.error")
                    }
                    TemplateScanReplyForm(model: model)
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            Button(action: done) { Text("scanAR.sheet.done") }
                .buttonStyle(.cy(.primary, .l))
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x4)
                .accessibilityIdentifier("scanAR.sheet.done")
        }
        .cySheet(detents: [.large])
        .interactiveDismissDisabled(dirty)
        .onChange(of: model.draft.advanced.value["scan"]) { _, _ in issue = nil }
        .cyDialogSheet(Text("scanAR.exit.title"), isPresented: $confirmExit) {
            Button("scanAR.exit.discard", role: .destructive) { restore(); close() }
            Button("scanAR.exit.keep") { close() }
            Button("scanAR.exit.continue", role: .cancel) {}
        }
    }

    private func attemptClose() { if dirty { confirmExit = true } else { close() } }
    /// MP `closeScanSheet`: 退出 puts the section back as it was when the sheet opened.
    private func restore() {
        guard model.canEdit else { return }
        model.mediaReferencesWillChange()
        var next = model.draft
        next.advanced.value["scan"] = snapshot
        model.draft = next
        model.changed()
    }
    /// MP `saveScanSheet`: 完成 checks the section first; the first problem is said in the sheet.
    private func done() {
        var scan = model.scanFields
        scan["enabled"] = .bool(true)
        if let found = TemplateScanAR.issue(scan) { issue = found; CYHaptic.error(); return }
        close()
    }
}

/// The sheet body, in the MP order: 扫码后回什么 · 回复内容 · (语音 / 图片 / 显形图 · 宽度 · 东西怎么出来 · 识别图 · 3D 模型) · 奖励分.
@MainActor struct TemplateScanReplyForm: View {
    @ObservedObject var model: TemplateAuthoringModel

    private var kind: String { model.scanFields["kind"]?.string ?? "TEXT" }
    private var arMode: String { model.scanFields["arMode"]?.string ?? "NONE" }

    private func text(_ field: String, limit: Int = 512) -> Binding<String> {
        Binding(get: { model.scanText(field) }, set: { value in
            model.editScan(media: field != "reply") { $0[field] = .string(String(value.prefix(limit))) }
        })
    }
    private var scale: Binding<Double> {
        Binding(get: { model.scanFields["overlayScale"]?.number ?? 60 }, set: { value in
            model.editScan { $0["overlayScale"] = .number((value / 5).rounded() * 5) }
        })
    }
    private var xp: Binding<String> {
        Binding(get: { model.scanText("xp") }, set: { value in
            let digits = String(value.filter(\.isNumber).prefix(3))
            model.editScan { $0["xp"] = digits.isEmpty ? .string("") : .number(Double(digits) ?? 0) }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            section("scanAR.kind.title") {
                TemplateScanChoiceTiles(choices: TemplateScanChoices.kinds, selected: kind) { model.pickScanKind($0) }
            }
            section("scanAR.reply.title", required: kind == "TEXT") {
                TextField(text: text("reply", limit: 200), prompt: Text("scanAR.reply.prompt"), axis: .vertical) { Text("scanAR.reply.title") }
                    .lineLimit(2...6)
                    .accessibilityIdentifier("scanAR.reply")
            }
            switch kind {
            case "VOICE":
                section("scanAR.voice.title", required: true) {
                    TextField(text: text("audioUrl"), prompt: Text("scanAR.address.prompt")) { Text("scanAR.voice.title") }
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("scanAR.audioUrl")
                }
            case "IMAGE":
                section("scanAR.image.title", required: true) { TemplateScanImageField(model: model, field: "imageUrl") }
            case "OVERLAY":
                section("scanAR.overlay.title", required: true) { TemplateScanImageField(model: model, field: "overlayUrl") }
                section("scanAR.scale.title") {
                    HStack(spacing: CYDS.Space.x3) {
                        Slider(value: scale, in: 20...100, step: 5)
                            .accessibilityLabel(Text("scanAR.scale.title"))
                            .accessibilityIdentifier("scanAR.scale")
                        Text(verbatim: "\(Int(scale.wrappedValue))").cyText(.meta, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                section("scanAR.arMode.title") {
                    TemplateScanChoiceTiles(choices: TemplateScanChoices.arModes, selected: arMode) { model.pickScanARMode($0) }
                }
                if arMode == "MARKER" {
                    section("scanAR.marker.title", required: true) { TemplateScanImageField(model: model, field: "markerUrl") }
                }
                if arMode != "NONE" || !model.scanText("modelUrl").isEmpty {
                    section("scanAR.model.title") { TemplateScanModelField(model: model) }
                }
            default:
                EmptyView()
            }
            section("scanAR.xp.title") {
                TextField(text: xp, prompt: Text("scanAR.xp.prompt")) { Text("scanAR.xp.title") }
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("scanAR.xp")
            }
        }
        .disabled(!model.canEdit)
    }

    @ViewBuilder private func section<Content: View>(_ title: LocalizedStringKey, required: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                Text(title).cyText(.meta, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                if required { Text(verbatim: "*").cyText(.meta).foregroundStyle(CYColor.dangerText).accessibilityHidden(true) }
            }
            content()
        }
    }
}

/// MP "与「完成方式」同一套 tile 读法": icon + name + one line + a radio dot on the right.
@MainActor struct TemplateScanChoiceTiles: View {
    let choices: [TemplateScanChoices.Choice]
    let selected: String
    let pick: (String) -> Void

    var body: some View {
        VStack(spacing: CYDS.Space.x2) {
            ForEach(choices) { choice in
                let on = choice.id == selected
                Button { if !on { pick(choice.id) } } label: {
                    HStack(spacing: CYDS.Space.x3) {
                        Image(systemName: choice.icon)
                            .cyText(.bodyMedium, weight: .semibold)
                            .frame(width: CYDS.Size.chip, height: CYDS.Size.chip)
                            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(LocalizedStringKey(choice.label)).cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                            Text(LocalizedStringKey(choice.sub)).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: CYDS.Space.x2)
                        Image(systemName: on ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(on ? CYDS.Tone.text : CYDS.Tone.text2)
                            .accessibilityHidden(true)
                    }
                    .padding(CYDS.Space.x3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYDS.Tone.raised.opacity(on ? 1 : 0.5), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("scanAR." + choice.kind + "." + choice.id)
                .sensoryFeedback(.selection, trigger: on)
            }
        }
    }
}

// MARK: - Upload consent (privacy gate)

/// Shown once before the first creator upload from this device: what leaves the phone and who sees it.
private struct TemplateScanUploadConsent: ViewModifier {
    @Binding var isPresented: Bool
    let proceed: () -> Void
    @AppStorage("cy_scan_media_upload_consent") private var agreed = false

    func body(content: Content) -> some View {
        content.cyDialogSheet(Text("scanAR.consent.title"), isPresented: $isPresented) {
            Button("scanAR.consent.agree") { agreed = true; proceed() }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("scanAR.consent.body")
        }
    }
}

private extension View {
    func templateScanUploadConsent(_ isPresented: Binding<Bool>, proceed: @escaping () -> Void) -> some View {
        modifier(TemplateScanUploadConsent(isPresented: isPresented, proceed: proceed))
    }
}

private enum TemplateScanConsent {
    static var agreed: Bool { UserDefaults.standard.bool(forKey: "cy_scan_media_upload_consent") }
}

// MARK: - Image (显形图 / 识别图 / 图片)

/// MP `chooseImage(skipCrop)`: the picked photo is uploaded as is (a transparent PNG keeps its alpha), and the
/// returned address goes into the field.
@MainActor struct TemplateScanImageField: View {
    @ObservedObject var model: TemplateAuthoringModel
    let field: String
    @Environment(\.templateScanMediaSource) private var source
    @State private var picking = false
    @State private var asking = false
    @State private var item: PhotosPickerItem?
    @State private var busy = false
    @State private var message: TemplateScanMessage?

    private var reference: String { model.scanText(field) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if !reference.isEmpty {
                DiscoveryArtwork(source: reference)
                    .clipShape(.rect(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityLabel(Text("scanAR.image.set"))
                    .accessibilityIdentifier("scanAR.image." + field)
                HStack(spacing: CYDS.Space.x2) {
                    Button(action: start) { Text("scanAR.image.replace") }
                        .buttonStyle(.cy(.secondary, fullWidth: false, busy: busy))
                        .disabled(source == nil || busy)
                    Button(role: .destructive) { model.editScan(media: true) { $0[field] = .string("") } } label: { Text("scanAR.image.remove") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("scanAR.image.remove." + field)
                }
            } else {
                Button(action: start) {
                    Label { Text(LocalizedStringKey(busy ? "scanAR.upload.busy" : "scanAR.image.choose")) } icon: { Image(systemName: "photo.badge.plus") }
                }
                .buttonStyle(.cy(.secondary, busy: busy))
                .disabled(source == nil || busy)
                .accessibilityIdentifier("scanAR.image.choose." + field)
            }
            if source == nil { Text("scanAR.upload.unavailable").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
            if let message {
                message.text.cyText(.caption).foregroundStyle(CYColor.dangerText).fixedSize(horizontal: false, vertical: true)
            }
        }
        .photosPicker(isPresented: $picking, selection: $item, matching: .images)
        .templateScanUploadConsent($asking) { picking = true }
        .onChange(of: item) { _, picked in
            guard let picked else { return }
            item = nil
            Task { await upload(picked) }
        }
    }

    private func start() { if TemplateScanConsent.agreed { picking = true } else { asking = true } }

    private func upload(_ picked: PhotosPickerItem) async {
        guard let source else { return }
        busy = true; message = nil
        defer { busy = false }
        do {
            guard let raw = try await picked.loadTransferable(type: Data.self), let encoded = Self.encode(raw) else {
                message = .key("scanAR.image.invalid"); return
            }
            switch try await source.upload(encoded.data, kind: .image(png: encoded.png)) {
            case .approved(let url):
                model.editScan(media: true) { $0[field] = .string(url) }
                CYHaptic.success()
            case .reviewing:
                message = .key("scanAR.review.pending")
            case .rejected(_, let reason):
                message = reason.map { .server($0) } ?? .key("scanAR.review.rejected")
            }
        } catch { message = .failure(error) }
    }

    /// PNG stays PNG (alpha survives, as MP `skipCrop` keeps it); anything else is the shared downsized JPEG.
    static func encode(_ raw: Data) -> (data: Data, png: Bool)? {
        guard raw.starts(with: [0x89, 0x50, 0x4E, 0x47]), let image = UIImage(data: raw) else {
            return PlayerContentImageUploader.jpeg(from: raw).map { (data: $0, png: false) }
        }
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let longest = max(pixels.width, pixels.height)
        if raw.count <= TemplateScanAR.maximumUploadBytes && longest <= PlayerContentImageUploader.maximumEdge { return (data: raw, png: true) }
        guard longest > 0 else { return nil }
        let scale = min(1, PlayerContentImageUploader.maximumEdge / longest)
        let target = CGSize(width: (pixels.width * scale).rounded(), height: (pixels.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1; format.opaque = false
        let data = UIGraphicsImageRenderer(size: target, format: format).pngData { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        return data.count <= TemplateScanAR.maximumUploadBytes ? (data: data, png: true) : nil
    }
}

// MARK: - 3D 模型 (.glb)

/// What this device knows about the model it uploaded for a draft: the file, and the review the server holds.
struct TemplateScanModelRecord: Codable, Equatable {
    enum State: String, Codable { case reviewing, approved, rejected }
    var fileName: String
    var byteSize: Int
    var assetID: String
    var state: State
    var reason: String?
    var url: String?

    static func key(_ draft: UUID) -> String { "cy_scan_model_" + draft.uuidString }
    static func load(_ draft: UUID) -> TemplateScanModelRecord? {
        UserDefaults.standard.data(forKey: key(draft)).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }
    static func save(_ record: TemplateScanModelRecord?, _ draft: UUID) {
        if let record, let data = try? JSONEncoder().encode(record) { UserDefaults.standard.set(data, forKey: key(draft)) }
        else { UserDefaults.standard.removeObject(forKey: key(draft)) }
    }
}

/// MP `uploadScanModel` / `clearScanModel`: one .glb from Files, rejected before upload when it is not .glb or is
/// over 10 MB, uploaded on the creator media channel, held for review, then written to `scan.modelUrl`.
@MainActor struct TemplateScanModelField: View {
    @ObservedObject var model: TemplateAuthoringModel
    @Environment(\.templateScanMediaSource) private var source
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var importing = false
    @State private var asking = false
    @State private var busy = false
    @State private var message: TemplateScanMessage?
    @State private var record: TemplateScanModelRecord?
    @State private var localBytes: Data?
    @State private var preview: SCNScene?
    @State private var previewing = false
    @State private var previewFailed = false

    static let types: [UTType] = [UTType("org.khronos.glb"), UTType(filenameExtension: "glb", conformingTo: .data),
                                  UTType(mimeType: "model/gltf-binary")].compactMap { $0 }

    private var draftID: UUID { model.coordinator.identity.draftID }
    private var modelURL: String { model.scanText("modelUrl") }
    private var shownRecord: TemplateScanModelRecord? {
        guard let record else { return nil }
        if !modelURL.isEmpty { return record.url == modelURL ? record : nil }
        return record.state == .approved ? nil : record
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if !modelURL.isEmpty {
                uploadedRow
            } else if let pending = shownRecord {
                pendingRow(pending)
            } else {
                Button(action: start) {
                    Label { Text(LocalizedStringKey(busy ? "scanAR.upload.busy" : "scanAR.model.upload")) } icon: { Image(systemName: "plus") }
                }
                .buttonStyle(.cy(.secondary, busy: busy))
                .disabled(source == nil || busy)
                .accessibilityLabel(Text("scanAR.model.upload.a11y"))
                .accessibilityIdentifier("scanAR.model.upload")
                Text("scanAR.model.hint").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                if source == nil { Text("scanAR.upload.unavailable").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
            }
            if let message {
                message.text.cyText(.caption).foregroundStyle(CYColor.dangerText).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("scanAR.model.message")
            }
            if previewing {
                if let preview {
                    TemplateScanModelPreview(scene: preview, spins: !reduceMotion)
                        .accessibilityIdentifier("scanAR.model.preview")
                } else if previewFailed {
                    Text("scanAR.model.previewFailed").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ProgressView()
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: Self.types, allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            Task { await importFile(url) }
        }
        .templateScanUploadConsent($asking) { importing = true }
        .onAppear {
            record = TemplateScanModelRecord.load(draftID)
            if let record, record.state == .reviewing, modelURL.isEmpty { Task { await refresh(record, retry: false) } }
        }
    }

    private var uploadedRow: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("scanAR.model.done").cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                    fileLine(name: shownRecord?.fileName ?? URL(string: modelURL)?.lastPathComponent ?? "", size: shownRecord?.byteSize)
                    Text("scanAR.review.approved").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
                Spacer(minLength: CYDS.Space.x2)
                Button(action: remove) {
                    Image(systemName: "xmark").cyText(.meta, weight: .bold).frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("scanAR.model.remove"))
                .accessibilityIdentifier("scanAR.model.remove")
            }
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("scanAR.model.uploaded")
            Button(action: togglePreview) { Text(LocalizedStringKey(previewing ? "scanAR.model.hidePreview" : "scanAR.model.preview")) }
                .buttonStyle(.cy(.text, fullWidth: false))
                .accessibilityIdentifier("scanAR.model.previewToggle")
        }
    }

    private func pendingRow(_ pending: TemplateScanModelRecord) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: pending.state == .rejected ? "exclamationmark.triangle.fill" : "clock")
                    .foregroundStyle(pending.state == .rejected ? CYColor.dangerText : CYDS.Tone.text2).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    fileLine(name: pending.fileName, size: pending.byteSize)
                    if pending.state == .rejected {
                        (pending.reason.map { Text(verbatim: $0) } ?? Text("scanAR.review.rejected"))
                            .cyText(.caption).foregroundStyle(CYColor.dangerText)
                    } else {
                        Text("scanAR.review.reviewing").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                Spacer(minLength: CYDS.Space.x2)
                Button(action: remove) {
                    Image(systemName: "xmark").cyText(.meta, weight: .bold).frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("scanAR.model.remove"))
            }
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("scanAR.model.pending")
            HStack(spacing: CYDS.Space.x2) {
                if pending.state == .rejected {
                    Button { Task { await refresh(pending, retry: true) } } label: { Text("scanAR.review.resubmit") }
                        .buttonStyle(.cy(.secondary, fullWidth: false, busy: busy))
                } else {
                    Button { Task { await refresh(pending, retry: false) } } label: { Text("scanAR.review.refresh") }
                        .buttonStyle(.cy(.secondary, fullWidth: false, busy: busy))
                        .accessibilityIdentifier("scanAR.review.refresh")
                }
                if localBytes != nil {
                    Button(action: togglePreview) { Text(LocalizedStringKey(previewing ? "scanAR.model.hidePreview" : "scanAR.model.preview")) }
                        .buttonStyle(.cy(.text, fullWidth: false))
                }
            }
            .disabled(source == nil || busy)
        }
    }

    private func fileLine(name: String, size: Int?) -> some View {
        let sizeText = size.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
        return Text(verbatim: [name, sizeText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
            .cyText(.caption).foregroundStyle(CYDS.Tone.text2).lineLimit(1).truncationMode(.middle)
    }

    private func start() { if TemplateScanConsent.agreed { importing = true } else { asking = true } }

    private func importFile(_ url: URL) async {
        message = nil
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        if let issue = TemplateScanAR.checkModelFile(name: name, size: size) { message = .key(issue.labelKey); CYHaptic.error(); return }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { message = .key("scanAR.upload.failed"); return }
        if let issue = TemplateScanAR.checkModelFile(name: name, size: data.count) { message = .key(issue.labelKey); CYHaptic.error(); return }
        // Server MimeTypeUtils: a glTF 2.0 binary starts with "glTF" and little-endian version 2.
        guard data.count >= 8, data.prefix(4) == Data("glTF".utf8), data[data.startIndex + 4] == 2 else {
            message = .key("scanAR.model.notGLB"); CYHaptic.error(); return
        }
        await upload(data, name: name)
    }

    private func upload(_ data: Data, name: String) async {
        guard let source else { return }
        busy = true
        defer { busy = false }
        localBytes = data; preview = nil; previewing = false; previewFailed = false
        do {
            let outcome = try await source.upload(data, kind: .model(fileName: name))
            apply(outcome, fileName: name, byteSize: data.count)
        } catch { message = .failure(error) }
    }

    private func refresh(_ pending: TemplateScanModelRecord, retry: Bool) async {
        guard let source else { return }
        busy = true; message = nil
        defer { busy = false }
        do { apply(try await source.status(pending.assetID, retry: retry), fileName: pending.fileName, byteSize: pending.byteSize) }
        catch { message = .failure(error) }
    }

    private func apply(_ outcome: TemplateScanMediaUploader.Outcome, fileName: String, byteSize: Int) {
        let next: TemplateScanModelRecord
        switch outcome {
        case .approved(let url):
            guard TemplateScanAR.isGLB(url) else { message = .key(TemplateScanAR.Issue.modelGLB.labelKey); return }
            next = .init(fileName: fileName, byteSize: byteSize, assetID: record?.assetID ?? "", state: .approved, url: url)
            model.editScan(media: true) { $0["modelUrl"] = .string(url) }
            CYHaptic.success()
        case .reviewing(let id):
            next = .init(fileName: fileName, byteSize: byteSize, assetID: id, state: .reviewing)
            message = .key("scanAR.review.pending")
        case .rejected(let id, let reason):
            next = .init(fileName: fileName, byteSize: byteSize, assetID: id, state: .rejected, reason: reason)
        }
        record = next
        TemplateScanModelRecord.save(next, draftID)
    }

    /// MP `clearScanModel`: the field goes empty; this device forgets the upload.
    private func remove() {
        if !modelURL.isEmpty { model.editScan(media: true) { $0["modelUrl"] = .string("") } }
        record = nil; localBytes = nil; preview = nil; previewing = false; message = nil
        TemplateScanModelRecord.save(nil, draftID)
    }

    private func togglePreview() {
        previewing.toggle()
        guard previewing, preview == nil else { return }
        previewFailed = false
        let bytes = localBytes, remote = URL(string: modelURL)
        Task {
            do {
                let data: Data
                if let bytes { data = bytes }
                else if let remote, let host = remote.host { data = try await PlayKitGLBDownloader().load(remote, approvedHosts: [host]) }
                else { throw PlayKitSpatialError.assetUnavailable }
                preview = try await PlayKitGLBDecoder().scene(from: data)
            } catch { previewFailed = true }
        }
    }
}

/// The same GLTFKit2 → SceneKit scene the player AR places, turning slowly so the creator sees every side.
/// Drag to rotate; Reduce Motion keeps it still.
struct TemplateScanModelPreview: View {
    let scene: SCNScene
    let spins: Bool

    var body: some View {
        SceneView(scene: prepared, options: [.allowsCameraControl, .autoenablesDefaultLighting])
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .background(CYDS.Tone.raised)
            .clipShape(.rect(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityLabel(Text("scanAR.model.preview"))
    }

    private var prepared: SCNScene {
        let key = "scanAR.spin"
        if spins, scene.rootNode.action(forKey: key) == nil {
            scene.rootNode.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 12)), forKey: key)
        } else if !spins {
            scene.rootNode.removeAction(forKey: key)
        }
        return scene
    }
}
