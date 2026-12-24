import SwiftUI

/// Which part of a continent's map is on screen. Kept apart from the view so the
/// arithmetic can be tested.
struct MapCamera: Equatable {
    static let maxZoom: CGFloat = 8

    /// 1 fits the whole continent.
    private(set) var zoom: CGFloat = 1
    /// The map point in the middle of the view.
    private(set) var center: CGPoint
    let mapSize: CGSize

    init(mapSize: CGSize) {
        self.mapSize = mapSize
        center = CGPoint(x: mapSize.width / 2, y: mapSize.height / 2)
    }

    /// Points on screen per map unit.
    func scale(in view: CGSize) -> CGFloat {
        min(view.width / mapSize.width, view.height / mapSize.height) * zoom
    }

    func transform(in view: CGSize) -> CGAffineTransform {
        let scale = scale(in: view)
        return CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: view.width / 2 - center.x * scale,
            ty: view.height / 2 - center.y * scale
        )
    }

    /// Zooms by `factor`, keeping whatever is under `anchor` (a view point) in place.
    func zoomed(by factor: CGFloat, around anchor: CGPoint, in view: CGSize) -> MapCamera {
        var camera = self
        camera.zoom = min(max(zoom * factor, 1), Self.maxZoom)
        let fixed = anchor.applying(transform(in: view).inverted())
        let scale = camera.scale(in: view)
        camera.center = CGPoint(
            x: fixed.x + (view.width / 2 - anchor.x) / scale,
            y: fixed.y + (view.height / 2 - anchor.y) / scale
        )
        return camera.clamped()
    }

    /// Moves the map with a finger that travelled `translation`.
    func panned(by translation: CGSize, in view: CGSize) -> MapCamera {
        let scale = scale(in: view)
        var camera = self
        camera.center.x -= translation.width / scale
        camera.center.y -= translation.height / scale
        return camera.clamped()
    }

    /// Keeps the continent in sight; at zoom 1 it is always centred.
    private func clamped() -> MapCamera {
        var camera = self
        let slackX = mapSize.width / 2 * (1 - 1 / zoom)
        let slackY = mapSize.height / 2 * (1 - 1 / zoom)
        camera.center.x = min(max(center.x, mapSize.width / 2 - slackX), mapSize.width / 2 + slackX)
        camera.center.y = min(max(center.y, mapSize.height / 2 - slackY), mapSize.height / 2 + slackY)
        return camera
    }
}

/// A continent with the current country lit up and the finished ones filled in.
/// Drawn in the app rather than with MapKit, whose labels would give the answer away.
struct ContinentMapView: View {
    let map: ContinentMap
    /// Codes of the countries in this round; the rest are drawn as plain land.
    let pool: Set<String>
    let marks: [String: MapQuizModel.Mark]
    var target: Country?
    /// Once answered, the target takes its mark's colour.
    var isAnswered = false

    @State private var camera: MapCamera
    @State private var move: Move?
    /// Resets itself when a gesture ends or is interrupted.
    @GestureState private var isGesturing = false

    init(map: ContinentMap, pool: Set<String>, marks: [String: MapQuizModel.Mark],
         target: Country? = nil, isAnswered: Bool = false) {
        self.map = map
        self.pool = pool
        self.marks = marks
        self.target = target
        self.isAnswered = isAnswered
        _camera = State(initialValue: MapCamera(mapSize: map.size))
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                draw(in: context, size: size, camera: liveCamera(in: size))
            }
            .contentShape(Rectangle())
            .gesture(zoomAndPan)
            .onChange(of: isGesturing) {
                guard !isGesturing else { return }
                camera = liveCamera(in: proxy.size)
                move = nil
            }
            .onTapGesture(count: 2) { location in
                withAnimation(.snappy) {
                    camera = camera.zoom > 1
                        ? MapCamera(mapSize: map.size)
                        : camera.zoomed(by: 3, around: location, in: proxy.size)
                }
            }
        }
        .background(MapColors.water)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        )
        .onChange(of: target) {
            camera = MapCamera(mapSize: map.size)
            move = nil
        }
        .accessibilityElement()
        .accessibilityLabel(target == nil
            ? "Map of \(map.continent.rawValue)"
            : "Map of \(map.continent.rawValue) with one country lit up")
        .accessibilityIdentifier("continentMap")
    }

    // MARK: - Gestures

    /// The pinch or drag in progress.
    private enum Move {
        case pinch(CGFloat, around: CGPoint)
        case drag(CGSize)
    }

    /// The camera including any gesture in progress.
    private func liveCamera(in size: CGSize) -> MapCamera {
        switch move {
        case .pinch(let factor, let anchor): camera.zoomed(by: factor, around: anchor, in: size)
        case .drag(let translation): camera.panned(by: translation, in: size)
        case nil: camera
        }
    }

    private var zoomAndPan: some Gesture {
        MagnifyGesture()
            .simultaneously(with: DragGesture())
            .updating($isGesturing) { _, state, _ in state = true }
            .onChanged { value in
                if let pinch = value.first {
                    move = .pinch(pinch.magnification, around: pinch.startLocation)
                } else if let drag = value.second {
                    // A finger left over from a pinch shouldn't turn it into a drag.
                    if case .pinch = move { return }
                    move = .drag(drag.translation)
                }
            }
    }

    // MARK: - Drawing

    private func draw(in context: GraphicsContext, size: CGSize, camera: MapCamera) {
        let transform = camera.transform(in: size)

        context.fill(map.land.applying(transform), with: .color(MapColors.otherLand))
        context.stroke(map.land.applying(transform), with: .color(MapColors.border.opacity(0.4)), lineWidth: 0.5)

        for (code, shape) in map.shapes where code != target?.code {
            let color = color(for: code)
            // A grey border would swallow the colour of small islands.
            let outline = marks[code] == nil ? MapColors.border : shape.halo == nil ? .black.opacity(0.25) : color
            fill(shape, with: color, in: context, transform: transform, outline: outline, lineWidth: 0.5)
        }

        guard let target, let shape = map.shapes[target.code] else { return }
        let highlight = color(for: target.code)
        if let halo = shape.halo {
            let area = halo.applying(transform)
            // One see-through layer, so the fill and its outline don't darken each other.
            var faded = context
            faded.opacity = 0.35
            faded.drawLayer { layer in
                layer.fill(area, with: .color(highlight))
                layer.stroke(area, with: .color(highlight),
                             style: StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round))
            }
        }
        fill(shape, with: highlight, in: context, transform: transform, outline: highlight, lineWidth: 1.5)

        if let closeUp = shape.closeUp {
            draw(closeUp, dot: shape.dot.applying(transform), highlight: highlight, in: context, size: size,
                 dots: map.shapes.filter { pool.contains($0.key) }.map { $0.value.dot.applying(transform) })
        }
    }

    private func fill(_ shape: ContinentMap.Shape, with color: Color, in context: GraphicsContext,
                      transform: CGAffineTransform, outline: Color, lineWidth: CGFloat) {
        let path = shape.path.applying(transform)
        context.fill(path, with: .color(color), style: FillStyle(eoFill: true))
        context.stroke(path, with: .color(outline), lineWidth: lineWidth)
        if shape.isSpeck {
            let dot = shape.dot.applying(transform)
            let circle = Path(ellipseIn: CGRect(x: dot.x - 3, y: dot.y - 3, width: 6, height: 6))
            context.fill(circle, with: .color(color))
            context.stroke(circle, with: .color(outline), lineWidth: lineWidth)
        }
    }

    /// The magnifying circle for a small country, joined to its place on the map.
    private func draw(_ closeUp: ContinentMap.CloseUp, dot: CGPoint, highlight: Color,
                      in context: GraphicsContext, size: CGSize, dots: [CGPoint]) {
        let circle = Self.closeUpFrame(in: size, target: dot, dots: dots)

        var line = Path()
        line.move(to: dot)
        line.addLine(to: CGPoint(x: circle.midX, y: circle.midY))
        context.stroke(line, with: .color(highlight.opacity(0.7)), lineWidth: 1.5)

        let scale = circle.width / ContinentMap.CloseUp.width
        let transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: circle.minX, ty: circle.minY)
        let edge = Path(ellipseIn: circle)
        context.fill(edge, with: .color(Color(.systemBackground)))
        context.drawLayer { layer in
            layer.clip(to: edge)
            layer.fill(edge, with: .color(MapColors.water))
            let land = closeUp.land.applying(transform)
            layer.fill(land, with: .color(MapColors.otherLand))
            layer.stroke(land, with: .color(MapColors.border), lineWidth: 0.5)
            let country = closeUp.country.applying(transform)
            layer.fill(country, with: .color(highlight), style: FillStyle(eoFill: true))
            // Thick enough to keep the smallest islands visible.
            layer.stroke(country, with: .color(highlight), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        context.stroke(edge, with: .color(highlight), lineWidth: 2.5)
    }

    /// Picks the corner that hides the fewest countries, then the one farthest from the target.
    static func closeUpFrame(in size: CGSize, target: CGPoint, dots: [CGPoint]) -> CGRect {
        let diameter = min(max(min(size.width, size.height) * 0.38, 90), 200)
        let inset: CGFloat = 10
        let corners = [inset, size.width - inset - diameter].flatMap { x in
            [inset, size.height - inset - diameter].map { y in
                CGRect(x: x, y: y, width: diameter, height: diameter)
            }
        }
        func distance(_ frame: CGRect, _ point: CGPoint) -> CGFloat {
            hypot(frame.midX - point.x, frame.midY - point.y)
        }
        func hidden(_ frame: CGRect) -> Int {
            dots.filter { distance(frame, $0) < diameter / 2 }.count
        }
        // Leave room for the halo around the target.
        let clear = corners.filter { distance($0, target) > diameter / 2 + 24 }
        return (clear.isEmpty ? corners : clear).min {
            (hidden($0), -distance($0, target)) < (hidden($1), -distance($1, target))
        } ?? corners[0]
    }

    private func color(for code: String) -> Color {
        guard pool.contains(code) else { return MapColors.otherLand }
        if code == target?.code, !isAnswered { return MapColors.highlight }
        return marks[code].map(MapColors.color(for:)) ?? MapColors.unanswered
    }
}

enum MapColors {
    static let water = Color(.systemTeal).opacity(0.18)
    static let otherLand = Color(.systemGray4)
    static let unanswered = Color(.secondarySystemGroupedBackground)
    static let border = Color(.systemGray)
    static let highlight = Color(.systemIndigo)

    static func color(for mark: MapQuizModel.Mark) -> Color {
        switch mark {
        case .firstTry: Color(.systemGreen)
        case .later: Color(.systemYellow)
        case .missed: Color(.systemRed)
        }
    }
}
