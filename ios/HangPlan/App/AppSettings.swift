import Foundation
import HangPlanCore

/// User preferences stored in UserDefaults (via @AppStorage in views).
enum AppSettings {
    static let unitsKey = "units"

    /// Inches in the US (and Liberia, Myanmar), centimetres elsewhere. The user can change it.
    static var defaultUnit: LengthUnit {
        Units.defaultUnit(region: Locale.current.region?.identifier)
    }
}
