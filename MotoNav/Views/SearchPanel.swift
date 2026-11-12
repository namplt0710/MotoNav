import MotoNavCore
import SwiftUI

struct SearchPanel: View {
    @Environment(AppModel.self) private var model
    @State private var search: SearchViewModel?
    @State private var savingPlace: Place?
    @State private var openCategory: PlaceCategory?
    @State private var creatingCategory = false
    @State private var importing = false

    var body: some View {
        VStack(spacing: 0) {
            if let search {
                SearchField(search: search)
                    .padding([.horizontal, .top])
                    .padding(.bottom, 8)
                content(search)
            }
        }
        .task {
            if search == nil {
                let location = model.location
                search = SearchViewModel(client: model.placesClient, near: { location.lastFix?.coordinate })
            }
        }
    }

    @ViewBuilder
    private func content(_ search: SearchViewModel) -> some View {
        List {
            if let error = model.routeError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if search.isActive {
                if let error = search.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(search.suggestions) { suggestion in
                    Button {
                        Task { await model.choose(suggestion, search: search) }
                    } label: {
                        SuggestionRow(suggestion: suggestion)
                    }
                    .tint(.primary)
                }
            } else {
                ParkingSection()
                if model.parking == nil {
                    Section {
                        Button("Lưu chỗ gửi xe ở đây", systemImage: "parkingsign.circle") {
                            Task { await model.saveParkingHere() }
                        }
                    }
                }
                if let watchRoute = model.watchRoute {
                    Section("Tuyến từ đồng hồ") {
                        Button {
                            model.startWatchRoute()
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(watchRoute.destination.name).bold()
                                    Text(NavFormatters.routeSummary(watchRoute))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "applewatch")
                            }
                        }
                        .tint(.primary)
                        Button("Dừng chuyến đi trên đồng hồ", systemImage: "stop.circle", role: .destructive) {
                            model.stopWatchRoute()
                        }
                    }
                }
                NearbySection()
                placeSection("Yêu thích", places: model.favorites, icon: "star.fill", empty: "Vuốt trái trên một địa điểm để thêm vào Yêu thích.")
                categorySection
                placeSection("Gần đây", places: model.recents, icon: "clock", empty: "Chưa có địa điểm nào. Bạn cũng có thể giữ lâu trên bản đồ để chọn điểm đến.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
        .sheet(item: $savingPlace) { place in
            SaveToCategoryView(place: place)
        }
        .sheet(item: $openCategory) { category in
            CategoryDetailView(categoryID: category.id)
        }
        .sheet(isPresented: $creatingCategory) {
            CategoryEditorView(category: nil)
        }
        .sheet(isPresented: $importing) {
            NavigationStack {
                GoogleImportView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Xong") { importing = false }
                        }
                    }
            }
        }
    }

    private var categorySection: some View {
        Section("Danh mục") {
            ForEach(model.categories) { category in
                Button {
                    openCategory = category
                } label: {
                    CategoryRow(category: category)
                }
                .tint(.primary)
            }
            Button("Danh mục mới", systemImage: "plus") { creatingCategory = true }
            Button("Nhập từ Google Maps", systemImage: "square.and.arrow.down") { importing = true }
        }
    }

    @ViewBuilder
    private func placeSection(_ title: String, places: [Place], icon: String, empty: String) -> some View {
        Section(title) {
            if places.isEmpty {
                Text(empty)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(places) { place in
                Button {
                    Task { await model.choose(place) }
                } label: {
                    PlaceRow(place: place, icon: icon)
                }
                .tint(.primary)
                .swipeActions(edge: .leading) {
                    Button("Lưu", systemImage: "bookmark") { savingPlace = place }
                        .tint(.blue)
                }
                .swipeActions(edge: .trailing) {
                    let favorite = model.isFavorite(place)
                    Button(favorite ? "Bỏ thích" : "Yêu thích", systemImage: favorite ? "star.slash" : "star") {
                        Task { await model.toggleFavorite(place) }
                    }
                    .tint(.yellow)
                }
            }
        }
    }
}

private struct SearchField: View {
    @Bindable var search: SearchViewModel

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Tìm điểm đến", text: $search.query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if search.isSearching {
                ProgressView()
            } else if !search.query.isEmpty {
                Button("Xoá", systemImage: "xmark.circle.fill") { search.query = "" }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }
}

private struct SuggestionRow: View {
    let suggestion: PlaceSuggestion

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.mainText).bold()
                if !suggestion.secondaryText.isEmpty {
                    Text(suggestion.secondaryText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let d = suggestion.distanceMeters {
                Text(NavFormatters.distance(d))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct PlaceRow: View {
    let place: Place
    let icon: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).bold()
                if !place.address.isEmpty {
                    Text(place.address)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(icon == "star.fill" ? .yellow : .secondary)
        }
    }
}
