import Foundation

/// A single MaxRects bin (Best Short Side Fit), the algorithm from Jukka Jylänki's "A Thousand Ways
/// to Pack the Bin" (public domain), also used by the MIT-licensed `maxrects-packer` the web app
/// uses for salon layouts. Positions are top-left; rects never overlap and stay inside the bin.
struct MaxRectsBin {
    private(set) var free: [Rect]
    init(width: Double, height: Double) { free = [Rect(x: 0, y: 0, w: width, h: height)] }

    /// Place a w×h rect; nil if it doesn't fit.
    mutating func insert(_ w: Double, _ h: Double) -> Pt? {
        var best: Rect?
        var bestShort = Double.infinity, bestLong = Double.infinity
        for f in free where w <= f.w + 1e-9 && h <= f.h + 1e-9 {
            let short = min(f.w - w, f.h - h), long = max(f.w - w, f.h - h)
            if short < bestShort || (short == bestShort && long < bestLong) {
                best = Rect(x: f.x, y: f.y, w: w, h: h)
                bestShort = short
                bestLong = long
            }
        }
        guard let used = best else { return nil }
        var next: [Rect] = []
        for f in free {
            if !f.overlaps(used, eps: 0) { next.append(f); continue }
            if used.x > f.x { next.append(Rect(x: f.x, y: f.y, w: used.x - f.x, h: f.h)) }
            if used.right < f.right { next.append(Rect(x: used.right, y: f.y, w: f.right - used.right, h: f.h)) }
            if used.y > f.y { next.append(Rect(x: f.x, y: f.y, w: f.w, h: used.y - f.y)) }
            if used.bottom < f.bottom { next.append(Rect(x: f.x, y: used.bottom, w: f.w, h: f.bottom - used.bottom)) }
        }
        // Drop free rects contained in others.
        free = next.enumerated().filter { i, a in
            !next.enumerated().contains { j, b in
                i != j && a.x >= b.x && a.y >= b.y && a.right <= b.right && a.bottom <= b.bottom && (a != b || j < i)
            }
        }.map(\.1)
        return Pt(used.x, used.y)
    }
}
