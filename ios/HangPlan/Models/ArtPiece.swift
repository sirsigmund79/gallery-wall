import Foundation
import HangPlanCore
import SwiftData

/// A piece of art in the library (spec §4 ArtPiece). Sizes are the OUTER size incl. frame, in mm.
@Model
final class ArtPiece {
    var id: UUID = UUID()
    var name: String = ""
    var widthMm: Double = 0
    var heightMm: Double = 0
    /// File name in the image store (nil → neutral labelled rectangle).
    var imageFile: String?
    var hangTypeRaw: String = HangType.wire.rawValue
    var hangDropMm: Double = Hanging.defaultWireDropMm
    var hangInsetMm: Double = 0
    var statusRaw: String = PieceStatus.owned.rawValue
    var tags: [String] = []
    var notes: String = ""
    /// "manual" (typed) or "photo" (measured from a photo / AR).
    var measuredBy: String = "manual"
    var confidenceRaw: String?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(name: String, widthMm: Double, heightMm: Double) {
        self.name = name
        self.widthMm = widthMm
        self.heightMm = heightMm
    }

    var status: PieceStatus {
        get { PieceStatus(rawValue: statusRaw) ?? .owned }
        set { statusRaw = newValue.rawValue }
    }

    var hangType: HangType {
        get { HangType(rawValue: hangTypeRaw) ?? .wire }
        set { hangTypeRaw = newValue.rawValue }
    }

    /// Hooks for the hang guide, from the stored parameters.
    var hangSpec: HangSpec {
        Hanging.spec(hangType, widthMm: widthMm, HangParams(dropMm: hangDropMm, insetMm: hangInsetMm))
    }

    var aspect: Double { heightMm > 0 ? widthMm / heightMm : 1 }
}

enum PieceStatus: String, CaseIterable, Identifiable, Codable {
    case idea, owned, planned, hung, storage
    var id: String { rawValue }
    var label: String {
        switch self {
        case .idea: "Idea"
        case .owned: "Owned"
        case .planned: "Planned"
        case .hung: "Hung"
        case .storage: "In Storage"
        }
    }
    var symbol: String {
        switch self {
        case .idea: "lightbulb"
        case .owned: "checkmark.circle"
        case .planned: "calendar"
        case .hung: "photo.artframe"
        case .storage: "archivebox"
        }
    }
}
