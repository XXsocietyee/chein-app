import SwiftUI

// cloud-1209 publish-pages: the 12-05 `publish/fabu` gaps that still had no UI, matching MP master
// (chengyinhub-xcx pages/publish/fabu) in structure and design system v3 in style. The ProjectEdit* files only
// carry hook lines into these views.

// 已移到第 N 位 / 撤销 (MP fabu index.wxml:821-825): the base's `ProjectEditStoryMoveUndo` bar, with its copy in the
// catalog (projectStory.undo.*).

// MARK: - 分支任务 / 图片组 cards in the story flow (MP fabu index.wxml:574-599)

/// MP 分支任务 card: each branch with where it leads (继续本章 / 结束本章 / 跳到第 N 章).
struct ProjectStoryBranchSummary: View {
    let block: ProjectEditBlock
    private var options: [[String: ProjectEditJSON]] { block.sourceFields?["options"]?.array?.compactMap(\.object) ?? [] }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if block.content.isEmpty {
                Text("projectStory.branch.noQuestion")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.warning)
            }
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let label = option["text"]?.text ?? ""
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    Image(systemName: "arrow.turn.down.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if label.isEmpty {
                            Text("projectStory.branch.emptyOption")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text3)
                        } else {
                            Text(verbatim: label)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        destination(option["to"]?.text ?? "continue")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("projectStory.branch." + block.id)
    }
    private func destination(_ raw: String) -> Text {
        if raw == "end" { return Text("fixr9.ap.story.branch.to.end") }
        if raw.hasPrefix("chapter:"), let number = Int(raw.dropFirst("chapter:".count)) {
            return Text("fixr9.ap.story.branch.to.chapter \(number)")
        }
        return Text("fixr9.ap.story.branch.to.continue")
    }
}

/// MP 图片组 card: the chosen layout (单图…四图) as cells, filled cells first, plus the caption.
struct ProjectStoryGallerySummary: View {
    let block: ProjectEditBlock
    private var layout: Int {
        let raw = Int(block.fieldText("layout")) ?? 1
        return (1...4).contains(raw) ? raw : 1
    }
    private var filled: Int {
        let images = block.sourceFields?["images"]?.array?.compactMap(\.object) ?? []
        return min(layout, images.filter { !($0["url"]?.text ?? "").isEmpty }.count)
    }
    var body: some View {
        let cells = layout, picked = filled
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                ForEach(0..<cells, id: \.self) { index in
                    let isFilled = index < picked
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .fill(isFilled ? CYDS.Tone.raised : CYDS.Tone.card)
                        .overlay {
                            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                .strokeBorder(CYDS.Tone.hairline, style: StrokeStyle(lineWidth: 1, dash: isFilled ? [] : [4, 3]))
                        }
                        .overlay {
                            Image(systemName: isFilled ? "photo.fill" : "plus")
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(isFilled ? CYDS.Tone.text2 : CYDS.Tone.text3)
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.chip, maxHeight: CYDS.Size.chip)
                }
            }
            .accessibilityHidden(true)
            HStack(spacing: CYDS.Space.x1) {
                Text(LocalizedStringKey("fixr9.ap.story.gallery.layout." + String(cells)))
                Text(verbatim: "·").accessibilityHidden(true)
                Text("projectStory.gallery.filled \(picked) \(cells)")
            }
            .cyText(.caption)
            .foregroundStyle(picked < cells ? CYDS.Tone.warning : CYDS.Tone.text2)
            .accessibilityElement(children: .combine)
        }
        .accessibilityIdentifier("projectStory.gallery." + block.id)
    }
}

// MARK: - 待编排区 · 待归章 (MP fabu index.wxml:228-249)

/// 「N 个素材尚未进入章节」 under the 待编排区 title.
struct ProjectPendingMaterialsCount: View {
    let count: Int
    var body: some View {
        Text("projectPending.count \(count)")
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("projectPending.count")
    }
}

/// MP `pendingMaterialStates` (`ProjectEditPendingPlaceState.configured`): 地点已配置 · 待归章, else 待选地点 · 不能发布.
struct ProjectPendingMaterialState: View {
    let material: ProjectEditPendingMaterial
    var body: some View {
        let ready = ProjectEditPendingPlaceState.configured(material.node)
        Label {
            Text(LocalizedStringKey(ready ? "projectPending.state.ready" : "projectPending.state.needsPlace"))
        } icon: {
            Image(systemName: ready ? "mappin.circle.fill" : "exclamationmark.circle")
        }
        .cyText(.caption, weight: .medium)
        .foregroundStyle(ready ? CYDS.Tone.success : CYDS.Tone.warning)
        .accessibilityIdentifier("projectPending.state." + material.id)
    }
}

// MARK: - 录入地点 / 继续录入地点 (MP fabu index.wxml:211, 232 `startClubPlaceCapture`)

struct ProjectPlaceCaptureRequest: Identifiable {
    let id = UUID()
    let lease: ProjectEditStarterController.Lease
}

/// Record a place now and arrange it into a chapter later: it lands in 待编排区 as a 地点素材
/// (`ProjectEditPendingMaterial.Kind.place`). Local draft only, like every other pending material.
@MainActor struct ProjectPlaceCaptureButton: View {
    @ObservedObject var model: ProjectEditModel
    var continuing = false
    var identifier: String?
    @State private var request: ProjectPlaceCaptureRequest?
    private var key: String { continuing ? "projectPlaceCapture.continue" : "projectPlaceCapture.enter" }
    var body: some View {
        Button {
            guard let lease = model.captureStarterLease() else { return }
            CYHaptics.impactLight.play()
            request = .init(lease: lease)
        } label: {
            Label { Text(LocalizedStringKey(key)) } icon: { Image(systemName: "mappin.and.ellipse") }
                .frame(minHeight: CYSpacing.minTouchTarget)
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .disabled(!model.fullEdit)
        .accessibilityIdentifier(identifier ?? key)
        .cySheet(item: $request) { original in
            NavigationStack {
                ProjectPlaceCaptureForm(model: model, request: original) { request = nil }
            }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
}

@MainActor private struct ProjectPlaceCaptureForm: View {
    @ObservedObject var model: ProjectEditModel
    let request: ProjectPlaceCaptureRequest
    let close: () -> Void
    @State private var node = ProjectEditNode()
    @State private var saveUnconfirmed = false
    private var isCurrent: Bool { model.isCurrentStarterLease(request.lease) }
    var body: some View {
        Group {
            if isCurrent {
                DiscoverLiquidForm {
                    Section {
                        Text("projectPlaceCapture.note")
                        if saveUnconfirmed {
                            Text("projectPending.saveUnconfirmed").accessibilityIdentifier("projectPending.saveUnconfirmed")
                        }
                    }
                    ProjectEditNodeFields(node: $node).typedCoordinates()
                }
                .modifier(ProjectEditorFormSurface())
                .scrollDismissesKeyboard(.interactively)
            } else {
                Text("projectStarter.stale")
            }
        }
        .appNavigationTitle("projectPlaceCapture.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.cancel", action: close).accessibilityIdentifier("projectPlaceCapture.close")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("projectPending.saveMaterial", action: save)
                    .disabled(!isCurrent || !ProjectEditPendingMaterials.canSave(node))
                    .accessibilityIdentifier("projectPlaceCapture.save")
            }
        }
    }
    private func save() {
        guard isCurrent, let next = try? ProjectEditPendingMaterials.saving(node, kind: .place, in: model.draft) else { return }
        guard model.persistLocalChange(next, lease: request.lease) else { saveUnconfirmed = true; return }
        CYHaptics.impactLight.play()
        close()
    }
}
