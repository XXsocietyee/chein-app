import SwiftUI

/// Mini parity: nickname openPop4/cancel4/confirm4; introduction openPop/cancel/confirm.
enum ProfileTextField: String, CaseIterable {
    case name, introduction, caseIntroduction, contactQR, preferences, casePictures
    var titleKey: String {
        switch self {
        case .caseIntroduction: return "profile.case.description"
        case .contactQR: return "profile.contactQR.title"
        case .preferences: return "profile.preferenceRemoval.title"
        case .casePictures: return "profile.caseRemoval.title"
        default: return "profile.edit.\(rawValue)"
        }
    }
    func value(in draft: ProfileEditDraft) -> String {
        switch self {
        case .name: return draft.name
        case .introduction: return draft.introduction
        case .caseIntroduction: return draft.caseIntroduction ?? ""
        case .contactQR: return "" // Contact QR uses the action-only editor; never expose a raw URL input.
        case .preferences: return "" // Selection actions use a dedicated editor, never free-form IDs.
        case .casePictures: return "" // Source-index removal has an action-only editor.
        }
    }
}

/// Captures the current editor, complete page draft and replacement snapshot.
/// It grants only a single local field-stage operation, never a network write.
struct ProfileTextFieldEdit: Identifiable {
    let id = UUID()
    let field: ProfileTextField
    let identity: ProfileReadIdentity
    let viewerRevision: UInt64?
    let generation: Int
    let modelRevision: Int
    let draftRevision: UInt64
    let snapshot: ProfileEditSnapshot
    let draft: ProfileEditDraft
    var originalText: String {
        field == .caseIntroduction ? (draft.caseIntroduction ?? snapshot.caseIntroduction ?? "") : field.value(in: draft)
    }
}

struct ProfileTextFieldEditor: View {
    let edit: ProfileTextFieldEdit
    let caseImageReader: (any RetainedPublicImageReading)?
    let nicknameReader: (any ProfileNicknameAvailabilityReading)?
    let cancel: () -> Void
    let confirm: (String) -> Void
    @Environment(\.locale) private var locale
    @State private var text: String
    init(edit: ProfileTextFieldEdit, caseImageReader: (any RetainedPublicImageReading)? = nil, nicknameReader: (any ProfileNicknameAvailabilityReading)? = nil, cancel: @escaping () -> Void, confirm: @escaping (String) -> Void) {
        self.edit = edit; self.caseImageReader = caseImageReader; self.cancel = cancel; self.confirm = confirm
        self.nicknameReader = nicknameReader
        _text = State(initialValue: edit.originalText)
    }

    private var fieldTitle: String {
        appLocalized(String.LocalizationValue(stringLiteral: edit.field.titleKey), locale: locale)
    }

    private var introductionPlaceholder: String {
        String(localized: LocalizedStringResource("profile.edit.introductionPlaceholder", locale: locale))
    }

    private var namePlaceholder: String {
        String(localized: LocalizedStringResource("profile.edit.namePlaceholder", locale: locale))
    }

    private func limitError(limit: Int) -> String? {
        guard ProfileFieldLimit.exceeds(text, limit: limit) else { return nil }
        return locale.language.languageCode?.identifier == "zh"
            ? "最多输入 \(limit) 字"
            : "Up to \(limit) characters"
    }

    private var applyDisabled: Bool {
        edit.field == .contactQR
            || (edit.field == .caseIntroduction && edit.snapshot.caseIntroduction == nil)
            || edit.field == .preferences
            || edit.field == .casePictures
            || ((edit.field == .name || edit.field == .introduction) && ProfileFieldLimit.exceeds(text))
            || (edit.field == .name && ProfileFieldLimit.exceeds(text, limit: ProfileFieldLimit.nicknameMaxUTF16))
    }

    @ViewBuilder
    private func noticeCard(_ key: LocalizedStringKey, identifier: String? = nil) -> some View {
        let content = Text(key)
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }

    @ViewBuilder
    private var fieldContent: some View {
        if edit.field == .contactQR {
            noticeCard("profile.contactQR.noUpload")
        } else if edit.field == .preferences {
            noticeCard("profile.preferenceRemoval.hint")
        } else if edit.field == .casePictures {
            noticeCard("profile.caseRemoval.hint")
        } else if edit.field == .name {
            CYRevolutField(
                label: fieldTitle,
                text: $text,
                placeholder: namePlaceholder,
                errorMessage: limitError(limit: ProfileFieldLimit.nicknameMaxUTF16),
                maxLength: ProfileFieldLimit.nicknameMaxUTF16
            )
            .textContentType(.nickname)
            .accessibilityIdentifier("profile.edit.name")
            ProfileNicknameSheetSection(edit: edit, text: $text, reader: nicknameReader)
                .id(nicknameReader?.sourceRevision)
        } else if edit.field == .introduction {
            CYRevolutTextArea(
                label: fieldTitle,
                text: $text,
                placeholder: introductionPlaceholder,
                errorMessage: limitError(limit: ProfileFieldLimit.maxUTF16),
                maxLength: ProfileFieldLimit.maxUTF16
            )
            .accessibilityIdentifier("profile.edit.introduction")
            // gerenziliao.wxml:105 paints the count, including 0, as N/140.
            ProfileFieldLimitCounter(text: text)
        } else if edit.field == .caseIntroduction, edit.snapshot.caseIntroduction == nil {
            noticeCard("profile.case.descriptionUnavailable", identifier: "profile.case.descriptionUnavailable")
        } else {
            CYRevolutTextArea(
                label: fieldTitle,
                text: $text
            )
            .accessibilityIdentifier("profile.edit.\(edit.field.rawValue)")
        }
    }

    @ViewBuilder
    private var casePortfolioContent: some View {
        if edit.draft.removesCasePictures {
            noticeCard("profile.caseRemoval.staged", identifier: "profile.caseRemoval.stagedInDescription")
        } else {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                ProfileCasePortfolioSection(
                    casePics: edit.draft.casePictureSubset.flatMap { $0.matches(source: edit.snapshot.casePics) ? $0.wireValue : nil } ?? edit.snapshot.casePics,
                    scope: edit.id,
                    reader: caseImageReader
                )
            }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                fieldContent
                Text("profile.fieldEdit.hint")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(.horizontal, CYDS.Space.x1)
                if edit.field == .caseIntroduction {
                    casePortfolioContent
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button {
                confirm(text)
            } label: {
                Text("profile.fieldEdit.apply")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .disabled(applyDisabled)
            .accessibilityIdentifier("profile.fieldEdit.apply")
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x3)
        }
        .appNavigationTitle(key: edit.field.titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.cancel", role: .cancel) { cancel() }
                    .accessibilityIdentifier("profile.fieldEdit.cancel")
            }
        }
    }
}

/// N/140 (N/24 for the nickname, A3-04), as the source field counter.
struct ProfileFieldLimitCounter: View {
    let text: String
    var limit: Int = ProfileFieldLimit.maxUTF16
    var body: some View {
        Text(verbatim: "\(ProfileFieldLimit.count(text))/\(limit)")
            .cyText(.meta, monospacedDigit: true)
            .foregroundStyle(ProfileFieldLimit.exceeds(text, limit: limit) ? CYColor.dangerText : CYColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityIdentifier("profile.edit.limit")
    }
}
