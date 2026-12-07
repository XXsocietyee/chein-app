import SwiftUI

/// MP 收集册 (owner P-3, 2026-10-30): the badge-wall, stamp-album and object-cards pages each draw `album-head`
/// (收集册 + 勋章 / 邮票 / 藏品) and swap segments in place, whichever page was opened. This builds the same book from
/// the session, so an entry that opens one of the three pages lands on that segment with the head, as the MP does.
/// Signed out, the book stays behind the access gate (登录后查看, button 登录) instead of each segment's own prompt.
@MainActor struct SessionCollectionAlbumView: View {
    let initial: CollectionAlbumSegment
    /// Play-side `badgeCode` read back on the 勋章 segment (MP badge-wall `?badgeCode=`).
    var focusBadgeCode: String? = nil
    @EnvironmentObject private var session: AppSession
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    private var signIn: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }

    var body: some View {
        if session.profileReader.identity == nil {
            signedOutGate
        } else {
            CollectionAlbumView(initial: initial,
                                medal: medalDestination,
                                stamp: stampDestination,
                                object: objectDestination)
        }
    }

    private var signedOutGate: some View {
        CYEmptyState(systemImage: "person.crop.circle",
                     LocalizedStringKey(ChannelCopy.text("登录后查看", "Sign in to view", locale: locale)),
                     messageIdentifier: "collection.album.signIn",
                     actionTitle: signIn == nil ? nil : LocalizedStringKey(ChannelCopy.text("登录", "Sign in", locale: locale)),
                     actionIdentifier: "collection.album.signIn.action",
                     actionStyle: .primary,
                     action: signIn)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .navigationTitle(Text("u10.album.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyDomainPageBackground()
            .themeDomain(.player)
    }

    private var medalDestination: () -> AnyView {
        { [session, focusBadgeCode] in
            AnyView(ProfileBadgesView(reader: session.profileReader, media: session.makeObjectCardImageLoader(),
                                      focusBadgeCode: focusBadgeCode))
        }
    }

    /// Same stamp album as the account passport pile: the metadata album when configured, else the roam album.
    /// SALBUM-r7-1: 打开集邮相机 opens the session camera, not the disabled bare one.
    private var stampDestination: () -> AnyView {
        { [session] in
            let camera: () -> AnyView = { [session] in AnyView(SessionRoamStampCameraView().environmentObject(session)) }
            if session.roamAlbumMetadataReader.isConfigured {
                return AnyView(RoamAlbumMetadataDestination(reader: session.roamAlbumMetadataReader, stampDestination: camera)
                    .id(session.roamAlbumMetadataReader.scope))
            }
            return AnyView(RoamStampAlbumView(reader: session.roamExperienceReader, stampDestination: camera))
        }
    }

    private var objectDestination: () -> AnyView {
        { [session] in AnyView(SessionObjectCardsView().environmentObject(session)) }
    }
}

/// Hosts with a session inject the 收集册 opener; nil (fixtures, previews) keeps the reader-only wall push.
/// Arguments: the segment to open and the play-side badge code to read back on 勋章 (nil for none).
private struct CollectionAlbumHostKey: EnvironmentKey {
    static let defaultValue: (@MainActor (CollectionAlbumSegment, String?) -> AnyView)? = nil
}
extension EnvironmentValues {
    var collectionAlbumHost: (@MainActor (CollectionAlbumSegment, String?) -> AnyView)? {
        get { self[CollectionAlbumHostKey.self] }
        set { self[CollectionAlbumHostKey.self] = newValue }
    }
}
