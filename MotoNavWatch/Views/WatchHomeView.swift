import MotoNavCore
import SwiftUI

struct WatchHomeView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            List {
                if !model.hasAPIKey {
                    Label("Thiếu Stadia Maps API key", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.footnote)
                }
                if let route = model.pendingRoute {
                    Button {
                        model.startNavigation(route)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Tuyến từ iPhone", systemImage: "iphone")
                                .font(.caption)
                                .foregroundStyle(.green)
                            Text(route.destination.name)
                                .font(.headline)
                                .lineLimit(2)
                            Text(NavFormatters.distance(route.distanceMeters))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                NavigationLink(value: WatchScreen.search) {
                    Label("Tìm kiếm", systemImage: "magnifyingglass")
                }

                if let home = model.settings.home {
                    NavigationLink(value: WatchScreen.preview(home)) {
                        Label("Về nhà", systemImage: "house.fill")
                    }
                }
                if let work = model.settings.work {
                    NavigationLink(value: WatchScreen.preview(work)) {
                        Label("Đi làm", systemImage: "briefcase.fill")
                    }
                }

                if !model.favorites.isEmpty {
                    Section("Yêu thích") {
                        ForEach(model.favorites) { place in
                            NavigationLink(value: WatchScreen.preview(place)) {
                                WatchPlaceRow(place: place)
                            }
                        }
                    }
                }

                if !model.categories.isEmpty {
                    Section("Danh mục") {
                        ForEach(model.categories) { category in
                            NavigationLink(value: WatchScreen.category(category.id)) {
                                HStack {
                                    CategoryIcon(category: category, size: 24)
                                    Text(category.name).lineLimit(2)
                                    Spacer()
                                    Text("\(category.places.count)")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if !model.recents.isEmpty {
                    Section("Gần đây") {
                        ForEach(model.recents) { place in
                            NavigationLink(value: WatchScreen.preview(place)) {
                                WatchPlaceRow(place: place)
                            }
                        }
                    }
                }
            }
            .navigationTitle("MotoNav")
            .navigationDestination(for: WatchScreen.self) { screen in
                switch screen {
                case .search: WatchSearchView()
                case .preview(let place): WatchRoutePreviewView(place: place)
                case .category(let id): WatchCategoryView(categoryID: id)
                }
            }
        }
        .fullScreenCover(isPresented: $model.isNavigationPresented) {
            WatchNavigationView()
        }
        .alert("MotoNav", isPresented: Binding(get: { model.quickError != nil }, set: { if !$0 { model.quickError = nil } })) {
            Button("OK") { model.quickError = nil }
        } message: {
            Text(model.quickError ?? "")
        }
    }
}

struct WatchPlaceRow: View {
    let place: Place

    var body: some View {
        VStack(alignment: .leading) {
            Text(place.name)
                .lineLimit(2)
            if !place.address.isEmpty {
                Text(place.address)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}
