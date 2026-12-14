import Foundation

// Hook geometry and hang-guide coordinates (spec §4 HangSpec, §6.7). Port of src/geometry/layout/hang.ts.

public enum HangType: String, Codable, CaseIterable, Sendable {
    case sawtooth, wire, dring2, custom

    public var label: String {
        switch self {
        case .sawtooth: "Sawtooth hanger"
        case .wire: "Picture wire"
        case .dring2: "Two D-rings"
        case .custom: "Other (single hook)"
        }
    }
}

public struct Hook: Equatable, Codable, Sendable {
    /// Relative to the piece's top-left corner, mm.
    public var dx: Mm, dy: Mm
    public init(dx: Mm, dy: Mm) { self.dx = dx; self.dy = dy }
}

public struct HangSpec: Equatable, Codable, Sendable {
    public var type: HangType
    public var hooks: [Hook]
    public init(type: HangType, hooks: [Hook]) { self.type = type; self.hooks = hooks }
}

public struct HangParams: Equatable, Sendable {
    /// Top edge down to the hook point (taut-wire peak for wire).
    public var dropMm: Mm
    /// D-rings only: side edge in to each ring.
    public var insetMm: Mm
    public init(dropMm: Mm, insetMm: Mm) { self.dropMm = dropMm; self.insetMm = insetMm }
}

/// The parts of a wall the hang guide measures from.
public struct WallFrame: Equatable, Sendable {
    public var bounds: Rect
    public var floorY: Mm?
    public var ceilingY: Mm?
    public init(bounds: Rect, floorY: Mm? = nil, ceilingY: Mm? = nil) { self.bounds = bounds; self.floorY = floorY; self.ceilingY = ceilingY }
}

public enum VerticalDatum: String, Sendable, CaseIterable {
    case floor, ceiling, top
    public var label: String {
        switch self {
        case .floor: "up from floor"
        case .ceiling: "down from ceiling"
        case .top: "down from top of wall area"
        }
    }
}

public struct HookPosition: Equatable, Sendable {
    public var index: Int
    public var wall: Pt
    public var fromLeft: Mm
    public var vertical: Mm
}

public enum Hanging {
    // Round imperial defaults (read cleanly in metric too).
    public static let sawtoothDropMm = 12.7, defaultWireDropMm = 76.2, defaultDringInsetMm = 50.8, defaultDringDropMm = 76.2

    public static func defaultParams(_ type: HangType) -> HangParams {
        switch type {
        case .sawtooth, .custom: HangParams(dropMm: sawtoothDropMm, insetMm: 0)
        case .wire: HangParams(dropMm: defaultWireDropMm, insetMm: 0)
        case .dring2: HangParams(dropMm: defaultDringDropMm, insetMm: defaultDringInsetMm)
        }
    }

    public static func spec(_ type: HangType, widthMm: Mm, _ p: HangParams) -> HangSpec {
        if type == .dring2 {
            let a = min(max(0, p.insetMm), widthMm / 2)
            return HangSpec(type: type, hooks: [Hook(dx: a, dy: p.dropMm), Hook(dx: widthMm - a, dy: p.dropMm)])
        }
        return HangSpec(type: type, hooks: [Hook(dx: widthMm / 2, dy: p.dropMm)])
    }

    public static func params(of spec: HangSpec) -> HangParams {
        guard let first = spec.hooks.first else { return defaultParams(spec.type) }
        return HangParams(dropMm: first.dy, insetMm: spec.type == .dring2 ? first.dx : 0)
    }

    /// Rebuild a spec after the piece's width changes (keeps centred/inset hooks correct).
    public static func resize(_ spec: HangSpec, widthMm: Mm) -> HangSpec {
        spec.type == .custom ? spec : self.spec(spec.type, widthMm: widthMm, params(of: spec))
    }

    public static func availableDatums(_ wall: WallFrame) -> [VerticalDatum] {
        var out: [VerticalDatum] = []
        if wall.floorY != nil { out.append(.floor) }
        if wall.ceilingY != nil { out.append(.ceiling) }
        out.append(.top)
        return out
    }

    public static func hookPositions(at placement: Pt, _ hang: HangSpec, wall: WallFrame, datum: VerticalDatum) -> [HookPosition] {
        hang.hooks.enumerated().map { i, h in
            let x = placement.x + h.dx, y = placement.y + h.dy
            let vertical: Mm
            switch datum {
            case .floor: vertical = (wall.floorY ?? wall.bounds.bottom) - y
            case .ceiling: vertical = y - (wall.ceilingY ?? wall.bounds.y)
            case .top: vertical = y - wall.bounds.y
            }
            return HookPosition(index: i, wall: Pt(x, y), fromLeft: x - wall.bounds.x, vertical: vertical)
        }
    }
}
