import Foundation

// Auto-arrange / mix-and-match (spec §6.6). Port of src/geometry/layout/arrange/.

public enum ArrangeStyle: String, CaseIterable, Sendable, Codable { case row, grid, salon, symmetric }
public enum StyleChoice: Hashable, Sendable {
    case any
    case only(ArrangeStyle)
}

public enum KeepOutKind: String, Codable, CaseIterable, Sendable {
    case tv, window, door, furniture, other
    /// Things art sits above (centred, with a gap) rather than just avoiding.
    public var isAnchor: Bool { self == .tv || self == .furniture }
}

public struct ArrangePiece: Equatable, Sendable {
    public var id: String
    public var w: Mm, h: Mm
    /// Fixed position (locked in the editor). Always kept, never moved.
    public var locked: Pt?
    public init(id: String, w: Mm, h: Mm, locked: Pt? = nil) { self.id = id; self.w = w; self.h = h; self.locked = locked }
}

public struct KeepOut: Equatable, Sendable {
    public var rect: Rect
    public var kind: KeepOutKind
    public init(_ rect: Rect, kind: KeepOutKind) { self.rect = rect; self.kind = kind }
}

public struct WallSpec: Sendable {
    /// Wall (or hanging area) bounds in mm.
    public var bounds: Rect
    public var floorY: Mm?
    public var ceilingY: Mm?
    public var keepOut: [KeepOut]
    /// Bounds are a panel/hanging area to fill, not the whole wall.
    public var hangArea: Bool
    public init(bounds: Rect, floorY: Mm? = nil, ceilingY: Mm? = nil, keepOut: [KeepOut] = [], hangArea: Bool = false) {
        self.bounds = bounds; self.floorY = floorY; self.ceilingY = ceilingY; self.keepOut = keepOut; self.hangArea = hangArea
    }
}

public enum ArrangeMode: Sendable { case mix, rearrange }

public struct ArrangeInput: Sendable {
    public var wall: WallSpec
    public var pool: [ArrangePiece]
    public var mode: ArrangeMode
    public var style: StyleChoice
    public var gap: Mm
    public var seed: UInt32
    public var count: Int
    public init(wall: WallSpec, pool: [ArrangePiece], mode: ArrangeMode, style: StyleChoice = .any, gap: Mm = Units.inToMm(2), seed: UInt32, count: Int = 6) {
        self.wall = wall; self.pool = pool; self.mode = mode; self.style = style; self.gap = gap; self.seed = seed; self.count = count
    }
}

public struct Placed: Equatable, Sendable {
    public var id: String
    public var x: Mm, y: Mm
}

public struct Variant: Sendable {
    public var style: ArrangeStyle
    public var placements: [Placed]
    public var score: Double
    public var terms: [String: Double]
}

public struct Zone: Sendable {
    /// Where art may go (wall minus margins).
    public var usable: Rect
    /// Where the group goes: its centre ('centre') or the middle of its bottom edge ('bottom').
    public var target: Pt
    public var targetWidth: Mm
    public var targetHeight: Mm
    public var keepOut: [Rect]
    public enum Align: Sendable { case centre, bottom }
    public var align: Align
    public var area: Mm { targetWidth * targetHeight }
}
