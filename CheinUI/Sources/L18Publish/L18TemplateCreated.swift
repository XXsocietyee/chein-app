import SwiftUI

/// A gameplay template that `template-editor` saved. The id always comes from the server.
struct L18CreatedTemplate: Sendable, Equatable {
    let id: Int
    let title: String
    var cover: String?
}

/// Set by the page that opens `template-editor` with `params: ["from": "story"]`; called once, after the server
/// confirmed the save.
private struct L18TemplateCreatedKey: EnvironmentKey {
    static var defaultValue: ((L18CreatedTemplate) -> Void)? { nil }
}

extension EnvironmentValues {
    var l18TemplateCreated: ((L18CreatedTemplate) -> Void)? {
        get { self[L18TemplateCreatedKey.self] }
        set { self[L18TemplateCreatedKey.self] = newValue }
    }
}
