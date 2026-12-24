import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

extension PhoneCountryCode {
    /// US launch r1, one-app: the picker default on every phone entry follows the per-user market
    /// (`RegionalLaunchConfiguration.storefrontMarket`: account region → last sign-in country code → device
    /// region → build market). CN starts on +86 as before; US starts on +1.
    static var launchDefault: PhoneCountryCode {
        .default(marketCode: RegionalLaunchConfiguration.storefrontMarket?.rawValue)
    }
}

/// Native audit 1224 #5: inside a sheet the country list is pushed in that sheet's own `NavigationStack`, never a
/// second sheet. The field hands this to its host, which owns the always-drawn `navigationDestination`.
/// ui-3 review 12-24: Hashable by `id`, so `navigationDestination(item:)` hands the page its own value while it slides
/// away, whatever the host's optional is by then.
struct PhoneCountryPushRequest: Identifiable, Hashable {
    let id = UUID()
    let selected: PhoneCountryCode
    let onPick: (PhoneCountryCode) -> Void

    static func == (lhs: PhoneCountryPushRequest, rhs: PhoneCountryPushRequest) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The country list as a pushed page (system back, search in the bar): the same rows as `CYRevolutPickerSheet`.
struct PhoneCountryPickPage: View {
    let request: PhoneCountryPushRequest
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var query = ""
    @State private var pickTick = 0

    private var options: [CYRevolutPickerOption<PhoneCountryCode>] {
        PhoneCountryCode.allCases.map { option in
            CYRevolutPickerOption(
                id: option,
                title: "\(option.flag) \(appLocalized(String.LocalizationValue(stringLiteral: option.nameKey), locale: locale))",
                trailing: option.dialCode
            )
        }
    }

    private var filtered: [CYRevolutPickerOption<PhoneCountryCode>] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return options }
        return options.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || ($0.trailing?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    var body: some View {
        ScrollView {
            if filtered.isEmpty {
                CYSearchPromptRow("liquid.search.noResults")
            } else {
                CYGroupedCard {
                    LazyVStack(spacing: 0) {
                        ForEach(filtered) { option in
                            CYGroupedRow(
                                verbatim: option.title,
                                value: option.trailing.flatMap { $0.isEmpty ? nil : Text(verbatim: $0) },
                                chevron: false,
                                isSelected: option.id == request.selected
                            ) {
                                pickTick += 1
                                request.onPick(option.id)
                                dismiss()
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        .cyLiquidCanvas()
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text(verbatim: appLocalized("auth.phone.countryCode", locale: locale)))
        .appNavigationTitle(key: "auth.phone.countryCode")
        .navigationBarTitleDisplayMode(.inline)
        .cyHaptic(.selection, trigger: pickTick)
        .accessibilityIdentifier("phone.countryCode.page")
    }
}

/// US launch r1: +86 / +1 phone entry for forms that keep the server string in their draft (activity
/// registration, profile participants). `wire` carries the server value: China the bare digits it always
/// sent, the US E.164 `+1XXXXXXXXXX`. The field shows the US number grouped as `(555) 123-4567`.
struct PhoneCountryField<Field: Hashable>: View {
    private let titleKey: LocalizedStringKey
    @Binding private var wire: String
    private let prompt: Text?
    private let identifier: String
    private let focus: FocusState<Field?>.Binding
    private let focusValue: Field
    private let errorMessage: String?
    private let helper: String?
    /// #5: set by a host inside a sheet (the participant form) to push the list; nil keeps today's own sheet.
    private let pushCountry: ((PhoneCountryPushRequest) -> Void)?
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var country: PhoneCountryCode
    @State private var text: String
    @State private var showingCountryPicker = false

    init(_ titleKey: LocalizedStringKey, wire: Binding<String>, prompt: Text? = nil, identifier: String,
         focus: FocusState<Field?>.Binding, equals focusValue: Field,
         errorMessage: String? = nil, helper: String? = nil,
         pushCountry: ((PhoneCountryPushRequest) -> Void)? = nil) {
        self.titleKey = titleKey
        _wire = wire
        self.prompt = prompt
        self.identifier = identifier
        self.focus = focus
        self.focusValue = focusValue
        self.errorMessage = errorMessage
        self.helper = helper
        self.pushCountry = pushCountry
        let stored = PhoneCountryCode.split(wire: wire.wrappedValue)
        let start = wire.wrappedValue.isEmpty ? PhoneCountryCode.launchDefault : stored.country
        _country = State(initialValue: start)
        // A stored China value is shown as it came (a masked value is never rebuilt); the US is grouped.
        _text = State(initialValue: start == .china ? stored.national : start.fieldText(stored.national))
    }

    private var isFocused: Bool { focus.wrappedValue == focusValue }
    private var hasError: Bool {
        if let errorMessage, !errorMessage.isEmpty { return true }
        return false
    }
    private var fieldFill: Color {
        if hasError { return CYDS.Tone.danger.opacity(0.20) }
        return isFocused ? CYDS.Tone.raised : CYDS.Tone.card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(spacing: CYDS.Space.x2) {
                countryButton
                phoneCapsule
            }
            if let errorMessage, !errorMessage.isEmpty {
                Label {
                    Text(verbatim: errorMessage)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                        .accessibilityHidden(true)
                }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.danger)
                .padding(.horizontal, CYDS.Space.x1)
            } else if let helper, !helper.isEmpty {
                Text(verbatim: helper)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(.horizontal, CYDS.Space.x1)
            }
        }
        .sheet(isPresented: $showingCountryPicker) {
            CYRevolutPickerSheet(
                searchPrompt: appLocalized("auth.phone.countryCode", locale: locale),
                options: PhoneCountryCode.allCases.map { option in
                    CYRevolutPickerOption(
                        id: option,
                        title: "\(option.flag) \(appLocalized(String.LocalizationValue(stringLiteral: option.nameKey), locale: locale))",
                        trailing: option.dialCode
                    )
                },
                selectedID: country
            ) { picked in
                country = picked.id
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: text) { _, value in
            let formatted = country.fieldText(value)
            if formatted != value { text = formatted }
            publish(formatted)
        }
        .onChange(of: country) { _, picked in
            let formatted = picked.fieldText(text)
            if formatted != text { text = formatted }
            publish(formatted)
        }
        .onChange(of: wire) { _, value in
            // A saved participant picked elsewhere replaces the draft; mirror it without echoing back.
            guard value != country.draftWire(text) else { return }
            let stored = PhoneCountryCode.split(wire: value)
            if !value.isEmpty { country = stored.country }
            text = stored.country == .china ? stored.national : stored.country.fieldText(stored.national)
        }
    }

    private var phoneCapsule: some View {
        HStack(spacing: CYDS.Space.x2) {
            VStack(alignment: .leading, spacing: 2) {
                if isFocused || !text.isEmpty {
                    Text(titleKey)
                        .cyText(.caption)
                        .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
                        .transition(.opacity)
                }
                TextField(titleKey, text: $text, prompt: prompt)
                    .cyText(.body)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused(focus, equals: focusValue)
                    .accessibilityIdentifier(identifier)
            }
            if isFocused && !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text3)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.plain)
                // Native audit 1224 #19: it clears the number, so VoiceOver says 清除 / Clear, not 关闭.
                .accessibilityLabel(Text("liquid.field.clear"))
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .frame(minHeight: 58)
        .background(fieldFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isFocused)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
    }

    private func publish(_ formatted: String) {
        let next = country.draftWire(formatted)
        if next != wire { wire = next }
    }

    private var countryButton: some View {
        Button {
            if let pushCountry {
                pushCountry(PhoneCountryPushRequest(selected: country, onPick: { picked in country = picked }))
            } else {
                showingCountryPicker = true
            }
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Text(verbatim: country.flag)
                    .cyText(.body)
                Text(verbatim: country.dialCode)
                    .cyText(.body)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
                Image(systemName: "chevron.down")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: 58)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .fixedSize()
        }
        .buttonStyle(CYListRowButtonStyle())
        .accessibilityLabel(Text("auth.phone.countryCode"))
        .accessibilityValue(Text(LocalizedStringKey(country.nameKey)) + Text(verbatim: " " + country.dialCode))
        .accessibilityIdentifier(identifier + ".countryCode")
    }
}
