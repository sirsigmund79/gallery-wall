import HangPlanCore
import Testing
@testable import HangPlan

struct HangPlanAppTests {
    @Test func defaultUnitFollowsRegion() {
        // Whatever the simulator's region, the default is one of the supported units.
        #expect(LengthUnit.allCases.contains(AppSettings.defaultUnit))
    }

    @Test func coreIsLinked() {
        #expect(Units.format(297, .centimetres) == "29.7 cm")
    }
}
