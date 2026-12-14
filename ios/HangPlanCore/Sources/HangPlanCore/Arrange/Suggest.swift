import Foundation

/// Generate candidate sets and layouts, keep the valid ones, score, return a varied top N.
/// Deterministic for a given seed.
public enum Suggest {
    public static let tries = 6
    public static let subsets = 8

    public static func suggest(_ input: ArrangeInput) -> [Variant] {
        let zone = ArtZone.zone(for: input.wall)
        var rng = Mulberry32(seed: input.seed)
        let styles: [ArrangeStyle] = { if case .only(let s) = input.style { return [s] }; return ArrangeStyle.allCases }()
        let obstacles = input.pool.compactMap { p in p.locked.map { Rect(x: $0.x, y: $0.y, w: p.w, h: p.h) } } + zone.keepOut

        var sets: [[ArrangePiece]] = []
        if input.mode == .rearrange { sets = [input.pool] } else {
            for _ in 0..<subsets { if let s = SetSelection.select(input.pool, zone: zone, rng: &rng) { sets.append(s) } }
        }

        var candidates: [Variant] = []
        for set in sets {
            let free = set.filter { $0.locked == nil }, fixed = set.filter { $0.locked != nil }
            let byId = Dictionary(uniqueKeysWithValues: set.map { ($0.id, $0) })
            for style in styles {
                for _ in 0..<tries {
                    guard let rel = Generate.generate(style, free, gap: input.gap, rng: &rng, zone: zone),
                          let placed = Generate.place(rel, zone: zone, obstacles: obstacles, gap: input.gap) else { continue }
                    let all = placed + fixed.map { Placed(id: $0.id, x: $0.locked!.x, y: $0.locked!.y) }
                    let rects = all.map { Rect(x: $0.x, y: $0.y, w: byId[$0.id]!.w, h: byId[$0.id]!.h) }
                    guard !rects.isEmpty, Score.valid(rects, zone: zone, minGap: input.gap * 0.9) else { continue }
                    let s = Score.score(rects, zone: zone)
                    candidates.append(Variant(style: style, placements: all, score: s.score, terms: s.terms))
                }
            }
        }
        candidates.sort { $0.score > $1.score }

        func key(_ v: Variant) -> String {
            v.placements.map { "\($0.id)@\(Int(($0.x / 40).rounded())),\(Int(($0.y / 40).rounded()))" }.sorted().joined(separator: "|")
        }
        func styleSet(_ v: Variant) -> String { "\(v.style):" + v.placements.map(\.id).sorted().joined(separator: ",") }
        let isAny: Bool = { if case .any = input.style { return true }; return false }()
        var out: [Variant] = [], seen = Set<String>(), perStyle: [ArrangeStyle: Int] = [:], perStyleSet: [String: Int] = [:]
        for (maxStyle, maxStyleSet) in [(2, 1), (Int.max, 1), (Int.max, Int.max)] {
            for c in candidates {
                if out.count >= input.count { break }
                let k = key(c), ss = styleSet(c)
                if seen.contains(k) { continue }
                if isAny && perStyle[c.style, default: 0] >= maxStyle { continue }
                if perStyleSet[ss, default: 0] >= maxStyleSet { continue }
                seen.insert(k)
                perStyle[c.style, default: 0] += 1
                perStyleSet[ss, default: 0] += 1
                out.append(c)
            }
        }
        return out.sorted { $0.score > $1.score }
    }
}
