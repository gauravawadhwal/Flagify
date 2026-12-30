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
///
/// The same map is an atlas when `atlas` is set: every country has a colour, and tapping
/// one makes it the target.
struct ContinentMapView: View {
    struct Atlas {
        /// Whether to write the names on the map. The target always has its name.
        var showsNames: Bool
        /// Called with the country or territory under a tap, or nil for the sea.
        var onTap: (Country?) -> Void
    }

    let map: ContinentMap
    /// Codes of the places in this round; the rest are drawn as plain land.
    let pool: Set<String>
    let marks: [String: MapQuizModel.Mark]
    var target: Country?
    /// Tells apart two questions in a row about the same country.
    var questionNumber = 0
    /// Once answered, the target takes its mark's colour and stops glowing.
    var isAnswered = false
    /// False while another quiz is on screen, so the glow doesn't run unseen.
    var isActive = true
    /// The capitals to mark, or nil for none.
    var capitals: CapitalMarks?
    var atlas: Atlas?
    /// The seas, rivers, mountains and so on to show instead of the countries, or nil for none.
    var landmarks: LandmarkLayer?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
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
    /// The names in the atlas, prepared once per size of the view.
    @State private var names: [String: Name] = [:]
    /// The names of the countries when the atlas shows landmarks.
    @State private var countryNames: [String: Name] = [:]
    /// The scale from which each capital's star shows, if the atlas shows them all.
    @State private var stars: [String: CGFloat] = [:]
    @State private var labelStyle = MapLabelStyle()
    /// The countries named around the lit-up landmark, once they are worked out.
    @State private var hints: Hints?
    /// Names for what is in view while the place of its own name isn't, or has no room for it yet.
    @State private var extras = VisibleNames.Extras()
    /// Goes up when the names above are worked out again.
    @State private var namesVersion = 0
    @State private var pictures = PictureCache()

    init(map: ContinentMap, pool: Set<String>, marks: [String: MapQuizModel.Mark],
         target: Country? = nil, questionNumber: Int = 0, isAnswered: Bool = false, isActive: Bool = true,
         capitals: CapitalMarks? = nil, atlas: Atlas? = nil, landmarks: LandmarkLayer? = nil) {
        self.map = map
        self.pool = pool
        self.marks = marks
        self.target = target
        self.questionNumber = questionNumber
        self.isAnswered = isAnswered
        self.isActive = isActive
        self.capitals = capitals
        self.atlas = atlas
        self.landmarks = landmarks
        _camera = State(initialValue: MapCamera(landmarks?.map.bounds(on: map) ?? map.bounds))
    }

    /// Landmarks need more of the surroundings than the countries do.
    private var bounds: MapBounds { landmarks?.map.bounds(on: map) ?? map.bounds }
    /// All of it in view.
    private var whole: MapCamera { MapCamera(bounds) }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let settled = flight?.to ?? liveCamera(in: size)
            // Read here, because a Canvas doesn't notice when they change.
            let names = names, countryNames = countryNames, stars = stars, hints = hints, extras = extras
            TimelineView(.animation(paused: flight == nil)) { timeline in
                let camera = flight?.camera(at: timeline.date) ?? settled
                ZStack {
                    layers(camera: camera, settled: settled, names: names, countryNames: countryNames, stars: stars,
                           hints: hints, extras: extras, size: size)
                    extraNames(extras, camera: camera, size: size)
                }
            }
            .contentShape(Rectangle())
            .gesture(zoomAndPan)
            .onTapGesture(count: 2) { doubleTap(at: $0, in: size) }
            // After the double tap, which it has to wait for.
            .gesture(SpatialTapGesture().onEnded { tap(at: $0.location, in: size) },
                     including: atlas == nil ? .subviews : .all)
            .accessibilityElement()
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(spokenValue)
            .accessibilityIdentifier("continentMap")
            .overlay(alignment: .bottomTrailing) { viewButton(settled: settled, in: size) }
            .onAppear {
                // A moment on the whole continent first, to show where the country is.
                follow(in: size, after: 0.5)
            }
            .onChange(of: bounds) { rebound(in: size) }
            .onChange(of: Question(number: questionNumber, target: target, landmark: landmarks?.target)) {
                // Tapping the sea in the atlas only puts the light out.
                if atlas == nil || targetPlace != nil { follow(in: size) }
            }
            .onChange(of: LabelLook(size: size, typeSize: typeSize, colorScheme: colorScheme, displayScale: displayScale,
                                    showsCapitals: showsAllCapitals, showsLandmarks: landmarks != nil),
                      initial: true) { placeLabels(in: size) }
            .onChange(of: size) { refit(in: size) }
            .onChange(of: viewCue(settled, in: size), initial: true) { findExtras(for: settled, in: size) }
            .task(id: HintCue(landmark: landmarks?.showsCountries == true ? landmarks?.target : nil, size: size,
                              typeSize: typeSize, colorScheme: colorScheme, displayScale: displayScale)) {
                await findHints(in: size)
            }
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

    private var spokenLabel: String {
        let name = "Map of \(map.continent.rawValue)"
        return targetPlace == nil || atlas != nil ? name : name + " with one place lit up"
    }

    /// The lit-up country. In the quiz, that would be the answer.
    private var spokenValue: String {
        if atlas != nil, let landmark = landmarks?.target { return landmark.name }
        if let hints, landmarks?.showsCountries == true, hints.landmark == landmarks?.target, !hints.names.isEmpty {
            return "Near " + hints.names.map { $0.name.label.lines.joined(separator: " ") }.formatted(.list(type: .and))
        }
        guard atlas != nil, let target else { return "" }
        let capital = capitals?.namesTarget == true ? target.capital.map { ", capital \($0.name)" } : nil
        return target.fullName + (capital ?? "")
    }

    /// What the lit-up country, territory or landmark covers.
    private var targetPlace: CGRect? {
        if let landmarks { return landmarks.targetShape?.focus }
        return target.flatMap { map.shapes[$0.code]?.focus }
    }

    @ViewBuilder
    private func layers(camera: MapCamera, settled: MapCamera, names: [String: Name], countryNames: [String: Name],
                        stars: [String: CGFloat], hints: Hints?, extras: VisibleNames.Extras, size: CGSize) -> some View {
        if let landmarks {
            landmarkLayers(landmarks, camera: camera, settled: settled, names: names, countryNames: countryNames,
                           hints: hints, extras: extras, size: size)
        } else {
            countryLayers(camera: camera, settled: settled, names: names, stars: stars, extras: extras, size: size)
        }
    }

    /// Separate layers, so the glow can move without redrawing the continent.
    /// - Parameter settled: Where the map will be once it stops moving. Decides how the
    ///   target is marked, so that doesn't change on the way.
    private func countryLayers(camera: MapCamera, settled: MapCamera, names: [String: Name],
                               stars: [String: CGFloat], extras: VisibleNames.Extras, size: CGSize) -> some View {
        let transform = camera.transform(in: size)
        let targetShape = target.flatMap { map.shapes[$0.code] }
        let closeUp = targetShape.flatMap { shape in
            // Someone who has moved on in the atlas doesn't need it any more.
            atlas != nil && !settled.visibleRect(in: size).contains(shape.dot)
                ? nil : Self.closeUp(for: shape, camera: settled, in: size)
        }
        return ZStack {
            Canvas { context, _ in drawContinent(in: context, camera: camera, size: size) }
            if let target, let shape = targetShape {
                let outline = TargetOutline(shape, transform: transform, settledScale: settled.scale(in: size))
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPulsing)) { timeline in
                    Canvas { context, _ in
                        let pulse = isPulsing
                            ? TargetPulse(at: timeline.date.timeIntervalSinceReferenceDate) : .still
                        draw(outline, color: color(for: target.code), pulse: isAnswered ? nil : pulse, in: context)
                    }
                }
            }
            if atlas != nil || capitals?.showsTarget == true {
                Canvas { context, _ in
                    drawNames(names, stars: stars, extras: extras, in: context, camera: camera, settled: settled, size: size,
                              hasCloseUp: closeUp != nil)
                }
            }
            if let target, let shape = targetShape {
                if let closeUp {
                    let place = settled.transform(in: size)
                    let circle = Self.closeUpFrame(
                        in: size, target: shape.dot.applying(place),
                        dots: map.shapes.filter { pool.contains($0.key) }.map { $0.value.dot.applying(place) }
                    )
                    Canvas { context, _ in
                        draw(closeUp, in: circle, dot: shape.dot.applying(transform),
                             highlight: color(for: target.code), context: context)
                        drawCapital(of: target, inCloseUp: circle, in: context)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: closeUp == nil)
    }

    /// The seas go under the land, then mountains and deserts on it, then rivers and lakes. The
    /// lit-up landmark is on top of the others of its sort.
    private func landmarkLayers(_ landmarks: LandmarkLayer, camera: MapCamera, settled: MapCamera,
                                names: [String: Name], countryNames: [String: Name], hints: Hints?,
                                extras: VisibleNames.Extras, size: CGSize) -> some View {
        let transform = camera.transform(in: size)
        let visible = camera.visibleRect(in: size).insetBy(dx: -12 / max(transform.a, 0.001), dy: -12 / max(transform.a, 0.001))
        let shape = landmarks.targetShape
        let kind = shape?.landmark.kind
        let countries = landmarks.showsCountries && hints?.landmark == landmarks.target ? hints : nil
        let target = TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPulsing)) { timeline in
            Canvas { context, _ in
                guard let shape else { return }
                let pulse = isPulsing
                    ? TargetPulse(at: timeline.date.timeIntervalSinceReferenceDate) : .still
                landmarks.drawTarget(shape, pulse: landmarks.isAnswered ? nil : pulse, in: context, transform: transform,
                                     settledScale: settled.scale(in: size), visible: visible, zoom: camera.zoom)
            }
        }
        return ZStack {
            Canvas { context, _ in landmarks.drawSeas(in: context, transform: transform) }
            if kind?.isSea == true { target }
            Canvas { context, _ in
                drawContinent(in: context, camera: camera, size: size)
                landmarks.drawGround(in: context, transform: transform, visible: visible, zoom: camera.zoom)
            }
            if kind?.isWater == false { target }
            Canvas { context, _ in
                landmarks.drawFreshWater(in: context, transform: transform, visible: visible, zoom: camera.zoom)
            }
            if kind == .river || kind == .lake { target }
            if let countries {
                Canvas { context, _ in
                    drawHints(countries.names + countries.others, extras: extras, in: context, transform: transform,
                              settledScale: settled.scale(in: size), size: size)
                }
                .transition(.opacity)
            }
            if atlas != nil {
                Canvas { context, _ in
                    drawLandmarkNames(names, countries: countryNames, extras: extras, lit: shape, in: context,
                                      camera: camera, settled: settled, size: size)
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: countries?.landmark)
    }

    // MARK: - Moving to the country

    private struct Question: Equatable {
        let number: Int
        let target: Country?
        let landmark: Landmark?
    }

    /// Where the map goes by itself: the current country and what is around it.
    private func home(in size: CGSize) -> MapCamera {
        if let landmarks {
            guard let shape = landmarks.targetShape else { return whole }
            let close = MapCamera(framing: shape.focus, within: bounds, in: size)
            return atlas == nil ? close : resting(in: size).moved(to: shape.focus, from: close, in: size)
        }
        guard let shape = target.flatMap({ map.shapes[$0.code] }) else { return whole }
        if atlas != nil { return resting(in: size).moved(to: shape, on: map, in: size) }
        return MapCamera(framing: shape, on: map, in: size)
    }

    private func follow(in size: CGSize, after delay: TimeInterval = 0) {
        isMoveStale = isGesturing
        isFollowing = true
        fly(to: home(in: size), in: size, after: delay)
    }

    /// The atlas went from countries to landmarks or back, which don't end at the same edge.
    private func rebound(in size: CGSize) {
        if targetPlace != nil { follow(in: size) } else { fly(to: resting(in: size), in: size) }
    }

    /// Where the map is, or will be once it stops moving by itself.
    private func resting(in size: CGSize) -> MapCamera {
        let last = flight?.to ?? camera
        return last.zoom > 1 ? last.within(bounds, in: size) : whole
    }

    private func fly(to destination: MapCamera, in size: CGSize, after delay: TimeInterval = 0) {
        let current = (flight?.camera(at: .now) ?? liveCamera(in: size)).within(bounds, in: size)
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
        // The atlas can be zoomed in without a country to go back to.
        let zoomsOut = atlas == nil ? isFollowing : settled.zoom > 1
        let isUseful = atlas == nil
            ? targetPlace != nil && (home.zoom > 1 || settled != home)
            : zoomsOut || home.zoom > 1
        if isUseful {
            Button {
                if zoomsOut {
                    isFollowing = false
                    fly(to: whole, in: size)
                } else {
                    follow(in: size)
                }
            } label: {
                Image(systemName: zoomsOut ? "arrow.down.right.and.arrow.up.left" : "scope")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(MapColors.highlight)
                    .frame(width: 40, height: 40)
                    .background(.regularMaterial, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel(zoomsOut ? "Show the whole continent" : "Go to the lit-up place")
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
            fly(to: whole, in: size)
        } else if atlas == nil, home(in: size).zoom > 1 {
            follow(in: size)
        } else {
            isFollowing = false
            fly(to: current.zoomed(by: 3, around: location, in: size), in: size)
        }
    }

    private func tap(at location: CGPoint, in size: CGSize) {
        let current = flight?.camera(at: .now) ?? camera
        let point = location.applying(current.transform(in: size).inverted())
        if let landmarks {
            let isLand = map.isLand(at: point)
            landmarks.onTap?(landmarks.map.landmark(at: point, scale: current.scale(in: size), isLand: isLand))
            return
        }
        atlas?.onTap(map.country(at: point, scale: current.scale(in: size)))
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
    private var isPulsing: Bool {
        isActive && !isAnswered && landmarks?.isAnswered != true && !reduceMotion && atlas == nil
    }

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
            context.fill(path, with: .color(landmarks == nil ? MapColors.otherLand : LandmarkColors.otherLand))
            context.stroke(path, with: .color(MapColors.border.opacity(0.4)), lineWidth: 0.5)
        }

        // Dots go on top, or a surrounding country could cover them.
        var dots: [(path: Path, color: Color, outline: Color)] = []
        for (code, shape) in map.shapes where code != target?.code && shape.bounds.intersects(visible) {
            let color = color(for: code)
            // A grey border would swallow the colour of small islands.
            let outline = landmarks != nil ? MapColors.border.opacity(0.55) : marks[code] == nil ? MapColors.border : shape.halo == nil ? .black.opacity(0.25) : color
            fill(shape.path.applying(transform), with: color, outline: outline, lineWidth: 0.5, in: context)
            if landmarks == nil, let dot = Self.dot(for: shape, transform: transform) { dots.append((dot, color, outline)) }
        }
        for dot in dots {
            fill(dot.path, with: dot.color, outline: dot.outline, lineWidth: 0.5, in: context)
        }
    }

    // MARK: - Names

    private struct Name {
        let label: MapLabel
        let picture: MapLabelStyle.Picture
    }

    /// What the names' places and pictures depend on.
    private struct LabelLook: Equatable {
        let size: CGSize
        let typeSize: DynamicTypeSize
        let colorScheme: ColorScheme
        let displayScale: CGFloat
        let showsCapitals: Bool
        let showsLandmarks: Bool
    }

    private var showsAllCapitals: Bool { capitals?.showsAll == true }

    private func placeLabels(in size: CGSize) {
        guard atlas != nil else { return }
        defer {
            pictures.all = [:]
            extras = VisibleNames.Extras()
            namesVersion += 1
        }
        let style = MapLabelStyle()
        labelStyle = style
        let wholeScale = whole.scale(in: size)
        countryNames = [:]
        if let landmarks {
            let water = MapLabelStyle(isItalic: true)
            stars = [:]
            let labels = landmarks.map.placeLabels(wholeScale: wholeScale) { lines, isWater in
                (isWater ? water : style).measure(lines)
            }
            let small = MapLabelStyle(weight: .medium)
            countryNames = landmarks.map.placeCountries(on: map, around: Array(labels.values), wholeScale: wholeScale,
                                                        measure: small.measure).mapValues {
                Name(label: $0, picture: small.picture(of: $0, color: Self.quietName, colorScheme: colorScheme,
                                                       displayScale: displayScale))
            }
            names = labels.reduce(into: [:]) { names, item in
                guard let kind = Landmark.byID[item.key]?.kind else { return }
                names[item.key] = Name(label: item.value, picture: (kind.isWater ? water : style).picture(
                    of: item.value, color: LandmarkColors.name(kind), colorScheme: colorScheme, displayScale: displayScale
                ))
            }
            return
        }
        let labels: [String: MapLabel]
        if showsAllCapitals {
            let placed = CapitalLabels.place(on: map, wholeScale: wholeScale, measure: style.measure)
            labels = placed.names
            stars = placed.stars
        } else {
            labels = MapLabel.place(on: map, wholeScale: wholeScale, measure: style.measure)
            stars = [:]
        }
        names = labels.mapValues {
            Name(label: $0, picture: style.picture(of: $0, colorScheme: colorScheme, displayScale: displayScale))
        }
    }

    private func drawNames(_ names: [String: Name], stars: [String: CGFloat], extras: VisibleNames.Extras, in context: GraphicsContext,
                           camera: MapCamera, settled: MapCamera, size: CGSize, hasCloseUp: Bool) {
        let transform = camera.transform(in: size)
        let scale = camera.scale(in: size)
        let wholeScale = whole.scale(in: size)
        let settledScale = settled.scale(in: size)
        let view = CGRect(origin: .zero, size: size)

        func opacity(from minScale: CGFloat) -> Double {
            Self.nameOpacity(from: minScale, scale: scale, settledScale: settledScale, wholeScale: wholeScale)
        }

        // What belongs to the target always shows, and the rest makes way for it.
        var taken: [CGRect] = []
        let star = target.flatMap { targetStar(of: $0, transform: transform, hasCloseUp: hasCloseUp) }
        if atlas != nil, !showsAllCapitals, let target, let label = names[target.code]?.label,
           let shape = map.shapes[target.code] {
            let place = Self.targetNamePlace(label, on: shape, transform: transform, settledScale: settledScale, clearOf: star)
            let center = CGPoint(x: place.frame.midX, y: place.frame.midY)
            if place.isOnTop {
                labelStyle.draw(label, at: center, color: .white, edge: MapColors.highlight, in: context)
            } else {
                labelStyle.draw(label, at: center, in: context)
            }
            taken.append(place.frame)
        }
        if let star, let capital = target?.capital {
            CapitalStar.draw(at: CGPoint(x: star.midX, y: star.midY), isTarget: true, in: context)
            let inside = view.insetBy(dx: 2, dy: 2)
            taken.append(star)
            // Singapore is already written there.
            if showsAllCapitals || atlas == nil || capital.name != target?.name,
               let name = drawCapitalName(capital, besides: CGPoint(x: star.midX, y: star.midY),
                                          clearOf: Array(taken.dropLast()), in: context,
                                          fits: { inside.contains($0) }) {
                taken.append(name)
            }
        }

        for (code, minScale) in stars where code != target?.code && minScale <= scale * 1.001 {
            guard let dot = Capital.dots[code] else { continue }
            let center = dot.point.applying(transform)
            guard view.insetBy(dx: -6, dy: -6).contains(center),
                  !taken.contains(where: { $0.contains(center) }) else { continue }
            CapitalStar.draw(at: center, isTarget: false, opacity: opacity(from: minScale), in: context)
        }
        guard atlas?.showsNames == true else { return }
        let extras = extras.frames(transform), buttons = Self.buttons(in: size, isShown: settled.zoom > 1)
        taken += extras.values
        for (code, name) in names where code != target?.code && name.label.minScale <= scale * 1.001 && extras[code] == nil {
            let frame = name.label.frame(transform), strength = VisibleNames.strength(frame, in: size, clearOf: buttons)
            guard strength > 0, !taken.contains(where: { $0.intersects(frame) }) else { continue }
            name.picture.draw(at: name.label.center(transform), opacity: opacity(from: name.label.minScale) * strength, in: context)
        }
    }

    private func drawLandmarkNames(_ names: [String: Name], countries: [String: Name], extras: VisibleNames.Extras,
                                   lit shape: LandmarkMap.Shape?, in context: GraphicsContext, camera: MapCamera, settled: MapCamera, size: CGSize) {
        let transform = camera.transform(in: size)
        let scale = camera.scale(in: size)
        let view = CGRect(origin: .zero, size: size)
        var taken: CGRect?
        if let shape, let label = names[shape.landmark.id]?.label,
           let center = shape.targetSpot(for: label, in: view, transform: transform) {
            let isBeside = shape.landmark.kind == .lake
            labelStyle.draw(label, at: center, color: isBeside ? .primary : .white,
                            edge: isBeside ? Color(MapColors.nameEdge) : MapColors.highlight, in: context)
            taken = CGRect(x: center.x - label.size.width / 2, y: center.y - label.size.height / 2,
                           width: label.size.width, height: label.size.height)
        }
        guard atlas?.showsNames == true else { return }
        let settledScale = settled.scale(in: size), wholeScale = whole.scale(in: size)
        let extras = extras.frames(transform), buttons = Self.buttons(in: size, isShown: settled.zoom > 1)
        let covered = [taken].compactMap { $0 } + extras.values
        func draw(_ name: Name) {
            guard name.label.minScale <= scale * 1.001 else { return }
            let frame = name.label.frame(transform), strength = VisibleNames.strength(frame, in: size, clearOf: buttons)
            guard strength > 0, !covered.contains(where: { $0.intersects(frame) }) else { return }
            let opacity = Self.nameOpacity(from: name.label.minScale, scale: scale, settledScale: settledScale,
                                           wholeScale: wholeScale)
            name.picture.draw(at: name.label.center(transform), opacity: opacity * strength, in: context)
        }
        for (code, name) in countries where extras[code] == nil { draw(name) }
        for (id, name) in names where id != shape?.landmark.id && extras[id] == nil { draw(name) }
    }

    // MARK: - Names for what is in view

    /// The pictures of the extra names, which come and go as the map moves.
    private final class PictureCache {
        var all: [String: MapLabelStyle.Picture] = [:]
    }

    /// Changes when the map has moved so far that other names may fit, and when it comes to rest.
    private struct ViewCue: Equatable {
        let zoom: Int
        let x: Int
        let y: Int
        let size: CGSize
        let isMoving: Bool
        let isFollowing: Bool
        let target: Country?
        let landmark: Landmark?
        let showsNames: Bool
        let version: Int

        init(_ camera: MapCamera, in size: CGSize, isMoving: Bool, isFollowing: Bool, target: Country?, landmark: Landmark?,
             showsNames: Bool, version: Int) {
            let scale = camera.scale(in: size)
            // Steps of a tenth in zoom, and of a tenth of the view.
            zoom = Int((log(max(camera.zoom, 0.01)) * 10).rounded())
            x = Int((camera.center.x * scale / max(size.width * 0.1, 1)).rounded())
            y = Int((camera.center.y * scale / max(size.height * 0.1, 1)).rounded())
            self.size = size
            self.isMoving = isMoving
            self.isFollowing = isFollowing
            self.target = target
            self.landmark = landmark
            self.showsNames = showsNames
            self.version = version
        }
    }

    private func viewCue(_ settled: MapCamera, in size: CGSize) -> ViewCue {
        ViewCue(settled, in: size, isMoving: isGesturing, isFollowing: isFollowing, target: target,
                landmark: landmarks?.target, showsNames: showsExtraNames, version: namesVersion)
    }

    /// Whether this map has names to add to. Among capitals, the stars say where the names go.
    private var showsExtraNames: Bool {
        atlas.map { $0.showsNames && !showsAllCapitals } ?? (landmarks?.showsCountries == true)
    }

    /// The corner that the button to zoom out covers.
    private static func buttons(in size: CGSize, isShown: Bool) -> [CGRect] {
        isShown ? [CGRect(x: size.width - 60, y: size.height - 60, width: 60, height: 60)] : []
    }

    /// Gives every country and landmark in view a name, if there is room for it.
    private func findExtras(for camera: MapCamera, in size: CGSize) {
        guard showsExtraNames, size.width > 1, size.height > 1 else {
            if extras != VisibleNames.Extras() { extras = VisibleNames.Extras() }
            return
        }
        let found = atlas == nil ? extrasInGame(for: camera, in: size) : extrasInAtlas(for: camera, in: size)
        guard found != extras else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { extras = found }
    }

    private func extrasInAtlas(for camera: MapCamera, in size: CGSize) -> VisibleNames.Extras {
        let transform = camera.transform(in: size), view = CGRect(origin: .zero, size: size)
        var taken = Self.buttons(in: size, isShown: camera.zoom > 1)
        if let landmarks {
            var lit: String?
            if let shape = landmarks.targetShape, let label = names[shape.landmark.id]?.label,
               let center = shape.targetSpot(for: label, in: view, transform: transform) {
                lit = shape.landmark.id
                taken.append(CGRect(x: center.x - label.size.width / 2, y: center.y - label.size.height / 2,
                                    width: label.size.width, height: label.size.height))
            }
            let water = MapLabelStyle(isItalic: true)
            var visible = VisibleNames(map: map, camera: camera, view: size, taken: taken)
            return visible.fill(around: extras, landmarks: landmarks.map, landmarkNames: names.mapValues(\.label),
                                countryNames: countryNames.mapValues(\.label), lit: lit,
                                // With the whole map in view, the landmarks have it to themselves.
                                namesCountries: camera.zoom > 1.1,
                                measureLandmark: { ($1 ? water : labelStyle).measure($0) }, measure: Self.measure(weight: .medium))
        }
        var lit: String?
        if let target, let shape = map.shapes[target.code], let label = names[target.code]?.label {
            // The same places as in `drawNames`.
            let center = shape.dot.applying(transform)
            let hasCloseUp = view.contains(center) && Self.closeUp(for: shape, camera: camera, in: size) != nil
            let star = targetStar(of: target, transform: transform, hasCloseUp: hasCloseUp)
            let name = Self.targetNamePlace(label, on: shape, transform: transform, settledScale: camera.scale(in: size), clearOf: star).frame
            if name.intersects(view) {
                lit = target.code
                taken.append(name)
            }
            if let star, let capital = target.capital {
                let inside = view.insetBy(dx: 2, dy: 2)
                taken.append(star)
                if let frame = capitalNameFrame(capital, besides: CGPoint(x: star.midX, y: star.midY), clearOf: [name],
                                                fits: { inside.contains($0) }) {
                    taken.append(frame)
                }
            }
            if hasCloseUp {
                let dots = map.shapes.filter { pool.contains($0.key) }.map { $0.value.dot.applying(transform) }
                taken.append(Self.closeUpFrame(in: size, target: center, dots: dots))
            }
        }
        var visible = VisibleNames(map: map, camera: camera, view: size, taken: taken)
        return visible.fill(around: extras, countryNames: names.mapValues(\.label), lit: lit, measure: Self.measure(weight: .semibold))
    }

    private static func measure(weight: UIFont.Weight) -> VisibleNames.Measure {
        let normal = MapLabelStyle(weight: weight), small = MapLabelStyle(weight: weight, isSmall: true)
        return { lines, isSmall in (isSmall ? small : normal).measure(lines) }
    }

    /// In the game, only once someone looks around: where the map stops by itself it stays calm.
    private func extrasInGame(for camera: MapCamera, in size: CGSize) -> VisibleNames.Extras {
        guard !isFollowing, let landmark = landmarks?.target, let hints, hints.landmark == landmark else { return .init() }
        let back = camera.transform(in: size).inverted()
        var visible = VisibleNames(map: map, camera: camera, view: size, taken: CountryHints.buttons(in: size))
        let own = Dictionary((hints.names + hints.others).map { ($0.code, $0.name.label) }, uniquingKeysWith: { first, _ in first })
        return visible.fill(
            around: extras, countryNames: own, skipping: CountryHints.secrets(for: landmark, on: map),
            measure: Self.measure(weight: .medium),
            avoiding: { hints.cover.isMarked(in: $0.applying(back)) }
        )
    }

    /// Drawn as views, so that they can fade in.
    private func extraNames(_ extras: VisibleNames.Extras, camera: MapCamera, size: CGSize) -> some View {
        let transform = camera.transform(in: size)
        let buttons = atlas == nil ? CountryHints.buttons(in: size) : Self.buttons(in: size, isShown: camera.zoom > 1)
        return ZStack {
            // By their spots, so a name that moves fades over rather than slides across the map.
            ForEach(extras.all, id: \.spot) { extra in
                if extra.label.minScale <= transform.a * 1.001 {
                    let drawn = picture(of: extra)
                    drawn.image
                        .resizable()
                        .frame(width: drawn.size.width, height: drawn.size.height)
                        .opacity(VisibleNames.strength(extra.label.frame(transform), in: size, clearOf: buttons))
                        .position(extra.label.center(transform))
                        .transition(.opacity)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    private func picture(of extra: VisibleNames.Extra) -> MapLabelStyle.Picture {
        let key = extra.id + "|" + extra.label.lines.joined(separator: "|") + (extra.isSmall ? "|small" : "")
        if let known = pictures.all[key] { return known }
        let kind = Landmark.byID[extra.id]?.kind
        let style = kind.map { MapLabelStyle(isItalic: $0.isWater) }
            ?? MapLabelStyle(weight: landmarks == nil ? .semibold : .medium, isSmall: extra.isSmall)
        let color = kind.map(LandmarkColors.name) ?? (landmarks == nil ? .label : Self.quietName)
        let picture = style.picture(of: extra.label, color: color, colorScheme: colorScheme, displayScale: displayScale)
        pictures.all[key] = picture
        return picture
    }

    // MARK: - Countries around a landmark

    private struct Hints {
        let landmark: Landmark
        let names: [Hint]
        /// Those that only show when zooming in further.
        let others: [Hint]
        /// Where the landmark is, which the names shouldn't cover.
        let cover: LandGrid
    }

    private struct Hint {
        /// The country's.
        let code: String
        let name: Name
    }

    /// The same grey as other small print.
    private static let quietName = UIColor.label.withAlphaComponent(0.65)

    /// What the names depend on. Without a landmark, there are none.
    private struct HintCue: Equatable {
        let landmark: Landmark?
        let size: CGSize
        let typeSize: DynamicTypeSize
        let colorScheme: ColorScheme
        let displayScale: CGFloat
    }

    /// Works out off the main thread where the names go: it tries hundreds of places.
    private func findHints(in size: CGSize) async {
        guard let landmarks, landmarks.showsCountries, let shape = landmarks.targetShape,
              size.width > 1, size.height > 1 else { return }
        let map = map, camera = home(in: size), style = MapLabelStyle(weight: .medium)
        let color = Self.quietName, colorScheme = colorScheme, displayScale = displayScale
        let found = await Task.detached(priority: .userInitiated) {
            // The pictures of dozens of names would hold up the map on its way there.
            func name(_ label: MapLabel) -> Name {
                Name(label: label, picture: style.picture(of: label, color: color, colorScheme: colorScheme,
                                                          displayScale: displayScale))
            }
            let near = CountryHints.place(around: shape, on: map, camera: camera, in: size,
                                          clearOf: CountryHints.buttons(in: size), measure: style.measure)
            let others = CountryHints.others(than: near, around: shape, on: map, camera: camera, in: size,
                                             measure: style.measure)
            var cover = LandGrid(size: map.size, land: [shape.area], countries: [])
            cover.mark(shape.lines)
            return Hints(landmark: shape.landmark, names: near.map { Hint(code: $0.country.code, name: name($0.label)) },
                         others: others.map { Hint(code: $0.country.code, name: name($0.label)) }, cover: cover)
        }.value
        guard !Task.isCancelled else { return }
        pictures.all = [:]
        extras = VisibleNames.Extras()
        hints = found
        namesVersion += 1
    }

    /// The names stay on their countries while the map moves. One that would be cut off at the
    /// edge, or run under a button, goes away.
    private func drawHints(_ hints: [Hint], extras: VisibleNames.Extras, in context: GraphicsContext, transform: CGAffineTransform,
                           settledScale: CGFloat, size: CGSize) {
        let wholeScale = whole.scale(in: size)
        let buttons = CountryHints.buttons(in: size), taken = extras.frames(transform)
        for hint in hints where hint.name.label.minScale <= transform.a * 1.001 && taken[hint.code] == nil {
            let name = hint.name, frame = name.label.frame(transform)
            let strength = VisibleNames.strength(frame, in: size, clearOf: buttons)
            guard strength > 0, !taken.values.contains(where: { $0.intersects(frame) }) else { continue }
            let opacity = Self.nameOpacity(from: name.label.minScale, scale: transform.a, settledScale: settledScale,
                                           wholeScale: wholeScale)
            name.picture.draw(at: name.label.center(transform), opacity: strength * opacity, in: context)
        }
    }

    /// Things that aren't there from the start fade in as they get their room, and are fully
    /// there once the map stops.
    private static func nameOpacity(from minScale: CGFloat, scale: CGFloat, settledScale: CGFloat,
                                    wholeScale: CGFloat) -> Double {
        let ramp = min(settledScale / minScale - 1, 0.06)
        let isFading = ramp > 0.001 && minScale > wholeScale * 1.001
        return isFading ? min(Double((scale / minScale - 1) / ramp), 1) : 1
    }

    /// Where the target's name goes, and whether that is on the country itself.
    private static func targetNamePlace(_ label: MapLabel, on shape: ContinentMap.Shape, transform: CGAffineTransform,
                                        settledScale: CGFloat, clearOf star: CGRect?) -> (frame: CGRect, isOnTop: Bool) {
        var center = label.center(transform)
        var isOnTop = label.offset == .zero
        if isOnTop, shape.size * transform.a < label.size.width {
            // The name would hide the country, so it goes underneath.
            isOnTop = false
            center = CGPoint(x: shape.focus.midX, y: shape.focus.maxY).applying(transform)
            center.y += label.size.height / 2 + 6
        }
        if TargetOutline.needsHalo(shape, settledScale: settledScale) {
            // Clear of the ring around it.
            center.x += label.offset.width == 0 ? 0 : label.offset.width < 0 ? -9 : 9
            center.y += label.offset.height == 0 ? 0 : label.offset.height < 0 ? -9 : 9
        }
        func frame() -> CGRect {
            CGRect(x: center.x - label.size.width / 2, y: center.y - label.size.height / 2,
                   width: label.size.width, height: label.size.height)
        }
        if let star, frame().intersects(star) {
            // Above or below the star, whichever is closer.
            let shift = (label.size.height + star.height) / 2 + 1
            center.y = center.y < star.midY ? star.midY - shift : star.midY + shift
        }
        return (frame(), isOnTop)
    }

    // MARK: - The target's capital

    /// Where its star goes on the map, unless the close-up shows it or it stays hidden.
    private func targetStar(of target: Country, transform: CGAffineTransform, hasCloseUp: Bool) -> CGRect? {
        guard capitals?.showsTarget == true, let dot = target.capital?.dot,
              !(hasCloseUp && dot.closeUp != nil) else { return nil }
        let center = dot.point.applying(transform), reach = CapitalStar.targetRadius
        return CGRect(x: center.x - reach, y: center.y - reach, width: 2 * reach, height: 2 * reach)
    }

    /// Its star and name in the magnifying circle, where there is room for them.
    private func drawCapital(of target: Country, inCloseUp circle: CGRect, in context: GraphicsContext) {
        guard capitals?.showsTarget == true, let capital = target.capital, let place = capital.dot?.closeUp else { return }
        let scale = circle.width / ContinentMap.CloseUp.width
        let star = CGPoint(x: circle.minX + place.x * scale, y: circle.minY + place.y * scale)
        CapitalStar.draw(at: star, isTarget: true, in: context)
        let radius = circle.width / 2 - 3
        _ = drawCapitalName(capital, besides: star, clearOf: [], in: context) { frame in
            [frame.minX, frame.maxX].allSatisfy { x in
                [frame.minY, frame.maxY].allSatisfy { y in hypot(x - circle.midX, y - circle.midY) <= radius }
            }
        }
    }

    private func drawCapitalName(_ capital: Capital, besides star: CGPoint, clearOf taken: [CGRect],
                                 in context: GraphicsContext, fits: (CGRect) -> Bool) -> CGRect? {
        guard let frame = capitalNameFrame(capital, besides: star, clearOf: taken, fits: fits) else { return nil }
        labelStyle.draw(MapLabel(lines: MapLabel.wrapped(capital.name), anchor: .zero, offset: .zero, size: frame.size),
                        at: CGPoint(x: frame.midX, y: frame.midY), in: context)
        return frame
    }

    private func capitalNameFrame(_ capital: Capital, besides star: CGPoint, clearOf taken: [CGRect],
                                  fits: (CGRect) -> Bool) -> CGRect? {
        guard capitals?.namesTarget == true else { return nil }
        let size = labelStyle.measure(MapLabel.wrapped(capital.name))
        guard let center = CapitalStar.nameCenter(besides: star, size: size, clearOf: taken, fits: fits) else { return nil }
        return CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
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

    private func fill(_ country: Path, with color: Color, outline: Color, lineWidth: CGFloat,
                      in context: GraphicsContext) {
        context.fill(country, with: .color(color), style: FillStyle(eoFill: true))
        context.stroke(country, with: .color(outline), lineWidth: lineWidth)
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
            halo = !Self.needsHalo(shape, settledScale: settledScale) ? nil : shape.halo.map {
                let area = $0.applying(transform)
                return area.union(area.strokedPath(StrokeStyle(lineWidth: 18, lineCap: .round, lineJoin: .round)))
            }
        }

        /// Whether a country needs help to be noticed.
        static func needsHalo(_ shape: ContinentMap.Shape, settledScale: CGFloat) -> Bool {
            let isScattered = shape.size < 0.25 * max(shape.focus.width, shape.focus.height)
            return shape.halo != nil && (isScattered || ContinentMapView.isTiny(shape, scale: settledScale))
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
        for path in [outline.country, outline.dot].compactMap({ $0 }) {
            fill(path, with: color, outline: color, lineWidth: outline.halo == nil ? 0.5 : 1.5, in: context)
        }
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
        if landmarks != nil { return LandmarkColors.land }
        guard pool.contains(code) else { return MapColors.otherLand }
        if code == target?.code, !isAnswered { return MapColors.highlight }
        if atlas != nil { return MapColors.tints[map.tints[code] ?? 0] }
        return marks[code].map(MapColors.color(for:)) ?? MapColors.unanswered
    }
}

enum MapColors {
    static let water = Color(.systemTeal).opacity(0.18)
    static let otherLand = Color(.systemGray4)
    static let unanswered = Color(.secondarySystemGroupedBackground)
    static let border = Color(.systemGray)
    static let highlight = Color(.systemIndigo)
    /// Drawn around names, to lift them off the map.
    static let nameEdge = UIColor { UIColor.systemBackground.resolvedColor(with: $0).withAlphaComponent(0.85) }
    /// The countries in the atlas: pale enough for the names and the lit-up country to
    /// stand out. As many as `ContinentMap.tintCount`.
    static let tints = [
        tint(light: 0xB2DFBE, dark: 0x3A6B4C),
        tint(light: 0xFAE2A0, dark: 0x75652F),
        tint(light: 0xF7C8AA, dark: 0x80513A),
        tint(light: 0xF0BECD, dark: 0x79445A)
    ]

    static func color(for mark: MapQuizModel.Mark) -> Color {
        switch mark {
        case .firstTry: Color(.systemGreen)
        case .later: Color(.systemYellow)
        case .missed: Color(.systemRed)
        }
    }

    private static func tint(light: UInt32, dark: UInt32) -> Color { adaptive(light: light, dark: dark) }

    /// A colour for light mode and one for dark mode.
    static func adaptive(light: UInt32, dark: UInt32) -> Color { Color(adaptiveUIColor(light: light, dark: dark)) }

    static func adaptiveUIColor(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }
}
