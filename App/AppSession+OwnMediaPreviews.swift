import Foundation

extension AppSession {
    struct OwnMediaImagePreviewIdentity: Equatable {
        let context: RuntimeDependencyContext?
        let viewerRevision: UInt64
        let listScope: UUID
        let approval: UUID?
        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.viewerRevision == rhs.viewerRevision, lhs.listScope == rhs.listScope, lhs.approval == rhs.approval else { return false }
            switch (lhs.context, rhs.context) {
            case (nil, nil): return true
            case let (left?, right?): return ContentDraftContextFence.matches(left, right) && left.session.role.utf8.elementsEqual(right.session.role.utf8)
            default: return false
            }
        }
    }
    private func ownMediaImagePreviewApproval(_ asset: OwnMediaAsset) -> OwnMediaImagePreviewApproval? {
        guard asset.id > 0, asset.mediaType == .image, ownMediaReader.isSignedIn, ownMediaReader.isAvailable,
              let context = currentRuntimeDependencyContext,
              let approval = composition.selectedOwnMediaImagePreviewApproval(assetID: asset.id, context: context),
              approval.viewerRevision == compositionViewerRevision else { return nil }
        return approval
    }
    func ownMediaImagePreviewIdentity(_ asset: OwnMediaAsset) -> OwnMediaImagePreviewIdentity {
        .init(context: currentRuntimeDependencyContext, viewerRevision: compositionViewerRevision,
              listScope: ownMediaReader.scope, approval: ownMediaImagePreviewApproval(asset)?.revision)
    }
    var ownMediaImagePreviewAccess: OwnMediaImagePreviewAccess {
        .init(sourceRevision: { [weak self] asset in self?.ownMediaImagePreviewApproval(asset)?.revision },
              makeReader: { [weak self] asset in self?.makeOwnMediaImagePreviewReader(asset) })
    }
    func makeOwnMediaImagePreviewReader(_ asset: OwnMediaAsset,
                metadata: (any OwnMediaImagePreviewMetadataReading)? = nil,
                imageReader: (any OwnMediaPrivateImageReading)? = nil) -> OwnMediaImagePreviewReader? {
        let identity = ownMediaImagePreviewIdentity(asset)
        guard let approval = ownMediaImagePreviewApproval(asset) else { return nil }
        let reader = OwnMediaImagePreviewReader(approval: approval,
            currentContext: { [weak self] in
                guard let self, self.ownMediaImagePreviewIdentity(asset) == identity else { return nil }; return self.currentRuntimeDependencyContext
            }, currentViewerRevision: { [weak self] in
                guard let self, self.ownMediaImagePreviewIdentity(asset) == identity else { return nil }; return self.compositionViewerRevision
            }, selected: { [weak self] in
                guard let self, self.ownMediaImagePreviewIdentity(asset) == identity else { return nil }; return self.ownMediaImagePreviewApproval(asset)
            }, listReader: ownMediaReader, metadata: metadata, imageReader: imageReader)
        composition.ownMediaImagePreviewSelection.register(reader); return reader
    }

    func noteOwnMediaListed(_ rows: [OwnMediaAsset], before cursor: Int64?) {
        guard let context = currentRuntimeDependencyContext else { composition.dropOwnMediaImagePreviews(); return }
        composition.noteOwnMediaListed(rows, before: cursor, context: context)
    }

    /// The small picture of one own photo, with the moment its address ends. Nil without an approval, for another type, for
    /// a host outside the list, after sign-out, and for every failure. The address and the bytes live only in this call.
    func ownMediaThumbnail(_ asset: OwnMediaAsset, currentAsset: @escaping () -> OwnMediaAsset?,
                           metadata: (any OwnMediaImagePreviewMetadataReading)? = nil,
                           imageReader: (any OwnMediaPrivateImageReading)? = nil) async -> (jpeg: Data, until: ContinuousClock.Instant)? {
        guard asset.mediaType == .image, ownMediaReader.isSignedIn, ownMediaReader.isAvailable,
              let context = currentRuntimeDependencyContext,
              let approval = composition.issueOwnMediaImagePreview(asset, context: context, viewerRevision: compositionViewerRevision)
        else { return nil }
        defer { composition.ownMediaImagePreviewSelection.revoke(approval) }
        guard let reader = makeOwnMediaImagePreviewReader(asset, metadata: metadata, imageReader: imageReader),
              let loaded = try? await reader.load(asset: asset, currentAsset: currentAsset, presentationIsCurrent: { !Task.isCancelled })
        else { return nil }
        let bytes = loaded.bytes
        let made = await Task.detached(priority: .utility) { OwnMediaThumbnail.make(bytes) }.value
        // Signed out, another account or another role while the copy was made: nothing is handed over.
        guard let small = made, !Task.isCancelled, reader.isConfigured else { return nil }
        return (small, loaded.displayDeadline)
    }

    struct OwnMediaApprovedLinkIdentity: Equatable {
        let context: RuntimeDependencyContext?
        let viewerRevision: UInt64
        let listScope: UUID
        let approval: UUID?
        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.viewerRevision == rhs.viewerRevision, lhs.listScope == rhs.listScope, lhs.approval == rhs.approval else { return false }
            switch (lhs.context, rhs.context) {
            case (nil, nil): return true
            case let (left?, right?): return ContentDraftContextFence.matches(left, right) && left.session.role.utf8.elementsEqual(right.session.role.utf8)
            default: return false
            }
        }
    }
    private func ownMediaApprovedLinkApproval(_ asset: OwnMediaAsset) -> OwnMediaApprovedLinkApproval? {
        guard OwnMediaApprovedLinkReader.canCopy(asset), ownMediaReader.isSignedIn, ownMediaReader.isAvailable,
              let context = currentRuntimeDependencyContext,
              let approval = composition.selectedOwnMediaApprovedLinkApproval(assetID: asset.id, context: context),
              approval.viewerRevision == compositionViewerRevision else { return nil }
        return approval
    }
    func ownMediaApprovedLinkIdentity(_ asset: OwnMediaAsset) -> OwnMediaApprovedLinkIdentity {
        .init(context: currentRuntimeDependencyContext, viewerRevision: compositionViewerRevision,
              listScope: ownMediaReader.scope, approval: ownMediaApprovedLinkApproval(asset)?.revision)
    }
    var ownMediaApprovedLinkAccess: OwnMediaApprovedLinkAccess {
        .init(sourceRevision: { [weak self] asset in self?.ownMediaApprovedLinkApproval(asset)?.revision },
              makeReader: { [weak self] asset in self?.makeOwnMediaApprovedLinkReader(asset) })
    }
    func makeOwnMediaApprovedLinkReader(_ asset: OwnMediaAsset,
                transport: (any OwnMediaApprovedLinkDispatching)? = nil) -> OwnMediaApprovedLinkReader? {
        let identity = ownMediaApprovedLinkIdentity(asset)
        guard let approval = ownMediaApprovedLinkApproval(asset) else { return nil }
        let reader = OwnMediaApprovedLinkReader(approval: approval,
            currentContext: { [weak self] in
                guard let self, self.ownMediaApprovedLinkIdentity(asset) == identity else { return nil }; return self.currentRuntimeDependencyContext
            }, currentViewerRevision: { [weak self] in
                guard let self, self.ownMediaApprovedLinkIdentity(asset) == identity else { return nil }; return self.compositionViewerRevision
            }, selected: { [weak self] in
                guard let self, self.ownMediaApprovedLinkIdentity(asset) == identity else { return nil }; return self.ownMediaApprovedLinkApproval(asset)
            }, listReader: ownMediaReader, transport: transport)
        composition.ownMediaApprovedLinkSelection.register(reader); return reader
    }

    struct OwnMediaAudioPreviewIdentity: Equatable {
        let context: RuntimeDependencyContext?
        let viewerRevision: UInt64
        let listScope: UUID
        let approval: UUID?
        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.viewerRevision == rhs.viewerRevision, lhs.listScope == rhs.listScope, lhs.approval == rhs.approval else { return false }
            switch (lhs.context, rhs.context) {
            case (nil, nil): return true
            case let (left?, right?): return ContentDraftContextFence.matches(left, right) && left.session.role.utf8.elementsEqual(right.session.role.utf8)
            default: return false
            }
        }
    }
    private func ownMediaAudioPreviewApproval(_ asset: OwnMediaAsset) -> OwnMediaAudioPreviewApproval? {
        guard asset.id > 0, asset.mediaType == .audio, ownMediaReader.isSignedIn, ownMediaReader.isAvailable,
              let context = currentRuntimeDependencyContext,
              let approval = composition.selectedOwnMediaAudioPreviewApproval(assetID: asset.id, context: context),
              approval.viewerRevision == compositionViewerRevision else { return nil }
        return approval
    }
    func ownMediaAudioPreviewIdentity(_ asset: OwnMediaAsset) -> OwnMediaAudioPreviewIdentity {
        .init(context: currentRuntimeDependencyContext, viewerRevision: compositionViewerRevision,
              listScope: ownMediaReader.scope, approval: ownMediaAudioPreviewApproval(asset)?.revision)
    }
    var ownMediaAudioPreviewAccess: OwnMediaAudioPreviewAccess {
        .init(sourceRevision: { [weak self] asset in self?.ownMediaAudioPreviewApproval(asset)?.revision },
              makeReader: { [weak self] asset in self?.makeOwnMediaAudioPreviewReader(asset) })
    }
    func makeOwnMediaAudioPreviewReader(_ asset: OwnMediaAsset,
                metadata: (any OwnMediaAudioPreviewMetadataReading)? = nil,
                audioReader: (any OwnMediaPrivateAudioReading)? = nil) -> OwnMediaAudioPreviewReader? {
        let identity = ownMediaAudioPreviewIdentity(asset)
        guard let approval = ownMediaAudioPreviewApproval(asset) else { return nil }
        let reader = OwnMediaAudioPreviewReader(approval: approval,
            currentContext: { [weak self] in
                guard let self, self.ownMediaAudioPreviewIdentity(asset) == identity else { return nil }; return self.currentRuntimeDependencyContext
            }, currentViewerRevision: { [weak self] in
                guard let self, self.ownMediaAudioPreviewIdentity(asset) == identity else { return nil }; return self.compositionViewerRevision
            }, selected: { [weak self] in
                guard let self, self.ownMediaAudioPreviewIdentity(asset) == identity else { return nil }; return self.ownMediaAudioPreviewApproval(asset)
            }, listReader: ownMediaReader, metadata: metadata, audioReader: audioReader)
        composition.ownMediaAudioPreviewSelection.register(reader); ownMediaAudioPreviewLifetime.register(reader); return reader
    }

    struct OwnMediaModelPreviewIdentity: Equatable {
        let context: RuntimeDependencyContext?
        let viewerRevision: UInt64
        let listScope: UUID
        let approval: UUID?
        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.viewerRevision == rhs.viewerRevision, lhs.listScope == rhs.listScope, lhs.approval == rhs.approval else { return false }
            switch (lhs.context, rhs.context) {
            case (nil, nil): return true
            case let (left?, right?): return ContentDraftContextFence.matches(left, right) && left.session.role.utf8.elementsEqual(right.session.role.utf8)
            default: return false
            }
        }
    }
    private func ownMediaModelPreviewApproval(_ asset: OwnMediaAsset) -> OwnMediaModelPreviewApproval? {
        guard asset.id > 0, asset.mediaType == .model3D, ownMediaReader.isSignedIn, ownMediaReader.isAvailable,
              let context = currentRuntimeDependencyContext,
              let approval = composition.selectedOwnMediaModelPreviewApproval(assetID: asset.id, context: context),
              approval.viewerRevision == compositionViewerRevision else { return nil }
        return approval
    }
    func ownMediaModelPreviewIdentity(_ asset: OwnMediaAsset) -> OwnMediaModelPreviewIdentity {
        .init(context: currentRuntimeDependencyContext, viewerRevision: compositionViewerRevision,
              listScope: ownMediaReader.scope, approval: ownMediaModelPreviewApproval(asset)?.revision)
    }
    var ownMediaModelPreviewAccess: OwnMediaModelPreviewAccess {
        .init(sourceRevision: { [weak self] asset in self?.ownMediaModelPreviewApproval(asset)?.revision },
              makeReader: { [weak self] asset in self?.makeOwnMediaModelPreviewReader(asset) })
    }
    func makeOwnMediaModelPreviewReader(_ asset: OwnMediaAsset,
                metadata: (any OwnMediaModelPreviewMetadataReading)? = nil,
                modelReader: (any OwnMediaPrivateModelReading)? = nil) -> OwnMediaModelPreviewReader? {
        let identity = ownMediaModelPreviewIdentity(asset)
        guard let approval = ownMediaModelPreviewApproval(asset) else { return nil }
        let reader = OwnMediaModelPreviewReader(approval: approval,
            currentContext: { [weak self] in
                guard let self, self.ownMediaModelPreviewIdentity(asset) == identity else { return nil }; return self.currentRuntimeDependencyContext
            }, currentViewerRevision: { [weak self] in
                guard let self, self.ownMediaModelPreviewIdentity(asset) == identity else { return nil }; return self.compositionViewerRevision
            }, selected: { [weak self] in
                guard let self, self.ownMediaModelPreviewIdentity(asset) == identity else { return nil }; return self.ownMediaModelPreviewApproval(asset)
            }, listReader: ownMediaReader, metadata: metadata, modelReader: modelReader)
        composition.ownMediaModelPreviewSelection.register(reader); ownMediaModelPreviewLifetime.register(reader); return reader
    }
}
