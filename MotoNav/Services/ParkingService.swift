import MapKit
import MotoNavCore

/// Chỗ gửi xe gần nhất: lưu file JSON và ảnh vé trong Application Support.
enum ParkingService {
    static let fileURL = URL.applicationSupportDirectory.appending(path: "parking.json")
    static let photoName = "parking-photo.jpg"
    static var photoURL: URL { URL.applicationSupportDirectory.appending(path: photoName) }

    static func load() -> ParkingSpot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(ParkingSpot.self, from: data)
    }

    static func save(_ spot: ParkingSpot?) {
        guard let spot else {
            try? FileManager.default.removeItem(at: fileURL)
            try? FileManager.default.removeItem(at: photoURL)
            return
        }
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(spot).write(to: fileURL, options: .atomic)
    }

    static func savePhoto(_ data: Data) -> Bool {
        (try? data.write(to: photoURL, options: .atomic)) != nil
    }

    /// Mở Apple Maps chỉ đường đi bộ tới chỗ xe.
    static func walk(to spot: ParkingSpot) {
        let item = MKMapItem(location: CLLocation(latitude: spot.coordinate.latitude, longitude: spot.coordinate.longitude), address: nil)
        item.name = "Xe của tôi"
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}
