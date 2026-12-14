import Foundation

// How good an arrangement looks: weighted gallery-wall rules of thumb, each term 0…1.
public enum Score {
    public static let weights: [(String, Double)] = [
        ("centre", 2), ("balance", 1.5), ("gaps", 1.5), ("align", 1), ("width", 1), ("fill", 1), ("margin", 0.5),
    ]
    static let alignEps = 3.0
    static func c01(_ v: Double) -> Double { max(0, min(1, v)) }

    /// Hard constraints: inside the usable area, clear of keep-outs, no overlaps.
    public static func valid(_ rects: [Rect], zone: Zone, minGap: Mm) -> Bool {
        let U = zone.usable
        for r in rects {
            if r.x < U.x - 0.5 || r.y < U.y - 0.5 || r.right > U.right + 0.5 || r.bottom > U.bottom + 0.5 { return false }
            if zone.keepOut.contains(where: { r.overlaps($0) }) { return false }
        }
        let half = max(0, minGap / 2 - 0.5)
        let g = rects.map { Rect(x: $0.x - half, y: $0.y - half, w: $0.w + 2 * half, h: $0.h + 2 * half) }
        for i in g.indices { for j in g.indices where j > i && g[i].overlaps(g[j]) { return false } }
        return true
    }

    public static func score(_ rects: [Rect], zone: Zone) -> (score: Double, terms: [String: Double]) {
        let A = rects.reduce(0) { $0 + $1.w * $1.h }
        let x0 = rects.map(\.x).min()!, y0 = rects.map(\.y).min()!
        let x1 = rects.map(\.right).max()!, y1 = rects.map(\.bottom).max()!
        let bw = x1 - x0, bh = y1 - y0
        let gcx = rects.reduce(0) { $0 + $1.cx * $1.w * $1.h } / A
        let gcy = rects.reduce(0) { $0 + $1.cy * $1.w * $1.h } / A
        let U = zone.usable
        let dy = zone.align == .bottom ? y1 - zone.target.y : gcy - zone.target.y
        let centre = c01(1 - hypot((gcx - zone.target.x) / (U.w * 0.25 == 0 ? 1 : U.w * 0.25), dy / (U.h * 0.25 == 0 ? 1 : U.h * 0.25)))
        let mid = (x0 + x1) / 2
        let moment = rects.reduce(0) { $0 + ($1.cx - mid) * $1.w * $1.h }
        let balance = c01(1 - abs(moment) / (A * (bw / 2 == 0 ? 1 : bw / 2)) / 0.5)
        let gs = Snap.existingGaps(rects, axis: .x).map(\.gap) + Snap.existingGaps(rects, axis: .y).map(\.gap)
        var gaps = 1.0
        if gs.count > 1 {
            let m = gs.reduce(0, +) / Double(gs.count)
            let sd = sqrt(gs.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(gs.count))
            gaps = c01(1 - sd / (m == 0 ? 1 : m) * 2)
        }
        let lines = { (q: Rect) in [q.x, q.cx, q.right, q.y, q.cy, q.bottom] }
        var aligned = 0
        for (i, r) in rects.enumerated() {
            let mine = lines(r)
            if rects.enumerated().contains(where: { j, o in j != i && zip(lines(o), mine).contains { abs($0 - $1) < alignEps } }) { aligned += 1 }
        }
        let align = rects.count > 1 ? Double(aligned) / Double(rects.count) : 1
        let width = c01(1 - abs(bw - zone.targetWidth) / zone.targetWidth)
        let fill = c01((A / (bw * bh) - 0.35) / 0.45)
        let minMargin = min(x0 - U.x, U.right - x1, y0 - U.y, U.bottom - y1)
        let marginDen = min(U.w, U.h) * 0.1
        let margin = c01(minMargin / (marginDen == 0 ? 1 : marginDen))
        let terms = ["centre": centre, "balance": balance, "gaps": gaps, "align": align, "width": width, "fill": fill, "margin": margin]
        let wsum = weights.reduce(0) { $0 + $1.1 }
        return (weights.reduce(0) { $0 + $1.1 * terms[$1.0]! } / wsum, terms)
    }
}
