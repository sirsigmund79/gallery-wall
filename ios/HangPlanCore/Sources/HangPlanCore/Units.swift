import Foundation

/// Millimetres. All lengths are stored in mm (spec §4).
public typealias Mm = Double

public enum LengthUnit: String, CaseIterable, Codable, Sendable {
    case inches = "in"
    case centimetres = "cm"
    case millimetres = "mm"

    public var symbol: String { rawValue }
}

public enum Units {
    public static let mmPerInch = 25.4
    /// Imperial display resolution: 1/16 in.
    public static let inchDenominator = 16

    public static func mmToIn(_ mm: Mm) -> Double { mm / mmPerInch }
    public static func inToMm(_ inches: Double) -> Mm { inches * mmPerInch }

    /// Inches rounded to the nearest 1/16 as whole + reduced fraction:
    /// 11.4375 → "11 7/16", 0.5 → "1/2", 12 → "12". Never mixes decimals.
    public static func formatInches(_ inches: Double, denominator: Int = inchDenominator) -> String {
        let negative = inches < 0
        let total = Int((abs(inches) * Double(denominator)).rounded())
        let whole = total / denominator
        var num = total % denominator
        var den = denominator
        if num != 0 {
            let g = gcd(num, den)
            num /= g
            den /= g
        }
        let s: String
        if num == 0 { s = String(whole) }
        else if whole == 0 { s = "\(num)/\(den)" }
        else { s = "\(whole) \(num)/\(den)" }
        return negative && total != 0 ? "-" + s : s
    }

    /// A millimetre length in the user's unit, with the unit suffix.
    public static func format(_ mm: Mm, _ unit: LengthUnit) -> String {
        switch unit {
        case .inches:
            return "\(formatInches(mmToIn(mm))) in"
        case .centimetres:
            let cm = (mm.rounded()) / 10 // 1 mm resolution
            return cm == cm.rounded() ? "\(Int(cm)) cm" : String(format: "%.1f cm", cm)
        case .millimetres:
            return "\(Int(mm.rounded())) mm"
        }
    }

    /// The number part of `format` (for text fields that show the unit separately).
    public static func formatNumber(_ mm: Mm, _ unit: LengthUnit) -> String {
        let s = format(mm, unit)
        return String(s.dropLast(unit.symbol.count + 1))
    }

    /// Parse a typed length into mm. Accepts decimals and fractions
    /// ("11 7/16", "11-7/16", "7/16", "11.5", "29,7") and an optional unit
    /// suffix that overrides `defaultUnit` ("29.7 cm", "297mm", "11 in", `11"`).
    public static func parse(_ input: String, defaultUnit: LengthUnit) -> Mm? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !s.isEmpty else { return nil }
        var unit = defaultUnit
        for (suffix, u) in [("inches", LengthUnit.inches), ("inch", .inches), ("in", .inches), ("\"", .inches), ("″", .inches), ("cm", .centimetres), ("mm", .millimetres)] where s.hasSuffix(suffix) {
            unit = u
            s = String(s.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        let value: Double
        if let m = s.wholeMatch(of: /(\d+)(?:\s+|-)(\d+)\s*\/\s*(\d+)/) {
            guard let w = Double(m.1), let n = Double(m.2), let d = Double(m.3), d != 0 else { return nil }
            value = w + n / d
        } else if let m = s.wholeMatch(of: /(\d+)\s*\/\s*(\d+)/) {
            guard let n = Double(m.1), let d = Double(m.2), d != 0 else { return nil }
            value = n / d
        } else if s.replacingOccurrences(of: ",", with: ".").wholeMatch(of: /\d+\.?\d*|\.\d+/) != nil {
            guard let v = Double(s.replacingOccurrences(of: ",", with: ".")) else { return nil }
            value = v
        } else {
            return nil
        }
        guard value.isFinite else { return nil }
        switch unit {
        case .inches: return inToMm(value)
        case .centimetres: return value * 10
        case .millimetres: return value
        }
    }

    /// Regions that use inches for this kind of measurement.
    static let imperialRegions: Set<String> = ["US", "LR", "MM"]

    /// Default unit for a region code such as "US" or "GB" (nil → metric).
    public static func defaultUnit(region: String?) -> LengthUnit {
        guard let r = region?.uppercased() else { return .centimetres }
        return imperialRegions.contains(r) ? .inches : .centimetres
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        var (a, b) = (a, b)
        while b != 0 { (a, b) = (b, a % b) }
        return a
    }
}
