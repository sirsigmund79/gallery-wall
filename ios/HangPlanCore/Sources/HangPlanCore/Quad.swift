import Foundation

// Quadrilaterals: ordering, measurement, confidence, standard sizes. Port of src/geometry/quad.ts.

public enum Confidence: String, Codable, Sendable { case high, check, low }

public enum Quads {
    /// Order 4 points TL, TR, BR, BL (image coords, y down).
    public static func order(_ pts: [Pt]) -> Quad {
        precondition(pts.count == 4, "A quad needs 4 points")
        let cx = pts.reduce(0) { $0 + $1.x } / 4, cy = pts.reduce(0) { $0 + $1.y } / 4
        let sorted = pts.sorted { atan2($0.y - cy, $0.x - cx) < atan2($1.y - cy, $1.x - cx) }
        var tl = 0
        for i in 1..<4 where sorted[i].x + sorted[i].y < sorted[tl].x + sorted[tl].y { tl = i }
        return (0..<4).map { sorted[(tl + $0) % 4] }
    }

    public static func area(_ pts: [Pt]) -> Double {
        var a = 0.0
        for i in pts.indices {
            let p = pts[i], q = pts[(i + 1) % pts.count]
            a += p.x * q.y - q.x * p.y
        }
        return abs(a) / 2
    }

    public static func isConvex(_ q: [Pt]) -> Bool {
        var sign = 0.0
        for i in q.indices {
            let a = q[i], b = q[(i + 1) % q.count], c = q[(i + 2) % q.count]
            let z = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
            if abs(z) < 1e-9 { continue }
            if sign == 0 { sign = z > 0 ? 1 : -1 } else if (z > 0 ? 1 : -1) != sign { return false }
        }
        return true
    }

    public static func bbox(_ pts: [Pt]) -> Rect {
        let xs = pts.map(\.x), ys = pts.map(\.y)
        let x = xs.min()!, y = ys.min()!
        return Rect(x: x, y: y, w: xs.max()! - x, h: ys.max()! - y)
    }

    public static func bboxIoU(_ a: [Pt], _ b: [Pt]) -> Double {
        let A = bbox(a), B = bbox(b)
        let ix = max(0, min(A.right, B.right) - max(A.x, B.x)), iy = max(0, min(A.bottom, B.bottom) - max(A.y, B.y))
        let inter = ix * iy
        let union = A.w * A.h + B.w * B.h - inter
        return inter / (union == 0 ? 1 : union)
    }

    public static func bboxContains(_ outer: [Pt], _ inner: [Pt], slack: Double = 2) -> Bool {
        let O = bbox(outer), I = bbox(inner)
        return I.x >= O.x - slack && I.y >= O.y - slack && I.right <= O.right + slack && I.bottom <= O.bottom + slack
    }

    // MARK: Measuring

    public static let highEdgePct = 2.0, highAngleDeg = 3.0, checkEdgePct = 5.0, checkAngleDeg = 6.0

    public struct Measure: Equatable, Sendable {
        public var widthMm: Mm, heightMm: Mm, edgeDiffPct: Double, maxAngleErrDeg: Double, confidence: Confidence
    }

    private static func cornerAngle(_ a: Pt, _ b: Pt, _ c: Pt) -> Double {
        let u = (a.x - b.x, a.y - b.y), v = (c.x - b.x, c.y - b.y)
        let cosv = (u.0 * v.0 + u.1 * v.1) / (hypot(u.0, u.1) * hypot(v.0, v.1))
        return acos(max(-1, min(1, cosv))) * 180 / .pi
    }

    /// Measure a quad on the plane: mean of opposite edges, plus how rectangular it is.
    public static func measure(_ q: Quad, _ map: PlaneMap) -> Measure {
        let m = q.map { map.toMm($0) }
        let (tl, tr, br, bl) = (m[0], m[1], m[2], m[3])
        let top = dist(tl, tr), bottom = dist(bl, br), left = dist(tl, bl), right = dist(tr, br)
        let w = (top + bottom) / 2, h = (left + right) / 2
        let edge = max(abs(top - bottom) / w, abs(left - right) / h) * 100
        let ang = [cornerAngle(bl, tl, tr), cornerAngle(tl, tr, br), cornerAngle(tr, br, bl), cornerAngle(br, bl, tl)].map { abs($0 - 90) }.max()!
        let conf: Confidence = edge <= highEdgePct && ang <= highAngleDeg ? .high : edge <= checkEdgePct && ang <= checkAngleDeg ? .check : .low
        return Measure(widthMm: w, heightMm: h, edgeDiffPct: edge, maxAngleErrDeg: ang, confidence: conf)
    }

    // MARK: Standard sizes

    public struct StandardSize: Sendable {
        public let label: String
        /// Short side, long side.
        public let a: Mm, b: Mm
    }

    static func inch(_ a: Double, _ b: Double) -> StandardSize {
        let f = { (v: Double) in v == v.rounded() ? String(Int(v)) : String(v) }
        return StandardSize(label: "\(f(a)) × \(f(b)) in", a: Units.inToMm(a), b: Units.inToMm(b))
    }
    static func cm(_ a: Double, _ b: Double) -> StandardSize { StandardSize(label: "\(Int(a)) × \(Int(b)) cm", a: a * 10, b: b * 10) }

    public static let standardSizes: [StandardSize] = [
        inch(4, 6), inch(5, 7), inch(8, 10), inch(8.5, 11), inch(11, 14), inch(12, 16), inch(16, 20), inch(18, 24), inch(20, 24), inch(24, 36),
        StandardSize(label: "A5", a: 148, b: 210), StandardSize(label: "A4", a: 210, b: 297), StandardSize(label: "A3", a: 297, b: 420), StandardSize(label: "A2", a: 420, b: 594),
        cm(13, 18), cm(20, 30), cm(30, 40), cm(40, 50), cm(50, 70), cm(70, 100),
    ]
    public static let snapTolerancePct = 1.5

    /// The closest standard size within tolerance on both sides, oriented like the measurement.
    public static func snapSuggestion(widthMm: Mm, heightMm: Mm) -> (label: String, widthMm: Mm, heightMm: Mm)? {
        let portrait = heightMm >= widthMm
        let (s, l) = portrait ? (widthMm, heightMm) : (heightMm, widthMm)
        var best: (StandardSize, Double)?
        for size in standardSizes {
            let e = max(abs(s - size.a) / size.a, abs(l - size.b) / size.b) * 100
            if e <= snapTolerancePct, best == nil || e < best!.1 { best = (size, e) }
        }
        guard let (size, _) = best else { return nil }
        return portrait ? (size.label, size.a, size.b) : (size.label, size.b, size.a)
    }

    /// Least-squares similarity (scale + rotation + translation) mapping src onto dst (2D Umeyama).
    public static func similarityFit(_ src: [Pt], _ dst: [Pt]) -> Mat3 {
        let n = Double(src.count)
        let ms = Pt(src.reduce(0) { $0 + $1.x } / n, src.reduce(0) { $0 + $1.y } / n)
        let md = Pt(dst.reduce(0) { $0 + $1.x } / n, dst.reduce(0) { $0 + $1.y } / n)
        var a = 0.0, b = 0.0, ss = 0.0
        for i in src.indices {
            let x = src[i].x - ms.x, y = src[i].y - ms.y, u = dst[i].x - md.x, v = dst[i].y - md.y
            a += x * u + y * v
            b += x * v - y * u
            ss += x * x + y * y
        }
        let c = a / ss, s = b / ss
        return [c, -s, md.x - (c * ms.x - s * ms.y), s, c, md.y - (s * ms.x + c * ms.y), 0, 0, 1]
    }
}

/// How image pixels map to millimetres on the photographed plane.
public enum PlaneMap: Sendable {
    case homography(Mat3)
    case scale(pxPerMm: Double)

    public func toMm(_ p: Pt) -> Pt {
        switch self {
        case .homography(let h): return M3.apply(h, p)
        case .scale(let k): return Pt(p.x / k, p.y / k)
        }
    }
}
