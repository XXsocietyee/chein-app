import CheinRoute
import SwiftUI

/// A gameplay template that `template-editor` really saved, handed back to the page that opened it
/// (studio2-editor's 创建玩法 opens it with `L18Route("template-editor", params: ["from": "story"])`).
/// Set by the opener; called by the template editor only with a template id from the server.
private struct L18TemplateCreatedKey: EnvironmentKey {
    static var defaultValue: ((Studio2GameRef) -> Void)? { nil }
}

extension EnvironmentValues {
    var l18TemplateCreated: ((Studio2GameRef) -> Void)? {
        get { self[L18TemplateCreatedKey.self] }
        set { self[L18TemplateCreatedKey.self] = newValue }
    }
}
