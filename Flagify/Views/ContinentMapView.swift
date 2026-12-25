import SwiftUI

/// One moment of the glow around the country being asked. Kept apart from the view so
/// the timing can be tested.
struct TargetPulse: Equatable {
    /// Seconds per pulse.
    static let period: TimeInterval = 1.6
    /// For Reduce Motion: a steady glow that is wide enough to stand out by itself.
    static let still = TargetPulse(spread: 0.55, strength: 0.75, lift: 0)

    /// How far the glow reaches: 0 at the outline, 1 at its widest.
    let spread: Double
    /// How strong the glow is. It fades as it spreads.
    let strength: Double
    /// How much lighter the country itself gets, from 0 to 1.
    let lift: Double

    init(at time: TimeInterval) {
        let phase = (time / Self.period).truncatingRemainder(dividingBy: 1)
        spread = 1 - (1 - phase) * (1 - phase)  // Quick at first, then slowing down.
        strength = 1 - phase
        lift = 0.5 - 0.5 * cos(2 * .pi * phase)
    }

    private init(spread: Double, strength: Double, lift: Double) {
        self.spread = spread
        self.strength = strength
        self.lift = lift
    }
}

/// A continent with the current country lit up and the finished ones filled in.
/// Drawn in the app rather than with MapKit, whose labels would give the answer away.
///
/// The map moves to each country by itself. A pinch, drag or double tap takes over until
/// the next one.
struct ContinentMapView: View {
    let map: ContinentMap
    /// Codes of the countries in this round; the rest are drawn as plain land.
    let pool: Set<String>
    let marks: [String: MapQuizModel.Mark]
    var target: Country?
    /// Tells apart two questions in a row about the same country.
    var questionNumber = 0
    /// Once answered, the target takes its mark's colour and stops glowing.
    var isAnswered = false
    /// False while another quiz is on screen, so the glow doesn't run unseen.
    var isActive = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera: MapCamera
    /// The move in progress, if the map is moving by itself.
    @State private var flight: MapFlight?
    /// Whether the map is on the current country, or on its way there.
    @State private var isFollowing = true
    @State private var move: Move?
    /// True when a new question came up under the finger: what is left of that gesture is ignored.
    @State private var isMoveStale = false
    /// Resets itself when a gesture ends or is interrupted.
    @GestureState private var isGesturing = false

    init(map: ContinentMap, pool: Set<String>, marks: [String: MapQuizModel.Mark],
         target: Country? = nil, questionNumber: Int = 0, isAnswered: Bool = false, isActive: Bool = true) {
        self.map = map
        self.pool = pool
        self.marks = marks
        self.target = target
        self.questionNumber = questionNumber
        self.isAnswered = isAnswered
        self.isActive = isActive
        _camera = State(initialValue: MapCamera(mapSize: map.size))
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let settled = flight?.to ?? liveCamera(in: size)
            TimelineView(.animation(paused: flight == nil)) { timeline in
                layers(camera: flight?.camera(at: timeline.date) ?? settled, settled: settled, size: size)
            }
            .contentShape(Rectangle())
            .gesture(zoomAndPan)
            .onTapGesture(count: 2) { doubleTap(at: $0, in: size) }
            .accessibilityElement()
            .accessibilityLabel(target == nil
                ? "Map of \(map.continent.rawValue)"
                : "Map of \(map.continent.rawValue) with one country lit up")
            .accessibilityIdentifier("continentMap")
            .overlay(alignment: .bottomTrailing) { viewButton(settled: settled, in: size) }
            .onAppear {
                // A moment on the whole continent first, to show where the country is.
                follow(in: size, after: 0.5 * demoSlow)
            }
            .onChange(of: Question(number: questionNumber, target: target)) { follow(in: size) }
            .onChange(of: size) { refit(in: size) }
            .onChange(of: isGesturing) {
                guard !isGesturing else { return }
                camera = liveCamera(in: size)
                move = nil
                isMoveStale = false
            }
        }
        .task(id: flight) {
            guard let flight else { return }
            try? await Task.sleep(for: .seconds(max(flight.end.timeIntervalSinceNow, 0)))
            guard !Task.isCancelled else { return }
            camera = flight.to
            self.flight = nil
        }
        .background(MapColors.water)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        )
    }

    /// Three layers, so the glow can move without redrawing the continent.
    /// - Parameter settled: Where the map will be once it stops moving. Decides how the
    ///   target is marked, so that doesn't change on the way.
    private func layers(camera: MapCamera, settled: MapCamera, size: CGSize) -> some View {
        let transform = camera.transform(in: size)
        let targetShape = target.flatMap { map.shapes[$0.code] }
        let closeUp = targetShape.flatMap { Self.closeUp(for: $0, camera: settled, in: size) }
        return ZStack {
            Canvas { context, _ in
                let t = CACurrentMediaTime()
                drawContinent(in: context, camera: camera, size: size)
                NSLog("COUNT %.2f %.1f %.3f", (CACurrentMediaTime() - t) * 1000, camera.zoom, t)
            }
            if let target, let shape = targetShape {
                let outline = TargetOutline(shape, transform: transform, settledScale: settled.scale(in: size))
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPulsing)) { timeline in
                    Canvas { context, _ in
                        let pulse = isPulsing
                            ? TargetPulse(at: timeline.date.timeIntervalSinceReferenceDate / demoSlow) : .still
                        draw(outline, color: color(for: target.code), pulse: isAnswered ? nil : pulse, in: context)
                    }
                }
                if let closeUp {
                    let place = settled.transform(in: size)
                    let circle = Self.closeUpFrame(
                        in: size, target: shape.dot.applying(place),
                        dots: map.shapes.filter { pool.contains($0.key) }.map { $0.value.dot.applying(place) }
                    )
                    Canvas { context, _ in
                        draw(closeUp, in: circle, dot: shape.dot.applying(transform),
                             highlight: color(for: target.code), context: context)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: closeUp == nil)
    }

    // MARK: - Moving to the country

    private struct Question: Equatable {
        let number: Int
        let target: Country?
    }

    /// Where the map goes by itself: the current country and what is around it.
    private func home(in size: CGSize) -> MapCamera {
        guard let shape = target.flatMap({ map.shapes[$0.code] }) else { return MapCamera(mapSize: map.size) }
        return MapCamera(framing: shape, on: map, in: size)
    }

    private func follow(in size: CGSize, after delay: TimeInterval = 0) {
        isMoveStale = isGesturing
        isFollowing = true
        fly(to: home(in: size), in: size, after: delay)
    }

    private func fly(to destination: MapCamera, in size: CGSize, after delay: TimeInterval = 0) {
        let current = flight?.camera(at: .now) ?? liveCamera(in: size)
        move = nil
        if reduceMotion || current == destination {
            camera = destination
            flight = nil
        } else {
            camera = current
            flight = MapFlight(from: current, to: destination, start: .now.addingTimeInterval(delay))
        }
    }

    /// Keeps the country in place when the map changes size, as it does for the keyboard.
    private func refit(in size: CGSize) {
        // Another mode on screen leaves this one no room.
        guard isFollowing, size.width > 1, size.height > 1 else { return }
        if flight != nil {
            flight?.to = home(in: size)
        } else {
            camera = home(in: size)
        }
    }

    /// Out to the whole continent, or back to the country.
    @ViewBuilder
    private func viewButton(settled: MapCamera, in size: CGSize) -> some View {
        // For a large country they are the same, so there is nowhere to go.
        let home = self.home(in: size)
        if target != nil, home.zoom > 1 || settled != home {
            Button {
                if isFollowing {
                    isFollowing = false
                    fly(to: MapCamera(mapSize: map.size), in: size)
                } else {
                    follow(in: size)
                }
            } label: {
                Image(systemName: isFollowing ? "arrow.down.right.and.arrow.up.left" : "scope")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(MapColors.highlight)
                    .frame(width: 40, height: 40)
                    .background(.regularMaterial, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel(isFollowing ? "Show the whole continent" : "Go to the lit-up country")
            .accessibilityIdentifier("mapViewButton")
        }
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

    private func doubleTap(at location: CGPoint, in size: CGSize) {
        let current = flight?.to ?? camera
        if current.zoom > 1 {
            isFollowing = false
            fly(to: MapCamera(mapSize: map.size), in: size)
        } else if home(in: size).zoom > 1 {
            follow(in: size)
        } else {
            isFollowing = false
            fly(to: current.zoomed(by: 3, around: location, in: size), in: size)
        }
    }

    /// Stops the map where it is, so a finger can take over.
    private func takeOver() {
        if let flight { camera = flight.camera(at: .now) }
        flight = nil
        isFollowing = false
    }

    private var zoomAndPan: some Gesture {
        MagnifyGesture()
            .simultaneously(with: DragGesture())
            .updating($isGesturing) { _, state, _ in state = true }
            .onChanged { value in
                if isMoveStale { return }
                if move == nil { takeOver() }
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

    /// Whether the target is glowing with movement.
    private var isPulsing: Bool { isActive && !isAnswered && !reduceMotion }

    /// Everything but the target. Skips what is out of view, so it keeps up while moving.
    private func drawContinent(in context: GraphicsContext, camera: MapCamera, size: CGSize) {
        let transform = camera.transform(in: size)
        let scale = camera.scale(in: size)
        guard scale > 0 else { return }
        // A little extra for the outlines and dots of countries just out of view.
        let visible = camera.visibleRect(in: size).insetBy(dx: -8 / scale, dy: -8 / scale)

        for land in map.land where land.bounds.intersects(visible) {
            // Too small to make out.
            if max(land.bounds.width, land.bounds.height) * scale < 0.7 { continue }
            let path = land.path.applying(transform)
            context.fill(path, with: .color(MapColors.otherLand))
            context.stroke(path, with: .color(MapColors.border.opacity(0.4)), lineWidth: 0.5)
        }

        for (code, shape) in map.shapes where code != target?.code && shape.bounds.intersects(visible) {
            let color = color(for: code)
            // A grey border would swallow the colour of small islands.
            let outline = marks[code] == nil ? MapColors.border : shape.halo == nil ? .black.opacity(0.25) : color
            fill(shape.path.applying(transform), dot: Self.dot(for: shape, transform: transform),
                 with: color, outline: outline, lineWidth: 0.5, in: context)
        }
    }

    /// A dot to draw on top of a country that is too small to see.
    private static func dot(for shape: ContinentMap.Shape, transform: CGAffineTransform) -> Path? {
        guard shape.size * transform.a < 4.2 else { return nil }
        let center = shape.dot.applying(transform)
        return Path(ellipseIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6))
    }

    /// Whether a country is hard to spot at this scale, even lit up.
    private static func isTiny(_ shape: ContinentMap.Shape, scale: CGFloat) -> Bool {
        shape.size * scale < 12
    }

    private func fill(_ country: Path, dot: Path?, with color: Color, outline: Color, lineWidth: CGFloat,
                      in context: GraphicsContext) {
        context.fill(country, with: .color(color), style: FillStyle(eoFill: true))
        context.stroke(country, with: .color(outline), lineWidth: lineWidth)
        if let dot {
            context.fill(dot, with: .color(color))
            context.stroke(dot, with: .color(outline), lineWidth: lineWidth)
        }
    }

    /// The target's outlines on screen, worked out once rather than for every frame.
    private struct TargetOutline {
        let country: Path
        let dot: Path?
        /// The area around a small or scattered country.
        let halo: Path?
        /// What the glow surrounds: the halo if there is one, otherwise the country.
        var edge: Path { halo ?? country }

        init(_ shape: ContinentMap.Shape, transform: CGAffineTransform, settledScale: CGFloat) {
            country = shape.path.applying(transform)
            dot = ContinentMapView.dot(for: shape, transform: transform)
            let isScattered = shape.size < 0.25 * max(shape.focus.width, shape.focus.height)
            let needsHalo = isScattered || ContinentMapView.isTiny(shape, scale: settledScale)
            halo = !needsHalo ? nil : shape.halo.map {
                let area = $0.applying(transform)
                return area.union(area.strokedPath(StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round)))
            }
        }
    }

    /// The target, above the other countries. It keeps a white edge once answered, to
    /// tell it from neighbours of the same colour, but only glows until then.
    private func draw(_ outline: TargetOutline, color: Color, pulse: TargetPulse?, in context: GraphicsContext) {
        if let pulse {
            // Wide faint strokes under narrow ones make a soft edge without a blur.
            let reach = 8 + 26 * pulse.spread
            for share in [1, 0.7, 0.4] {
                context.stroke(outline.edge, with: .color(color.opacity(0.4 * pulse.strength)),
                               style: StrokeStyle(lineWidth: reach * share, lineJoin: .round))
            }
        }
        context.stroke(outline.edge, with: .color(.white), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))
        if let halo = outline.halo {
            // Pale, whatever colours the neighbours are, so the country shows up on it.
            context.fill(halo, with: .color(.white.opacity(0.7)))
            context.fill(halo, with: .color(color.opacity(0.3)))
        }
        // A wider outline keeps the smallest islands visible.
        fill(outline.country, dot: outline.dot, with: color, outline: color,
             lineWidth: outline.halo == nil ? 0.5 : 1.5, in: context)
        if let pulse {
            context.fill(outline.country, with: .color(.white.opacity(0.35 * pulse.lift)),
                         style: FillStyle(eoFill: true))
        }
    }

    /// The magnifying circle for a small country, joined to its place on the map.
    private func draw(_ closeUp: ContinentMap.CloseUp, in circle: CGRect, dot: CGPoint, highlight: Color,
                      context: GraphicsContext) {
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

    /// The country's close-up, if it is still tiny with the map like this and the circle
    /// would show it much larger.
    static func closeUp(for shape: ContinentMap.Shape, camera: MapCamera, in size: CGSize) -> ContinentMap.CloseUp? {
        let scale = camera.scale(in: size)
        guard let closeUp = shape.closeUp, scale > 0, isTiny(shape, scale: scale),
              closeUpDiameter(in: size) / closeUp.side >= 2 * scale else { return nil }
        return closeUp
    }

    private static func closeUpDiameter(in size: CGSize) -> CGFloat {
        min(max(min(size.width, size.height) * 0.38, 90), 200)
    }

    /// Picks the corner that hides the fewest countries, then the one farthest from the
    /// target. The bottom right corner is left to the button.
    static func closeUpFrame(in size: CGSize, target: CGPoint, dots: [CGPoint]) -> CGRect {
        let diameter = closeUpDiameter(in: size)
        let inset: CGFloat = 10
        let right = size.width - inset - diameter, bottom = size.height - inset - diameter
        let corners = [(inset, inset), (inset, bottom), (right, inset)].map {
            CGRect(x: $0.0, y: $0.1, width: diameter, height: diameter)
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
