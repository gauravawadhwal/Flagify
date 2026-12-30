import SwiftUI

/// The landmarks on one continent's map, in the units of `ContinentMap`.
///
/// The data comes from Natural Earth via `scripts/build_landmarks.py`.
struct LandmarkMap {
    struct Shape {
        let landmark: Landmark
        /// Everything but a river, whose area is only its mouth, if that is wide. A sea runs on
        /// under the land, so draw it first.
        let area: Path
        /// A river's course.
        let lines: [[CGPoint]]
        let course: Path
        let bounds: CGRect
        /// The part that is inside the map's frame, to zoom in on.
        let focus: CGRect
        /// Where its name can go, best first.
        let spots: [CGPoint]
        /// The side of a square with the same area, or the length of a river.
        let size: CGFloat
        /// The width of the widest place in it. Zero for a river.
        let room: CGFloat
        /// Points all over it, or along a river: other places for its name when `spots` are out of view.
        let inside: [CGPoint]
        /// Points spread over mountains and deserts, for the pattern that tells them apart.
        let texture: [CGPoint]
    }

    let continent: Continent
    /// The part of the continent's map to show. It goes further than the countries need, so that
    /// a landmark on the edge, such as the Urals, is clear of it.
    let frame: CGRect
    /// Largest first, so that a small one is drawn on top of what surrounds it.
    let shapes: [Shape]

    var landmarks: [Landmark] { shapes.map(\.landmark) }

    subscript(landmark: Landmark) -> Shape? { shapes.first { $0.landmark == landmark } }

    /// As close as the countries' own map gets.
    func bounds(on map: ContinentMap) -> MapBounds {
        let wider = max(frame.width / map.size.width, frame.height / map.size.height)
        return MapBounds(frame: frame, maxZoom: map.maxZoom * wider, give: 0.25)
    }
}

// MARK: - Finding a landmark

extension LandmarkMap {
    /// The landmark a finger at `point` means, or nil for none.
    /// - Parameters:
    ///   - scale: Points on screen per map unit. Rivers and small lakes are easier to hit than
    ///     they look.
    ///   - isLand: Whether there is land at that point, which hides the sea.
    func landmark(at point: CGPoint, scale: CGFloat, isLand: Bool) -> Landmark? {
        guard scale > 0 else { return nil }
        let reach = 14 / scale
        let water = shapes.compactMap { shape -> (landmark: Landmark, distance: CGFloat)? in
            guard shape.landmark.kind == .river || shape.landmark.kind == .lake,
                  shape.bounds.insetBy(dx: -reach, dy: -reach).contains(point) else { return nil }
            let distance = shape.distance(to: point)
            return distance <= reach ? (shape.landmark, distance) : nil
        }
        if let nearest = water.min(by: { $0.distance < $1.distance }) { return nearest.landmark }

        let around = shapes.reversed().filter { $0.contains(point) }  // The smallest first.
        if let land = around.first(where: { !$0.landmark.kind.isWater }) { return land.landmark }
        return isLand ? nil : around.first { $0.landmark.kind.isSea }?.landmark
    }
}

extension LandmarkMap.Shape {
    func contains(_ point: CGPoint) -> Bool {
        bounds.contains(point) && area.contains(point, eoFill: true)
    }

    /// How far a point is from a river or lake, in map units.
    func distance(to point: CGPoint) -> CGFloat {
        if contains(point) { return 0 }
        var nearest = lines.isEmpty ? hypot(spots[0].x - point.x, spots[0].y - point.y) : .infinity
        for line in lines {
            for (a, b) in zip(line, line.dropFirst()) {
                let dx = b.x - a.x, dy = b.y - a.y
                let along = ((point.x - a.x) * dx + (point.y - a.y) * dy) / max(dx * dx + dy * dy, 0.001)
                let share = min(max(along, 0), 1)
                nearest = min(nearest, hypot(a.x + share * dx - point.x, a.y + share * dy - point.y))
            }
        }
        area.forEach { element in
            if case .line(let corner) = element {
                nearest = min(nearest, hypot(corner.x - point.x, corner.y - point.y))
            }
        }
        return nearest
    }
}

// MARK: - Loading

extension LandmarkMap {
    /// Read from the app bundle the first time it's used, which takes a moment: do that off the
    /// main thread.
    static let all: [Continent: LandmarkMap] = {
        guard let url = Bundle.main.url(forResource: "Landmarks", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode([String: FileMap].self, from: data)
        else { fatalError("Landmarks.json is missing from the app or can't be read") }
        var maps: [Continent: LandmarkMap] = [:]
        for continent in Continent.allCases {
            guard let entry = file[continent.rawValue] else { continue }
            let shapes = entry.shapes.compactMap { id, shape in Landmark.byID[id].map { Shape($0, shape) } }
            maps[continent] = LandmarkMap(continent: continent, frame: CGRect(edges: entry.frame), shapes: shapes.sorted {
                ($0.size, $1.landmark.id) > ($1.size, $0.landmark.id)
            })
        }
        return maps
    }()

    private struct FileMap: Decodable {
        /// Left, top, right, bottom.
        let frame: [Int]
        let shapes: [String: FileShape]
    }

    fileprivate struct FileShape: Decodable {
        let areas: [[Int]]?
        let lines: [[Int]]?
        let spots: [[Int]]
        let size: CGFloat
        let room: CGFloat?
        /// Left, top, right, bottom.
        let focus: [Int]
        let texture: [Int]?
    }
}

private extension LandmarkMap.Shape {
    init(_ landmark: Landmark, _ file: LandmarkMap.FileShape) {
        func points(_ flat: [Int]) -> [CGPoint] {
            stride(from: 0, to: flat.count - 1, by: 2).map { CGPoint(x: flat[$0], y: flat[$0 + 1]) }
        }
        self.landmark = landmark
        lines = (file.lines ?? []).map(points)
        var area = Path(), course = Path()
        for ring in file.areas ?? [] {
            area.addLines(points(ring))
            area.closeSubpath()
        }
        for line in lines { course.addLines(line) }
        self.area = area
        self.course = course
        bounds = area.isEmpty ? course.boundingRect
            : course.isEmpty ? area.boundingRect : area.boundingRect.union(course.boundingRect)
        focus = CGRect(edges: file.focus)
        inside = lines.isEmpty ? area.pointsInside(every: min(max(min(focus.width, focus.height) / 12, 60), 250)) : lines.flatMap { $0 }
        spots = file.spots.map { CGPoint(x: $0[0], y: $0[1]) }
        size = file.size
        room = file.room ?? 0
        texture = points(file.texture ?? [])
    }
}

private extension Path {
    func pointsInside(every step: CGFloat) -> [CGPoint] {
        let bounds = boundingRect
        guard !isEmpty, step > 0 else { return [] }
        var points: [CGPoint] = []
        forEachRow(every: step, from: bounds.minY + step / 2, count: Int(bounds.height / step) + 1) { row, crossings in
            for index in stride(from: 0, to: crossings.count - 1, by: 2) {
                for x in stride(from: (crossings[index] / step).rounded(.up) * step, through: crossings[index + 1], by: step) {
                    points.append(CGPoint(x: x, y: bounds.minY + step * (CGFloat(row) + 0.5)))
                }
            }
        }
        return points
    }
}

private extension CGRect {
    /// From left, top, right and bottom.
    init(edges: [Int]) {
        self.init(x: edges[0], y: edges[1], width: edges[2] - edges[0], height: edges[3] - edges[1])
    }
}
