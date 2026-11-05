struct ValhallaRouteRequest: Encodable {
    struct Location: Encodable {
        let lat: Double
        let lon: Double
        let type = "break"
        let heading: Int?
        let headingTolerance: Int?

        enum CodingKeys: String, CodingKey {
            case lat, lon, type, heading
            case headingTolerance = "heading_tolerance"
        }
    }

    struct MotorcycleOptions: Encodable {
        let useHighways: Double

        enum CodingKeys: String, CodingKey { case useHighways = "use_highways" }
    }

    struct CostingOptions: Encodable { let motorcycle: MotorcycleOptions }

    let locations: [Location]
    let costing = "motorcycle"
    let costingOptions = CostingOptions(motorcycle: MotorcycleOptions(useHighways: 0))
    let language = "vi-VN"
    let units = "kilometers"
    let id = "motonav"

    enum CodingKeys: String, CodingKey {
        case locations, costing, language, units, id
        case costingOptions = "costing_options"
    }
}

struct ValhallaRouteResponse: Decodable {
    struct Trip: Decodable {
        let legs: [Leg]?
        let summary: Summary?
    }

    struct Summary: Decodable {
        let length: Double?
        let time: Double?
        let hasHighway: Bool?
        let hasToll: Bool?
        let hasFerry: Bool?

        enum CodingKeys: String, CodingKey {
            case length, time
            case hasHighway = "has_highway"
            case hasToll = "has_toll"
            case hasFerry = "has_ferry"
        }
    }

    struct Leg: Decodable {
        let shape: String?
        let maneuvers: [Maneuver]?
    }

    struct Maneuver: Decodable {
        let type: Int?
        let instruction: String?
        let length: Double?
        let time: Double?
        let beginShapeIndex: Int?
        let endShapeIndex: Int?

        enum CodingKeys: String, CodingKey {
            case type, instruction, length, time
            case beginShapeIndex = "begin_shape_index"
            case endShapeIndex = "end_shape_index"
        }
    }

    let trip: Trip?
}
