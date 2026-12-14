import Foundation

/// Default names for new pieces: "Piece N", numbered across the whole library so separate scans
/// never produce duplicates. Port of src/features/art/naming.ts.
public enum Naming {
    /// `count` names continuing after max(library size, highest "Piece N"), skipping taken names.
    public static func nextPieceNames(existing: [String], count: Int) -> [String] {
        let taken = Set(existing)
        var n = existing.count
        for name in existing {
            if let m = name.wholeMatch(of: /Piece (\d+)/), let v = Int(m.1) { n = max(n, v) }
        }
        var out: [String] = []
        while out.count < count {
            n += 1
            let name = "Piece \(n)"
            if !taken.contains(name) { out.append(name) }
        }
        return out
    }

    /// "Wall N" for the next wall.
    public static func nextWallName(existing: [String]) -> String {
        var n = existing.count
        for name in existing {
            if let m = name.wholeMatch(of: /Wall (\d+)/), let v = Int(m.1) { n = max(n, v) }
        }
        while true {
            n += 1
            if !existing.contains("Wall \(n)") { return "Wall \(n)" }
        }
    }
}
