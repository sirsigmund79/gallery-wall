import Foundation

// Smart-guide snapping (spec §6.5): edges, centres, wall lines, equal gaps. Port of src/geometry/layout/snap.ts.

public struct SnapTargets: Sendable {
    public var others: [Rect]
    public var linesX: [Mm]
    public var linesY: [Mm]
    public init(others: [Rect], linesX: [Mm] = [], linesY: [Mm] = []) { self.others = others; self.linesX = linesX; self.linesY = linesY }
}

public struct Guide: Equatable, Sendable {
    public enum Kind: Sendable { case edge, center, line }
    public var axis: Axis2, at: Mm, kind: Kind
}

public struct GapMark: Equatable, Sendable {
    public var axis: Axis2, from: Mm, to: Mm, cross: Mm
}

public struct SnapResult: Equatable, Sendable {
    public var x: Mm, y: Mm
    public var guides: [Guide]
    public var gaps: [GapMark]
}

public enum Snap {
    public struct Gap { public let gap: Mm; public let a: Rect; public let b: Rect }

    /// All gaps between pairs of pieces facing each other along `axis` (nearest neighbour only).
    public static func existingGaps(_ rects: [Rect], axis: Axis2) -> [Gap] {
        let cross: Axis2 = axis == .x ? .y : .x
        var out: [Gap] = []
        for (i, a) in rects.enumerated() {
            var best: (Mm, Rect)?
            for (j, b) in rects.enumerated() where i != j && a.spanOverlap(b, axis: cross) {
                let g = axis == .x ? b.x - a.right : b.y - a.bottom
                if g > 0, best == nil || g < best!.0 { best = (g, b) }
            }
            if let (g, b) = best { out.append(Gap(gap: g, a: a, b: b)) }
        }
        return out
    }

    private struct Cand { var pos: Mm, dist: Double, guide: Guide?, gap: Mm? }

    private static func candidates(_ r: Rect, _ t: SnapTargets, _ axis: Axis2, _ th: Mm) -> [Cand] {
        let pos = axis == .x ? r.x : r.y, size = axis == .x ? r.w : r.h
        let lo = { (o: Rect) in axis == .x ? o.x : o.y }, hi = { (o: Rect) in axis == .x ? o.right : o.bottom }, mid = { (o: Rect) in axis == .x ? o.cx : o.cy }
        var c: [Cand] = []
        func push(_ p: Mm, _ g: Guide? = nil, _ gap: Mm? = nil) {
            let d = abs(p - pos)
            if d <= th { c.append(Cand(pos: p, dist: d, guide: g, gap: gap)) }
        }
        for o in t.others {
            for (line, kind) in [(lo(o), Guide.Kind.edge), (hi(o), .edge), (mid(o), .center)] {
                push(line, Guide(axis: axis, at: line, kind: kind))
                push(line - size, Guide(axis: axis, at: line, kind: kind))
                push(line - size / 2, Guide(axis: axis, at: line, kind: kind))
            }
        }
        for line in axis == .x ? t.linesX : t.linesY {
            push(line, Guide(axis: axis, at: line, kind: .line))
            push(line - size, Guide(axis: axis, at: line, kind: .line))
            push(line - size / 2, Guide(axis: axis, at: line, kind: .line))
        }
        let cross: Axis2 = axis == .x ? .y : .x
        let gaps = existingGaps(t.others, axis: axis).map(\.gap)
        for o in t.others where r.spanOverlap(o, axis: cross) {
            for g in gaps {
                push(hi(o) + g, nil, g)
                push(lo(o) - g - size, nil, g)
            }
        }
        return c
    }

    private static func best(_ c: [Cand]) -> Cand? {
        c.reduce(nil) { b, x in
            guard let b else { return x }
            return x.dist < b.dist - 1e-9 || (abs(x.dist - b.dist) <= 1e-9 && x.guide != nil && b.guide == nil) ? x : b
        }
    }

    private static func gapMarks(_ r: Rect, _ others: [Rect], _ axis: Axis2, _ gap: Mm) -> [GapMark] {
        existingGaps(others + [r], axis: axis).filter { abs($0.gap - gap) < 0.5 }.map { g in
            let (a, b) = (g.a, g.b)
            let lo = axis == .x ? max(a.y, b.y) : max(a.x, b.x)
            let hi = axis == .x ? min(a.bottom, b.bottom) : min(a.right, b.right)
            return GapMark(axis: axis, from: axis == .x ? a.right : a.bottom, to: axis == .x ? b.x : b.y, cross: (lo + hi) / 2)
        }
    }

    /// Snap a moving rect. `threshold` in mm (callers convert from screen points via the zoom).
    public static func snap(_ r: Rect, to t: SnapTargets, threshold: Mm) -> SnapResult {
        let bx = best(candidates(r, t, .x, threshold))
        let x = bx?.pos ?? r.x
        var moved = r
        moved.x = x
        let by = best(candidates(moved, t, .y, threshold))
        let y = by?.pos ?? r.y
        var final = moved
        final.y = y
        var guides: [Guide] = [], gaps: [GapMark] = []
        for (b, axis) in [(bx, Axis2.x), (by, .y)] {
            guard let b else { continue }
            if let g = b.guide { guides.append(g) }
            if let gap = b.gap { gaps += gapMarks(final, t.others, axis, gap) }
        }
        return SnapResult(x: x, y: y, guides: guides, gaps: gaps)
    }
}
