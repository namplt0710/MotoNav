import Foundation
import MotoNavCore
import Observation

@Observable
final class SearchViewModel {
    var query = "" {
        didSet { if query != oldValue { scheduleSearch() } }
    }
    private(set) var suggestions: [PlaceSuggestion] = []
    private(set) var isSearching = false
    private(set) var error: String?
    private(set) var sessionToken = PlacesClient.newSessionToken()

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let client: PlacesClient?
    @ObservationIgnored private let near: () -> Coordinate?

    static let debounce: Duration = .milliseconds(350)
    static let minLength = 2

    init(client: PlacesClient?, near: @escaping () -> Coordinate?) {
        self.client = client
        self.near = near
    }

    var isActive: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private func scheduleSearch() {
        task?.cancel()
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count >= Self.minLength else {
            suggestions = []
            isSearching = false
            error = nil
            return
        }
        guard let client else {
            error = GoogleAPIError.missingAPIKey.localizedDescription
            return
        }
        task = Task { [weak self] in
            try? await Task.sleep(for: Self.debounce)
            guard let self, !Task.isCancelled else { return }
            isSearching = true
            defer { isSearching = false }
            do {
                let result = try await client.autocomplete(text, near: near(), sessionToken: sessionToken)
                guard !Task.isCancelled else { return }
                suggestions = result
                error = result.isEmpty ? "Không tìm thấy địa điểm phù hợp." : nil
            } catch {
                guard !Task.isCancelled else { return }
                AppLog.api.error("Autocomplete lỗi: \(error.localizedDescription, privacy: .public)")
                self.error = error.localizedDescription
            }
        }
    }

    func finishSession() {
        task?.cancel()
        query = ""
        suggestions = []
        error = nil
        sessionToken = PlacesClient.newSessionToken()
    }
}
