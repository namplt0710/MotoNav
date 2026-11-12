import MotoNavCore
import SwiftUI

struct NearbySection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(NearbyKind.allCases) { kind in
                        let selected = model.nearbyKind == kind
                        Button {
                            if selected { model.clearNearby() } else { Task { await model.showNearby(kind) } }
                        } label: {
                            Label(kind.title, systemImage: kind.symbol)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selected ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.quaternary), in: .capsule)
                                .foregroundStyle(selected ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))

            if model.nearbyLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let error = model.nearbyError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(model.nearbyResults) { result in
                Button {
                    Task { await model.choose(result.place) }
                } label: {
                    HStack {
                        PlaceRow(place: result.place, icon: model.nearbyKind?.symbol ?? "mappin")
                        Spacer()
                        Text(NavFormatters.distance(result.distance))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(.primary)
            }
        } header: {
            Text("Quanh đây")
        } footer: {
            if model.nearbyKind != nil {
                Text("Dữ liệu địa điểm từ Apple Maps.")
            }
        }
    }
}
