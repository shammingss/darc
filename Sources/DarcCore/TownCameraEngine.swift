// TownCameraEngine.swift
// Darc Browser — "Moveable Little Town" Homepage
// Pure Swift 6 camera mathematics, 2:1 dimetric projection, polygon hit-testing,
// spring-damped pan/zoom clamping (0.65x–1.80x), and 0-FPS idle redraw controller.
//
// Target: macOS 26 Tahoe (26.6.2+) | Zero third-party dependencies | Zero AppKit/SwiftUI imports.

import CoreGraphics
import Foundation
import Observation

// MARK: - Semantic Zoom Tier

/// Three-level semantic zoom grammar aligned with `figma-tokens.json` (`global.zoom.*`).
/// Controls visual density so the town stays serene at every magnification.
public enum SemanticZoomTier: String, CaseIterable, Codable, Sendable, Comparable {
    /// `0.65× – 0.84×`: Minimal architectural silhouettes + ambient semantic lanterns only. Zero text pills.
    case macro
    /// `0.85× – 1.34×` (default `1.0×`): Crisp 1px architecture + floating glass glance pills.
    case district
    /// `1.35× – 1.80×` (or explicit selection): Hero framing, blueprint engravings, and Level 3 glass inspector drawer.
    case focused

    private var sortRank: Int {
        switch self {
        case .macro: return 0
        case .district: return 1
        case .focused: return 2
        }
    }

    public static func < (lhs: SemanticZoomTier, rhs: SemanticZoomTier) -> Bool {
        lhs.sortRank < rhs.sortRank
    }

    /// Whether Level 2 floating glass summary pills should mount.
    public var showsGlancePills: Bool {
        self == .district
    }

    /// Whether secondary architectural mullions, coordinate engravings, and fine ticks render.
    public var showsArchitecturalDetails: Bool {
        self == .focused
    }

    /// Human-readable tier label for accessibility and diagnostics.
    public var displayName: String {
        switch self {
        case .macro: return "Macro Overview"
        case .district: return "District View"
        case .focused: return "Focused Inspector"
        }
    }
}

// MARK: - Core 6 Districts

/// The 6 core architectural districts of Darc's "Moveable Little Town" homepage.
/// Spatial layout sits on a 4.2-tile orthogonal 2:1 dimetric street grid matching
/// the balanced courtyard cluster in `visual-direction.md`.
public enum TownDistrictID: String, CaseIterable, Identifiable, Codable, Sendable {
    case clocktowerPlaza = "clocktower"
    case pantryVault = "pantry"
    case townHall = "town-hall"
    case postOffice = "post-office"
    case greenhouse = "greenhouse"
    case centralStation = "central-station"

    public var id: String { rawValue }

    /// Keyboard jump shortcut (`1`–`6`).
    public var hotkeyDigit: Int {
        switch self {
        case .clocktowerPlaza: return 1
        case .pantryVault: return 2
        case .townHall: return 3
        case .postOffice: return 4
        case .greenhouse: return 5
        case .centralStation: return 6
        }
    }

    public init?(hotkeyDigit: Int) {
        guard let match = Self.allCases.first(where: { $0.hotkeyDigit == hotkeyDigit }) else {
            return nil
        }
        self = match
    }

    public var title: String {
        switch self {
        case .clocktowerPlaza: return "Clocktower Plaza"
        case .pantryVault: return "Pantry & Vault"
        case .townHall: return "Town Hall"
        case .postOffice: return "Post Office"
        case .greenhouse: return "Greenhouse"
        case .centralStation: return "Central Station"
        }
    }

    public var subtitle: String {
        switch self {
        case .clocktowerPlaza: return "Calendar & Today's Timeline"
        case .pantryVault: return "Inventory & Expiry Tracker"
        case .townHall: return "Daily Focus · Top 3"
        case .postOffice: return "Quick Capture Inbox"
        case .greenhouse: return "Habits & Routines"
        case .centralStation: return "Workspaces & Portals"
        }
    }

    /// Level 3 subtle plinth engraving displayed at `focused` zoom (`10px SF Mono`).
    public var coordinateEngraving: String {
        switch self {
        case .clocktowerPlaza: return "CLOCKTOWER // 01·NW"
        case .pantryVault: return "PANTRY & VAULT // 34° N"
        case .townHall: return "TOWN HALL // 03·NE"
        case .postOffice: return "POST OFFICE // 00·CTR"
        case .greenhouse: return "GREENHOUSE // 05·SE"
        case .centralStation: return "CENTRAL STATION // 06·SW"
        }
    }

    /// World grid center `(u, v, z=0)` on the 4.2-tile isometric courtyard layout.
    public var gridCenter: TownWorldPoint {
        switch self {
        case .clocktowerPlaza: return TownWorldPoint(u: -4.2, v: 0.0, z: 0.0)
        case .pantryVault:     return TownWorldPoint(u: -4.2, v: -4.2, z: 0.0)
        case .townHall:        return TownWorldPoint(u: 0.0, v: -4.2, z: 0.0)
        case .postOffice:      return TownWorldPoint(u: 0.0, v: 0.0, z: 0.0)
        case .greenhouse:      return TownWorldPoint(u: 4.2, v: 0.0, z: 0.0)
        case .centralStation:  return TownWorldPoint(u: 0.0, v: 4.2, z: 0.0)
        }
    }

    /// Building footprint `(widthU, depthV)` in isometric tile units.
    public var footprintTiles: CGSize {
        switch self {
        case .clocktowerPlaza: return CGSize(width: 1.55, height: 1.55)
        case .pantryVault:     return CGSize(width: 2.05, height: 2.05)
        case .townHall:        return CGSize(width: 2.35, height: 2.00)
        case .postOffice:      return CGSize(width: 1.75, height: 1.55)
        case .greenhouse:      return CGSize(width: 2.15, height: 1.90)
        case .centralStation:  return CGSize(width: 2.25, height: 1.85)
        }
    }

    /// Primary extruded vertical wall height in logical canvas points (`z` axis).
    public var wallHeight: CGFloat {
        switch self {
        case .clocktowerPlaza: return 86.0
        case .pantryVault:     return 56.0
        case .townHall:        return 48.0
        case .postOffice:      return 30.0
        case .greenhouse:      return 34.0
        case .centralStation:  return 38.0
        }
    }

    /// Additional roof spire / pediment / barrel-vault height above `wallHeight`.
    public var roofApexHeight: CGFloat {
        switch self {
        case .clocktowerPlaza: return 36.0
        case .pantryVault:     return 4.0
        case .townHall:        return 18.0
        case .postOffice:      return 6.0
        case .greenhouse:      return 20.0
        case .centralStation:  return 18.0
        }
    }

    /// Perimeter quadrant offset (in iso-canvas points at `1.0×`) for Level 2 floating glance pills,
    /// keeping the central walkways and architectural silhouettes unobstructed.
    public var glancePillCanvasOffset: CGPoint {
        switch self {
        case .clocktowerPlaza: return CGPoint(x: -116, y: -96)
        case .pantryVault:     return CGPoint(x: 108, y: -74)
        case .townHall:        return CGPoint(x: 118, y: 44)
        case .postOffice:      return CGPoint(x: 0, y: -62)
        case .greenhouse:      return CGPoint(x: 74, y: 66)
        case .centralStation:  return CGPoint(x: -102, y: 68)
        }
    }

    /// Vertical visual-center bias so tall silhouettes (e.g., Clocktower spire) frame centered in Level 3.
    public var focusVerticalBias: CGFloat {
        (wallHeight + roofApexHeight * 0.5) * 0.45
    }
}

// MARK: - World Coordinates & 2:1 Dimetric Projection

/// A 3D architectural point in isometric grid space:
/// - `u`: Southeast grid axis (tile units)
/// - `v`: Southwest grid axis (tile units)
/// - `z`: Vertical elevation upward (logical canvas points)
public struct TownWorldPoint: Equatable, Hashable, Codable, Sendable {
    public var u: CGFloat
    public var v: CGFloat
    public var z: CGFloat

    public init(u: CGFloat, v: CGFloat, z: CGFloat = 0) {
        self.u = u
        self.v = v
        self.z = z
    }

    /// Painter's depth key: larger `u + v` is closer to the viewer.
    public var painterDepth: CGFloat { u + v }
}

/// Pixel-crisp 2:1 dimetric projection (`atan(0.5) ≈ 26.565°`, `64×32pt` base tile).
/// Avoids subpixel stair-stepping on 1× and 2× macOS Retina displays.
public struct IsometricProjection: Equatable, Sendable {
    public let tileWidth: CGFloat
    public let tileHeight: CGFloat
    public let elevationScale: CGFloat

    public static let darcDefault = IsometricProjection(
        tileWidth: 64.0,
        tileHeight: 32.0,
        elevationScale: 1.0
    )

    public init(tileWidth: CGFloat = 64.0, tileHeight: CGFloat = 32.0, elevationScale: CGFloat = 1.0) {
        self.tileWidth = max(1.0, tileWidth)
        self.tileHeight = max(1.0, tileHeight)
        self.elevationScale = max(0.01, elevationScale)
    }

    public var halfTileWidth: CGFloat { tileWidth * 0.5 }
    public var halfTileHeight: CGFloat { tileHeight * 0.5 }

    /// Projects `(u, v, z)` into unscaled iso-canvas coordinates centered at `(0, 0)`.
    public func worldToCanvas(_ point: TownWorldPoint) -> CGPoint {
        let isoX = (point.u - point.v) * halfTileWidth
        let isoY = (point.u + point.v) * halfTileHeight - point.z * elevationScale
        return CGPoint(x: isoX, y: isoY)
    }

    /// Exact algebraic inverse on a horizontal plane at `elevation` (`z`).
    public func canvasToWorld(_ canvasPoint: CGPoint, elevation: CGFloat = 0) -> TownWorldPoint {
        let adjustedY = canvasPoint.y + elevation * elevationScale
        let uMinusV = canvasPoint.x / halfTileWidth
        let uPlusV = adjustedY / halfTileHeight
        return TownWorldPoint(
            u: 0.5 * (uMinusV + uPlusV),
            v: 0.5 * (uPlusV - uMinusV),
            z: elevation
        )
    }

    /// Transforms an iso-canvas coordinate into viewport screen coordinates.
    public func canvasToScreen(
        _ canvasPoint: CGPoint,
        camera: TownCameraState,
        viewportSize: CGSize
    ) -> CGPoint {
        CGPoint(
            x: (canvasPoint.x - camera.center.x) * camera.zoom + viewportSize.width * 0.5,
            y: (canvasPoint.y - camera.center.y) * camera.zoom + viewportSize.height * 0.5
        )
    }

    /// Transforms a viewport screen coordinate into iso-canvas coordinates.
    public func screenToCanvas(
        _ screenPoint: CGPoint,
        camera: TownCameraState,
        viewportSize: CGSize
    ) -> CGPoint {
        let safeZoom = max(camera.zoom, 0.001)
        return CGPoint(
            x: (screenPoint.x - viewportSize.width * 0.5) / safeZoom + camera.center.x,
            y: (screenPoint.y - viewportSize.height * 0.5) / safeZoom + camera.center.y
        )
    }

    /// Full pipeline: World `(u, v, z)` -> Viewport screen point.
    public func worldToScreen(
        _ worldPoint: TownWorldPoint,
        camera: TownCameraState,
        viewportSize: CGSize
    ) -> CGPoint {
        canvasToScreen(worldToCanvas(worldPoint), camera: camera, viewportSize: viewportSize)
    }

    /// Full inverse pipeline: Viewport screen point -> World `(u, v, elevation)`.
    public func screenToWorld(
        _ screenPoint: CGPoint,
        camera: TownCameraState,
        viewportSize: CGSize,
        elevation: CGFloat = 0
    ) -> TownWorldPoint {
        canvasToWorld(
            screenToCanvas(screenPoint, camera: camera, viewportSize: viewportSize),
            elevation: elevation
        )
    }

    /// Ground plinth diamond in clockwise iso-canvas order: North, East, South, West.
    public func plinthDiamondPolygon(
        center: TownWorldPoint,
        footprintTiles: CGSize,
        tilePadding: CGFloat = 0.0
    ) -> TownPolygon2D {
        let halfU = footprintTiles.width * 0.5 + tilePadding
        let halfV = footprintTiles.height * 0.5 + tilePadding
        let vertices = [
            worldToCanvas(TownWorldPoint(u: center.u - halfU, v: center.v - halfV, z: center.z)),
            worldToCanvas(TownWorldPoint(u: center.u + halfU, v: center.v - halfV, z: center.z)),
            worldToCanvas(TownWorldPoint(u: center.u + halfU, v: center.v + halfV, z: center.z)),
            worldToCanvas(TownWorldPoint(u: center.u - halfU, v: center.v + halfV, z: center.z)),
        ]
        return TownPolygon2D(vertices: vertices)
    }

    /// Closed outer architectural silhouette polygon for an extruded isometric building
    /// (6-gon prism envelope, or 7-gon when `roofApexHeight > 0`), suitable for exact hit-testing.
    public func extrudedSilhouettePolygon(
        center: TownWorldPoint,
        footprintTiles: CGSize,
        wallHeight: CGFloat,
        roofApexHeight: CGFloat,
        tilePadding: CGFloat = 0.14
    ) -> TownPolygon2D {
        let halfU = footprintTiles.width * 0.5 + tilePadding
        let halfV = footprintTiles.height * 0.5 + tilePadding
        let zBase = center.z
        let zTop = center.z + wallHeight

        let topNorth = worldToCanvas(TownWorldPoint(u: center.u - halfU, v: center.v - halfV, z: zTop))
        let topEast  = worldToCanvas(TownWorldPoint(u: center.u + halfU, v: center.v - halfV, z: zTop))
        let botEast  = worldToCanvas(TownWorldPoint(u: center.u + halfU, v: center.v - halfV, z: zBase))
        let botSouth = worldToCanvas(TownWorldPoint(u: center.u + halfU, v: center.v + halfV, z: zBase))
        let botWest  = worldToCanvas(TownWorldPoint(u: center.u - halfU, v: center.v + halfV, z: zBase))
        let topWest  = worldToCanvas(TownWorldPoint(u: center.u - halfU, v: center.v + halfV, z: zTop))

        var vertices: [CGPoint] = []
        vertices.reserveCapacity(roofApexHeight > 0.5 ? 7 : 6)

        if roofApexHeight > 0.5 {
            let apex = worldToCanvas(TownWorldPoint(u: center.u, v: center.v, z: zTop + roofApexHeight))
            if apex.y < topNorth.y {
                vertices.append(apex)
            } else {
                vertices.append(topNorth)
            }
        } else {
            vertices.append(topNorth)
        }

        vertices.append(contentsOf: [topEast, botEast, botSouth, botWest, topWest])
        return TownPolygon2D(vertices: vertices)
    }

    /// Snaps a logical coordinate onto the active Retina pixel grid (`1 / backingScale`)
    /// so resting 1px architectural hairlines stay razor-sharp.
    public static func snapToPixelGrid(_ value: CGFloat, backingScale: CGFloat) -> CGFloat {
        let scale = max(1.0, backingScale)
        return (value * scale).rounded() / scale
    }

    public static func snapPointToPixelGrid(_ point: CGPoint, backingScale: CGFloat) -> CGPoint {
        CGPoint(
            x: snapToPixelGrid(point.x, backingScale: backingScale),
            y: snapToPixelGrid(point.y, backingScale: backingScale)
        )
    }
}

// MARK: - Polygon Hit-Testing

/// Immutable 2D polygon with fast AABB rejection, boundary inclusion, and ray-casting point-in-polygon.
public struct TownPolygon2D: Equatable, Sendable {
    public let vertices: [CGPoint]
    public let boundingBox: CGRect

    public init(vertices: [CGPoint]) {
        self.vertices = vertices
        if let first = vertices.first {
            var minX = first.x
            var maxX = first.x
            var minY = first.y
            var maxY = first.y
            for point in vertices.dropFirst() {
                minX = min(minX, point.x)
                maxX = max(maxX, point.x)
                minY = min(minY, point.y)
                maxY = max(maxY, point.y)
            }
            self.boundingBox = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        } else {
            self.boundingBox = .zero
        }
    }

    /// Returns `true` if `point` lies inside or on the boundary of this polygon.
    public func contains(_ point: CGPoint, boundaryEpsilon: CGFloat = 0.75) -> Bool {
        guard vertices.count >= 3 else { return false }
        guard boundingBox.insetBy(dx: -boundaryEpsilon, dy: -boundaryEpsilon).contains(point) else {
            return false
        }

        var inside = false
        var previousIndex = vertices.count - 1

        for currentIndex in 0..<vertices.count {
            let a = vertices[previousIndex]
            let b = vertices[currentIndex]

            if Self.distanceSquaredToSegment(point: point, a: a, b: b) <= boundaryEpsilon * boundaryEpsilon {
                return true
            }

            let crossesY = (a.y > point.y) != (b.y > point.y)
            if crossesY {
                let intersectX = a.x + (point.y - a.y) * (b.x - a.x) / (b.y - a.y)
                if point.x < intersectX {
                    inside.toggle()
                }
            }
            previousIndex = currentIndex
        }

        return inside
    }

    private static func distanceSquaredToSegment(point: CGPoint, a: CGPoint, b: CGPoint) -> CGFloat {
        let abX = b.x - a.x
        let abY = b.y - a.y
        let lengthSq = abX * abX + abY * abY
        if lengthSq <= 1e-9 {
            let dx = point.x - a.x
            let dy = point.y - a.y
            return dx * dx + dy * dy
        }
        let t = max(0.0, min(1.0, ((point.x - a.x) * abX + (point.y - a.y) * abY) / lengthSq))
        let projX = a.x + t * abX
        let projY = a.y + t * abY
        let dx = point.x - projX
        let dy = point.y - projY
        return dx * dx + dy * dy
    }
}

/// Precomputed isometric hit-test volume and depth-sort key for one district.
public struct TownDistrictHitVolume: Identifiable, Equatable, Sendable {
    public let id: TownDistrictID
    public let painterDepth: CGFloat
    public let canvasOrigin: CGPoint
    public let plinth: TownPolygon2D
    public let silhouette: TownPolygon2D

    /// Builds depth-sorted volumes (back-to-front for painter's rendering; iterate `.reversed()` for hit-testing).
    public static func buildDefaults(
        projection: IsometricProjection = .darcDefault,
        enabledDistricts: Set<TownDistrictID> = Set(TownDistrictID.allCases)
    ) -> [TownDistrictHitVolume] {
        TownDistrictID.allCases
            .filter { enabledDistricts.contains($0) }
            .map { district in
                let center = district.gridCenter
                return TownDistrictHitVolume(
                    id: district,
                    painterDepth: center.painterDepth,
                    canvasOrigin: projection.worldToCanvas(center),
                    plinth: projection.plinthDiamondPolygon(
                        center: center,
                        footprintTiles: district.footprintTiles,
                        tilePadding: 0.22
                    ),
                    silhouette: projection.extrudedSilhouettePolygon(
                        center: center,
                        footprintTiles: district.footprintTiles,
                        wallHeight: district.wallHeight,
                        roofApexHeight: district.roofApexHeight,
                        tilePadding: 0.16
                    )
                )
            }
            .sorted { lhs, rhs in
                if lhs.painterDepth != rhs.painterDepth {
                    return lhs.painterDepth < rhs.painterDepth
                }
                return lhs.id.hotkeyDigit < rhs.id.hotkeyDigit
            }
    }
}

// MARK: - Camera State & Configuration

/// Immutable snapshot of camera framing in iso-canvas space.
public struct TownCameraState: Equatable, Codable, Sendable {
    public var center: CGPoint
    public var zoom: CGFloat

    public init(center: CGPoint = CGPoint(x: 0, y: -24), zoom: CGFloat = 1.0) {
        self.center = center
        self.zoom = zoom
    }
}

/// Tuned architectural motion, clamp, and semantic zoom parameters matching `figma-tokens.json`.
public struct TownCameraConfiguration: Equatable, Codable, Sendable {
    public var minZoom: CGFloat = 0.65
    public var maxZoom: CGFloat = 1.80
    public var defaultZoom: CGFloat = 1.00
    public var focusedDistrictZoom: CGFloat = 1.50

    /// Upper exclusive threshold for `macro` (`0.65...0.84` -> `< 0.85`).
    public var districtTierMinZoom: CGFloat = 0.85
    /// Lower inclusive threshold for `focused` (`1.35...1.80`).
    public var focusedTierMinZoom: CGFloat = 1.35

    /// Optical resting center in iso-canvas space (slightly elevated for tall Clocktower/Pantry spires).
    public var defaultRestCenter: CGPoint = CGPoint(x: 0.0, y: -24.0)

    /// Clamped iso-canvas pan region so the user can inspect every perimeter without losing the town.
    public var worldPanBounds: CGRect = CGRect(x: -360.0, y: -280.0, width: 720.0, height: 560.0)

    /// Soft resistance multiplier (`0...1`) applied when dragging/pinching slightly past hard clamps.
    public var rubberBandFactor: CGFloat = 0.26

    /// Critically-damped spring constants (`damping ≈ 2 * sqrt(stiffness)` -> zero overshoot).
    public var springStiffness: CGFloat = 240.0
    public var springDamping: CGFloat = 31.0

    /// Exponential drag deceleration for manual pointer-drag flicks (1/sec).
    public var dragInertiaDecay: CGFloat = 7.5

    /// Programmatic district-glide duration (`360ms` from `global.motion.duration.cameraGlide`).
    public var cameraGlideDuration: TimeInterval = 0.360

    /// Micro hover/selection transition duration (`140ms` from `global.motion.duration.micro`).
    public var microTransitionDuration: TimeInterval = 0.140

    /// Settle tolerances guaranteeing rapid drop back to **0 FPS idle**.
    public var restVelocityEpsilon: CGFloat = 0.25   // pt/s
    public var restPositionEpsilon: CGFloat = 0.15   // pt
    public var restZoomVelocityEpsilon: CGFloat = 0.002
    public var restZoomEpsilon: CGFloat = 0.0005

    public static let darcDefault = TownCameraConfiguration()

    public init() {}

    public func tier(for zoom: CGFloat) -> SemanticZoomTier {
        if zoom < districtTierMinZoom {
            return .macro
        } else if zoom < focusedTierMinZoom {
            return .district
        } else {
            return .focused
        }
    }

    public func clampZoom(_ value: CGFloat) -> CGFloat {
        min(maxZoom, max(minZoom, value))
    }

    /// Applies gentle rubber-band resistance outside `[minZoom, maxZoom]` during active pinch gestures.
    public func rubberBandZoom(_ value: CGFloat) -> CGFloat {
        if value < minZoom {
            let overshoot = minZoom - value
            return max(minZoom * 0.86, minZoom - overshoot * rubberBandFactor)
        }
        if value > maxZoom {
            let overshoot = value - maxZoom
            return min(maxZoom * 1.12, maxZoom + overshoot * rubberBandFactor)
        }
        return value
    }

    public func clampCenter(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(worldPanBounds.maxX, max(worldPanBounds.minX, point.x)),
            y: min(worldPanBounds.maxY, max(worldPanBounds.minY, point.y))
        )
    }

    /// Applies gentle rubber-band resistance outside `worldPanBounds` while actively dragging/scrolling.
    public func rubberBandCenter(_ point: CGPoint) -> CGPoint {
        let clampedX = min(worldPanBounds.maxX, max(worldPanBounds.minX, point.x))
        let clampedY = min(worldPanBounds.maxY, max(worldPanBounds.minY, point.y))
        return CGPoint(
            x: clampedX + (point.x - clampedX) * rubberBandFactor,
            y: clampedY + (point.y - clampedY) * rubberBandFactor
        )
    }
}

// MARK: - Architectural Cubic-Bezier Timing (`[0.22, 1, 0.36, 1]`)

/// Pure Swift cubic-bezier evaluator matching `global.motion.easing.architectural`.
public struct ArchitecturalCubicBezier: Sendable {
    public let x1: Double
    public let y1: Double
    public let x2: Double
    public let y2: Double

    /// Decisive architectural deceleration with zero overshoot (`[0.22, 1, 0.36, 1]`).
    public static let architectural = ArchitecturalCubicBezier(x1: 0.22, y1: 1.0, x2: 0.36, y2: 1.0)

    public init(x1: Double, y1: Double, x2: Double, y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }

    public func evaluate(at progress: Double) -> Double {
        let x = min(1.0, max(0.0, progress))
        if x <= 0.0 { return 0.0 }
        if x >= 1.0 { return 1.0 }

        var t = x
        for _ in 0..<6 {
            let currentX = sampleCurve(t, p1: x1, p2: x2) - x
            let derivative = sampleCurveDerivative(t, p1: x1, p2: x2)
            if abs(currentX) < 1e-6 || abs(derivative) < 1e-6 {
                break
            }
            t = min(1.0, max(0.0, t - currentX / derivative))
        }
        return sampleCurve(t, p1: y1, p2: y2)
    }

    private func sampleCurve(_ t: Double, p1: Double, p2: Double) -> Double {
        let u = 1.0 - t
        return 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t
    }

    private func sampleCurveDerivative(_ t: Double, p1: Double, p2: Double) -> Double {
        let u = 1.0 - t
        return 3.0 * u * u * p1 + 6.0 * u * t * (p2 - p1) + 3.0 * t * t * (1.0 - p2)
    }
}

// MARK: - Gesture Phase Abstraction

/// Platform-agnostic gesture phase fed by AppKit scroll-wheel / drag events or SwiftUI gestures.
public enum TownGesturePhase: Sendable, Equatable {
    case began
    case changed
    case ended
    case cancelled
}

// MARK: - Explicit Event-Driven Redraw Controller (0 FPS Idle Guarantee)

/// Discrete reasons the Town canvas is allowed to paint a frame.
public enum TownRedrawReason: String, Hashable, Sendable {
    case initialMount
    case gestureInput
    case inertialSpring
    case cameraGlide
    case hoverMicroTransition
    case dataMutation
    case minuteTick
    case themeChanged
    case viewportResize
}

/// Pluggable display-link driver protocol.
/// Implemented in AppKit via `NSView.displayLink(target:selector:)` in `TownCanvasView.swift`,
/// and mockable synchronously in unit tests with zero AppKit dependency.
@MainActor
public protocol TownFramePacingDriver: AnyObject {
    var isRunning: Bool { get }
    var nominalFramesPerSecond: Int { get }
    func start(onFrame: @escaping @MainActor (_ deltaTime: TimeInterval) -> Void)
    func stop()
}

/// Guarantees **strict 0 FPS at rest**:
/// - Zero `TimelineView` or permanent `CVDisplayLink` spin.
/// - Discrete events (`dataMutation`, `minuteTick`, `themeChanged`) emit exactly **1 frame** without starting a display link.
/// - Continuous animations (`cameraGlide`, `inertialSpring`, `hoverMicroTransition`) attach the display link only while active
///   and call `driver.stop()` on the exact frame motion settles.
@MainActor
@Observable
public final class TownRedrawController {
    /// Monotonically incremented only when a genuine canvas redraw is required.
    /// `TownCanvasView`'s `Canvas` reads this single token as its invalidation dependency.
    public private(set) var frameNonce: UInt64 = 0

    /// `true` strictly while a finite transition or spring settle is actively ticking; `false` at rest.
    public private(set) var isAnimating: Bool = false

    /// `0` when resting; matches active display refresh (`60`/`120`) only during active motion.
    public private(set) var activeFrameRateHint: Int = 0

    /// Most recent discrete trigger for profiling and telemetry.
    public private(set) var lastReason: TownRedrawReason = .initialMount

    @ObservationIgnored private weak var driver: (any TownFramePacingDriver)?
    @ObservationIgnored private var activeAnimations: Set<TownRedrawReason> = []
    @ObservationIgnored private var frameStepHandler: (@MainActor (TimeInterval) -> Bool)?

    public init() {}

    public func attach(
        driver: any TownFramePacingDriver,
        onFrameStep: @escaping @MainActor (TimeInterval) -> Bool
    ) {
        self.driver = driver
        self.frameStepHandler = onFrameStep
        if !activeAnimations.isEmpty {
            startDriverIfNeeded()
        }
    }

    public func detachDriver() {
        driver?.stop()
        driver = nil
        activeAnimations.removeAll()
        isAnimating = false
        activeFrameRateHint = 0
    }

    /// Emits exactly one canvas redraw without starting any display link.
    public func requestSingleFrame(reason: TownRedrawReason) {
        lastReason = reason
        frameNonce &+= 1
    }

    /// Starts the display link for a bounded motion phase (glide, spring clamp, 140ms hover).
    public func beginAnimation(reason: TownRedrawReason) {
        lastReason = reason
        activeAnimations.insert(reason)
        startDriverIfNeeded()
    }

    /// Marks one animation reason finished; stops the display link immediately if no reasons remain.
    public func endAnimation(reason: TownRedrawReason) {
        activeAnimations.remove(reason)
        if activeAnimations.isEmpty {
            stopDriverAndEnterIdle()
        }
    }

    /// Immediately halts all display links and enters 0-FPS idle (e.g., on `WKWebView` tab switch).
    public func suspendAll() {
        activeAnimations.removeAll()
        stopDriverAndEnterIdle()
    }

    /// Public stepping hook for deterministic headless unit tests without a display link.
    public func stepManually(deltaTime: TimeInterval) {
        handleFrameTick(deltaTime: deltaTime)
    }

    private func startDriverIfNeeded() {
        guard let driver else {
            // Even before a driver attaches, paint once so state is visually current.
            frameNonce &+= 1
            return
        }
        guard !driver.isRunning else { return }
        isAnimating = true
        activeFrameRateHint = driver.nominalFramesPerSecond
        driver.start { [weak self] deltaTime in
            self?.handleFrameTick(deltaTime: deltaTime)
        }
    }

    private func handleFrameTick(deltaTime: TimeInterval) {
        // Clamp dt to 1/30s to prevent spring blow-up after system wake or hitch.
        let clampedDT = min(1.0 / 30.0, max(1.0 / 240.0, deltaTime))
        let needsMoreFrames = frameStepHandler?(clampedDT) ?? false
        frameNonce &+= 1

        if !needsMoreFrames {
            activeAnimations.removeAll()
            stopDriverAndEnterIdle()
        }
    }

    private func stopDriverAndEnterIdle() {
        driver?.stop()
        isAnimating = false
        activeFrameRateHint = 0
    }
}

// MARK: - Town Camera Engine

/// Pure Swift 6 `@Observable` camera, hit-test, and motion controller for Darc's Moveable Little Town.
/// Owns all spatial state, spring clamping (`0.65×–1.80×`), semantic zoom tiers, and pixel-snapped settlement.
@MainActor
@Observable
public final class TownCameraEngine {
    // MARK: Observable State

    /// Current camera framing (iso-canvas center + zoom scale).
    public private(set) var camera: TownCameraState

    /// Active semantic zoom tier (`macro`, `district`, `focused`).
    public private(set) var zoomTier: SemanticZoomTier

    /// Currently hovered district under pointer, if any.
    public private(set) var hoveredDistrict: TownDistrictID?

    /// Smooth `0...1` architectural hover elevation intensity per district (`140ms` ease).
    public private(set) var hoverIntensities: [TownDistrictID: CGFloat]

    /// Currently focused district with its Level 3 frosted-glass inspector drawer open.
    public private(set) var selectedDistrict: TownDistrictID?

    /// Explicit 0-FPS idle redraw coordinator.
    public let redrawController: TownRedrawController

    // MARK: Configuration & Geometry (Non-Observed Hot Math State)

    @ObservationIgnored public let projection: IsometricProjection
    @ObservationIgnored public var configuration: TownCameraConfiguration
    @ObservationIgnored public var backingScaleFactor: CGFloat = 2.0
    @ObservationIgnored public var reduceMotion: Bool = false
    @ObservationIgnored public private(set) var hitVolumes: [TownDistrictHitVolume]

    // MARK: Internal Physics & Active Transitions

    private struct CameraGlide {
        let startCenter: CGPoint
        let targetCenter: CGPoint
        let startZoom: CGFloat
        let targetZoom: CGFloat
        let duration: TimeInterval
        var elapsed: TimeInterval = 0
    }

    private struct PinchSession {
        let startZoom: CGFloat
        let anchorCanvasPoint: CGPoint
    }

    @ObservationIgnored private var panVelocity: CGPoint = .zero
    @ObservationIgnored private var zoomVelocity: CGFloat = 0.0
    @ObservationIgnored private var targetCenterForSpring: CGPoint?
    @ObservationIgnored private var targetZoomForSpring: CGFloat?
    @ObservationIgnored private var activeGlide: CameraGlide?
    @ObservationIgnored private var pinchSession: PinchSession?
    @ObservationIgnored private var isInteractiveGestureActive: Bool = false

    // MARK: Init

    public init(
        configuration: TownCameraConfiguration = .darcDefault,
        projection: IsometricProjection = .darcDefault,
        enabledDistricts: Set<TownDistrictID> = Set(TownDistrictID.allCases)
    ) {
        self.configuration = configuration
        self.projection = projection
        let initialCamera = TownCameraState(
            center: configuration.defaultRestCenter,
            zoom: configuration.clampZoom(configuration.defaultZoom)
        )
        self.camera = initialCamera
        self.zoomTier = configuration.tier(for: initialCamera.zoom)
        self.hoveredDistrict = nil
        self.selectedDistrict = nil
        self.hoverIntensities = Dictionary(
            uniqueKeysWithValues: TownDistrictID.allCases.map { ($0, 0.0) }
        )
        self.redrawController = TownRedrawController()
        self.hitVolumes = TownDistrictHitVolume.buildDefaults(
            projection: projection,
            enabledDistricts: enabledDistricts
        )
    }

    // MARK: Lifecycle & Driver Attachment

    public func attachFrameDriver(_ driver: any TownFramePacingDriver) {
        redrawController.attach(driver: driver) { [weak self] deltaTime in
            self?.stepMotionFrame(deltaTime: deltaTime) ?? false
        }
        redrawController.requestSingleFrame(reason: .initialMount)
    }

    /// Called immediately when Darc switches away from `darc://town` to a `WKWebView` tab.
    /// Stops any active display link, zeroes velocities, and snaps to resting pixel alignment.
    public func suspend() {
        isInteractiveGestureActive = false
        pinchSession = nil
        panVelocity = .zero
        zoomVelocity = 0.0

        if let glide = activeGlide {
            applyCameraState(
                center: configuration.clampCenter(glide.targetCenter),
                zoom: configuration.clampZoom(glide.targetZoom),
                snapToPixels: true
            )
            activeGlide = nil
        } else {
            applyCameraState(
                center: configuration.clampCenter(camera.center),
                zoom: configuration.clampZoom(camera.zoom),
                snapToPixels: true
            )
        }

        targetCenterForSpring = nil
        targetZoomForSpring = nil
        hoveredDistrict = nil
        for district in TownDistrictID.allCases {
            hoverIntensities[district] = 0.0
        }
        redrawController.suspendAll()
    }

    public func updateEnabledDistricts(_ enabledDistricts: Set<TownDistrictID>) {
        hitVolumes = TownDistrictHitVolume.buildDefaults(
            projection: projection,
            enabledDistricts: enabledDistricts
        )
        if let selected = selectedDistrict, !enabledDistricts.contains(selected) {
            selectedDistrict = nil
        }
        redrawController.requestSingleFrame(reason: .dataMutation)
    }

    // MARK: Hit-Testing & Hover

    /// Front-to-back polygon hit-test in iso-canvas space (foreground spires always win).
    public func hitTestDistrict(at screenPoint: CGPoint, viewportSize: CGSize) -> TownDistrictID? {
        let canvasPoint = projection.screenToCanvas(
            screenPoint,
            camera: camera,
            viewportSize: viewportSize
        )
        for volume in hitVolumes.reversed() {
            if volume.silhouette.contains(canvasPoint) || volume.plinth.contains(canvasPoint) {
                return volume.id
            }
        }
        return nil
    }

    /// Updates pointer hover state and triggers either a crisp 140ms highlight or instant cut (Reduce Motion).
    @discardableResult
    public func updateHover(screenPoint: CGPoint?, viewportSize: CGSize) -> TownDistrictID? {
        let nextHovered = screenPoint.flatMap { hitTestDistrict(at: $0, viewportSize: viewportSize) }
        guard nextHovered != hoveredDistrict else { return hoveredDistrict }
        hoveredDistrict = nextHovered

        if reduceMotion {
            for district in TownDistrictID.allCases {
                hoverIntensities[district] = (district == nextHovered) ? 1.0 : 0.0
            }
            redrawController.requestSingleFrame(reason: .hoverMicroTransition)
        } else {
            redrawController.beginAnimation(reason: .hoverMicroTransition)
        }
        return hoveredDistrict
    }

    // MARK: Trackpad Scroll-Wheel Pan & Mouse Drag

    /// Applies two-finger trackpad scroll or primary-button drag deltas (in screen points).
    /// Supports macOS native momentum phases plus elastic boundary clamping on release.
    public func applyPan(
        screenDelta: CGSize,
        phase: TownGesturePhase,
        isSystemMomentum: Bool = false,
        estimatedScreenVelocity: CGSize = .zero
    ) {
        // User interaction immediately interrupts any automated camera glide.
        activeGlide = nil

        let safeZoom = max(camera.zoom, 0.001)
        let canvasDX = -screenDelta.width / safeZoom
        let canvasDY = -screenDelta.height / safeZoom

        switch phase {
        case .began:
            isInteractiveGestureActive = true
            panVelocity = .zero
            targetCenterForSpring = nil
            fallthrough

        case .changed:
            let proposed = CGPoint(x: camera.center.x + canvasDX, y: camera.center.y + canvasDY)
            let bounded = isSystemMomentum
                ? configuration.clampCenter(proposed)
                : configuration.rubberBandCenter(proposed)
            applyCameraState(center: bounded, zoom: camera.zoom, snapToPixels: false)
            redrawController.requestSingleFrame(reason: .gestureInput)

        case .ended, .cancelled:
            isInteractiveGestureActive = false
            if !isSystemMomentum && !reduceMotion {
                panVelocity = CGPoint(
                    x: -estimatedScreenVelocity.width / safeZoom,
                    y: -estimatedScreenVelocity.height / safeZoom
                )
            } else {
                panVelocity = .zero
            }
            engageSpringSettleIfNeeded()
        }
    }

    // MARK: Trackpad Pinch (`MagnifyGesture`) & Scroll-Wheel Zoom

    public func beginPinchZoom(anchorScreen: CGPoint, viewportSize: CGSize) {
        activeGlide = nil
        isInteractiveGestureActive = true
        zoomVelocity = 0.0
        targetZoomForSpring = nil
        let anchorCanvas = projection.screenToCanvas(
            anchorScreen,
            camera: camera,
            viewportSize: viewportSize
        )
        pinchSession = PinchSession(startZoom: camera.zoom, anchorCanvasPoint: anchorCanvas)
    }

    /// Updates magnification anchored cleanly under the trackpad cursor (`0.65×–1.80×` with soft edge give).
    public func updatePinchZoom(
        magnification: CGFloat,
        anchorScreen: CGPoint,
        viewportSize: CGSize
    ) {
        if pinchSession == nil {
            beginPinchZoom(anchorScreen: anchorScreen, viewportSize: viewportSize)
        }
        guard let session = pinchSession else { return }

        let rawZoom = session.startZoom * max(0.1, magnification)
        let boundedZoom = configuration.rubberBandZoom(rawZoom)
        let anchoredCenter = CGPoint(
            x: session.anchorCanvasPoint.x - (anchorScreen.x - viewportSize.width * 0.5) / boundedZoom,
            y: session.anchorCanvasPoint.y - (anchorScreen.y - viewportSize.height * 0.5) / boundedZoom
        )

        applyCameraState(
            center: configuration.rubberBandCenter(anchoredCenter),
            zoom: boundedZoom,
            snapToPixels: false
        )
        redrawController.requestSingleFrame(reason: .gestureInput)
    }

    public func endPinchZoom(velocity: CGFloat = 0.0) {
        guard pinchSession != nil else { return }
        isInteractiveGestureActive = false
        pinchSession = nil
        zoomVelocity = reduceMotion ? 0.0 : velocity * 0.12
        engageSpringSettleIfNeeded()
    }

    /// Discrete or modifier-held scroll-wheel zoom anchored cleanly at cursor position.
    public func applyWheelZoom(
        scrollDeltaY: CGFloat,
        anchorScreen: CGPoint,
        viewportSize: CGSize
    ) {
        activeGlide = nil
        let sensitivity: CGFloat = 0.0085
        let factor = exp(scrollDeltaY * sensitivity)
        let anchorCanvas = projection.screenToCanvas(
            anchorScreen,
            camera: camera,
            viewportSize: viewportSize
        )
        let targetZoom = configuration.clampZoom(camera.zoom * factor)
        let targetCenter = configuration.clampCenter(
            CGPoint(
                x: anchorCanvas.x - (anchorScreen.x - viewportSize.width * 0.5) / targetZoom,
                y: anchorCanvas.y - (anchorScreen.y - viewportSize.height * 0.5) / targetZoom
            )
        )
        applyCameraState(center: targetCenter, zoom: targetZoom, snapToPixels: true)
        redrawController.requestSingleFrame(reason: .gestureInput)
    }

    /// Step zoom triggered by `+` / `-` keys or bottom-right zoom pill buttons (centered on viewport).
    public func stepZoom(byMultiplier multiplier: CGFloat) {
        let targetZoom = configuration.clampZoom(camera.zoom * multiplier)
        glide(toCenter: configuration.clampCenter(camera.center), zoom: targetZoom)
    }

    // MARK: Programmatic District Focus & Reset (`1`–`6`, `0`, `Esc`)

    /// Smoothly glides the camera to frame `district` beside the right-hand 360pt Level 3 frosted inspector drawer.
    public func focusDistrict(
        _ district: TownDistrictID,
        viewportSize: CGSize,
        inspectorReservedWidth: CGFloat = 376.0
    ) {
        selectedDistrict = district
        let targetZoom = configuration.clampZoom(configuration.focusedDistrictZoom)
        let districtCanvas = projection.worldToCanvas(district.gridCenter)

        // Shift building optically left of viewport center so the 360pt right inspector never covers it.
        let effectiveReserve = min(inspectorReservedWidth, viewportSize.width * 0.42)
        let horizontalCanvasOffset = (effectiveReserve * 0.5) / targetZoom
        let verticalCanvasOffset = -district.focusVerticalBias

        let targetCenter = configuration.clampCenter(
            CGPoint(
                x: districtCanvas.x + horizontalCanvasOffset,
                y: districtCanvas.y + verticalCanvasOffset
            )
        )
        glide(toCenter: targetCenter, zoom: targetZoom)
    }

    /// Dismisses the Level 3 Inspector drawer, optionally returning smoothly to the default `1.0×` District View.
    public func dismissInspector(resetToOverview: Bool = false) {
        let hadSelection = selectedDistrict != nil
        selectedDistrict = nil

        if resetToOverview {
            resetCamera()
        } else if hadSelection {
            // Pull back gently from Level 3 if currently zoomed past district tier.
            if camera.zoom >= configuration.focusedTierMinZoom {
                glide(toCenter: configuration.defaultRestCenter, zoom: configuration.defaultZoom)
            } else {
                redrawController.requestSingleFrame(reason: .dataMutation)
            }
        }
    }

    /// Resets pan/zoom cleanly to the default `1.0×` architectural framing (`0` or `⌘0`).
    public func resetCamera() {
        selectedDistrict = nil
        glide(toCenter: configuration.defaultRestCenter, zoom: configuration.clampZoom(configuration.defaultZoom))
    }

    // MARK: Discrete Single-Frame Triggers (Zero Display-Link Spin)

    public func notifyDataMutation() {
        redrawController.requestSingleFrame(reason: .dataMutation)
    }

    public func notifyMinuteTick() {
        redrawController.requestSingleFrame(reason: .minuteTick)
    }

    public func notifyThemeChanged() {
        redrawController.requestSingleFrame(reason: .themeChanged)
    }

    public func notifyViewportResized() {
        redrawController.requestSingleFrame(reason: .viewportResize)
    }

    // MARK: Internal Glide & Critically-Damped Spring Solver

    private func glide(toCenter targetCenter: CGPoint, zoom targetZoom: CGFloat) {
        let clampedCenter = configuration.clampCenter(targetCenter)
        let clampedZoom = configuration.clampZoom(targetZoom)
        panVelocity = .zero
        zoomVelocity = 0.0
        targetCenterForSpring = nil
        targetZoomForSpring = nil

        if reduceMotion {
            activeGlide = nil
            applyCameraState(center: clampedCenter, zoom: clampedZoom, snapToPixels: true)
            redrawController.requestSingleFrame(reason: .cameraGlide)
            return
        }

        let posDelta = hypot(clampedCenter.x - camera.center.x, clampedCenter.y - camera.center.y)
        let zoomDelta = abs(clampedZoom - camera.zoom)
        if posDelta < configuration.restPositionEpsilon && zoomDelta < configuration.restZoomEpsilon {
            activeGlide = nil
            applyCameraState(center: clampedCenter, zoom: clampedZoom, snapToPixels: true)
            redrawController.requestSingleFrame(reason: .cameraGlide)
            return
        }

        activeGlide = CameraGlide(
            startCenter: camera.center,
            targetCenter: clampedCenter,
            startZoom: camera.zoom,
            targetZoom: clampedZoom,
            duration: configuration.cameraGlideDuration
        )
        redrawController.beginAnimation(reason: .cameraGlide)
    }

    private func engageSpringSettleIfNeeded() {
        let clampedCenter = configuration.clampCenter(camera.center)
        let clampedZoom = configuration.clampZoom(camera.zoom)

        let outOfPanBounds = hypot(clampedCenter.x - camera.center.x, clampedCenter.y - camera.center.y) > configuration.restPositionEpsilon
        let outOfZoomBounds = abs(clampedZoom - camera.zoom) > configuration.restZoomEpsilon
        let hasPanVelocity = hypot(panVelocity.x, panVelocity.y) > configuration.restVelocityEpsilon
        let hasZoomVelocity = abs(zoomVelocity) > configuration.restZoomVelocityEpsilon

        if reduceMotion || (!outOfPanBounds && !outOfZoomBounds && !hasPanVelocity && !hasZoomVelocity) {
            panVelocity = .zero
            zoomVelocity = 0.0
            targetCenterForSpring = nil
            targetZoomForSpring = nil
            applyCameraState(center: clampedCenter, zoom: clampedZoom, snapToPixels: true)
            redrawController.requestSingleFrame(reason: .gestureInput)
            return
        }

        targetCenterForSpring = outOfPanBounds ? clampedCenter : nil
        targetZoomForSpring = outOfZoomBounds ? clampedZoom : nil
        redrawController.beginAnimation(reason: .inertialSpring)
    }

    /// Advances all bounded animations by `deltaTime`. Returns `false` the exact frame
    /// everything has settled so `TownRedrawController` drops straight back to **0 FPS**.
    private func stepMotionFrame(deltaTime: TimeInterval) -> Bool {
        var stillAnimating = false

        // 1. Programmatic architectural camera glide (`360ms`, `[0.22, 1, 0.36, 1]`).
        if var glide = activeGlide {
            glide.elapsed += deltaTime
            let rawT = min(1.0, glide.elapsed / max(0.01, glide.duration))
            let eased = CGFloat(ArchitecturalCubicBezier.architectural.evaluate(at: rawT))

            let nextCenter = CGPoint(
                x: glide.startCenter.x + (glide.targetCenter.x - glide.startCenter.x) * eased,
                y: glide.startCenter.y + (glide.targetCenter.y - glide.startCenter.y) * eased
            )
            let nextZoom = glide.startZoom + (glide.targetZoom - glide.startZoom) * eased

            if rawT >= 1.0 {
                activeGlide = nil
                applyCameraState(center: glide.targetCenter, zoom: glide.targetZoom, snapToPixels: true)
            } else {
                activeGlide = glide
                applyCameraState(center: nextCenter, zoom: nextZoom, snapToPixels: false)
                stillAnimating = true
            }
        } else if !isInteractiveGestureActive {
            // 2. Critically-damped spring clamping + inertial pan coasting.
            let dt = CGFloat(deltaTime)
            var nextCenter = camera.center
            var nextZoom = camera.zoom
            var cameraActive = false

            // Pan physics
            let clampedCenter = configuration.clampCenter(nextCenter)
            let outsideBounds = hypot(clampedCenter.x - nextCenter.x, clampedCenter.y - nextCenter.y) > configuration.restPositionEpsilon

            if outsideBounds || targetCenterForSpring != nil {
                let target = configuration.clampCenter(nextCenter)
                let forceX = (target.x - nextCenter.x) * configuration.springStiffness - panVelocity.x * configuration.springDamping
                let forceY = (target.y - nextCenter.y) * configuration.springStiffness - panVelocity.y * configuration.springDamping
                panVelocity.x += forceX * dt
                panVelocity.y += forceY * dt
                nextCenter.x += panVelocity.x * dt
                nextCenter.y += panVelocity.y * dt

                let err = hypot(target.x - nextCenter.x, target.y - nextCenter.y)
                let speed = hypot(panVelocity.x, panVelocity.y)
                if err < configuration.restPositionEpsilon && speed < configuration.restVelocityEpsilon {
                    nextCenter = target
                    panVelocity = .zero
                    targetCenterForSpring = nil
                } else {
                    cameraActive = true
                }
            } else if hypot(panVelocity.x, panVelocity.y) > configuration.restVelocityEpsilon {
                let decay = exp(-configuration.dragInertiaDecay * dt)
                panVelocity.x *= decay
                panVelocity.y *= decay
                let candidate = CGPoint(x: nextCenter.x + panVelocity.x * dt, y: nextCenter.y + panVelocity.y * dt)
                nextCenter = configuration.clampCenter(candidate)
                if nextCenter != candidate {
                    // Hit world boundary cleanly during coast -> damp to zero without bounce.
                    panVelocity = .zero
                } else if hypot(panVelocity.x, panVelocity.y) > configuration.restVelocityEpsilon {
                    cameraActive = true
                } else {
                    panVelocity = .zero
                }
            }

            // Zoom physics
            let clampedZoom = configuration.clampZoom(nextZoom)
            let zoomOutOfBounds = abs(clampedZoom - nextZoom) > configuration.restZoomEpsilon
            if zoomOutOfBounds || targetZoomForSpring != nil || abs(zoomVelocity) > configuration.restZoomVelocityEpsilon {
                let target = clampedZoom
                let accel = (target - nextZoom) * configuration.springStiffness - zoomVelocity * configuration.springDamping
                zoomVelocity += accel * dt
                nextZoom += zoomVelocity * dt

                let err = abs(target - nextZoom)
                if err < configuration.restZoomEpsilon && abs(zoomVelocity) < configuration.restZoomVelocityEpsilon {
                    nextZoom = target
                    zoomVelocity = 0.0
                    targetZoomForSpring = nil
                } else {
                    cameraActive = true
                }
            }

            if cameraActive {
                applyCameraState(center: nextCenter, zoom: nextZoom, snapToPixels: false)
                stillAnimating = true
            } else if nextCenter != camera.center || nextZoom != camera.zoom {
                applyCameraState(center: nextCenter, zoom: nextZoom, snapToPixels: true)
            }
        }

        // 3. 140ms hover highlight micro-transitions.
        let hoverStep = CGFloat(deltaTime / max(0.01, configuration.microTransitionDuration))
        for district in TownDistrictID.allCases {
            let target: CGFloat = (district == hoveredDistrict) ? 1.0 : 0.0
            let current = hoverIntensities[district] ?? 0.0
            if abs(target - current) > 0.005 {
                let updated: CGFloat
                if target > current {
                    updated = min(target, current + hoverStep)
                } else {
                    updated = max(target, current - hoverStep)
                }
                hoverIntensities[district] = updated
                if abs(target - updated) > 0.005 {
                    stillAnimating = true
                } else {
                    hoverIntensities[district] = target
                }
            }
        }

        if !stillAnimating && !isInteractiveGestureActive {
            // Final pixel-grid snap so resting 1px architectural wireframes have zero subpixel blur.
            applyCameraState(
                center: configuration.clampCenter(camera.center),
                zoom: configuration.clampZoom(camera.zoom),
                snapToPixels: true
            )
        }

        return stillAnimating
    }

    private func applyCameraState(center: CGPoint, zoom: CGFloat, snapToPixels: Bool) {
        let finalCenter = snapToPixels
            ? IsometricProjection.snapPointToPixelGrid(center, backingScale: backingScaleFactor)
            : center
        let nextState = TownCameraState(center: finalCenter, zoom: zoom)
        if nextState != camera {
            camera = nextState
        }
        let nextTier = configuration.tier(for: zoom)
        if nextTier != zoomTier {
            zoomTier = nextTier
        }
    }
}
