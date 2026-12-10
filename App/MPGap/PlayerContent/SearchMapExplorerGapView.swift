import MapKit
import SwiftUI

/// `PC-A-5-1` / `PC-A-5-2` / `PC-A-5-3` / `PC-A-5-4` / `PC-A-5-5`:
/// Map-first search explorer (`pages/searchmap/index`) with floating search bar,
/// merchant category filter chips, `sort_type: 1` (`最近`), and bottom result sheet.
public struct SearchMapExplorerGapView: View {
    @Binding public var keyword: String
    public let categories: [SearchMapCategoryChip]
    @Binding public var selectedCategoryID: Int?
    public let places: [SearchMapPlaceItem]
    public let isLoading: Bool
    public let locationDenied: Bool

    @State private var selectedPlace: SearchMapPlaceItem?
    @State private var showAllResultsSheet = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var onSearch: () -> Void
    public var onOpenLocationSettings: () -> Void
    public var onOpenInMaps: (SearchMapPlaceItem) -> Void
    public var onSelectPlace: (SearchMapPlaceItem) -> Void

    public init(
        keyword: Binding<String>,
        categories: [SearchMapCategoryChip],
        selectedCategoryID: Binding<Int?>,
        places: [SearchMapPlaceItem],
        isLoading: Bool = false,
        locationDenied: Bool = false,
        onSearch: @escaping () -> Void = {},
        onOpenLocationSettings: @escaping () -> Void = {},
        onOpenInMaps: @escaping (SearchMapPlaceItem) -> Void = { _ in },
        onSelectPlace: @escaping (SearchMapPlaceItem) -> Void = { _ in }
    ) {
        self._keyword = keyword
        self.categories = categories
        self._selectedCategoryID = selectedCategoryID
        self.places = places
        self.isLoading = isLoading
        self.locationDenied = locationDenied
        self.onSearch = onSearch
        self.onOpenLocationSettings = onOpenLocationSettings
        self.onOpenInMaps = onOpenInMaps
        self.onSelectPlace = onSelectPlace
    }

    public var body: some View {
        Map {
            ForEach(places) { place in
                Annotation(
                    place.title,
                    coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
                ) {
                    Button {
                        selectedPlace = place
                    } label: {
                        // MP map marker art (`pages/searchmap/images/dsmapicon`).
                        MPAsset.MapMarker.pagesSearchmapImagesDSmapicon
                            .resizable()
                            .scaledToFit()
                            .frame(
                                width: selectedPlace?.id == place.id ? 34 : 28,
                                height: selectedPlace?.id == place.id ? 34 : 28
                            )
                            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: selectedPlace?.id)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .mapControls {
            MapCompass()
            MapScaleView()
        }
        .sensoryFeedback(.selection, trigger: selectedPlace?.id)
        .ignoresSafeArea(edges: .bottom)
        // Apple Maps pattern: the system search field in the navigation bar; submitting searches.
        .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("searchMap.placeholder"))
        .onSubmit(of: .search, onSearch)
        .toolbar {
            if !categories.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    // Merchant category filter as a system menu; choosing the active one clears it (MP chip toggle).
                    Menu {
                        ForEach(categories) { cat in
                            let active = selectedCategoryID == cat.id
                            Button {
                                selectedCategoryID = active ? nil : cat.id
                                onSearch()
                            } label: {
                                if active {
                                    Label { Text(verbatim: cat.name) } icon: { Image(systemName: "checkmark") }
                                } else {
                                    Text(verbatim: cat.name)
                                }
                            }
                        }
                    } label: {
                        Label("searchMap.filters", systemImage: selectedCategoryID == nil
                              ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                    .accessibilityValue(Text(verbatim: categories.first(where: { $0.id == selectedCategoryID })?.name ?? ""))
                }
            }
        }
        .safeAreaInset(edge: .top) {
            if locationDenied {
                let deniedLayout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1)) : AnyLayout(HStackLayout())
                deniedLayout {
                    Label("searchMap.locationDenied", systemImage: "location.slash")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }
                    Button(action: onOpenLocationSettings) {
                        Text("searchMap.openSettings")
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.link)
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1)
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                showAllResultsSheet = true
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    if isLoading {
                        ProgressView()
                            .tint(CYDS.Tone.text)
                    }
                    Image(systemName: "list.bullet")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    Text("searchMap.nearby.resultsNearest \(places.count)")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .monospacedDigit()
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x2)
            .accessibilityIdentifier("searchMap.gap.allResultsButton")
        }
        .sheet(item: $selectedPlace) { place in
            NavigationStack {
                List {
                    Section {
                        LabeledContent("searchMap.place.kind", value: place.kindLabel)
                        LabeledContent("searchMap.place.address", value: place.address)
                    }
                    .listRowBackground(CYDS.Tone.card)
                    Section {
                        Button("searchMap.place.openMaps") { onOpenInMaps(place) }
                            .foregroundStyle(CYDS.Tone.link)
                        Button("searchMap.place.viewDetail") { onSelectPlace(place) }
                            .foregroundStyle(CYDS.Tone.text)
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg)
                .navigationTitle(Text(verbatim: place.title))
                .navigationBarTitleDisplayMode(.inline)
                .cyTransparentEdgeNav()
            }
            .preferredColorScheme(.dark)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CYDS.Tone.bg)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .sheet(isPresented: $showAllResultsSheet) {
            NavigationStack {
                Group {
                    if places.isEmpty {
                        ContentUnavailableView("searchMap.emptyResults", systemImage: "magnifyingglass")
                    } else {
                        List(places) { place in
                            Button {
                                showAllResultsSheet = false
                                selectedPlace = place
                            } label: {
                                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                    Text(verbatim: place.title)
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                    Text(verbatim: place.address)
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text2)
                                }
                            }
                            .listRowBackground(CYDS.Tone.card)
                        }
                        .listStyle(.insetGrouped)
                        .scrollContentBackground(.hidden)
                    }
                }
                .background(CYDS.Tone.bg)
                .navigationTitle(Text("searchMap.allResults"))
                .navigationBarTitleDisplayMode(.inline)
                .cyTransparentEdgeNav()
            }
            .preferredColorScheme(.dark)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(CYDS.Tone.bg)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .preferredColorScheme(.dark)
        .cyPageTitle("searchMap.title")
    }
}
