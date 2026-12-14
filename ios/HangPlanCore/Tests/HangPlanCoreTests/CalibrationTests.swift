import Foundation
import Testing
@testable import HangPlanCore

// Ported from src/geometry/calibration.test.ts.
struct CalibrationTests {
    func m(_ p: (Double, Double), _ q: (Double, Double), _ len: Double) -> LengthMeasurement {
        LengthMeasurement(p: Pt(p.0, p.1), q: Pt(q.0, q.1), lengthMm: len)
    }

    @Test func axisClassification() {
        #expect(Calibration.axis(of: m((0, 0), (100, 0), 1)) == .h)
        #expect(Calibration.axis(of: m((0, 0), (100, 36), 1)) == .h)
        #expect(Calibration.axis(of: m((0, 0), (100, 37), 1)) == .diag)
        #expect(Calibration.axis(of: m((0, 0), (0, -50), 1)) == .v)
        #expect(Calibration.axis(of: m((0, 0), (-36, 100), 1)) == .v)
    }

    @Test func medianAndSpread() {
        #expect(median([3, 1, 2]) == 2)
        #expect(median([4, 1, 2, 3]) == 2.5)
        #expect(Calibration.spreadPct([1]) == 0)
        #expect(close(Calibration.spreadPct([0.99, 1, 1.01]), 2, 1e-9))
    }

    @Test func noUsableMeasurement() {
        #expect(Calibration.fit([], guided: false) == nil)
        #expect(Calibration.fit([m((0, 0), (0, 0), 100)], guided: false) == nil)
    }

    @Test func oneMeasurement() {
        let one = [m((10, 10), (310, 10), 150)]
        #expect(Calibration.fit(one, guided: true)?.quality == .good)
        let imp = Calibration.fit(one, guided: false)!
        #expect(imp.pxPerMm == 2)
        #expect(imp.quality == .check)
    }

    @Test func agreeingMeasurementsAreGood() {
        let f = Calibration.fit([m((0, 0), (200, 0), 100), m((0, 0), (0, 401), 200), m((5, 5), (305, 5), 150)], guided: false)!
        #expect(f.quality == .good)
        #expect(f.anisotropy == nil)
    }

    @Test func sameAxisDisagreement() {
        #expect(Calibration.fit([m((0, 0), (200, 0), 100), m((0, 0), (205, 0), 100)], guided: false)?.quality == .check)
        #expect(Calibration.fit([m((0, 0), (200, 0), 100), m((0, 0), (210, 0), 100)], guided: false)?.quality == .poor)
    }

    @Test func recoversTwoAxisForeshortening() {
        let sx = 2 * cos(12 * Double.pi / 180), sy = 2.0
        let f = Calibration.fit([
            m((0, 0), (1000 * sx, 0), 1000),
            m((0, 0), (0, 800 * sy), 800),
            m((100, 100), (100 + 300 * sx, 100 + 400 * sy), 500),
        ], guided: false)!
        #expect(close(f.anisotropy!.sx, sx))
        #expect(close(f.anisotropy!.sy, sy))
        #expect(f.quality == .good)
    }

    @Test func twoAxisWithTwoIsCheck_hugeAnisotropyIsPoor() {
        #expect(Calibration.fit([m((0, 0), (1950, 0), 1000), m((0, 0), (0, 1600), 800)], guided: false)?.quality == .check)
        #expect(Calibration.fit([m((0, 0), (1600, 0), 1000), m((0, 0), (0, 1600), 800)], guided: false)?.quality == .poor)
    }

    @Test func propertyScaleInvariance() {
        var r = TestRNG(1)
        for _ in 0..<300 {
            let n = r.int(1, 5)
            let ms = (0..<n).map { _ in m((Double(r.int(0, 3000)), Double(r.int(0, 3000))), (Double(r.int(0, 3000)), Double(r.int(0, 3000))), Double(r.int(10, 5000))) }
            let k = 0.1 + r.next() * 9.9
            let a = Calibration.fit(ms, guided: true)
            let b = Calibration.fit(ms.map { m(($0.p.x * k, $0.p.y * k), ($0.q.x * k, $0.q.y * k), $0.lengthMm) }, guided: true)
            if let a {
                #expect(abs(b!.pxPerMm / a.pxPerMm - k) < 1e-6 * k)
                #expect(b!.quality == a.quality)
            } else {
                #expect(b == nil)
            }
        }
    }
}
