import SwiftUI

/// How far a map goes. The landmarks need a little more of the surroundings than the countries.
struct MapBounds: Equatable {
    /// What zoom 1 fits in the view, in map units.
    var frame: CGRect
    /// How far a pinch can go.
    var maxZoom: CGFloat
    /// How far a view that is zoomed in may go over the edge of the frame, as a share of the
    /// way it can move without. It lets something near the edge come closer to the middle.
    var give: CGFloat = 0
}

/// Which part of a continent's map is on screen. Kept apart from the view so the
/// arithmetic can be tested.
struct MapCamera: Equatable {
    /// How far the map goes by itself. Lower, to leave the neighbours in view.
    static let maxFramingZoom: CGFloat = 3

    /// 1 fits the whole continent.
    private(set) var zoom: CGFloat = 1
    /// The map point in the middle of the view.
    private(set) var center: CGPoint
    private(set) var bounds: MapBounds

    /// The whole continent.
    init(_ map: ContinentMap) {
        self.init(map.bounds)
    }

    /// The whole map.
    init(_ bounds: MapBounds) {
        self.bounds = bounds
        center = CGPoint(x: bounds.frame.midX, y: bounds.frame.midY)
    }

    /// As close to this as the edges of the map allow.
    init(_ bounds: MapBounds, zoom: CGFloat, center: CGPoint) {
        self.bounds = bounds
        self.zoom = min(max(zoom, 1), bounds.maxZoom)
        self.center = center
        self = clamped()
    }

    /// Moves in on a country, but not so far that it loses its surroundings: the country
    /// takes up less than a third of the view, and a few others stay in sight. Large
    /// countries keep the whole continent.
    init(framing shape: ContinentMap.Shape, on map: ContinentMap, in view: CGSize) {
        let whole = MapCamera(map)
        let scale = whole.scale(in: view)
        self = whole
        guard scale > 0 else { return }

        let focus = shape.focus
        let fit = min(view.width / max(focus.width, 1), view.height / max(focus.height, 1)) / scale
        var closest = MapCamera(map.bounds, zoom: min(fit * 0.3, Self.maxFramingZoom),
                                center: CGPoint(x: focus.midX, y: focus.midY))
        // Islands too small to recognise don't help anyone find their way.
        let landmarks = map.shapes.values.filter { $0.size >= 80 && $0.dot != shape.dot }.map(\.dot)
        while closest.zoom > 1, landmarks.filter(closest.visibleRect(in: view).contains).count < 3 {
            closest = MapCamera(map.bounds, zoom: closest.zoom * 0.94, center: CGPoint(x: focus.midX, y: focus.midY))
        }
        // A slight zoom only cuts off the edges of the continent.
        if closest.zoom >= 1.25 { self = closest }
    }

    /// Where to go for a country that was tapped: like `init(framing:on:in:)`, but without
    /// backing away from someone who has already zoomed in further.
    func moved(to shape: ContinentMap.Shape, on map: ContinentMap, in view: CGSize) -> MapCamera {
        let framed = MapCamera(framing: shape, on: map, in: view)
        let whole = MapCamera(map).scale(in: view)
        guard zoom > framed.zoom, whole > 0 else { return framed }
        // The country itself still has to fit.
        let fit = min(view.width / max(shape.focus.width, 1), view.height / max(shape.focus.height, 1)) / whole
        return MapCamera(map.bounds, zoom: max(framed.zoom, min(zoom, fit * 0.8)),
                         center: CGPoint(x: shape.focus.midX, y: shape.focus.midY))
    }

    /// Moves in on a landmark. Those are large, so it may take up more of the view than a country,
    /// but not so much that nothing shows where on the continent it is.
    init(framing focus: CGRect, within bounds: MapBounds, in view: CGSize) {
        let whole = MapCamera(bounds)
        let scale = whole.scale(in: view)
        self = whole
        guard scale > 0 else { return }
        let fit = min(view.width / max(focus.width, 1), view.height / max(focus.height, 1)) / scale
        let zoom = min(fit * 0.5, Self.maxFramingZoom)
        // A slight zoom only cuts off the edges of the continent.
        guard zoom >= 1.25 else { return }
        self = MapCamera(bounds, zoom: zoom, center: CGPoint(x: focus.midX, y: focus.midY))
    }

    /// Where to go for a landmark that was tapped: to `framed`, without backing away from
    /// someone who has already zoomed in further, as long as the landmark fits.
    func moved(to focus: CGRect, from framed: MapCamera, in view: CGSize) -> MapCamera {
        let whole = MapCamera(bounds).scale(in: view)
        guard zoom > framed.zoom, whole > 0 else { return framed }
        let fit = min(view.width / max(focus.width, 1), view.height / max(focus.height, 1)) / whole
        return MapCamera(bounds, zoom: max(framed.zoom, min(zoom, fit * 0.8)), center: CGPoint(x: focus.midX, y: focus.midY))
    }

    /// The same place at the same size on a map that goes further, or less far.
    func within(_ bounds: MapBounds, in view: CGSize) -> MapCamera {
        let whole = MapCamera(bounds).scale(in: view)
        guard bounds != self.bounds, whole > 0 else { return self }
        return MapCamera(bounds, zoom: scale(in: view) / whole, center: center)
    }

    /// Points on screen per map unit.
    func scale(in view: CGSize) -> CGFloat {
        min(view.width / bounds.frame.width, view.height / bounds.frame.height) * zoom
    }

    /// The part of the map that is on screen.
    func visibleRect(in view: CGSize) -> CGRect {
        let scale = scale(in: view)
        guard scale > 0 else { return .null }
        let size = CGSize(width: view.width / scale, height: view.height / scale)
        return CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                      width: size.width, height: size.height)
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
        camera.zoom = min(max(zoom * factor, 1), bounds.maxZoom)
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

    /// Keeps the continent in sight; at zoom 1 it is always centred. The middle of the view
    /// never leaves the frame.
    private func clamped() -> MapCamera {
        var camera = self
        let share = min((1 - 1 / zoom) * (1 + bounds.give), 1)
        let middle = CGPoint(x: bounds.frame.midX, y: bounds.frame.midY)
        let slackX = bounds.frame.width / 2 * share, slackY = bounds.frame.height / 2 * share
        camera.center.x = min(max(center.x, middle.x - slackX), middle.x + slackX)
        camera.center.y = min(max(center.y, middle.y - slackY), middle.y + slackY)
        return camera
    }
}

/// A smooth move from one camera to another. Between two places that are far apart it
/// pulls back on the way, so you can see where you are going.
struct MapFlight: Equatable {
    let from: MapCamera
    var to: MapCamera
    let start: Date
    let duration: TimeInterval

    init(from: MapCamera, to: MapCamera, start: Date) {
        self.from = from
        self.to = to
        self.start = start
        duration = 0.8 + 0.5 * Self.distance(from, to)
    }

    var end: Date { start.addingTimeInterval(duration) }

    func camera(at date: Date) -> MapCamera {
        let time = min(max(date.timeIntervalSince(start) / duration, 0), 1)
        if time == 0 { return from }
        if time == 1 { return to }
        let progress = time * time * (3 - 2 * time)  // Starts and ends gently.

        // How much of the map is in view. Changing this steadily, rather than the zoom,
        // keeps the point being zoomed in on still.
        let start = 1 / from.zoom, end = 1 / to.zoom
        let pullBack = max(0, min(Self.distance(from, to) * 1.15, 1) - max(start, end))
        let span = start + (end - start) * progress + pullBack * pow(sin(.pi * progress), 2)
        return MapCamera(
            to.bounds,
            zoom: 1 / span,
            center: CGPoint(x: from.center.x + (to.center.x - from.center.x) * progress,
                            y: from.center.y + (to.center.y - from.center.y) * progress)
        )
    }

    /// How far apart the middles are, as a share of the map.
    private static func distance(_ a: MapCamera, _ b: MapCamera) -> CGFloat {
        max(abs(a.center.x - b.center.x) / b.bounds.frame.width, abs(a.center.y - b.center.y) / b.bounds.frame.height)
    }
}
