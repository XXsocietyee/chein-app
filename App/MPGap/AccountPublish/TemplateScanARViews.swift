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
    /// Model formats the backend stores, from the server flags (GLB only until they say otherwise).
    var serverModelFormats: () async -> Set<String> = { TemplateScanAR.serverModelExtensions }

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
                     token: { [weak self] in self?.currentRetainedImageCredentials?.token },
                     serverModelFormats: { [weak self] in
                         guard let self else { return TemplateScanAR.serverModelExtensions }
                         return TemplateScanAR.serverModelExtensions(flags: await self.creatorFeatureFlags())
                     })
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
        case .oversize?: return .key("scanAR.upload.oversize")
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
    private var markerWidth: Double? { model.scanFields["markerWidthCm"]?.number }
    /// A centimetre field: digits and one decimal point; empty removes the key (fit / ARKit estimates).
    private func centimeters(_ field: String) -> Binding<String> {
        Binding(get: {
            guard let value = model.scanFields[field]?.number else { return model.scanFields[field]?.string ?? "" }
            return value.rounded() == value ? String(Int(value)) : String(value)
        }, set: { raw in
            var text = String(raw.filter { $0.isNumber || $0 == "." }.prefix(6))
            if text.filter({ $0 == "." }).count > 1 { text = String(text.dropLast()) }
            model.editScan { scan in
                if text.isEmpty { scan.removeValue(forKey: field) }
                else if text.hasSuffix(".") { scan[field] = .string(text) }
                else { scan[field] = .number(Double(text) ?? 0) }
            }
        })
    }
    @State private var realSizeChosen = false
    private var realSize: Binding<Bool> {
        Binding(get: { realSizeChosen || model.scanFields["modelSizeCm"] != nil }, set: { on in
            realSizeChosen = on
            if !on { model.editScan { $0.removeValue(forKey: "modelSizeCm") } }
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
                    section("scanAR.marker.title", required: true) {
                        TemplateScanImageField(model: model, field: "markerUrl", camera: true,
                                               check: { [width = markerWidth] in await TemplateScanMarkerCheck.problem($0, widthCm: width) })
                        Text("scanAR.marker.hint").cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
                    }
                    section("scanAR.marker.width") {
                        HStack(spacing: CYDS.Space.x2) {
                            TextField(text: centimeters("markerWidthCm"), prompt: Text("scanAR.marker.widthPrompt")) { Text("scanAR.marker.width") }
                                .keyboardType(.decimalPad)
                                .accessibilityIdentifier("scanAR.markerWidth")
                            Text("scanAR.unit.cm").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        }
                        Text("scanAR.marker.widthHint").cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if arMode != "NONE" || !model.scanText("modelUrl").isEmpty {
                    section("scanAR.model.title") { TemplateScanModelField(model: model) }
                    section("scanAR.size.title") {
                        Picker(selection: realSize) {
                            Text("scanAR.size.fit").tag(false)
                            Text("scanAR.size.real").tag(true)
                        } label: { Text("scanAR.size.title") }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("scanAR.size")
                        if realSize.wrappedValue {
                            HStack(spacing: CYDS.Space.x2) {
                                TextField(text: centimeters("modelSizeCm"), prompt: Text("scanAR.size.prompt")) { Text("scanAR.size.real") }
                                    .keyboardType(.decimalPad)
                                    .accessibilityIdentifier("scanAR.modelSize")
                                Text("scanAR.unit.cm").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                        Text(realSize.wrappedValue ? "scanAR.size.realHint" : "scanAR.size.fitHint").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if arMode != "NONE" {
                    TemplateScanARTryOutButton(model: model)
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
    /// 认一张图: take the photo on the spot as well as pick one.
    var camera = false
    /// A problem with the picture itself (the marker must be trackable); checked before upload.
    var check: ((UIImage) async -> TemplateScanMessage?)?
    @Environment(\.templateScanMediaSource) private var source
    @State private var capturing = false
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
                    chooser { Text("scanAR.image.replace") }
                        .buttonStyle(.cy(.secondary, fullWidth: false, busy: busy))
                        .disabled(source == nil || busy)
                    Button(role: .destructive) { model.editScan(media: true) { $0[field] = .string("") } } label: { Text("scanAR.image.remove") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("scanAR.image.remove." + field)
                }
            } else {
                chooser {
                    Label { Text(LocalizedStringKey(busy ? "scanAR.upload.busy" : camera ? "scanAR.image.takeOrChoose" : "scanAR.image.choose")) } icon: { Image(systemName: camera ? "camera" : "photo.badge.plus") }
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
        .templateScanUploadConsent($asking) { if wantsCamera { capturing = true } else { picking = true } }
        .fullScreenCover(isPresented: $capturing) {
            CityCameraCapture(onCapture: { image in
                capturing = false
                Task { await upload(image.jpegData(compressionQuality: 0.92)) }
            }, onCancel: { capturing = false })
            .ignoresSafeArea()
        }
        .onChange(of: item) { _, picked in
            guard let picked else { return }
            item = nil
            Task { await upload(try? await picked.loadTransferable(type: Data.self)) }
        }
    }

    @State private var wantsCamera = false
    @ViewBuilder private func chooser<Content: View>(@ViewBuilder label: () -> Content) -> some View {
        if camera && CityCameraCapture.isAvailable {
            Menu {
                Button { start(camera: true) } label: { SwiftUI.Label("scanAR.image.take", systemImage: "camera") }
                Button { start(camera: false) } label: { SwiftUI.Label("scanAR.image.pick", systemImage: "photo.on.rectangle") }
            } label: { label() }
        } else {
            Button { start(camera: false) } label: { label() }
        }
    }

    private func start(camera: Bool) {
        wantsCamera = camera
        if TemplateScanConsent.agreed { if camera { capturing = true } else { picking = true } } else { asking = true }
    }

    private func upload(_ raw: Data?) async {
        guard let source else { return }
        busy = true; message = nil
        defer { busy = false }
        do {
            guard let raw, let encoded = Self.encode(raw) else {
                message = .key("scanAR.image.invalid"); return
            }
            if let check, let image = UIImage(data: encoded.data), let problem = await check(image) {
                message = problem; CYHaptic.error(); return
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

// MARK: - 3D 模型 (USDZ / GLB / Reality)

/// What this device knows about the model it prepared for a draft: the file, its cost, and the review the server holds.
struct TemplateScanModelRecord: Codable, Equatable {
    /// `local`: prepared on this phone, not on the server (format not stored there yet, or the upload did not go).
    enum State: String, Codable { case local, reviewing, approved, rejected }
    var fileName: String
    var byteSize: Int
    var assetID: String
    var state: State
    var reason: String?
    var url: String?
    var faces: Int?
    var texture: Int?
    var localExt: String?
    var converted: Bool?

    static func key(_ draft: UUID) -> String { "cy_scan_model_" + draft.uuidString }
    static func load(_ draft: UUID) -> TemplateScanModelRecord? {
        UserDefaults.standard.data(forKey: key(draft)).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }
    static func save(_ record: TemplateScanModelRecord?, _ draft: UUID) {
        if let record, let data = try? JSONEncoder().encode(record) { UserDefaults.standard.set(data, forKey: key(draft)) }
        else { UserDefaults.standard.removeObject(forKey: key(draft)) }
    }
    var measure: TemplateScanModelBudget.Measure { .init(faces: faces ?? 0, longestTexture: texture, bytes: byteSize) }
}

/// The 3D model row (proto `station-reveal`): import from Files or another app, scan on a LiDAR iPhone, or read how to
/// make one; then one card with the file, its cost, the review label (待审核 / 已通过 / 未通过), AR Quick Look and remove.
@MainActor struct TemplateScanModelField: View {
    @ObservedObject var model: TemplateAuthoringModel
    @ObservedObject private var incoming = TemplateScanIncomingModel.shared
    @Environment(\.templateScanMediaSource) private var source
    @State private var importing = false
    @State private var asking = false
    @State private var afterConsent: (() -> Void)?
    @State private var busy: LocalizedStringKey?
    @State private var message: TemplateScanMessage?
    @State private var record: TemplateScanModelRecord?
    @State private var howTo = false
    @State private var scanning = false
    @State private var confirmRemove = false
    @State private var serverFormats = TemplateScanAR.serverModelExtensions

    private var draftID: UUID { model.coordinator.identity.draftID }
    private var store: TemplateScanModelStore { .init(draftID: draftID) }
    private var modelURL: String { model.scanText("modelUrl") }
    private var shownRecord: TemplateScanModelRecord? {
        guard let record else { return nil }
        if !modelURL.isEmpty { return record.url == modelURL ? record : nil }
        return record.state == .approved ? nil : record
    }
    private var localFile: URL? { store.existing(shownRecord?.localExt) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let pending = incoming.pending, busy == nil {
                incomingBanner(pending)
            }
            if let shown = shownRecord {
                card(shown)
            } else if !modelURL.isEmpty {
                card(.init(fileName: URL(string: modelURL)?.lastPathComponent ?? "", byteSize: 0, assetID: "", state: .approved, url: modelURL))
            } else {
                emptyRow
            }
            if let busy {
                HStack(spacing: CYDS.Space.x2) { ProgressView(); Text(busy).cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("scanAR.model.busy")
            }
            if let message {
                message.text.cyText(.caption).foregroundStyle(CYColor.dangerText).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("scanAR.model.message")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: TemplateScanModelPipeline.importTypes, allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            Task { await take(url) }
        }
        .templateScanUploadConsent($asking) { afterConsent?(); afterConsent = nil }
        .cySheet(isPresented: $howTo) {
            TemplateScanModelHowTo(importFile: { howTo = false; gate { importing = true } }, close: { howTo = false })
        }
        .fullScreenCover(isPresented: $scanning) {
            TemplateScanObjectCaptureFlow(finish: { url in
                scanning = false
                if let url { Task { await take(url) } }
            })
        }
        .alert(Text("scanAR.model.removeTitle"), isPresented: $confirmRemove) {
            Button("scanAR.model.remove", role: .destructive, action: remove)
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("scanAR.model.removeBody")
        }
        .onAppear {
            record = TemplateScanModelRecord.load(draftID)
            if let record, record.state == .reviewing, modelURL.isEmpty { Task { await refresh(record, retry: false) } }
        }
        .task { if let source { serverFormats = await source.serverModelFormats() } }
    }

    // MARK: Rows

    private var emptyRow: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button { gate { importing = true } } label: {
                Label { Text("scanAR.model.import") } icon: { Image(systemName: "folder") }
            }
            .buttonStyle(.cy(.secondary))
            .disabled(!model.canEdit || busy != nil)
            .accessibilityLabel(Text("scanAR.model.upload.a11y"))
            .accessibilityIdentifier("scanAR.model.upload")
            if TemplateScanObjectCapture.isSupported {
                Button { gate { scanning = true } } label: {
                    Label { Text("scanAR.model.scan") } icon: { Image(systemName: "cube.transparent") }
                }
                .buttonStyle(.cy(.secondary))
                .disabled(!model.canEdit || busy != nil)
                .accessibilityIdentifier("scanAR.model.scan")
            }
            Button { howTo = true } label: { Text("scanAR.model.howTo") }
                .buttonStyle(.cy(.text, fullWidth: false))
                .accessibilityIdentifier("scanAR.model.howTo")
            Text("scanAR.model.hint").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            if source == nil { Text("scanAR.upload.unavailable").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
        }
    }

    private func incomingBanner(_ file: URL) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: "square.and.arrow.down").foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
            Text("scanAR.model.incoming \(file.lastPathComponent)").cyText(.caption).foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { gate { if let url = incoming.take() { Task { await take(url) } } } } label: { Text("scanAR.model.incoming.use") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(!model.canEdit)
            Button { incoming.discard() } label: { Image(systemName: "xmark").frame(width: CYDS.Size.touch, height: CYDS.Size.touch) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("common.cancel"))
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scanAR.model.incoming")
    }

    private func card(_ shown: TemplateScanModelRecord) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                Image(systemName: "cube.fill").cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
                    .frame(width: CYDS.Size.chip, height: CYDS.Size.chip)
                    .background(CYDS.Tone.bg, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: shown.fileName).cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1).truncationMode(.middle)
                    costLine(shown)
                    reviewLabel(shown)
                    if shown.converted == true {
                        Text("scanAR.model.converted").cyText(.micro, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                Spacer(minLength: CYDS.Space.x2)
                Button { confirmRemove = true } label: {
                    Image(systemName: "trash").cyText(.meta, weight: .semibold).frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                }
                .buttonStyle(.plain)
                .disabled(!model.canEdit)
                .accessibilityLabel(Text("scanAR.model.remove"))
                .accessibilityIdentifier("scanAR.model.remove")
            }
            if case .heavy(let notes) = TemplateScanModelBudget.verdict(shown.measure) {
                ForEach(notes, id: \.self) { note in
                    Label { Text(LocalizedStringKey(note.warnKey)) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("scanAR.model.heavy")
            }
            if shown.state == .local, let ext = shown.localExt, !serverFormats.contains(ext == "usdz" && shown.converted == true ? "glb" : ext) {
                Text("scanAR.model.serverPending").cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: CYDS.Space.x2) {
                Button(action: quickLook) { Label { Text("scanAR.model.view") } icon: { Image(systemName: "arkit") } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .disabled(busy != nil)
                    .accessibilityIdentifier("scanAR.model.quickLook")
                switch shown.state {
                case .reviewing:
                    Button { Task { await refresh(shown, retry: false) } } label: { Text("scanAR.review.refresh") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .disabled(source == nil || busy != nil)
                        .accessibilityIdentifier("scanAR.review.refresh")
                case .rejected:
                    Button { Task { await refresh(shown, retry: true) } } label: { Text("scanAR.review.resubmit") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .disabled(source == nil || busy != nil)
                default:
                    Menu {
                        Button { gate { importing = true } } label: { Label("scanAR.model.import", systemImage: "folder") }
                        if TemplateScanObjectCapture.isSupported {
                            Button { gate { scanning = true } } label: { Label("scanAR.model.scan", systemImage: "cube.transparent") }
                        }
                        Button { howTo = true } label: { Label("scanAR.model.howTo", systemImage: "questionmark.circle") }
                    } label: { Text("scanAR.model.replace") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .disabled(!model.canEdit || busy != nil)
                        .accessibilityIdentifier("scanAR.model.replace")
                }
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(shown.state == .approved ? "scanAR.model.uploaded" : "scanAR.model.pending")
    }

    private func costLine(_ shown: TemplateScanModelRecord) -> some View {
        var line = Text(verbatim: shown.byteSize > 0 ? ByteCountFormatter.string(fromByteCount: Int64(shown.byteSize), countStyle: .file) : "")
        if let faces = shown.faces { line = line + Text(verbatim: shown.byteSize > 0 ? " · " : "") + Text("scanAR.model.faces \(faces)") }
        if let texture = shown.texture { line = line + Text(verbatim: " · \(texture) px") }
        return line.cyText(.caption, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2)
    }

    @ViewBuilder private func reviewLabel(_ shown: TemplateScanModelRecord) -> some View {
        switch shown.state {
        case .approved: Text("scanAR.review.approved").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text)
        case .reviewing: Text("scanAR.review.reviewing").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
        case .rejected:
            VStack(alignment: .leading, spacing: 2) {
                Text("scanAR.review.rejectedLabel").cyText(.caption, weight: .semibold).foregroundStyle(CYColor.dangerText)
                if let reason = shown.reason { Text(verbatim: reason).cyText(.caption).foregroundStyle(CYColor.dangerText) }
            }
        case .local: Text("scanAR.review.local").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
        }
    }

    // MARK: Actions

    /// The privacy gate once per device before anything leaves the phone.
    private func gate(_ next: @escaping () -> Void) {
        if TemplateScanConsent.agreed { next() } else { afterConsent = next; asking = true }
    }

    private func take(_ url: URL) async {
        message = nil; busy = "scanAR.model.preparing"
        defer { busy = nil }
        let candidate: TemplateScanModelCandidate
        do { candidate = try await TemplateScanModelPipeline.prepare(url, draftID: draftID, serverFormats: serverFormats) }
        catch {
            message = .key((error as? TemplateScanModelPipeline.Failure)?.labelKey ?? "scanAR.model.unreadable"); CYHaptic.error(); return
        }
        if case .blocked(let note) = candidate.verdict { message = .key(note.blockKey); CYHaptic.error(); store.clear(); return }
        if !modelURL.isEmpty { model.editScan(media: true) { $0["modelUrl"] = .string("") } }
        var next = TemplateScanModelRecord(fileName: candidate.fileName, byteSize: candidate.measure.bytes, assetID: "", state: .local,
                                           faces: candidate.measure.faces, texture: candidate.measure.longestTexture,
                                           localExt: candidate.localFile.pathExtension, converted: candidate.converted)
        save(next)
        guard let upload = candidate.upload else { return }
        guard let source else { message = .key("scanAR.upload.unavailable"); return }
        busy = "scanAR.upload.busy"
        do {
            let outcome = try await source.upload(upload.data, kind: .model(fileName: upload.name))
            next = apply(outcome, to: next)
        } catch { message = .failure(error) }
    }

    private func refresh(_ pending: TemplateScanModelRecord, retry: Bool) async {
        guard let source else { return }
        busy = "scanAR.upload.busy"; message = nil
        defer { busy = nil }
        do { _ = apply(try await source.status(pending.assetID, retry: retry), to: pending) }
        catch { message = .failure(error) }
    }

    @discardableResult private func apply(_ outcome: TemplateScanMediaUploader.Outcome, to base: TemplateScanModelRecord) -> TemplateScanModelRecord {
        var next = base
        switch outcome {
        case .approved(let url):
            guard TemplateScanAR.modelExtension(url) != nil else { message = .key(TemplateScanAR.Issue.modelGLB.labelKey); return base }
            next.state = .approved; next.url = url; next.reason = nil
            model.editScan(media: true) { $0["modelUrl"] = .string(url) }
            CYHaptic.success()
        case .reviewing(let id):
            next.assetID = id; next.state = .reviewing
            message = .key("scanAR.review.pending")
        case .rejected(let id, let reason):
            next.assetID = id; next.state = .rejected; next.reason = reason
        }
        save(next)
        return next
    }

    private func save(_ next: TemplateScanModelRecord) { record = next; TemplateScanModelRecord.save(next, draftID) }

    /// MP `clearScanModel`: the field goes empty; this device forgets the upload and its local file.
    private func remove() {
        if !modelURL.isEmpty { model.editScan(media: true) { $0["modelUrl"] = .string(""); $0.removeValue(forKey: "modelSizeCm") } }
        record = nil; message = nil
        TemplateScanModelRecord.save(nil, draftID); store.clear()
    }

    private func quickLook() {
        if let localFile { TemplateScanQuickLook.present(localFile); return }
        guard let remote = URL(string: modelURL), let host = remote.host else { return }
        Task {
            busy = "scanAR.model.preparing"; defer { busy = nil }
            guard let file = await TemplateScanModelRemote.local(remote, host: host, draftID: draftID) else { message = .key("scanAR.model.previewFailed"); return }
            var next = shownRecord ?? .init(fileName: remote.lastPathComponent, byteSize: 0, assetID: "", state: .approved, url: modelURL)
            next.localExt = file.pathExtension; next.converted = remote.pathExtension.lowercased() == "glb"
            save(next)
            TemplateScanQuickLook.present(file)
        }
    }
}

/// An approved model on another device (or after a reinstall): fetched once into this draft's folder.
@MainActor enum TemplateScanModelRemote {
    static func local(_ remote: URL, host: String, draftID: UUID) async -> URL? {
        guard let ext = TemplateScanAR.modelExtension(remote.absoluteString), ext != "reality",
              let data = try? await PlayKitGLBDownloader(format: ext == "usdz" ? .usdz : .glb).load(remote, approvedHosts: [host]) else { return nil }
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
        guard (try? data.write(to: staged)) != nil else { return nil }
        defer { try? FileManager.default.removeItem(at: staged) }
        return try? await TemplateScanModelPipeline.prepare(staged, draftID: draftID).localFile
    }
}
