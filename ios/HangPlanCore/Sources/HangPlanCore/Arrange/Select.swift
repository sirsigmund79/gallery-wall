import Foundation

// Choose which pieces go together ("mix" mode).
public enum SetSelection {
    /// Art area as a share of the target group box (art fills ~55–70% of a group's own box).
    public static let fillMin = 0.5, fillMax = 0.7
    /// Largest/smallest area allowed in one set.
    public static let maxAreaRatio = 10.0
    public static let maxPieces = 9

    static func area(_ p: ArrangePiece) -> Mm { p.w * p.h }

    public static func select(_ pool: [ArrangePiece], zone: Zone, rng: inout Mulberry32) -> [ArrangePiece]? {
        let za = zone.area
        let locked = pool.filter { $0.locked != nil }
        let free = pool.filter { $0.locked == nil && $0.w <= zone.usable.w && $0.h <= zone.usable.h }
        if free.isEmpty && locked.isEmpty { return nil }
        var set = locked
        var total = set.reduce(0) { $0 + area($1) }

        let heroCands = free.filter { area($0) <= za * fillMax }
        if set.isEmpty && !heroCands.isEmpty {
            let weights = heroCands.map { sqrt(area($0)) }
            var pick = rng.next() * weights.reduce(0, +)
            var hero = heroCands[0]
            for (i, p) in heroCands.enumerated() {
                pick -= weights[i]
                if pick <= 0 { hero = p; break }
            }
            set.append(hero)
            total += area(hero)
        }
        for p in rng.shuffled(free) {
            if set.count >= maxPieces || total >= za * fillMin { break }
            if set.contains(where: { $0.id == p.id }) { continue }
            if total + area(p) > za * fillMax { continue }
            let areas = (set + [p]).map(area)
            if areas.max()! / areas.min()! > maxAreaRatio { continue }
            set.append(p)
            total += area(p)
        }
        return set.isEmpty ? nil : set
    }
}
