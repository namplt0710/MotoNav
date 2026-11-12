import MotoNavCore
import SwiftUI

/// Chọn một địa điểm (tìm kiếm hoặc từ chỗ đã lưu) để thêm làm điểm dừng hoặc đặt làm Nhà/Công ty.
struct PlacePickerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let title: String
    let onPick: (Place) -> Void
    @State private var search: SearchViewModel?
    @State private var resolving = false

    var body: some View {
        NavigationStack {
            List {
                if let search {
                    TextField("Tìm địa điểm", text: Bindable(search).query)
                        .autocorrectionDisabled()
                    if search.isActive {
                        ForEach(search.suggestions) { suggestion in
                            Button {
                                Task { await pick(suggestion, search) }
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(suggestion.mainText).bold()
                                    Text(suggestion.secondaryText).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .tint(.primary)
                        }
                    } else {
                        section("Yêu thích", model.favorites, "star.fill")
                        ForEach(model.categories) { c in section(c.name, Array(c.places.prefix(30)), c.symbol) }
                        section("Gần đây", model.recents, "clock")
                    }
                }
            }
            .overlay { if resolving { ProgressView() } }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Huỷ") { dismiss() } }
            }
            .task {
                if search == nil {
                    let location = model.location
                    search = SearchViewModel(client: model.placesClient, near: { location.lastFix?.coordinate })
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ name: String, _ places: [Place], _ icon: String) -> some View {
        if !places.isEmpty {
            Section(name) {
                ForEach(places) { place in
                    Button {
                        onPick(place)
                        dismiss()
                    } label: {
                        PlaceRow(place: place, icon: icon)
                    }
                    .tint(.primary)
                }
            }
        }
    }

    private func pick(_ suggestion: PlaceSuggestion, _ search: SearchViewModel) async {
        guard let client = model.placesClient else { return }
        resolving = true
        defer { resolving = false }
        if let place = try? await client.place(for: suggestion) {
            search.finishSession()
            onPick(place)
            dismiss()
        }
    }
}

struct AlongRouteView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind: NearbyKind = .gas
    @State private var results: [AlongRouteResult] = []
    @State private var loading = false
    @State private var error: String?
    @State private var adding: String?

    private static let kinds: [NearbyKind] = [.gas, .food, .cafe, .parking, .repair, .atm]

    var body: some View {
        NavigationStack {
            List {
                Picker("Loại", selection: $kind) {
                    ForEach(Self.kinds) { k in Label(k.title, systemImage: k.symbol).tag(k) }
                }
                .pickerStyle(.menu)
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if let error { Text(error).foregroundStyle(.secondary).font(.footnote) }
                ForEach(results) { r in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.place.name).bold()
                            Text("Còn \(NavFormatters.distance(r.ahead)) trên đường · lệch \(NavFormatters.distance(r.offset))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(adding == r.id ? "…" : "Ghé") {
                            Task { await add(r) }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(adding != nil)
                    }
                }
            }
            .navigationTitle("Tìm trên đường")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } }
            }
            .task(id: kind) { await load() }
        }
        .presentationDetents([.medium, .large])
    }

    private func load() async {
        guard let route = model.session.route else { return }
        loading = true
        error = nil
        results = []
        defer { loading = false }
        do {
            results = try await MapPlaces.alongRoute(kind, route: route, progress: model.session.snapshot?.progressMeters ?? 0)
            if results.isEmpty { error = "Không thấy \(kind.title.lowercased()) sát tuyến trong 8 km tới." }
        } catch {
            self.error = "Không tìm được, thử lại sau."
        }
    }

    private func add(_ r: AlongRouteResult) async {
        adding = r.id
        defer { adding = nil }
        do {
            try await model.addStopDuringNavigation(r.place)
            dismiss()
        } catch {
            self.error = "Không thêm được điểm dừng: \(error.localizedDescription)"
        }
    }
}
