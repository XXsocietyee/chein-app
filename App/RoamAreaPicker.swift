import SwiftUI

/// Empty-by-default manual search-center entry. The callback is the only output. The root owns
/// the in-memory selection and decides when its configured reader uses it. No persistence/network.
@MainActor
struct RoamAreaPicker: View {
    let onSelect: (RoamSearchArea) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var name = ""
    private var selectedArea: RoamSearchArea? {
        try? RoamSearchArea.manual(latitude: latitude, longitude: longitude, label: name)
    }
    private var latitudeIsInvalid: Bool {
        guard !latitude.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard let value = Double(latitude.trimmingCharacters(in: .whitespacesAndNewlines)),
              value.isFinite, (-90...90).contains(value) else { return true }
        return false
    }
    private var longitudeIsInvalid: Bool {
        guard !longitude.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard let value = Double(longitude.trimmingCharacters(in: .whitespacesAndNewlines)),
              value.isFinite, (-180...180).contains(value) else { return true }
        return false
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.section) {
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            Text("roam.area.explanation")
                            Text("roam.area.searchDisclosure").foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        Text("roam.area.coordinates").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                        CYGroupedCard {
                            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                                VStack(alignment: .leading, spacing: 6) {
                                    // UI tests type into `app.textFields["roam.area.latitude.input"]`, so this stays a bare TextField
                                    // (CYField wraps its input in an accessibility container) with the Liquid fill style.
                                    Text("roam.area.latitude").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                                    TextField("roam.area.latitude", text: $latitude)
                                        .playLiquidField()
                                        .keyboardType(.numbersAndPunctuation)
                                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                                        .accessibilityIdentifier("roam.area.latitude.input")
                                    Text("roam.area.latitudeHint").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                    if latitudeIsInvalid {
                                        Label("roam.area.invalidLatitude", systemImage: "exclamationmark.circle")
                                            .cyText(.meta).foregroundStyle(CYColor.dangerText)
                                            .accessibilityIdentifier("roam.area.latitude.error")
                                    }
                                }
                                VStack(alignment: .leading, spacing: 6) {
                                    // UI tests type into `app.textFields["roam.area.longitude.input"]`, so this stays a bare TextField
                                    // (CYField wraps its input in an accessibility container) with the Liquid fill style.
                                    Text("roam.area.longitude").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                                    TextField("roam.area.longitude", text: $longitude)
                                        .playLiquidField()
                                        .keyboardType(.numbersAndPunctuation)
                                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                                        .accessibilityIdentifier("roam.area.longitude.input")
                                    Text("roam.area.longitudeHint").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                    if longitudeIsInvalid {
                                        Label("roam.area.invalidLongitude", systemImage: "exclamationmark.circle")
                                            .cyText(.meta).foregroundStyle(CYColor.dangerText)
                                            .accessibilityIdentifier("roam.area.longitude.error")
                                    }
                                }
                                // UI tests type into `app.textFields["roam.area.name.input"]`: bare TextField, Liquid fill style.
                                Text("roam.area.name").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                                TextField("roam.area.name", text: $name)
                                    .playLiquidField()
                                    .accessibilityIdentifier("roam.area.name.input")
                            }
                        }
                        Text("roam.area.coordinateSystem").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyLiquidCanvas()
            .appNavigationTitle("roam.area.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("roam.area.cancel") { dismiss() }
                        .accessibilityIdentifier("roam.area.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("roam.area.select") {
                        guard let area = selectedArea else { return }
                        onSelect(area)
                        dismiss()
                    }
                    .disabled(selectedArea == nil)
                    .accessibilityIdentifier("roam.area.select")
                }
            }
        }
        .accessibilityIdentifier("roam.area.picker")
    }
}
