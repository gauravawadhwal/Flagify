import SwiftUI

/// Names for what is on screen but whose own name isn't.
///
/// `MapLabel.place` gives every name one place for the whole map. Zoomed in, that place is often
/// out of view while much of the country isn't, or it still waits for room that there is further
/// on. So when the map has moved, this finds a place in view for every name that is missing.
struct VisibleNames {
    /// One that was placed for this view. It stays on its spot while the map moves.
    struct Extra: Equatable {
        /// The country's code or the landmark's id.
        let id: String
        let label: MapLabel
        /// In smaller letters, because it has no room otherwise.
        var isSmall = false

        var spot: String { "\(id) \(label.anchor.x) \(label.anchor.y)" }
    }

    /// The map as it is on screen.
    let map: ContinentMap
    let camera: MapCamera
    let view: CGSize
    /// Parts of the view that names stay out of: buttons, and names that are there already.
    var taken: [CGRect]

    private let transform: CGAffineTransform
    private let scale: CGFloat
    /// What lies under each point of a lattice over the view.
    private let owners: [UInt8]
    /// How many of those points each country has.
    private let counts: [UInt8: Int]
    private let columns: Int
    private let rows: Int
    private static let step: CGFloat = 8
    /// How far a name stays from the edge of the view.
    static let edge: CGFloat = 5

    init(map: ContinentMap, camera: MapCamera, view: CGSize, taken: [CGRect]) {
        self.map = map
        self.camera = camera
        self.view = view
        self.taken = taken
        transform = camera.transform(in: view)
        scale = max(camera.scale(in: view), 0.0001)
        columns = max(Int(view.width / Self.step), 0)
        rows = max(Int(view.height / Self.step), 0)
        let back = CGAffineTransform(a: 1 / scale, b: 0, c: 0, d: 1 / scale,
                                     tx: camera.center.x - view.width / 2 / scale, ty: camera.center.y - view.height / 2 / scale)
        var owners: [UInt8] = []
        owners.reserveCapacity(columns * rows)
        for row in 0..<rows {
            for column in 0..<columns {
                owners.append(map.grid.owner(at: Self.point(column, row).applying(back)))
            }
        }
        self.owners = owners
        counts = owners.reduce(into: [:]) { counts, owner in
            if owner != LandGrid.sea { counts[owner, default: 0] += 1 }
        }
    }

    private static func point(_ column: Int, _ row: Int) -> CGPoint {
        CGPoint(x: (CGFloat(column) + 0.5) * step, y: (CGFloat(row) + 0.5) * step)
    }

    /// Whether a name is shown whole, as far as the view and what is in it are concerned.
    static func isWhole(_ frame: CGRect, in view: CGSize, clearOf buttons: [CGRect]) -> Bool {
        frame.minX >= edge && frame.minY >= edge && frame.maxX <= view.width - edge && frame.maxY <= view.height - edge
            && !buttons.contains { $0.intersects(frame) }
    }

    /// How strongly to draw a name: it fades near the edge of the view, rather than being cut off.
    static func strength(_ frame: CGRect, in view: CGSize, clearOf buttons: [CGRect]) -> Double {
        let room = min(frame.minX, frame.minY, view.width - frame.maxX, view.height - frame.maxY)
        return buttons.contains { $0.intersects(frame) } ? 0 : min(max(Double(room / edge), 0), 1)
    }

    // MARK: - Names that have a place

    /// The names from before the map moved that can stay where they are.
    mutating func keep(_ extras: [Extra], avoiding: (CGRect) -> Bool = { _ in false }) -> [Extra] {
        extras.filter { extra in
            let frame = extra.label.frame(transform)
            guard extra.label.minScale <= scale, fits(frame), !avoiding(frame) else { return false }
            // Closer by now, so there may be room for larger letters.
            if extra.isSmall, scale > extra.label.minScale * 1.5 { return false }
            taken.append(frame)
            return true
        }
    }

    /// The ids of the names that show whole in the place they have on the map, apart from `extras`.
    mutating func show(_ placed: [String: MapLabel], besides extras: [Extra]) -> Set<String> {
        var shown = Set(extras.map(\.id))
        // The names of one map never touch each other, but they can touch those of another.
        for (id, label) in placed.sorted(by: { ($0.value.minScale, $0.key) < ($1.value.minScale, $1.key) })
            where !shown.contains(id) && label.minScale <= scale * 1.001 {
            let frame = label.frame(transform)
            guard fits(frame.insetBy(dx: 0.1, dy: 0.1)) else { continue }
            taken.append(frame)
            shown.insert(id)
        }
        return shown
    }

    // MARK: - All of them

    /// The extra names on a map to look around on.
    struct Extras: Equatable {
        var landmarks: [Extra] = []
        var countries: [Extra] = []
        var all: [Extra] { landmarks + countries }

        /// Where they are at this moment, by their ids, apart from those the map has zoomed out from.
        func frames(_ transform: CGAffineTransform) -> [String: CGRect] {
            all.reduce(into: [:]) { frames, extra in
                if extra.label.minScale <= transform.a * 1.001 { frames[extra.id] = extra.label.frame(transform) }
            }
        }
    }

    /// What is missing in this view: the landmarks first, if the map shows them, then the countries.
    /// - Parameters:
    ///   - kept: The extra names from before the map moved. They stay where they are if they can.
    ///   - lit: What is lit up, whose name is drawn by itself.
    ///   - secrets: Codes of the countries that must not be named.
    ///   - avoiding: Whether a name in this part of the view would cover something it shouldn't.
    mutating func fill(around kept: Extras, landmarks: LandmarkMap? = nil, landmarkNames: [String: MapLabel] = [:],
                       countryNames: [String: MapLabel], lit: String? = nil, skipping secrets: Set<String> = [],
                       namesCountries: Bool = true,
                       measureLandmark: (_ lines: [String], _ isWater: Bool) -> CGSize = { _, _ in .zero },
                       measure: Measure, avoiding: (CGRect) -> Bool = { _ in false }) -> Extras {
        var extras = Extras()
        if let landmarks {
            extras.landmarks = keep(kept.landmarks.filter { $0.id != lit })
            let shown = show(landmarkNames.filter { $0.key != lit }, besides: extras.landmarks)
            extras.landmarks += self.landmarks(landmarks.shapes, except: shown.union([lit].compactMap { $0 }), measure: measureLandmark)
        }
        guard namesCountries else { return extras }
        extras.countries = keep(kept.countries.filter { $0.id != lit && !secrets.contains($0.id) }, avoiding: avoiding)
        let shown = show(countryNames.filter { $0.key != lit }, besides: extras.countries)
        extras.countries += countries(except: shown.union(secrets).union([lit].compactMap { $0 }), measure: measure, avoiding: avoiding)
        return extras
    }

    // MARK: - Countries

    /// The size of some lines of text, in normal or smaller letters.
    typealias Measure = (_ lines: [String], _ isSmall: Bool) -> CGSize

    /// A place for each of these countries that has room for its name in the view.
    /// - Parameters:
    ///   - named: Codes of the countries to leave out, such as those whose name is in view.
    ///   - avoiding: Something that isn't a name but shouldn't be covered.
    mutating func countries(except named: Set<String>, measure: Measure,
                            avoiding: (CGRect) -> Bool = { _ in false }) -> [Extra] {
        var lattice: [UInt8: [Int]] = [:]
        for (index, owner) in owners.enumerated() where owner != LandGrid.sea && owner != LandGrid.otherLand {
            lattice[owner, default: []].append(index)
        }
        var extras: [Extra] = []
        // The ones that take up the most of the view come first.
        let missing = lattice.compactMap { owner, squares -> (code: String, owner: UInt8, squares: [Int])? in
            let code = map.grid.codes[Int(owner) - 1]
            return named.contains(code) || squares.count < 3 ? nil : (code: code, owner: owner, squares: squares)
        }.sorted { ($1.squares.count, $0.code) < ($0.squares.count, $1.code) }

        for (code, owner, all) in missing {
            guard let country = Country.placeByCode[code] else { continue }
            let squares = mainland(all)
            // Where the whole country is in view, near its middle; otherwise near the middle of what is.
            var middle = CGPoint.zero
            for square in squares {
                let point = Self.point(square % columns, square / columns)
                middle.x += point.x / CGFloat(squares.count)
                middle.y += point.y / CGFloat(squares.count)
            }
            let candidates = squares.count > 160 ? squares.enumerated().filter { $0.offset % (squares.count / 80) == 0 }.map(\.element) : squares
            // One line in the usual letters if that fits well, or else what fits best.
            let breaks = Self.breaks(country.fullName)
            var best: (extra: Extra, frame: CGRect, score: CGFloat)?
            for (lines, isSmall) in breaks.map({ ($0, false) }) + breaks.map({ ($0, true) }) {
                if let best, best.score >= Self.good { break }
                let size = measure(lines, isSmall), handicap: CGFloat = isSmall ? 0.15 : 0
                for square in candidates {
                    let point = Self.point(square % columns, square / columns)
                    let frame = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
                    let away = hypot(point.x - middle.x, point.y - middle.y) / max(view.width, view.height) + handicap
                    if let best, 1 - away <= best.score { continue }
                    guard fits(frame), !avoiding(frame) else { continue }
                    let share = share(of: frame, on: owner)
                    if share >= Self.enough, share - away > best?.score ?? -1 {
                        best = (Extra(id: code, label: label(lines, frame), isSmall: isSmall), frame, share - away)
                    }
                }
            }
            if let best {
                extras.append(best.extra)
                taken.append(best.frame)
            }
        }
        return extras
    }

    private static func breaks(_ name: String) -> [[String]] {
        let one = MapLabel.wrapped(name), two = MapLabel.split(name)
        return one == two ? [one] : [one, two]
    }

    /// The parts of a country that its name can go on: not on Corsica while there is more of France.
    private func mainland(_ squares: [Int]) -> [Int] {
        var left = Set(squares), parts: [[Int]] = []
        while let first = left.popFirst() {
            var part = [first], next = 0
            while next < part.count {
                let square = part[next], column = square % columns
                next += 1
                for (other, isBeside) in [(square - 1, column > 0), (square + 1, column < columns - 1),
                                          (square - columns, true), (square + columns, true)]
                    where isBeside && left.remove(other) != nil { part.append(other) }
            }
            parts.append(part)
        }
        let most = parts.map(\.count).max() ?? 0
        // In order, so the same view always gives the same names.
        return parts.filter { $0.count * 2 >= most }.flatMap { $0 }.sorted()
    }

    /// The least of a name that has to be on its country or the sea.
    static let enough: CGFloat = 0.45
    /// From here on, no other way to write a name is tried.
    private static let good: CGFloat = 0.7

    /// How much of a name is on its country. The sea is nearly as good. A neighbour that has more of
    /// the name than the country itself, or is half hidden by it, would seem to be the one that is
    /// meant, so then it's 0.
    private func share(of frame: CGRect, on owner: UInt8) -> CGFloat {
        var sum: CGFloat = 0, count: CGFloat = 0
        var others: [UInt8: Int] = [:], own = 0
        // The points that are under the name.
        let left = max(Int((frame.minX / Self.step - 0.5).rounded(.up)), 0)
        let right = min(Int((frame.maxX / Self.step - 0.5).rounded(.down)), columns - 1)
        let top = max(Int((frame.minY / Self.step - 0.5).rounded(.up)), 0)
        let bottom = min(Int((frame.maxY / Self.step - 0.5).rounded(.down)), rows - 1)
        guard left <= right, top <= bottom else { return 0 }
        for row in top...bottom {
            for column in left...right {
                let found = owners[row * columns + column]
                count += 1
                if found == owner {
                    sum += 1
                    own += 1
                } else if found == LandGrid.sea {
                    sum += 0.8
                } else {
                    others[found, default: 0] += 1
                }
            }
        }
        let misleads = others.contains { other, covered in
            covered > own || (owner != LandGrid.sea && other != LandGrid.otherLand && covered * 2 > counts[other] ?? 0)
        }
        return misleads ? 0 : sum / count
    }

    // MARK: - Landmarks

    /// The same for the landmarks: on the part of each that is in view.
    mutating func landmarks(_ shapes: [LandmarkMap.Shape], except named: Set<String>,
                            measure: (_ lines: [String], _ isWater: Bool) -> CGSize) -> [Extra] {
        let visible = camera.visibleRect(in: view)
        var extras: [Extra] = []
        for shape in shapes where !named.contains(shape.landmark.id) && shape.bounds.intersects(visible) {
            // A lake has its name beside it, which comes into view with it.
            guard shape.landmark.kind != .lake else { continue }
            let isSea = shape.landmark.kind.isSea, isOcean = shape.landmark.kind == .ocean
            let points = shape.inside.filter { visible.contains($0) && (!isSea || map.grid.owner(at: $0) == LandGrid.sea) }
            guard !points.isEmpty else { continue }
            let middle = CGPoint(x: points.map(\.x).reduce(0, +) / CGFloat(points.count),
                                 y: points.map(\.y).reduce(0, +) / CGFloat(points.count))
            let lines = MapLabel.wrapped(shape.landmark.name), size = measure(lines, shape.landmark.kind.isWater)
            var best: (frame: CGRect, away: CGFloat)?
            for point in points {
                let away = hypot(point.x - middle.x, point.y - middle.y)
                if let best, away >= best.away { continue }
                let center = point.applying(transform)
                let frame = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
                guard fits(frame), !isSea || share(of: frame, on: LandGrid.sea) >= 0.75,
                      // An ocean's name isn't for the waters between its islands.
                      !isOcean || share(of: frame.insetBy(dx: -70, dy: -70), on: LandGrid.sea) >= 0.85 else { continue }
                best = (frame, away)
            }
            if let best {
                extras.append(Extra(id: shape.landmark.id, label: label(lines, best.frame)))
                taken.append(best.frame)
            }
        }
        return extras
    }

    // MARK: - Room

    private func fits(_ frame: CGRect) -> Bool { Self.isWhole(frame, in: view, clearOf: taken) }

    /// The name, fixed to the map point under its middle. It shows while the map is at least
    /// nearly as close as now, and doesn't yet touch another name.
    private func label(_ lines: [String], _ frame: CGRect) -> MapLabel {
        var label = MapLabel(lines: lines, anchor: CGPoint(x: frame.midX, y: frame.midY).applying(transform.inverted()),
                             offset: .zero, size: frame.size, minScale: scale * 0.8)
        for other in taken {
            let anchor = CGPoint(x: other.midX, y: other.midY).applying(transform.inverted())
            label.minScale = max(label.minScale, min(label.scaleClear(of: anchor, size: other.size), scale))
        }
        return label
    }
}
