import MotoNavCore
import SwiftUI

struct WatchCategoryView: View {
    @Environment(WatchModel.self) private var model
    let categoryID: UUID

    var body: some View {
        let category = model.categories.first { $0.id == categoryID }
        List {
            if let category {
                if category.places.isEmpty {
                    Text("Chưa có địa điểm")
                        .foregroundStyle(.secondary)
                }
                ForEach(category.places) { place in
                    NavigationLink(value: WatchScreen.preview(place)) {
                        WatchPlaceRow(place: place)
                    }
                }
            } else {
                Text("Danh mục đã bị xoá")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(category?.name ?? "Danh mục")
    }
}
