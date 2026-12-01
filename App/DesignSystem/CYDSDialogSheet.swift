import SwiftUI

// G11 design system: confirmations and action lists are bottom sheets (MP `cy-sheet` / `cy-option-sheet`),
// never a system alert or confirmation dialog.
//
// `cyDialogSheet` takes the arguments of `.confirmationDialog` and `.alert`, so a screen moves over by changing
// the modifier name. The title and message sit in the sheet body; the buttons are pinned at the bottom in the
// order the screen wrote them. A button's kind comes from its role: destructive is red, cancel is the quiet
// secondary, any other is the primary. A tap runs the button's action and closes the sheet, as the system
// dialog did. Swiping the sheet down closes it without an action.

/// The style of the buttons inside a dialog sheet.
struct CYDSDialogButtonStyle: PrimitiveButtonStyle {
    let close: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        let kind = Self.kind(for: configuration.role)
        return Button {
            configuration.trigger()
            close()
        } label: {
            configuration.label
        }
        .buttonStyle(CYDSButtonStyle(kind: kind, size: .l))
    }

    static func kind(for role: ButtonRole?) -> CYButtonVariant {
        if role == .destructive {
            return .destructive
        }
        if role == .cancel {
            return .secondary
        }
        return .primary
    }
}

/// The content of a dialog sheet: title, message, pinned buttons.
struct CYDSDialogSheet<Actions: View, Message: View>: View {
    let title: Text
    let close: () -> Void
    let actions: Actions
    let message: Message

    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let surface = CYDSSurface(look: look)
        return CYSheet(onClose: close) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                title
                    .cyText(CYDS.TypeRole.sheetTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                message
                    .cyText(CYDS.TypeRole.body)
                    .foregroundStyle(surface.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                actions
            }
            .buttonStyle(CYDSDialogButtonStyle(close: close))
        }
        // One container for UI tests and VoiceOver: its label is the title, as the system dialog's was.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(CYDSDialogSheetID.container)
    }
}

enum CYDSDialogSheetID {
    static let container = "cy.dialogSheet"
}

/// Builds the `presenting:` closures only while the data exists.
struct CYDSDialogPresenting<Value, Built: View>: View {
    let value: Value?
    let build: (Value) -> Built

    var body: some View {
        if let value {
            build(value)
        }
    }
}

private struct CYDSDialogSheetModifier<Actions: View, Message: View>: ViewModifier {
    let title: Text
    @Binding var isPresented: Bool
    let actions: () -> Actions
    let message: () -> Message

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) {
            CYDSDialogSheet(
                title: title,
                close: { isPresented = false },
                actions: actions(),
                message: message()
            )
        }
    }
}

// MARK: - Text title

extension View {
    /// `.confirmationDialog` / `.alert` as a design-system bottom sheet.
    func cyDialogSheet<A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: actions, message: message))
    }

    func cyDialogSheet<A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        let none: () -> EmptyView = { EmptyView() }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: actions, message: none))
    }

    func cyDialogSheet<T, A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        let builtActions: () -> CYDSDialogPresenting<T, A> = { CYDSDialogPresenting(value: data, build: actions) }
        let builtMessage: () -> CYDSDialogPresenting<T, M> = { CYDSDialogPresenting(value: data, build: message) }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: builtActions, message: builtMessage))
    }

    func cyDialogSheet<T, A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        let builtActions: () -> CYDSDialogPresenting<T, A> = { CYDSDialogPresenting(value: data, build: actions) }
        let none: () -> EmptyView = { EmptyView() }
        return modifier(CYDSDialogSheetModifier(title: title, isPresented: isPresented, actions: builtActions, message: none))
    }
}

// MARK: - Localized key title

extension View {
    func cyDialogSheet<A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    func cyDialogSheet<A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, actions: actions)
    }

    func cyDialogSheet<T, A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    func cyDialogSheet<T, A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        cyDialogSheet(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions)
    }
}

// MARK: - Resolved string title

extension View {
    func cyDialogSheet<S: StringProtocol, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A,
        @ViewBuilder message: @escaping () -> M
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, actions: actions, message: message)
    }

    func cyDialogSheet<S: StringProtocol, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: @escaping () -> A
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, actions: actions)
    }

    func cyDialogSheet<S: StringProtocol, T, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A,
        @ViewBuilder message: @escaping (T) -> M
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    func cyDialogSheet<S: StringProtocol, T, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: @escaping (T) -> A
    ) -> some View {
        cyDialogSheet(Text(verbatim: String(title)), isPresented: isPresented, presenting: data, actions: actions)
    }
}
