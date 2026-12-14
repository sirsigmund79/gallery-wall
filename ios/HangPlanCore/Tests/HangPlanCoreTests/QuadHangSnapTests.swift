import Foundation
import Testing
@testable import HangPlanCore

// Ported from quad.test.ts, layout/hang.test.ts, layout/snap.test.ts.
struct QuadTests {
    @Test func ordersCorners() {
        let q = Quads.order([Pt(100, 80), Pt(0, 0), Pt(0, 80), Pt(100, 0)])
        #expect(q == [Pt(0, 0), Pt(100, 0), Pt(100, 80), Pt(0, 80)])
    }
    @Test func anyPermutationGivesSameOrder() {
        let base = [Pt(10, 12), Pt(210, 20), Pt(205, 160), Pt(5, 150)]
        for perm in [[0, 1, 2, 3], [3, 2, 1, 0], [1, 3, 0, 2], [2, 0, 3, 1]] {
            #expect(Quads.order(perm.map { base[$0] }) == base)
        }
    }
    @Test func measures() {
        let m = Quads.measure([Pt(0, 0), Pt(200, 0), Pt(200, 100), Pt(0, 100)], .scale(pxPerMm: 2))
        #expect(m.widthMm == 100 && m.heightMm == 50 && m.confidence == .high)
        #expect(Quads.measure([Pt(0, 0), Pt(200, 0), Pt(210, 100), Pt(10, 100)], .scale(pxPerMm: 1)).confidence == .check)
        #expect(Quads.measure([Pt(0, 0), Pt(200, 0), Pt(180, 100), Pt(0, 100)], .scale(pxPerMm: 1)).confidence == .low)
        let h = Quads.measure([Pt(0, 0), Pt(400, 0), Pt(400, 200), Pt(0, 200)], .homography([0.5, 0, 0, 0, 0.5, 0, 0, 0, 1]))
        #expect(close(h.widthMm, 200) && close(h.heightMm, 100))
    }
    @Test func snapSuggestions() {
        let s = Quads.snapSuggestion(widthMm: Units.inToMm(16.1), heightMm: Units.inToMm(19.9))
        #expect(s?.label == "16 × 20 in")
        #expect(Quads.snapSuggestion(widthMm: Units.inToMm(20), heightMm: Units.inToMm(16))?.widthMm == Units.inToMm(20))
        #expect(Quads.snapSuggestion(widthMm: 211, heightMm: 295)?.label == "A4")
        #expect(Quads.snapSuggestion(widthMm: Units.inToMm(15), heightMm: Units.inToMm(20)) == nil)
        #expect(Quads.snapSuggestion(widthMm: Units.inToMm(8.5), heightMm: Units.inToMm(11))?.label == "8.5 × 11 in")
    }
    @Test func similarityFitIsExact() {
        let t = 0.3, k = 2.5
        let f = { (p: Pt) in Pt(k * (cos(t) * p.x - sin(t) * p.y) + 7, k * (sin(t) * p.x + cos(t) * p.y) - 3) }
        let src = [Pt(0, 0), Pt(10, 0), Pt(10, 5), Pt(0, 5)]
        let H = Quads.similarityFit(src, src.map(f))
        for p in [Pt(3, 4), Pt(-2, 9)] {
            let q = M3.apply(H, p)
            #expect(close(q.x, f(p).x) && close(q.y, f(p).y))
        }
    }
}

struct HangTests {
    let wall = WallFrame(bounds: R(100, 50, 3000, 2450), floorY: 2600, ceilingY: 0)

    @Test func specs() {
        #expect(Hanging.spec(.sawtooth, widthMm: 400, HangParams(dropMm: 15, insetMm: 0)).hooks == [Hook(dx: 200, dy: 15)])
        #expect(Hanging.spec(.dring2, widthMm: 600, HangParams(dropMm: 70, insetMm: 50)).hooks == [Hook(dx: 50, dy: 70), Hook(dx: 550, dy: 70)])
        #expect(Hanging.spec(.dring2, widthMm: 80, HangParams(dropMm: 70, insetMm: 50)).hooks.map(\.dx) == [40, 40])
        let s = Hanging.spec(.dring2, widthMm: 600, HangParams(dropMm: 70, insetMm: 50))
        #expect(Hanging.params(of: s) == HangParams(dropMm: 70, insetMm: 50))
        #expect(Hanging.resize(s, widthMm: 1000).hooks == [Hook(dx: 50, dy: 70), Hook(dx: 950, dy: 70)])
    }
    @Test func hookPositionsFromEachDatum() {
        let hang = Hanging.spec(.dring2, widthMm: 600, HangParams(dropMm: 70, insetMm: 50))
        let at = Pt(1000, 1200)
        let floor = Hanging.hookPositions(at: at, hang, wall: wall, datum: .floor)
        #expect(floor.map(\.fromLeft) == [950, 1450])
        #expect(floor.map(\.vertical) == [1330, 1330])
        #expect(Hanging.hookPositions(at: at, hang, wall: wall, datum: .ceiling)[0].vertical == 1270)
        #expect(Hanging.hookPositions(at: at, hang, wall: wall, datum: .top)[0].vertical == 1220)
        #expect(Hanging.availableDatums(WallFrame(bounds: R(0, 0, 1, 1))) == [.top])
        #expect(Hanging.availableDatums(wall) == [.floor, .ceiling, .top])
    }
}

struct SnapTests {
    @Test func leavesAloneWhenFar() {
        let s = Snap.snap(R(500, 500, 100, 100), to: SnapTargets(others: [R(0, 0, 50, 50)]), threshold: 10)
        #expect(s.x == 500 && s.y == 500 && s.guides.isEmpty)
    }
    @Test func edgesCentresAndLines() {
        #expect(Snap.snap(R(104, 500, 100, 100), to: SnapTargets(others: [R(100, 0, 200, 200)]), threshold: 10).x == 100)
        #expect(Snap.snap(R(0, 293, 100, 100), to: SnapTargets(others: [R(500, 300, 200, 100)]), threshold: 10).y == 300)
        let l = Snap.snap(R(1445, 0, 100, 100), to: SnapTargets(others: [], linesX: [1500]), threshold: 10)
        #expect(l.x == 1450 && l.guides.first?.kind == .line)
    }
    @Test func equalGaps() {
        let s = Snap.snap(R(303, 20, 100, 60), to: SnapTargets(others: [R(0, 0, 100, 100), R(150, 0, 100, 100)]), threshold: 6)
        #expect(s.x == 300)
        #expect(s.gaps.count == 2 && s.gaps.allSatisfy { $0.to - $0.from == 50 })
        let g = Snap.existingGaps([R(0, 0, 10, 10), R(20, 0, 10, 10), R(100, 0, 10, 10), R(20, 500, 10, 10)], axis: .x).map(\.gap).sorted()
        #expect(g == [10, 70])
    }
    @Test func neverMovesMoreThanThreshold() {
        var r = TestRNG(7)
        for _ in 0..<1000 {
            let rect = R(Double(r.int(0, 3000)), Double(r.int(0, 3000)), Double(r.int(10, 900)), Double(r.int(10, 900)))
            let others = (0..<r.int(0, 8)).map { _ in R(Double(r.int(0, 3000)), Double(r.int(0, 3000)), Double(r.int(10, 900)), Double(r.int(10, 900))) }
            let th = Double(r.int(1, 60))
            let s = Snap.snap(rect, to: SnapTargets(others: others, linesX: [1500], linesY: [1200]), threshold: th)
            #expect(abs(s.x - rect.x) <= th + 1e-9 && abs(s.y - rect.y) <= th + 1e-9)
        }
    }
}
