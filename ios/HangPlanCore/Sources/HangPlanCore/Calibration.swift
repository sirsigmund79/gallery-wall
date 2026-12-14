import Foundation

// Scale calibration from user measurements (spec §5.3–5.5). Port of src/geometry/calibration.ts.

public enum CalibrationQuality: String, Codable, Sendable { case good, check, poor }

public struct LengthMeasurement: Equatable, Sendable, Codable {
    public var p: Pt, q: Pt
    public var lengthMm: Mm
    public init(p: Pt, q: Pt, lengthMm: Mm) { self.p = p; self.q = q; self.lengthMm = lengthMm }
}

public enum MeasureAxis: Sendable { case h, v, diag }

public struct AxisScales: Equatable, Sendable, Codable {
    public var sx: Double, sy: Double
    public init(sx: Double, sy: Double) { self.sx = sx; self.sy = sy }
}

public struct CalibrationFit: Equatable, Sendable {
    public var pxPerMm: Double
    public var anisotropy: AxisScales?
    public var spreadPct: Double
    public var quality: CalibrationQuality
    public var advice: String?

    public init(pxPerMm: Double, anisotropy: AxisScales? = nil, spreadPct: Double, quality: CalibrationQuality, advice: String? = nil) {
        self.pxPerMm = pxPerMm; self.anisotropy = anisotropy; self.spreadPct = spreadPct; self.quality = quality; self.advice = advice
    }
}

public enum Calibration {
    public static let spreadGoodPct = 1.5
    public static let spreadCheckPct = 3.5
    public static let axisToleranceDeg = 20.0
    public static let maxAnisotropyPct = 10.0

    public static func axis(of m: LengthMeasurement) -> MeasureAxis {
        let deg = atan2(abs(m.q.y - m.p.y), abs(m.q.x - m.p.x)) * 180 / .pi
        if deg <= axisToleranceDeg { return .h }
        if deg >= 90 - axisToleranceDeg { return .v }
        return .diag
    }

    public static func impliedScale(_ m: LengthMeasurement) -> Double { dist(m.p, m.q) / m.lengthMm }

    public static func spreadPct(_ scales: [Double]) -> Double {
        guard scales.count >= 2 else { return 0 }
        return (scales.max()! - scales.min()!) / median(scales) * 100
    }

    public static func quality(spread pct: Double) -> CalibrationQuality {
        pct <= spreadGoodPct ? .good : pct <= spreadCheckPct ? .check : .poor
    }

    public static func segmentMm(_ p: Pt, _ q: Pt, sx: Double, sy: Double) -> Mm {
        hypot((q.x - p.x) / sx, (q.y - p.y) / sy)
    }

    /// Fit a calibration to one or more measurements (see the TS original for the rules).
    public static func fit(_ ms: [LengthMeasurement], guided: Bool) -> CalibrationFit? {
        let valid = ms.filter { $0.lengthMm > 0 && dist($0.p, $0.q) > 0 }
        guard !valid.isEmpty else { return nil }
        let scales = valid.map(impliedScale)
        let iso = median(scales)

        if valid.count == 1 {
            return guided
                ? CalibrationFit(pxPerMm: iso, spreadPct: 0, quality: .good)
                : CalibrationFit(pxPerMm: iso, spreadPct: 0, quality: .check, advice: "Add a second measurement on the other axis to verify.")
        }
        let isoSpread = spreadPct(scales)
        if isoSpread <= spreadGoodPct { return CalibrationFit(pxPerMm: iso, spreadPct: isoSpread, quality: .good) }

        let h = valid.filter { axis(of: $0) == .h }.map(impliedScale)
        let v = valid.filter { axis(of: $0) == .v }.map(impliedScale)
        if h.isEmpty || v.isEmpty {
            let q = quality(spread: isoSpread)
            return CalibrationFit(
                pxPerMm: iso, spreadPct: isoSpread, quality: q,
                advice: q == .poor
                    ? "Measurements disagree a lot. Was the photo taken at an angle? Try a straighter photo."
                    : "Add a measurement on the other axis (one across, one up-down) to correct for angle.")
        }
        let sx = median(h), sy = median(v)
        let residual = spreadPct(valid.map { segmentMm($0.p, $0.q, sx: sx, sy: sy) / $0.lengthMm })
        let anisoPct = abs(sx - sy) / min(sx, sy) * 100
        let aniso = AxisScales(sx: sx, sy: sy)
        if anisoPct > maxAnisotropyPct {
            return CalibrationFit(pxPerMm: sx, anisotropy: aniso, spreadPct: residual, quality: .poor,
                                  advice: "The photo looks strongly angled. Retake it facing the wall straight on.")
        }
        if valid.count <= 2 {
            return CalibrationFit(pxPerMm: sx, anisotropy: aniso, spreadPct: residual, quality: .check,
                                  advice: "Corrected for angle. Add a third measurement to confirm.")
        }
        return CalibrationFit(pxPerMm: sx, anisotropy: aniso, spreadPct: residual, quality: quality(spread: residual))
    }

    public static func axisScales(pxPerMm: Double, anisotropy: AxisScales?) -> AxisScales {
        anisotropy ?? AxisScales(sx: pxPerMm, sy: pxPerMm)
    }

    /// Rough ± figure to show next to a calibrated size.
    public static func accuracyPct(spreadPct: Double) -> Double { max(spreadGoodPct, (spreadPct * 10).rounded() / 10) }
}

