public struct Place: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var address: String
    public var coordinate: Coordinate

    public init(id: String, name: String, address: String, coordinate: Coordinate) {
        self.id = id
        self.name = name
        self.address = address
        self.coordinate = coordinate
    }
}
