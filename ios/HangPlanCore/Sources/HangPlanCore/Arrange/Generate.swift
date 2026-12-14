import Foundation

// Candidate arrangements of a set of pieces, relative to an arbitrary origin; `place` puts the group on the wall.
public enum Generate {
    public struct Rel: Sendable { public var p: ArrangePiece; public var x: Mm; public var y: Mm }

    static func area(_ p: ArrangePiece) -> Mm { p.w * p.h }

    /// Largest in the middle, the rest alternating outwards.
    static func centreOut(_ ps: [ArrangePiece]) -> [ArrangePiece] {
        var out: [ArrangePiece] = []
        for (i, p) in ps.sorted(by: { area($0) > area($1) }).enumerated() {
            if i % 2 == 1 { out.insert(p, at: 0) } else { out.append(p) }
        }
        return out
    }

    public static func row(_ ps: [ArrangePiece], gap: Mm, rng: inout Mulberry32, maxW: Mm = .infinity) -> [Rel] {
        let order = rng.next() < 0.6 ? centreOut(ps) : rng.shuffled(ps)
        func lineW(_ xs: [ArrangePiece]) -> Mm { xs.reduce(0) { $0 + $1.w } + gap * Double(max(0, xs.count - 1)) }
        func lay(_ xs: [ArrangePiece], y0: Mm, align: Int, H: Mm, x0: Mm) -> [Rel] {
            var x = x0
            return xs.map { p in
                let y = y0 + (align == 1 ? 0 : align == 2 ? H - p.h : (H - p.h) / 2)
                defer { x += p.w + gap }
                return Rel(p: p, x: x, y: y)
            }
        }
        if lineW(order) <= maxW || order.count < 2 {
            let align = rng.next() < 0.6 ? 0 : rng.next() < 0.5 ? 1 : 2 // centre, top, bottom
            return lay(order, y0: 0, align: align, H: order.map(\.h).max()!, x0: 0)
        }
        var cut = 1, best = Double.infinity
        for i in 1..<order.count {
            let d = abs(lineW(Array(order[..<i])) - lineW(Array(order[i...])))
            if d < best { best = d; cut = i }
        }
        let top = centreOut(Array(order[..<cut])), bot = centreOut(Array(order[cut...]))
        let Wt = lineW(top), Wb = lineW(bot), W = max(Wt, Wb)
        let Ht = top.map(\.h).max()!
        return lay(top, y0: 0, align: 2, H: Ht, x0: (W - Wt) / 2) + lay(bot, y0: Ht + gap, align: 1, H: 0, x0: (W - Wb) / 2)
    }

    public static func grid(_ ps: [ArrangePiece], gap: Mm, rng: inout Mulberry32, aspect: Double) -> [Rel] {
        let n = ps.count
        let order = rng.next() < 0.5 ? ps.sorted { area($0) > area($1) } : rng.shuffled(ps)
        var best: [Rel] = [], bestErr = Double.infinity
        for rows in 1...n {
            let cols = Int((Double(n) / Double(rows)).rounded(.up))
            if (rows - 1) * cols >= n { continue }
            let colW = (0..<cols).map { c in order.enumerated().filter { $0.offset % cols == c }.map(\.element.w).max() ?? 0 }
            let rowH = (0..<rows).map { r in order.enumerated().filter { $0.offset / cols == r }.map(\.element.h).max() ?? 0 }
            let W = colW.reduce(0, +) + gap * Double(cols - 1), H = rowH.reduce(0, +) + gap * Double(rows - 1)
            let err = abs(log(W / H / aspect))
            if err < bestErr {
                bestErr = err
                best = order.enumerated().map { i, p in
                    let c = i % cols, r = i / cols
                    let cx = colW[..<c].reduce(0, +) + gap * Double(c), cy = rowH[..<r].reduce(0, +) + gap * Double(r)
                    return Rel(p: p, x: cx + (colW[c] - p.w) / 2, y: cy + (rowH[r] - p.h) / 2)
                }
            }
        }
        return best
    }

    /// Salon: MaxRects packing into a bin of the target proportions.
    public static func salon(_ ps: [ArrangePiece], gap: Mm, rng: inout Mulberry32, zone: Zone) -> [Rel]? {
        let total = ps.reduce(0) { $0 + area($1) }
        let fill = 0.65 + rng.next() * 0.15
        let aspect = zone.targetWidth / zone.targetHeight * (0.8 + rng.next() * 0.4)
        let binH = sqrt(total / fill / aspect)
        let binW = max(binH * aspect, ps.map(\.w).max()!)
        var bin = MaxRectsBin(width: binW + gap, height: max(binH, ps.map(\.h).max()!) * 3 + gap)
        let order = rng.next() < 0.5 ? ps.sorted { area($0) > area($1) } : rng.shuffled(ps)
        var out: [Rel] = []
        for p in order {
            // Pieces are inflated by the gap so neighbours stay `gap` apart.
            guard let at = bin.insert(p.w + gap, p.h + gap) else { return nil }
            out.append(Rel(p: p, x: at.x, y: at.y))
        }
        return out
    }

    /// Symmetric: largest piece in the centre, similar pairs mirrored either side.
    public static func symmetric(_ ps: [ArrangePiece], gap: Mm, rng: inout Mulberry32) -> [Rel]? {
        var sorted = ps.sorted { area($0) > area($1) }
        let hero = sorted.removeFirst()
        var out = [Rel(p: hero, x: -hero.w / 2, y: -hero.h / 2)]
        var pairs: [(ArrangePiece, ArrangePiece)] = [], singles: [ArrangePiece] = []
        while !sorted.isEmpty {
            let a = sorted.removeFirst()
            if let j = sorted.firstIndex(where: { abs($0.w - a.w) / a.w < 0.2 && abs($0.h - a.h) / a.h < 0.2 }) {
                pairs.append((a, sorted.remove(at: j)))
            } else {
                singles.append(a)
            }
        }
        if pairs.isEmpty && !singles.isEmpty { return nil }
        let colW = pairs.flatMap { [$0.0.w, $0.1.w] }.max() ?? 0
        let stackH = pairs.reduce(0) { $0 + $1.0.h } + gap * Double(pairs.count - 1)
        var y = -stackH / 2
        for (a, b) in rng.next() < 0.5 ? pairs : pairs.reversed() {
            out.append(Rel(p: a, x: -hero.w / 2 - gap - (colW + a.w) / 2, y: y))
            out.append(Rel(p: b, x: hero.w / 2 + gap + (colW - b.w) / 2, y: y))
            y += a.h + gap
        }
        var above = -hero.h / 2 - gap, below = hero.h / 2 + gap
        for (i, s) in singles.enumerated() {
            if i % 2 == 0 {
                out.append(Rel(p: s, x: -s.w / 2, y: below))
                below += s.h + gap
            } else {
                above -= s.h
                out.append(Rel(p: s, x: -s.w / 2, y: above))
                above -= gap
            }
        }
        return out
    }

    public static func generate(_ style: ArrangeStyle, _ ps: [ArrangePiece], gap: Mm, rng: inout Mulberry32, zone: Zone) -> [Rel]? {
        if ps.isEmpty { return [] }
        switch style {
        case .row: return row(ps, gap: gap, rng: &rng, maxW: zone.usable.w)
        case .grid: return grid(ps, gap: gap, rng: &rng, aspect: zone.targetWidth / zone.targetHeight)
        case .salon: return salon(ps, gap: gap, rng: &rng, zone: zone)
        case .symmetric: return symmetric(ps, gap: gap, rng: &rng)
        }
    }

    /// Place a relative group: centred (or bottom-aligned) on the target, nudged to stay inside the
    /// usable area and clear of obstacles. Nil if it can't fit.
    public static func place(_ rel: [Rel], zone: Zone, obstacles: [Rect], gap: Mm) -> [Placed]? {
        if rel.isEmpty { return [] }
        let x0 = rel.map(\.x).min()!, y0 = rel.map(\.y).min()!
        let bw = rel.map { $0.x + $0.p.w }.max()! - x0, bh = rel.map { $0.y + $0.p.h }.max()! - y0
        let U = zone.usable
        if bw > U.w + 1e-6 || bh > U.h + 1e-6 { return nil }
        let clampX = { (x: Mm) in min(U.right - bw, max(U.x, x)) }
        let clampY = { (y: Mm) in min(U.bottom - bh, max(U.y, y)) }
        let baseX = clampX(zone.target.x - bw / 2)
        let baseY = clampY(zone.align == .bottom ? zone.target.y - bh : zone.target.y - bh / 2)
        let step = max(gap, 25)
        var tries: [(Double, Double)] = [(0, 0)]
        for k in 1...40 {
            let d = Double(k) * step
            tries += [(d, 0), (-d, 0), (0, -d)]
            if zone.align != .bottom { tries.append((0, d)) } // above an anchor: never slide down onto it
        }
        for (dx, dy) in tries {
            let ox = clampX(baseX + dx) - x0, oy = clampY(baseY + dy) - y0
            let out = rel.map { Placed(id: $0.p.id, x: $0.x + ox, y: $0.y + oy) }
            let clash = zip(out, rel).contains { o, r in
                let a = Rect(x: o.x - gap / 2, y: o.y - gap / 2, w: r.p.w + gap, h: r.p.h + gap)
                return obstacles.contains { a.overlaps($0) }
            }
            if !clash { return out }
        }
        return nil
    }
}
