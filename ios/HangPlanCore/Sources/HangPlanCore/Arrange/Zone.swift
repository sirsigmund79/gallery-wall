import Foundation

// Where on the wall a group of art should go.
public enum ArtZone {
    public static let sideMarginMm = Units.inToMm(6)
    public static let floorMarginMm = Units.inToMm(8)
    public static let eyeLevelMm = Units.inToMm(57)
    public static let targetWidthFrac = 0.66
    public static let targetAspect = 1.4
    /// Art sits this far above a TV or furniture.
    public static let anchorGapMm = Units.inToMm(8)
    public static let panelMarginMm = Units.inToMm(3)
    public static let panelWidthFrac = 0.8
    /// Group width relative to the anchor: a TV is visually heavy (≈ its width or a bit more); over furniture ≈ ¾.
    public static func anchorWidthFrac(_ k: KeepOutKind) -> Double { k == .tv ? 1.1 : 0.75 }

    /// Clear stretches (left → right) between keep-outs reaching into [bandTop, bandBottom].
    public static func freeSpans(_ x0: Mm, _ x1: Mm, bandTop: Mm, bandBottom: Mm, keepOut: [Rect], margin: Mm = sideMarginMm) -> [(Mm, Mm)] {
        let blocks = keepOut
            .filter { $0.y < bandBottom && $0.bottom > bandTop }
            .map { (max(x0, $0.x - margin), min(x1, $0.right + margin)) }
            .filter { $0.1 > $0.0 }
            .sorted { $0.0 < $1.0 }
        var out: [(Mm, Mm)] = []
        var cur = x0
        for (a, b) in blocks + [(x1, x1)] {
            if a > cur { out.append((cur, a)) }
            cur = max(cur, b)
        }
        return out
    }

    public static func widestFreeSpan(_ x0: Mm, _ x1: Mm, bandTop: Mm, bandBottom: Mm, keepOut: [Rect]) -> (Mm, Mm) {
        freeSpans(x0, x1, bandTop: bandTop, bandBottom: bandBottom, keepOut: keepOut).reduce((x0, x0)) { $1.1 - $1.0 > $0.1 - $0.0 ? $1 : $0 }
    }

    public static func zone(for wall: WallSpec) -> Zone {
        let b = wall.bounds
        let margin = wall.hangArea ? panelMarginMm : sideMarginMm
        let rects = wall.keepOut.map(\.rect)
        let top = max(b.y, wall.ceilingY ?? -.infinity) + margin
        var bottom: Mm = {
            if let f = wall.floorY, f - floorMarginMm < b.bottom - margin { return f - floorMarginMm }
            return b.bottom - margin
        }()
        let left = b.x + margin, right = b.right - margin
        let wallCx = (left + right) / 2
        let width = right - left

        // Anchors (TV, furniture) below the art: centre on the main one, bottom 8 in above it.
        let anchors = wall.keepOut.filter { $0.kind.isAnchor && $0.rect.x < right && $0.rect.right > left && $0.rect.y > top + 100 }
        let weight = { (k: KeepOut) in k.rect.w * k.rect.h * (1 - abs(k.rect.cx - wallCx) / width) }
        let main = anchors.max { weight($0) < weight($1) }
        if let main { bottom = min(bottom, main.rect.y - anchorGapMm) }
        let usable = Rect(x: left, y: top, w: max(0, width), h: max(0, bottom - top))

        if let main {
            let ax = main.rect.cx
            let spans = freeSpans(left, right, bandTop: top, bandBottom: bottom, keepOut: wall.keepOut.filter { $0 != main }.map(\.rect))
            let span = spans.first { $0.0 <= ax && ax <= $0.1 } ?? spans.reduce((left, left)) { $1.1 - $1.0 > $0.1 - $0.0 ? $1 : $0 }
            let spanW = max(0, span.1 - span.0)
            let targetWidth = max(min(main.rect.w * anchorWidthFrac(main.kind), spanW * 0.95), min(spanW, main.rect.w) * 0.5)
            let tx = min(span.1 - targetWidth / 2, max(span.0 + targetWidth / 2, ax))
            return Zone(usable: usable, target: Pt(tx, bottom), targetWidth: targetWidth, targetHeight: min(usable.h, targetWidth / targetAspect), keepOut: rects, align: .bottom)
        }

        // Otherwise: eye level, on the widest clear stretch.
        let eye = wall.floorY.map { $0 - eyeLevelMm } ?? (top + bottom) / 2
        let (s0, s1) = widestFreeSpan(left, right, bandTop: eye - usable.h * 0.25, bandBottom: eye + usable.h * 0.25, keepOut: rects)
        let span = s1 - s0 > 0 ? s1 - s0 : usable.w
        let targetWidth = span * (wall.hangArea ? panelWidthFrac : targetWidthFrac)
        let targetHeight = min(usable.h * (wall.hangArea ? 0.9 : 0.8), targetWidth / targetAspect)
        let cx = s1 - s0 > 0 ? (s0 + s1) / 2 : wallCx
        let half = min(targetHeight, usable.h) / 2
        let cy = min(bottom - half, max(top + half, eye))
        return Zone(usable: usable, target: Pt(cx, cy), targetWidth: targetWidth, targetHeight: targetHeight, keepOut: rects, align: .centre)
    }
}
