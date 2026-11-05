import MotoNavCore
import SwiftUI

struct WatchSearchView: View {
    @Environment(WatchModel.self) private var model
    @State private var query = ""
    @State private var results: [PlaceSuggestion] = []
    @State private var isLoading = false
    @State private var error: String?
    @State private var sessionToken = PlacesClient.newSessionToken()

    var body: some View {
        List {
            TextField("Nhập điểm đến", text: $query)
                .onSubmit { Task { await search() } }

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
            if let error {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            ForEach(results) { suggestion in
                Button {
                    Task { await choose(suggestion) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(suggestion.mainText)
                            .lineLimit(2)
                        HStack {
                            if !suggestion.secondaryText.isEmpty {
                                Text(suggestion.secondaryText)
                                    .lineLimit(1)
                            }
                            if let d = suggestion.distanceMeters {
                                Spacer()
                                Text(NavFormatters.distance(d))
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }
                .disabled(isLoading)
            }
        }
        .navigationTitle("Tìm kiếm")
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else { return }
        guard let client = model.placesClient else {
            error = GoogleAPIError.missingAPIKey.localizedDescription
            return
        }
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            results = try await client.autocomplete(text, near: model.location.lastFix?.coordinate, sessionToken: sessionToken)
            if results.isEmpty { error = "Không tìm thấy địa điểm phù hợp." }
        } catch {
            AppLog.api.error("Watch autocomplete lỗi: \(error.localizedDescription, privacy: .public)")
            self.error = error.localizedDescription
        }
    }

    private func choose(_ suggestion: PlaceSuggestion) async {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            let place = try await model.details(for: suggestion, sessionToken: sessionToken)
            sessionToken = PlacesClient.newSessionToken()
            model.path.append(.preview(place))
        } catch {
            self.error = error.localizedDescription
        }
    }
}
