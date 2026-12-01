import SwiftUI

/// Public-library prose and two-image preview only; the owner namespace has its
/// own view. The injected reader remains disabled by default in normal composition.
@MainActor struct DiscoveryPlayTemplatePresentationView: View {
    let presentation: DiscoveryPlayTemplatePresentation
    let scope: UUID
    let imageReader: any RetainedPublicImageReading
    /// The detail head (B57 `xb-head`) already names the publisher; it passes false to avoid a second row.
    var showsPublisher = true
    /// mp-r3-publish: MP templatedetail puts the image mosaic first and 创作者说 near the end (before 评价), so the
    /// detail renders `.media` and `.story` at those two places. `.all` keeps everything together.
    /// parity/g1-template: `.contents` is MP 包含内容 / 节点 (templatedetail.wxml:167-192) and `.creator` is MP 创作者说
    /// (wxml:194-206); the detail page renders those two in MP order, the fixture hosts keep `.all`.
    enum Part { case all, media, story, contents, creator }
    var part: Part = .all
    /// `.contents`: the play title for the single-image edition card and the per-image caption
    /// (`validationMethodStr || publisher`).
    var contentsTitle: String = ""
    var contentsCaption: String? = nil
    var isTopicTemplate = false
    /// `.creator`: MP `publisherText` (the author line, and the text when the story has none).
    var creatorName: String? = nil

    var body: some View {
        switch part {
        case .contents: contentsSection
        case .creator: creatorSection
        default:
            if part != .story { mediaSections }
            if part != .media { storySection }
        }
    }

    /// MP 包含内容: two or more images are a sideways strip, each captioned; otherwise one edition card with the cover
    /// (when there is one) and the play name. A topic template titles it 节点 with 「N 个预览」.
    @ViewBuilder private var contentsSection: some View {
        Section {
            if presentation.gallerySources.count > 1 {
                NativeMediaGalleryEntry(sources: presentation.gallerySources, scope: scope,
                                        titleKey: "discovery.template.contents", reader: imageReader)
                if let caption = contentsCaption?.trimmingCharacters(in: .whitespacesAndNewlines), !caption.isEmpty {
                    Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("discovery.template.contentsCaption")
                }
            } else {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    if let cover = presentation.gallerySources.first {
                        NativeMediaGalleryEntry(sources: [cover], scope: scope,
                                                titleKey: "discovery.template.contents", reader: imageReader)
                    }
                    Text(verbatim: contentsTitle).font(.headline)
                        .accessibilityIdentifier("discovery.template.edition")
                }
            }
        } header: {
            HStack {
                DiscoverySectionHeader(isTopicTemplate ? "discovery.template.nodes" : "discovery.template.contents",
                                       art: MPAsset.FeatureIcon.explore)
                if isTopicTemplate, !presentation.gallerySources.isEmpty {
                    Spacer(minLength: 0)
                    Text("discovery.template.previewCount \(presentation.gallerySources.count)")
                }
            }
        }
        .discoveryCardRow()
    }

    /// MP 创作者说: the story image, then the author line, then the story text (or the author when there is no text).
    @ViewBuilder private var creatorSection: some View {
        if presentation.hasStory {
            Section {
                if let image = presentation.storyImage {
                    NativeMediaImage(raw: image, reader: imageReader, zoomable: false)
                        .frame(maxWidth: .infinity).frame(height: 180)
                        .clipShape(.rect(cornerRadius: CYRadius.inner, style: .continuous)) // image crop only
                        .accessibilityIdentifier("discovery.template.storyImage")
                }
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    if let creatorName { Text(verbatim: creatorName).font(.subheadline.weight(.semibold)) }
                    if let text = presentation.storyText ?? creatorName {
                        Text(verbatim: text)
                            .font(.body)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("discovery.template.storyText")
                    }
                }
                .accessibilityElement(children: .combine)
            } header: {
                DiscoverySectionHeader("discovery.template.story", art: MPAsset.FeatureIcon.bulb)
            }
            .discoveryCardRow()
        }
    }

    @ViewBuilder private var mediaSections: some View {
        if showsPublisher, let publisher = presentation.publisher {
            Section {
                Text(verbatim: publisher)
                    .font(.body)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("discovery.template.publisherValue")
            } header: {
                DiscoverySectionHeader("discovery.template.publisher")
            }
            .discoveryCardRow()
        }
        if presentation.useCount != nil {
            Section {
                LabeledContent("discovery.template.useCount", value: presentation.useCountText)
                    .monospacedDigit()
                    .accessibilityIdentifier("discovery.template.useCount")
            }
            .discoveryCardRow()
        }
        if !presentation.gallerySources.isEmpty {
            Section {
                NativeMediaGalleryEntry(sources: presentation.gallerySources, scope: scope,
                                        titleKey: "discovery.template.images", reader: imageReader)
            } header: {
                DiscoverySectionHeader("discovery.template.images")
            }
            .discoveryCardRow()
        }
    }

    @ViewBuilder private var storySection: some View {
        if presentation.hasStory {
            Section {
                if let text = presentation.storyText {
                    Text(verbatim: text)
                        .font(.body)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("discovery.template.storyText")
                    }
                if presentation.storyImage != nil {
                    Text("discovery.template.storyImageInGallery")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("discovery.template.storyImage")
                    }
            } header: {
                // Round 4 image parity: MP 创作者说 header art (templatedetail.wxml:196 `art/3d/bulb.png`).
                DiscoverySectionHeader("discovery.template.story", art: MPAsset.FeatureIcon.bulb)
            }
            .discoveryCardRow()
        }
    }
}
