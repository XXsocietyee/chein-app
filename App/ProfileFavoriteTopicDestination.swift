import SwiftUI
import Observation

/// The account NavigationStack owns the route; a covered detail is still on that stack.
@MainActor @Observable final class ProfileFavoriteTopicNavigationOwner {
    private(set) var selection: ProfileFavoriteTopicSelection?
    private var mounted = false
    private var foreground = false
    private var scope: UUID?
    func appear(scope: UUID, foreground: Bool) {
        mounted = true; self.foreground = foreground; updateScope(scope)
    }
    func updateScope(_ value: UUID) {
        if scope != value { retireSelection(); scope = value }
    }
    func setForeground(_ value: Bool) {
        foreground = value
        if !value { retireSelection() }
    }
    func disappear() { mounted = false; retireSelection() }
    private var detailReaders: [UUID: ProfileFavoriteTopicReader] = [:]
    /// A cover that remounts the detail must keep the reader created for this selection.
    func detailReader(for selection: ProfileFavoriteTopicSelection, make: () -> ProfileFavoriteTopicReader) -> ProfileFavoriteTopicReader {
        if let existing = detailReaders[selection.id] { return existing }
        let made = make()
        detailReaders[selection.id] = made
        return made
    }
    @discardableResult func open(_ next: ProfileFavoriteTopicSelection, scope: UUID) -> Bool {
        guard mounted, foreground, self.scope == scope, next.isCurrent else { return false }
        retireSelection(); selection = next; return true
    }
    @discardableResult func close(id: UUID) -> Bool {
        guard let selected = selection, selected.id == id else { return false }
        detailReaders[id] = nil
        selected.retire(); selection = nil; return true
    }
    func binding(for selected: ProfileFavoriteTopicSelection) -> Binding<ProfileFavoriteTopicSelection?> {
        let id = selected.id
        return Binding(get: {
            guard self.selection?.id == id, selected.isCurrent else { return nil }
            return selected
        }, set: { value in
            if value == nil { _ = self.close(id: id) }
        })
    }
    private func retireSelection() {
        if let id = selection?.id { detailReaders[id] = nil }
        selection?.retire(); selection = nil
    }
}

/// A new UUID mounts a new non-nil native item binding; no initial-nil binding is reused.
@MainActor struct ProfileFavoriteTopicNavigationLayer<Destination: View>: View {
    let owner: ProfileFavoriteTopicNavigationOwner
    let destination: (ProfileFavoriteTopicSelection) -> Destination
    var body: some View {
        Group {
            if let selected = owner.selection {
                Color.clear
                    .navigationDestination(item: owner.binding(for: selected), destination: destination)
                    .id(selected.id)
            }
        }
    }
}

/// Reuses the original full detail and its chapter/activity children; only this selection reads.
/// `goTopic` opens that topic. The detail skeleton's spoken line is 正在加载内容. A retired
/// selection is not a second login wall: the public read has no signed-out sentence.
@MainActor struct ProfileFavoriteTopicDestination: View {
    let selection: ProfileFavoriteTopicSelection
    @ObservedObject var session: AppSession
    var navigationOwner: ProfileFavoriteTopicNavigationOwner? = nil
    let makeReader: () -> ProfileFavoriteTopicReader
    @Environment(\.locale) private var locale
    @State private var reader: ProfileFavoriteTopicReader?
    var body: some View {
        ZStack {
            if let reader, selection.isCurrent {
                SessionTopicDetailView(id: selection.topicID, session: session, topicReaderOverride: reader).id(reader.scope)
            } else if selection.isCurrent {
                CYSkeleton(variant: .detail, labelText: Text(verbatim: locale.pick("正在加载内容", "Loading content")))
                    .padding(.horizontal, CYSpacing.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear {
            guard reader == nil, selection.isCurrent else { return }
            if let navigationOwner {
                reader = navigationOwner.detailReader(for: selection, make: makeReader)
            } else {
                reader = makeReader()
            }
        }
    }
}
