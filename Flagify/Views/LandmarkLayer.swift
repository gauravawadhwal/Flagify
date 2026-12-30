import SwiftUI

/// The landmarks on a continent's map: what `ContinentMapView` shows on top of the land, or
/// under it for the seas.
struct LandmarkLayer {
    let map: LandmarkMap
    /// Ids of the landmarks to draw.
    let pool: Set<String>
    var marks: [String: MapQuizModel.Mark] = [:]
    var target: Landmark?
    /// Once answered, the target takes its mark's colour and stops glowing.
    var isAnswered = false
    /// Whether to name a few countries around the target, as a help in the game.
    var showsCountries = false
    /// Set in the atlas, where a tap lights up a landmark. Called with nil for a tap beside them.
    var onTap: ((Landmark?) -> Void)?

    var targetShape: LandmarkMap.Shape? { target.flatMap { map[$0] } }

    private var others: [LandmarkMap.Shape] {
        map.shapes.filter { pool.contains($0.landmark.id) && $0.landmark != target }
    }

    // MARK: - Drawing

    /// The answered seas, for under the land. The others are just water.
    func drawSeas(in context: GraphicsContext, transform: CGAffineTransform) {
        for shape in others where shape.landmark.kind.isSea {
            guard let mark = marks[shape.landmark.id] else { continue }
            context.fill(shape.area.applying(transform), with: .color(MapColors.color(for: mark).opacity(0.5)),
                         style: FillStyle(eoFill: true))
        }
    }

    /// Mountains and deserts.
    func drawGround(in context: GraphicsContext, transform: CGAffineTransform, visible: CGRect, zoom: CGFloat) {
        for shape in others where !shape.landmark.kind.isWater && shape.bounds.intersects(visible) {
            let mark = marks[shape.landmark.id].map(MapColors.color(for:))
            let area = shape.area.applying(transform)
            let color = mark ?? LandmarkColors.ground(shape.landmark.kind)
            // Soft edges, because mountains and deserts don't start at a line.
            for (width, strength) in [(9.0, 0.12), (5.0, 0.18)] {
                context.stroke(area, with: .color(color.opacity(strength)),
                               style: StrokeStyle(lineWidth: width, lineJoin: .round))
            }
            context.fill(area, with: .color(color.opacity(0.55)), style: FillStyle(eoFill: true))
            drawTexture(of: shape, color: LandmarkColors.texture(shape.landmark.kind), in: context,
                        transform: transform, visible: visible, zoom: zoom)
        }
    }

    /// Rivers and lakes, which go on top of the mountains and deserts they cross.
    func drawFreshWater(in context: GraphicsContext, transform: CGAffineTransform, visible: CGRect, zoom: CGFloat) {
        for shape in others where shape.landmark.kind.isWater && !shape.landmark.kind.isSea
            && shape.bounds.intersects(visible) {
            let color = marks[shape.landmark.id].map(MapColors.color(for:)) ?? LandmarkColors.water
            drawWater(shape, color: color, width: Self.riverWidth(zoom: zoom), in: context, transform: transform)
        }
    }

    /// The lit-up landmark. For a sea, the land goes on top of it afterwards.
    func drawTarget(_ shape: LandmarkMap.Shape, pulse: TargetPulse?, in context: GraphicsContext,
                    transform: CGAffineTransform, settledScale: CGFloat, visible: CGRect, zoom: CGFloat) {
        let kind = shape.landmark.kind
        let color = marks[shape.landmark.id].map(MapColors.color(for:)).flatMap { isAnswered ? $0 : nil }
            ?? MapColors.highlight
        let area = shape.area.applying(transform), course = shape.course.applying(transform)
        let width = Self.riverWidth(zoom: zoom) + 3
        let round = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }

        let isRinged = Self.needsRing(shape, scale: settledScale)
        if isRinged {
            let middle = CGPoint(x: shape.focus.midX, y: shape.focus.midY).applying(transform)
            let ring = Path(ellipseIn: CGRect(x: middle.x - 17, y: middle.y - 17, width: 34, height: 34))
            if let pulse {
                context.stroke(ring, with: .color(color.opacity(0.4 * pulse.strength)),
                               style: round(8 + 20 * pulse.spread))
            }
            context.fill(ring, with: .color(.white.opacity(0.65)))
            context.stroke(ring, with: .color(color), lineWidth: 2.5)
        } else if let pulse {
            // Wide faint strokes under narrow ones make a soft edge without a blur.
            let reach = 8 + 26 * pulse.spread
            for share in [1, 0.7, 0.4] {
                let glow = GraphicsContext.Shading.color(color.opacity(0.4 * pulse.strength))
                context.stroke(area, with: glow, style: round(reach * share))
                context.stroke(course, with: glow, style: round(width + reach * share * 0.7))
            }
        }

        // Inside the ring a white edge would hide the lake, so it gets a thicker one of its own colour.
        context.stroke(area, with: .color(isRinged ? color : .white), style: round(isRinged ? 1.5 : 3.5))
        context.stroke(course, with: .color(.white), style: round(width + 3))
        context.fill(area, with: .color(color.opacity(kind.isSea ? 0.8 : 1)), style: FillStyle(eoFill: true))
        context.stroke(course, with: .color(color), style: round(width))
        if let pulse {
            let light = GraphicsContext.Shading.color(.white.opacity(0.35 * pulse.lift))
            context.fill(area, with: light, style: FillStyle(eoFill: true))
            context.stroke(course, with: light, style: round(width))
        }
        drawTexture(of: shape, color: .white.opacity(0.55), in: context, transform: transform, visible: visible, zoom: zoom)
    }

    private func drawWater(_ shape: LandmarkMap.Shape, color: Color, width: CGFloat, in context: GraphicsContext,
                           transform: CGAffineTransform) {
        let area = shape.area.applying(transform)
        context.fill(area, with: .color(color), style: FillStyle(eoFill: true))
        // The outline keeps the smallest lakes in sight.
        context.stroke(area, with: .color(color), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
        context.stroke(shape.course.applying(transform), with: .color(color),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// Little peaks for mountains and dots of sand for deserts, as on a printed map.
    private func drawTexture(of shape: LandmarkMap.Shape, color: Color, in context: GraphicsContext,
                             transform: CGAffineTransform, visible: CGRect, zoom: CGFloat) {
        let size = min(1.7, sqrt(max(zoom, 1)))
        var pattern = Path()
        for point in shape.texture where visible.contains(point) {
            let center = point.applying(transform)
            if shape.landmark.kind == .mountains {
                pattern.move(to: CGPoint(x: center.x - 2.9 * size, y: center.y + 2.1 * size))
                pattern.addLine(to: CGPoint(x: center.x, y: center.y - 2.4 * size))
                pattern.addLine(to: CGPoint(x: center.x + 2.9 * size, y: center.y + 2.1 * size))
                pattern.closeSubpath()
            } else {
                pattern.addEllipse(in: CGRect(x: center.x - 0.8 * size, y: center.y - 0.8 * size,
                                              width: 1.6 * size, height: 1.6 * size))
            }
        }
        context.fill(pattern, with: .color(color))
    }

    private static func riverWidth(zoom: CGFloat) -> CGFloat { 1.5 * min(2, sqrt(max(zoom, 1))) }

    /// Whether a landmark is hard to spot even when it's lit up.
    static func needsRing(_ shape: LandmarkMap.Shape, scale: CGFloat) -> Bool {
        max(shape.focus.width, shape.focus.height) * scale < 20
    }
}

enum LandmarkColors {
    static let land = MapColors.adaptive(light: 0xF1F3E6, dark: 0x343B33)
    static let otherLand = MapColors.adaptive(light: 0xDDDFD6, dark: 0x272B28)
    static let water = MapColors.adaptive(light: 0x5BA7D8, dark: 0x4C93C4)

    static func ground(_ kind: Landmark.Kind) -> Color {
        kind == .desert ? MapColors.adaptive(light: 0xF2D58A, dark: 0x8A7030)
            : MapColors.adaptive(light: 0xCDAA86, dark: 0x6E5541)
    }

    static func texture(_ kind: Landmark.Kind) -> Color {
        kind == .desert ? MapColors.adaptive(light: 0xB98E2B, dark: 0xD9B75C)
            : MapColors.adaptive(light: 0x8A6242, dark: 0xB08D6C)
    }

    /// The names, as on a printed map: blue for water, brown for mountains.
    static func name(_ kind: Landmark.Kind) -> UIColor {
        switch kind {
        case .ocean, .sea, .river, .lake: MapColors.adaptiveUIColor(light: 0x1B5E93, dark: 0x9CD0F5)
        case .mountains: MapColors.adaptiveUIColor(light: 0x5E3B20, dark: 0xE6C7A9)
        case .desert: MapColors.adaptiveUIColor(light: 0x745208, dark: 0xF1D58B)
        }
    }

    /// What the icon on the card is drawn on.
    static func tile(_ kind: Landmark.Kind) -> Color {
        switch kind {
        case .ocean, .sea, .river, .lake: water
        case .mountains: MapColors.adaptive(light: 0x9A7150, dark: 0x8A6A50)
        case .desert: MapColors.adaptive(light: 0xD6A437, dark: 0xB48A2E)
        }
    }
}

// MARK: - Names

extension LandmarkMap {
    /// Places every name on the map, keyed by landmark id. Like the names of countries, they
    /// appear one by one while zooming in, the most famous first.
    /// - Parameter wholeScale: The scale at which the whole map is in view.
    func placeLabels(wholeScale: CGFloat,
                     measure: (_ lines: [String], _ isWater: Bool) -> CGSize) -> [String: MapLabel] {
        guard wholeScale > 0 else { return [:] }
        let sorted = shapes.filter(\.landmark.isFamous) + shapes.filter { !$0.landmark.isFamous }
        // A name beside one lake shouldn't seem to belong to another.
        let lakes = shapes.filter { $0.landmark.kind == .lake }.map { shape in
            (id: shape.landmark.id, body: MapLabel(lines: [], anchor: shape.spots[0], offset: .zero,
                                                   size: CGSize(width: 12, height: 12)))
        }
        var placed: [String: MapLabel] = [:]
        for shape in sorted {
            let lines = MapLabel.wrapped(shape.landmark.name)
            let size = measure(lines, shape.landmark.kind.isWater)
            var best: MapLabel?
            for var label in shape.labelSpots(lines: lines, size: size, wholeScale: wholeScale) {
                for other in placed.values { label.minScale = max(label.minScale, label.scaleClear(of: other)) }
                if shape.landmark.kind == .lake {
                    for lake in lakes where lake.id != shape.landmark.id {
                        label.minScale = max(label.minScale, label.scaleClear(of: lake.body))
                    }
                }
                label.minScale = max(label.minScale, label.scaleInside(frame))
                // The first spots are the nicest, so a later one has to be clearly better.
                if best.map({ label.minScale < $0.minScale * 0.98 }) ?? true { best = label }
            }
            placed[shape.landmark.id] = best
        }
        return placed
    }

    /// Places the names of the countries among those of the landmarks. There are none until the
    /// map is zoomed in a little, so the landmarks come first.
    func placeCountries(on map: ContinentMap, around landmarks: [MapLabel], wholeScale: CGFloat,
                        measure: ([String]) -> CGSize) -> [String: MapLabel] {
        MapLabel.place(on: map, wholeScale: wholeScale, among: .init(
            frame: frame, minScale: wholeScale * 1.5, labels: landmarks
        ), measure: measure)
    }
}

extension LandmarkMap.Shape {
    fileprivate func labelSpots(lines: [String], size: CGSize, wholeScale: CGFloat) -> [MapLabel] {
        if landmark.kind == .lake {
            // Beside it, or the name would hide the lake.
            let x = size.width / 2 + 3, y = size.height / 2 + 2
            let sides: [(CGPoint, CGSize)] = [
                (CGPoint(x: focus.maxX, y: focus.midY), CGSize(width: x, height: 0)),
                (CGPoint(x: focus.minX, y: focus.midY), CGSize(width: -x, height: 0)),
                (CGPoint(x: focus.midX, y: focus.maxY), CGSize(width: 0, height: y)),
                (CGPoint(x: focus.midX, y: focus.minY), CGSize(width: 0, height: -y))
            ]
            return sides.map { MapLabel(lines: lines, anchor: $0.0, offset: $0.1, size: size, minScale: wholeScale) }
        }
        // It may stick out of a narrow sea or range, as names do on printed maps, but not so far
        // that it seems to belong to something else.
        let fits = landmark.kind == .river ? 0 : size.width / (10 * max(room, 1))
        return spots.map {
            MapLabel(lines: lines, anchor: $0, offset: .zero, size: size, minScale: max(wholeScale, fits))
        }
    }

    /// Where the name of the lit-up landmark goes: its best spot that is in view.
    func targetSpot(for label: MapLabel, in view: CGRect, transform: CGAffineTransform) -> CGPoint? {
        let inside = view.insetBy(dx: label.size.width / 2 + 4, dy: label.size.height / 2 + 4)
        var centers = spots.map { $0.applying(transform) }
        if landmark.kind == .lake {
            let middle = CGPoint(x: focus.midX, y: focus.midY).applying(transform)
            let reach = max(focus.height * transform.a / 2 + 6, 22) + label.size.height / 2
            let isRinged = LandmarkLayer.needsRing(self, scale: transform.a)
            // Beside the lake as before, or clear of the ring around it.
            centers = (isRinged ? [] : [label.center(transform)])
                + [CGPoint(x: middle.x, y: middle.y + reach), CGPoint(x: middle.x, y: middle.y - reach)]
        }
        return centers.first(where: inside.contains)
    }
}
