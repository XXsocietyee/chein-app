import SwiftUI

/// A fresh read projection only; never a creation receipt or available quota.
struct ClubCreateCurrentRecordSection: View {
    let countText: String
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            LabeledContent {
                Text(verbatim: countText)
            } label: {
                Text(verbatim: clubR1("create.currentRecord.label", locale))
            }
            Text(verbatim: clubR1("create.currentRecord.note", locale))
                .cyText(.bodyCompact).foregroundStyle(.secondary)
        }.accessibilityIdentifier("club.ops.create.currentRecordCount")
    }
}
