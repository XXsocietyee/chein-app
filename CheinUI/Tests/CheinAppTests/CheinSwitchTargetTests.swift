#if os(iOS)
import SwiftUI
import Testing
import UIKit
@testable import CheinDesign

// QA-433 (ui-1 point 9): the kit switch takes touches on a target of at least 44 pt, centred on the drawn switch,
// and the layout keeps the switch's own height. Hosted in a real UIWindow.

@MainActor private final class SwitchModel: ObservableObject {
    @Published var on = false
    @Published var saving = false
    var refuses = false
}

@MainActor private struct SwitchProbe: View {
    @ObservedObject var model: SwitchModel

    var body: some View {
        CheinSwitch(isOn: Binding(get: { model.on }, set: { next in
            guard !model.refuses else { return }
            model.on = next
            // The page switches its own control off while it saves (PrivacyYourData: `.disabled(model.saving)`).
            model.saving = true
        }))
        .disabled(model.saving)
    }
}

@MainActor private func hosted<V: View>(_ view: V) -> (UIWindow, UIHostingController<V>) {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 400))
    let controller = UIHostingController(rootView: view)
    window.rootViewController = controller
    window.makeKeyAndVisible()
    controller.view.setNeedsLayout()
    controller.view.layoutIfNeeded()
    return (window, controller)
}

@MainActor private func first<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
    if let match = view as? T { return match }
    for sub in view.subviews {
        if let match = first(type, in: sub) { return match }
    }
    return nil
}

/// `sendActions(for:)` goes through `UIApplication`, which a package test does not have: call the switch's own targets.
@MainActor private func sendChange(_ control: UISwitch) throws {
    var sent = 0
    for target in control.allTargets {
        guard let object = target as? NSObject else { continue }
        for action in control.actions(forTarget: object, forControlEvent: .valueChanged) ?? [] {
            _ = object.perform(NSSelectorFromString(action), with: control)
            sent += 1
        }
    }
    try #require(sent == 1)
}

@MainActor private func settle() async throws {
    for _ in 0..<5 {
        try await Task.sleep(for: .milliseconds(60))
    }
}

@MainActor @Test func aTouchEightPointsAboveOrBelowReachesTheSwitch() throws {
    let (window, _) = hosted(VStack { Spacer(); CheinSwitch(isOn: .constant(false)); Spacer() })
    let control = try #require(first(UISwitch.self, in: window))
    let drawn = control.convert(control.bounds, to: window)
    func reaches(_ point: CGPoint) -> Bool {
        guard let hit = window.hitTest(point, with: nil) else { return false }
        return hit === control || hit.isDescendant(of: control)
    }
    // Above and below reach the very view a touch in the centre reaches, so the system's own recognizers get it.
    let centre = window.hitTest(CGPoint(x: drawn.midX, y: drawn.midY), with: nil)
    #expect(centre != nil)
    #expect(window.hitTest(CGPoint(x: drawn.midX, y: drawn.minY - 7.5), with: nil) === centre)
    #expect(window.hitTest(CGPoint(x: drawn.midX, y: drawn.maxY + 7.5), with: nil) === centre)
    #expect(reaches(CGPoint(x: drawn.midX, y: drawn.minY - 7.5)))
    #expect(reaches(CGPoint(x: drawn.midX, y: drawn.maxY + 7.5)))
    let reach = CheinSwitchMetrics.overhang
    #expect(reach >= 8)
    #expect(!reaches(CGPoint(x: drawn.midX, y: drawn.minY - reach - 2)))
    #expect(!reaches(CGPoint(x: drawn.midX, y: drawn.maxY + reach + 2)))
}

@MainActor @Test func theSwitchStaysOnWhenThePageDisablesItInTheSetter() async throws {
    let model = SwitchModel()
    let (window, _) = hosted(SwitchProbe(model: model))
    let control = try #require(first(UISwitch.self, in: window))
    control.setOn(true, animated: false)
    try sendChange(control)
    try await settle()
    #expect(model.on == true)
    #expect(control.isOn == true)
    #expect(control.isEnabled == false)
}

@MainActor @Test func theSwitchGoesBackWhenTheSetterRefuses() async throws {
    let model = SwitchModel()
    model.refuses = true
    let (window, _) = hosted(SwitchProbe(model: model))
    let control = try #require(first(UISwitch.self, in: window))
    control.setOn(true, animated: false)
    try sendChange(control)
    try await settle()
    #expect(model.on == false)
    #expect(control.isOn == false)
}

/// The same row as `.toggleStyle(.chein)` draws it, with a clear rectangle of the drawn switch's size in place of the
/// switch: the height a row had before the larger target (LabeledContent's own spacing included).
private struct PlainSwitchRow: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        LabeledContent {
            Color.clear.frame(width: UISwitch().intrinsicContentSize.width, height: CheinSwitchMetrics.switchHeight)
        } label: {
            configuration.label
        }
    }
}

@MainActor @Test func theRowKeepsTheSwitchHeight() {
    // The larger target is taken back from the layout: a row is as tall as the same row with the drawn switch.
    let size = CGSize(width: 390, height: 1000)
    let (_, kit) = hosted(Toggle("Row", isOn: .constant(true)).toggleStyle(.chein).font(.footnote))
    let (_, plain) = hosted(Toggle("Row", isOn: .constant(true)).toggleStyle(PlainSwitchRow()).font(.footnote))
    let kitHeight = kit.sizeThatFits(in: size).height
    let plainHeight = plain.sizeThatFits(in: size).height
    #expect(abs(kitHeight - plainHeight) < 0.5)
}
#endif
