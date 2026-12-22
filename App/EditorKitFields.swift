import SwiftUI

// Design hand-off r1 · Editor/Field, Editor/PopUp, Editor/Switch Row, Editor/Row, Editor/Option Row,
// Editor/Stepper and Editor/Number Row (CF-10, CF-14, CF-26, CF-27, CF-28, CF-34, CF-47, CF-74).

/// `Editor/Field` Kind.
enum EditorFieldKind: Equatable, Sendable {
    case line
    case area
}

/// Label above a field: label, red `*` when required, live counter at the trailing end.
struct EditorFieldLabel: View {
    let label: Text
    var required: Bool = false
    var counter: EditorCounter? = nil
    @Environment(\.cyPalette) private var palette
    var body: some View {
        HStack(spacing: 2) {
            label.cyText(.bodyMedium).foregroundStyle(palette.textSecondary)
            if required {
                Text(verbatim: "*").cyText(.bodyMedium).foregroundStyle(palette.danger).accessibilityHidden(true)
            }
            Spacer(minLength: CYSpacing.sm)
            if let counter {
                Text(verbatim: counter.text)
                    .cyText(.meta, monospacedDigit: true)
                    .foregroundStyle(counter.isAtLimit ? palette.danger : palette.textTertiary)
                    .contentTransition(.numericText())
                    .accessibilityHidden(true)
            }
        }
    }
}

/// One slot under each field: hint or error, never both (CF-10, ref 17). Error text sits on the
/// card surface, never on a pink fill (CF-66).
struct EditorFieldFootnote: View {
    var help: Text? = nil
    var error: Text? = nil
    @Environment(\.cyPalette) private var palette
    var body: some View {
        if let error {
            Label { error } icon: { Image(systemName: "exclamationmark.circle.fill") }
                .font(.footnote)
                .foregroundStyle(palette.danger)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
        } else if let help {
            help.cyText(.meta).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// `Editor/Field` Kind=Number: short, right-aligned, unit as suffix, number pad (CF-47).
struct EditorNumberField: View {
    @Binding var value: Int?
    var unit: EditorUnit? = nil
    var surface: EditorKitSurface = .onCard
    var isInvalid: Bool = false
    var accessibilityLabel: Text? = nil
    var accessibilityID: String? = nil

    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(spacing: CYSpacing.s1_5) {
            TextField(text: digits) { accessibilityLabel ?? Text(verbatim: "") }
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .cyText(.numericBody)
                .foregroundStyle(palette.textPrimary)
                .modifier(EditorOptionalIdentifier(identifier: accessibilityID))
            if let unit {
                EditorKitText.text(unit.key).cyText(.body).foregroundStyle(palette.textTertiary)
            }
        }
        .padding(.horizontal, EditorKitMetric.fieldPaddingX)
        .frame(minWidth: EditorKitMetric.numberFieldWidth, minHeight: EditorKitMetric.fieldHeight)
        .fixedSize(horizontal: true, vertical: false)
        .background(RoundedRectangle(cornerRadius: EditorKitMetric.fieldRadius, style: .continuous).fill(surface.fieldFill(palette)))
        .overlay(
            RoundedRectangle(cornerRadius: EditorKitMetric.fieldRadius, style: .continuous)
                .strokeBorder(isInvalid ? palette.danger : Color.clear, lineWidth: isInvalid ? EditorKitMetric.selectedBorder : 0)
        )
    }

    /// Digits only; an empty field is `nil` (unknown), never a magic 0.
    private var digits: Binding<String> {
        Binding(
            get: { value.map(String.init) ?? "" },
            set: { text in
                let filtered = String(text.filter(\.isASCII).filter(\.isNumber).prefix(9))
                value = filtered.isEmpty ? nil : Int(filtered)
            }
        )
    }
}

/// `Editor/Number Row`: label left, a number field with a unit suffix right, or a native stepper for
/// ranges up to 20 (CF-47). The range appears only as error text.
struct EditorNumberRow: View {
    let label: Text
    @Binding var value: Int?
    var unit: EditorUnit? = nil
    var range: ClosedRange<Int>? = nil
    var useStepper: Bool = false
    var surface: EditorKitSurface = .onCard
    var rangeError: Text? = nil
    var accessibilityID: String? = nil

    @Environment(\.cyPalette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isOutOfRange: Bool {
        guard let range else { return false }
        return EditorNumber.isOutOfRange(value, range)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                : AnyLayout(HStackLayout(spacing: CYSpacing.md))
            layout {
                label.cyText(.body).foregroundStyle(palette.textPrimary).fixedSize(horizontal: false, vertical: true)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.sm) }
                if useStepper, let range {
                    EditorStepper(value: Binding(get: { value ?? range.lowerBound }, set: { value = $0 }), range: range, unit: unit, fieldLabel: label)
                } else {
                    EditorNumberField(value: $value, unit: unit, surface: surface, isInvalid: isOutOfRange,
                                      accessibilityLabel: label, accessibilityID: accessibilityID)
                }
            }
            .frame(minHeight: EditorKitMetric.switchRowMinHeight)
            if isOutOfRange { EditorFieldFootnote(error: rangeError) }
        }
    }
}

/// `Editor/Stepper`: native stepper with the value shown between label and control (CF-15, ref 7).
struct EditorStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var unit: EditorUnit? = nil
    /// The host row's field name, so VoiceOver reads "Max tries, 3 times" instead of the number alone.
    var fieldLabel: Text? = nil
    @Environment(\.cyPalette) private var palette
    private var spokenValue: Text {
        if let unit { return Text(verbatim: "\(value) ") + EditorKitText.text(unit.key) }
        return Text(verbatim: String(value))
    }
    var body: some View {
        HStack(spacing: CYSpacing.sm) {
            HStack(spacing: 2) {
                Text(verbatim: String(value))
                    .cyText(.cardTitle, monospacedDigit: true)
                    .contentTransition(.numericText())
                if let unit { EditorKitText.text(unit.key).cyText(.body).foregroundStyle(palette.textTertiary) }
            }
            Stepper(value: $value, in: range) { Text(verbatim: String(value)) }
                .labelsHidden()
        }
        .accessibilityElement(children: .combine)
        .modifier(EditorStepperFieldLabel(label: fieldLabel, value: spokenValue))
    }
}

/// Names the combined stepper after its field when the host row passes one; otherwise the combined children stay as they are.
private struct EditorStepperFieldLabel: ViewModifier {
    let label: Text?
    let value: Text
    @ViewBuilder func body(content: Content) -> some View {
        if let label {
            content.accessibilityLabel(label).accessibilityValue(value)
        } else {
            content
        }
    }
}

/// `Editor/Switch Row`: label, optional one-line footnote saying what "on" does, native 51 × 31 switch (CF-14, CF-37).
struct EditorSwitchRow: View {
    let label: Text
    @Binding var isOn: Bool
    var footnote: Text? = nil
    var accessibilityID: String? = nil
    @Environment(\.cyPalette) private var palette
    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                label.cyText(.body).foregroundStyle(palette.textPrimary).fixedSize(horizontal: false, vertical: true)
                if let footnote {
                    footnote.cyText(.meta).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(minHeight: EditorKitMetric.switchRowMinHeight)
        .modifier(EditorOptionalIdentifier(identifier: accessibilityID))
    }
}

/// `Editor/Row` accessory.
enum EditorRowAccessory: Sendable {
    case chevron
    case popUp
    case none
}

private struct EditorOptionalSelectedBorder: ViewModifier {
    let active: Bool
    let isSelected: Bool
    func body(content: Content) -> some View {
        if active { content.editorSelectedBorder(isSelected) } else { content }
    }
}

/// Applies an accessibility identifier only when one is given.
struct EditorOptionalIdentifier: ViewModifier {
    let identifier: String?
    func body(content: Content) -> some View {
        if let identifier { content.accessibilityIdentifier(identifier) } else { content }
    }
}

