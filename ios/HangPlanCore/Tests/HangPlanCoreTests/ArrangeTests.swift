import Foundation
import Testing
@testable import HangPlanCore

// Ported from src/geometry/layout/arrange/arrange.test.ts.
struct ArrangeTests {
    static func P(_ id: String, _ w: Double, _ h: Double, locked: Pt? = nil) -> ArrangePiece {
        ArrangePiece(id: id, w: Units.inToMm(w), h: Units.inToMm(h), locked: locked)
    }
    static let wall = WallSpec(bounds: R(0, 0, 3000, 2400), floorY: 2400)
    static let eight = [P("a", 24, 36), P("b", 16, 20), P("c", 16, 20), P("d", 11, 14), P("e", 11, 14), P("f", 8, 10), P("g", 8, 10), P("h", 12, 12)]
    static let gap = Units.inToMm(2)

    func rects(_ v: Variant, _ pool: [ArrangePiece]) -> [Rect] {
        let byId = Dictionary(uniqueKeysWithValues: pool.map { ($0.id, $0) })
        return v.placements.map { R($0.x, $0.y, byId[$0.id]!.w, byId[$0.id]!.h) }
    }

    func checkValid(_ v: Variant, _ input: ArrangeInput) {
        let U = ArtZone.zone(for: input.wall).usable
        let rs = rects(v, input.pool)
        for r in rs {
            #expect(r.x >= U.x - 0.5 && r.y >= U.y - 0.5 && r.right <= U.right + 0.5 && r.bottom <= U.bottom + 0.5)
            for k in input.wall.keepOut { #expect(!r.overlaps(k.rect)) }
        }
        for i in rs.indices { for j in rs.indices where j > i { #expect(!rs[i].overlaps(rs[j])) } }
        for p in input.pool where p.locked != nil {
            let q = v.placements.first { $0.id == p.id }
            #expect(q?.x == p.locked!.x && q?.y == p.locked!.y)
        }
        #expect(Set(v.placements.map(\.id)).count == v.placements.count)
    }

    @Test(arguments: ArrangeStyle.allCases)
    func specAcceptance(_ style: ArrangeStyle) {
        let input = ArrangeInput(wall: Self.wall, pool: Self.eight, mode: .rearrange, style: .only(style), gap: Self.gap, seed: 1)
        let t0 = Date()
        let vs = Suggest.suggest(input)
        #expect(Date().timeIntervalSince(t0) < 2) // spec: < 500 ms in release; debug builds are slower
        #expect(vs.count >= (style == .symmetric ? 1 : 3))
        vs.forEach { checkValid($0, input) }
    }

    @Test func anyIsVaried() {
        let vs = Suggest.suggest(ArrangeInput(wall: Self.wall, pool: Self.eight, mode: .rearrange, seed: 3))
        #expect(vs.count == 6)
        #expect(Set(vs.map(\.style)).count >= 3)
    }

    @Test func deterministicAndShuffles() {
        let a = Suggest.suggest(ArrangeInput(wall: Self.wall, pool: Self.eight, mode: .mix, seed: 9)).map(\.placements)
        let b = Suggest.suggest(ArrangeInput(wall: Self.wall, pool: Self.eight, mode: .mix, seed: 9)).map(\.placements)
        let c = Suggest.suggest(ArrangeInput(wall: Self.wall, pool: Self.eight, mode: .mix, seed: 10)).map(\.placements)
        #expect(a == b)
        #expect(a != c)
    }

    @Test func mixFitsTheZone() {
        let big = Self.eight + [Self.P("i", 30, 40), Self.P("j", 20, 24), Self.P("k", 5, 7), Self.P("l", 36, 48)]
        let vs = Suggest.suggest(ArrangeInput(wall: Self.wall, pool: big, mode: .mix, seed: 4))
        #expect(!vs.isEmpty)
        let za = ArtZone.zone(for: Self.wall).area
        for v in vs { #expect(rects(v, big).reduce(0) { $0 + $1.w * $1.h } <= za * SetSelection.fillMax + 1) }
    }

    @Test func keepsLockedPieces() {
        let pool = [Self.P("lock", 16, 20, locked: Pt(300, 600))] + Array(Self.eight.prefix(5))
        let input = ArrangeInput(wall: Self.wall, pool: pool, mode: .rearrange, seed: 2)
        let vs = Suggest.suggest(input)
        #expect(!vs.isEmpty)
        vs.forEach { checkValid($0, input) }
    }

    @Test func doorKeepOut() {
        let door = R(200, 400, 914, 2000)
        let wall = WallSpec(bounds: R(0, 0, 3000, 2400), floorY: 2400, keepOut: [KeepOut(door, kind: .door)])
        let input = ArrangeInput(wall: wall, pool: Array(Self.eight.prefix(5)), mode: .rearrange, seed: 5)
        let vs = Suggest.suggest(input)
        #expect(!vs.isEmpty)
        vs.forEach { checkValid($0, input) }
        #expect(ArtZone.zone(for: wall).target.x > 1600)
    }

    @Test(arguments: [ArrangeMode.mix, .rearrange])
    func tvWall(_ mode: ArrangeMode) {
        let tv = R(1050, 1300, 900, 506), winL = R(100, 450, 600, 1450), winR = R(2300, 450, 600, 1450)
        let wall = WallSpec(bounds: R(0, 0, 3000, 2400), floorY: 2400, keepOut: [KeepOut(tv, kind: .tv), KeepOut(winL, kind: .window), KeepOut(winR, kind: .window)])
        let pool = mode == .rearrange ? Array(Self.eight[1..<6]) : Self.eight
        let input = ArrangeInput(wall: wall, pool: pool, mode: mode, seed: 11)
        let vs = Suggest.suggest(input)
        #expect(vs.count >= 3)
        for v in vs {
            checkValid(v, input)
            let rs = rects(v, pool)
            let x0 = rs.map(\.x).min()!, x1 = rs.map(\.right).max()!, y1 = rs.map(\.bottom).max()!
            #expect(y1 <= tv.y - Units.inToMm(8) + 0.5)
            #expect(abs((x0 + x1) / 2 - tv.cx) < 120)
        }
    }

    @Test func fillsAPanel() {
        let panel = WallSpec(bounds: R(600, 400, 1000, 1500), floorY: 2400, hangArea: true)
        let input = ArrangeInput(wall: panel, pool: Self.eight, mode: .mix, seed: 4)
        let vs = Suggest.suggest(input)
        #expect(!vs.isEmpty)
        vs.forEach { checkValid($0, input) }
        let rs = rects(vs[0], Self.eight)
        #expect(rs.map(\.right).max()! - rs.map(\.x).min()! > (1000 - 2 * Units.inToMm(3)) * 0.6)
    }

    @Test func propertyRandomWalls() {
        var r = TestRNG(42)
        for _ in 0..<1000 {
            let W = Double(r.int(1500, 6000)), H = Double(r.int(1800, 3200))
            let pool = (0..<r.int(1, 9)).map { Self.P("p\($0)", Double(r.int(4, 40)), Double(r.int(4, 40))) }
            let styles: [StyleChoice] = [.any, .only(.row), .only(.grid), .only(.salon), .only(.symmetric)]
            let input = ArrangeInput(wall: WallSpec(bounds: R(0, 0, W, H), floorY: r.next() < 0.5 ? H : nil), pool: pool,
                                     mode: r.next() < 0.5 ? .mix : .rearrange, style: styles[r.int(0, 4)], seed: UInt32(r.int(0, 1_000_000)), count: 3)
            Suggest.suggest(input).forEach { checkValid($0, input) }
        }
    }

    @Test func propertyRandomKeepOuts() {
        var r = TestRNG(43)
        let kinds = KeepOutKind.allCases
        for _ in 0..<500 {
            let keepOut = (0..<r.int(0, 4)).map { _ in KeepOut(R(Double(r.int(0, 3500)), Double(r.int(300, 2200)), Double(r.int(200, 1200)), Double(r.int(200, 900))), kind: kinds[r.int(0, 4)]) }
            let input = ArrangeInput(wall: WallSpec(bounds: R(0, 0, 4000, 2600), floorY: 2600, keepOut: keepOut), pool: Array(Self.eight.prefix(6)),
                                     mode: r.next() < 0.5 ? .mix : .rearrange, seed: UInt32(r.int(0, 1_000_000)), count: 3)
            Suggest.suggest(input).forEach { checkValid($0, input) }
        }
    }

    @Test func scoring() {
        let zone = ArtZone.zone(for: Self.wall)
        let h = Units.inToMm(20), w = Units.inToMm(16), g = Self.gap
        let cx = zone.target.x, cy = zone.target.y
        let neat = [-1.0, 0, 1].map { R(cx + $0 * (w + g) - w / 2, cy - h / 2, w, h) }
        let messy = [R(cx - 900, cy - 400, w, h), R(cx - 200, cy + 50, w, h), R(cx + 300, cy - 150, w, h)]
        #expect(Score.score(neat, zone: zone).score > Score.score(messy, zone: zone).score)
    }

    @Test func maxRectsNeverOverlapsAndStaysInside() {
        var r = TestRNG(5)
        for _ in 0..<200 {
            var bin = MaxRectsBin(width: 1000, height: 1000)
            var placed: [Rect] = []
            for _ in 0..<r.int(1, 15) {
                let w = Double(r.int(20, 400)), h = Double(r.int(20, 400))
                if let at = bin.insert(w, h) { placed.append(R(at.x, at.y, w, h)) }
            }
            for p in placed { #expect(p.x >= 0 && p.y >= 0 && p.right <= 1000 + 1e-9 && p.bottom <= 1000 + 1e-9) }
            for i in placed.indices { for j in placed.indices where j > i { #expect(!placed[i].overlaps(placed[j])) } }
        }
    }
}
