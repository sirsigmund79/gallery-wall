import Testing
@testable import HangPlanCore

// Ported from src/features/art/naming.test.ts.
struct NamingTests {
    @Test func names() {
        #expect(Naming.nextPieceNames(existing: [], count: 2) == ["Piece 1", "Piece 2"])
        #expect(Naming.nextPieceNames(existing: ["Piece 1", "Piece 2"], count: 2) == ["Piece 3", "Piece 4"])
        #expect(Naming.nextPieceNames(existing: ["Beach print", "Map"], count: 1) == ["Piece 3"])
        #expect(Naming.nextPieceNames(existing: ["Piece 7"], count: 1) == ["Piece 8"])
        #expect(Naming.nextPieceNames(existing: ["Piece 1", "x", "Piece 4"], count: 2) == ["Piece 5", "Piece 6"])
        #expect(Naming.nextWallName(existing: []) == "Wall 1")
        #expect(Naming.nextWallName(existing: ["Living room", "Wall 4"]) == "Wall 5")
    }
}
