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
        let topSpeed: Int

        enum CodingKeys: String, CodingKey {
            case useHighways = "use_highways"
            case topSpeed = "top_speed"
        }
    }

    struct CostingOptions: Encodable { let motorcycle: MotorcycleOptions }

    let locations: [Location]
    let alternates: Int?
    let costing = "motorcycle"
    /// Giới hạn 35 km/h cho ETA sát thực tế xe máy trong phố; không có thì Valhalla ước tính ~53 km/h ở Hà Nội.
    let costingOptions = CostingOptions(motorcycle: MotorcycleOptions(useHighways: 0, topSpeed: 35))
    let units = "kilometers"
    let id = "motonav"

    enum CodingKeys: String, CodingKey {
        case locations, costing, units, id, alternates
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
        struct Sign: Decodable {
            struct Element: Decodable { let text: String? }
            let exitTowardElements: [Element]?

            enum CodingKeys: String, CodingKey { case exitTowardElements = "exit_toward_elements" }
        }

        let type: Int?
        let instruction: String?
        let verbalAlert: String?
        let streetNames: [String]?
        let roundaboutExitCount: Int?
        let sign: Sign?
        let length: Double?
        let time: Double?
        let beginShapeIndex: Int?
        let endShapeIndex: Int?

        enum CodingKeys: String, CodingKey {
            case type, instruction, length, time, sign
            case streetNames = "street_names"
            case roundaboutExitCount = "roundabout_exit_count"
            case verbalAlert = "verbal_transition_alert_instruction"
            case beginShapeIndex = "begin_shape_index"
            case endShapeIndex = "end_shape_index"
        }
    }

    struct Alternate: Decodable { let trip: Trip? }

    let trip: Trip?
    let alternates: [Alternate]?
}
