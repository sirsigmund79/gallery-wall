import Foundation

/// A 2D point (image pixels or wall millimetres, depending on context).
public struct Pt: Equatable, Hashable, Sendable, Codable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// Corners in order: top-left, top-right, bottom-right, bottom-left.
public typealias Quad = [Pt]

public func dist(_ a: Pt, _ b: Pt) -> Double { hypot(b.x - a.x, b.y - a.y) }

public func median(_ xs: [Double]) -> Double {
    guard !xs.isEmpty else { return .nan }
    let s = xs.sorted()
    let m = s.count / 2
    return s.count % 2 == 1 ? s[m] : (s[m - 1] + s[m]) / 2
}

public func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, v)) }

/// Axis-aligned rectangle (top-left + size).
public struct Rect: Equatable, Hashable, Sendable, Codable {
    public var x: Double, y: Double, w: Double, h: Double
    public init(x: Double, y: Double, w: Double, h: Double) { self.x = x; self.y = y; self.w = w; self.h = h }
    public var right: Double { x + w }
    public var bottom: Double { y + h }
    public var cx: Double { x + w / 2 }
    public var cy: Double { y + h / 2 }

    /// Strict overlap (touching edges don't count). `eps` tolerates float noise.
    public func overlaps(_ b: Rect, eps: Double = 1e-6) -> Bool {
        x < b.right - eps && b.x < right - eps && y < b.bottom - eps && b.y < bottom - eps
    }

    /// Do the two rects share any extent on the given axis?
    public func spanOverlap(_ b: Rect, axis: Axis2) -> Bool {
        axis == .x ? x < b.right && b.x < right : y < b.bottom && b.y < bottom
    }
}

public enum Axis2: Sendable { case x, y }

// MARK: - 3×3 matrices (row-major, 9 values)

public typealias Mat3 = [Double]

public enum M3 {
    public static let identity: Mat3 = [1, 0, 0, 0, 1, 0, 0, 0, 1]

    public static func mul(_ a: Mat3, _ b: Mat3) -> Mat3 {
        var r = [Double](repeating: 0, count: 9)
        for i in 0..<3 { for j in 0..<3 { r[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j] } }
        return r
    }

    public static func det(_ m: Mat3) -> Double {
        m[0] * (m[4] * m[8] - m[5] * m[7]) - m[1] * (m[3] * m[8] - m[5] * m[6]) + m[2] * (m[3] * m[7] - m[4] * m[6])
    }

    public static func invert(_ m: Mat3) -> Mat3? {
        let d = det(m)
        guard abs(d) > 1e-15 else { return nil }
        let (a, b, c, e, f, g, h, i, k) = (m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8])
        return [
            (f * k - g * i) / d, (c * i - b * k) / d, (b * g - c * f) / d,
            (g * h - e * k) / d, (a * k - c * h) / d, (c * e - a * g) / d,
            (e * i - f * h) / d, (b * h - a * i) / d, (a * f - b * e) / d,
        ]
    }

    /// Apply a homography to a point.
    public static func apply(_ m: Mat3, _ p: Pt) -> Pt {
        let x = m[0] * p.x + m[1] * p.y + m[2]
        let y = m[3] * p.x + m[4] * p.y + m[5]
        let w = m[6] * p.x + m[7] * p.y + m[8]
        return Pt(x / w, y / w)
    }

    public static func translation(_ tx: Double, _ ty: Double) -> Mat3 { [1, 0, tx, 0, 1, ty, 0, 0, 1] }
    public static func scaling(_ sx: Double, _ sy: Double? = nil) -> Mat3 { [sx, 0, 0, 0, sy ?? sx, 0, 0, 0, 1] }
}
