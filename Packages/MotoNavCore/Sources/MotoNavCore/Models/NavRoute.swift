public struct NavRoute: Sendable {
    public let dto: RouteDTO
    public let coordinates: [Coordinate]
    public let cumulative: [Double]
    public let stepStartIndex: [Int]
    public let stepStartDistance: [Double]
    public let totalDistance: Double

    public init(dto: RouteDTO) {
        self.dto = dto
        var coords: [Coordinate] = []
        var starts: [Int] = []
        for step in dto.steps {
            var points = PolylineCodec.decode(step.encodedPolyline)
            if let last = coords.last, let first = points.first, GeoMath.distance(last, first) < 0.5 {
                points.removeFirst()
                starts.append(coords.count - 1)
            } else {
                starts.append(points.isEmpty ? max(coords.count - 1, 0) : coords.count)
            }
            coords.append(contentsOf: points)
        }
        if coords.isEmpty {
            coords = [dto.destination.coordinate]
            starts = starts.map { _ in 0 }
        }

        var cum = [0.0]
        cum.reserveCapacity(coords.count)
        for i in 1..<max(coords.count, 1) where i < coords.count {
            cum.append(cum[i - 1] + GeoMath.distance(coords[i - 1], coords[i]))
        }

        coordinates = coords
        cumulative = cum
        stepStartIndex = starts
        stepStartDistance = starts.map { cum[min($0, cum.count - 1)] }
        totalDistance = cum.last ?? 0
    }

    public var steps: [StepDTO] { dto.steps }
    public var destination: Place { dto.destination }
    public var segmentCount: Int { max(coordinates.count - 1, 0) }

    public func segmentLength(_ i: Int) -> Double {
        cumulative[i + 1] - cumulative[i]
    }

    public func stepIndex(atProgress progress: Double) -> Int {
        var result = 0
        for (i, start) in stepStartDistance.enumerated() where start <= progress {
            result = i
        }
        return result
    }

    public func stepLength(_ i: Int) -> Double {
        let end = i + 1 < stepStartDistance.count ? stepStartDistance[i + 1] : totalDistance
        return max(end - stepStartDistance[i], 0)
    }
}

extension NavRoute {
    public func coordinate(atDistance distance: Double) -> Coordinate {
        guard segmentCount > 0 else { return coordinates[0] }
        let d = min(max(distance, 0), totalDistance)
        var i = 0
        while i < segmentCount - 1 && cumulative[i + 1] < d { i += 1 }
        let len = segmentLength(i)
        let t = len > 0 ? (d - cumulative[i]) / len : 0
        let a = coordinates[i], b = coordinates[i + 1]
        return Coordinate(latitude: a.latitude + t * (b.latitude - a.latitude), longitude: a.longitude + t * (b.longitude - a.longitude))
    }

    public func bearing(atDistance distance: Double) -> Double {
        guard segmentCount > 0 else { return 0 }
        let d = min(max(distance, 0), totalDistance)
        var i = 0
        while i < segmentCount - 1 && cumulative[i + 1] <= d { i += 1 }
        return GeoMath.bearing(coordinates[i], coordinates[i + 1])
    }
}

extension NavRoute {
    /// Tách tuyến tại quãng đã đi: phần đã qua (kết thúc ở điểm hiện tại) và phần còn lại (bắt đầu ở điểm hiện tại).
    public func split(atDistance distance: Double) -> (traveled: [Coordinate], remaining: [Coordinate]) {
        guard segmentCount > 0 else { return ([], coordinates) }
        let d = min(max(distance, 0), totalDistance)
        let here = coordinate(atDistance: d)
        let next = cumulative.firstIndex { $0 > d } ?? coordinates.count
        return (Array(coordinates[..<next]) + [here], [here] + Array(coordinates[next...]))
    }
}

extension NavRoute {
    /// Vị trí của một điểm so với tuyến trong đoạn [from, to] (mét): quãng đường dọc tuyến và độ lệch khỏi tuyến.
    public func locate(_ c: Coordinate, from: Double = 0, to: Double = .infinity) -> (along: Double, offset: Double)? {
        guard segmentCount > 0 else { return nil }
        var best: (along: Double, offset: Double)?
        for i in 0..<segmentCount where cumulative[i + 1] >= from && cumulative[i] <= to {
            let p = GeoMath.project(c, coordinates[i], coordinates[i + 1])
            let along = cumulative[i] + p.t * segmentLength(i)
            if best == nil || p.distance < best!.offset { best = (along, p.distance) }
        }
        return best
    }

    /// Quãng đường dọc tuyến tới từng điểm dừng (theo thứ tự `dto.stops`).
    public var stopDistances: [Double] {
        steps.indices.filter { steps[$0].maneuver == .waypoint }.map { stepStartDistance[$0] }
    }

    /// Các điểm dừng còn ở phía trước `progress`.
    public func remainingStops(after progress: Double) -> [Place] {
        let distances = stopDistances
        return dto.stops.enumerated().compactMap { i, stop in
            guard distances.indices.contains(i) else { return stop }
            return distances[i] > progress + 30 ? stop : nil
        }
    }
}
