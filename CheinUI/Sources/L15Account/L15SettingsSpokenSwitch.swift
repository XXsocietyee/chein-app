import CheinDesign
import CheinRoute
import SwiftUI

extension View {
    /// VoiceOver for a switch row of 隐私保护: one switch with the row's name, its line as the hint and its state in words.
    /// The kit's switch stands in for itself with an unnamed toggle, so a row was read only as "0". `isOn` nil: the value is
    /// not known or is being saved, so no switch is offered and `waiting` is said instead.
    func l15SpokenSwitch(_ title: CheinCopy, hint: CheinCopy, isOn: Bool?, waiting: CheinCopy, lang: CheinLang,
                         set: @escaping (Bool) -> Void) -> some View {
        accessibilityRepresentation {
            if let isOn {
                Toggle(isOn: Binding(get: { isOn }, set: { set($0) })) { Text(title.text(lang)) }
                    .toggleStyle(.switch)
                    .accessibilityValue(Text((isOn ? L15SpokenSwitch.on : L15SpokenSwitch.off).text(lang)))
                    .accessibilityHint(Text(hint.text(lang)))
            } else {
                Text(title.text(lang))
                    .accessibilityValue(Text(waiting.text(lang)))
            }
        }
    }
}

enum L15SpokenSwitch {
    static let on = CheinCopy(zh: "已开启", en: "On")
    static let off = CheinCopy(zh: "已关闭", en: "Off")
    static let loading = CheinCopy(zh: "正在加载", en: "Loading")
    static let saving = CheinCopy(zh: "正在保存", en: "Saving")
}
