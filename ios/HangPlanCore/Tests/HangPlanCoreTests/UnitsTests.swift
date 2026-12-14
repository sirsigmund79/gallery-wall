import Testing
@testable import HangPlanCore

// Ported from src/geometry/units.test.ts.
struct UnitsTests {
    @Test func conversionRoundTrips() {
        #expect(abs(Units.mmToIn(25.4) - 1) < 1e-12)
        #expect(abs(Units.inToMm(Units.mmToIn(123.45)) - 123.45) < 1e-9)
    }

    @Test(arguments: [
        (11.4375, "11 7/16"), (12, "12"), (0.5, "1/2"), (0.25, "1/4"), (8.125, "8 1/8"),
        (0, "0"), (0.01, "0"), (15.97, "16"), (-2.5, "-2 1/2"),
    ])
    func formatInches(_ v: Double, _ s: String) {
        #expect(Units.formatInches(v) == s)
    }

    @Test func formatInchesNeverHasADecimalPoint() {
        for i in 0..<2000 { #expect(!Units.formatInches(Double(i) * 0.0371).contains(".")) }
    }

    @Test func formatLength() {
        #expect(Units.format(Units.inToMm(11 + 7.0 / 16), .inches) == "11 7/16 in")
        #expect(Units.format(297, .centimetres) == "29.7 cm")
        #expect(Units.format(300, .centimetres) == "30 cm")
        #expect(Units.format(297.4, .millimetres) == "297 mm")
        #expect(Units.formatNumber(297, .centimetres) == "29.7")
    }

    @Test(arguments: [
        ("11 7/16", LengthUnit.inches, Units.inToMm(11.4375)),
        ("11-7/16", .inches, Units.inToMm(11.4375)),
        ("7/16", .inches, Units.inToMm(0.4375)),
        ("11.5", .inches, Units.inToMm(11.5)),
        ("11\"", .centimetres, Units.inToMm(11)),
        ("11 in", .millimetres, Units.inToMm(11)),
        ("29.7 cm", .inches, 297),
        ("29,7", .centimetres, 297),
        ("297mm", .inches, 297),
        ("  85.6 MM ", .inches, 85.6),
    ])
    func parse(_ s: String, _ unit: LengthUnit, _ mm: Double) throws {
        let v = try #require(Units.parse(s, defaultUnit: unit))
        #expect(abs(v - mm) < 1e-6)
    }

    @Test(arguments: ["", "abc", "1/0", "1 2/0", "-3", "1.2.3", "5 ft"])
    func rejects(_ s: String) {
        #expect(Units.parse(s, defaultUnit: .inches) == nil)
    }

    @Test func roundTripsSixteenths() throws {
        for n in 1..<800 {
            let mm = Units.inToMm(Double(n) / 16)
            let back = try #require(Units.parse(Units.format(mm, .inches), defaultUnit: .millimetres))
            #expect(abs(back - mm) < 1e-6)
        }
    }

    @Test(arguments: [("US", LengthUnit.inches), ("GB", .centimetres), ("CA", .centimetres), ("DE", .centimetres)])
    func defaultUnit(_ region: String, _ unit: LengthUnit) {
        #expect(Units.defaultUnit(region: region) == unit)
    }

    @Test func defaultUnitWithoutRegionIsMetric() {
        #expect(Units.defaultUnit(region: nil) == .centimetres)
    }
}
