import HangPlanCore
import SwiftData
import SwiftUI

/// The art library: every piece with its real size.
struct ArtView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ArtPiece.updatedAt, order: .reverse) private var pieces: [ArtPiece]
    @AppStorage(AppSettings.unitsKey) private var unitsRaw: String = AppSettings.defaultUnit.rawValue
    @State private var query = ""
    @State private var statusFilter: PieceStatus?
    @State private var adding = false
    @State private var pendingDelete: ArtPiece?

    private var units: LengthUnit { LengthUnit(rawValue: unitsRaw) ?? AppSettings.defaultUnit }

    private var shown: [ArtPiece] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return pieces.filter { p in
            (statusFilter == nil || p.status == statusFilter)
                && (q.isEmpty || p.name.lowercased().contains(q) || p.tags.contains { $0.lowercased().contains(q) })
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if pieces.isEmpty {
                    ContentUnavailableView {
                        Label("No Art Yet", systemImage: "photo.on.rectangle.angled")
                    } description: {
                        Text("Add each piece with its outer size, including the frame. Soon you’ll be able to photograph several at once.")
                    } actions: {
                        Button("Add by Hand", systemImage: "plus") { adding = true }
                            .buttonStyle(.glassProminent)
                    }
                    .accessibilityIdentifier("art.empty")
                } else if shown.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 20) {
                            ForEach(shown) { piece in
                                NavigationLink(value: piece) {
                                    ArtTile(piece: piece, units: units)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Duplicate", systemImage: "plus.square.on.square") { duplicate(piece) }
                                    Menu("Status", systemImage: "tag") {
                                        ForEach(PieceStatus.allCases) { s in
                                            Button(s.label, systemImage: s.symbol) { piece.status = s; piece.updatedAt = .now }
                                        }
                                    }
                                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = piece }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Art")
            .navigationDestination(for: ArtPiece.self) { PieceForm(piece: $0) }
            .searchable(text: $query, prompt: "Search name or tag")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Status", selection: $statusFilter) {
                            Text("All").tag(PieceStatus?.none)
                            ForEach(PieceStatus.allCases) { Label($0.label, systemImage: $0.symbol).tag(PieceStatus?.some($0)) }
                        }
                    } label: {
                        Label("Filter", systemImage: statusFilter == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Add by Hand", systemImage: "square.and.pencil") { adding = true }
                        Button("Scan Art", systemImage: "camera.viewfinder") {}
                            .disabled(true)
                    } label: {
                        Label("Add Art", systemImage: "plus")
                    }
                    .accessibilityIdentifier("art.add")
                }
            }
            .sheet(isPresented: $adding) {
                NavigationStack { PieceForm(piece: nil) }
            }
            .confirmationDialog("Delete “\(pendingDelete?.name ?? "")”?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let p = pendingDelete { delete(p) }
                }
            } message: {
                Text("This can’t be undone.")
            }
        }
    }

    private func duplicate(_ p: ArtPiece) {
        let names = pieces.map(\.name)
        let copy = ArtPiece(name: "\(p.name) (copy)", widthMm: p.widthMm, heightMm: p.heightMm)
        copy.imageFile = ImageStore.duplicate(p.imageFile)
        copy.hangTypeRaw = p.hangTypeRaw
        copy.hangDropMm = p.hangDropMm
        copy.hangInsetMm = p.hangInsetMm
        copy.statusRaw = p.statusRaw
        copy.tags = p.tags
        copy.notes = p.notes
        if names.contains(copy.name) { copy.name = Naming.nextPieceNames(existing: names, count: 1)[0] }
        context.insert(copy)
    }

    private func delete(_ p: ArtPiece) {
        ImageStore.delete(p.imageFile)
        context.delete(p)
        pendingDelete = nil
    }
}

private struct ArtTile: View {
    let piece: ArtPiece
    let units: LengthUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PieceThumb(imageFile: piece.imageFile, aspect: piece.aspect, label: piece.name)
                .frame(maxWidth: .infinity, minHeight: 130, maxHeight: 130)
                .padding(10)
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
            Text(piece.name).font(.headline).lineLimit(1)
            Text("\(Units.format(piece.widthMm, units)) × \(Units.format(piece.heightMm, units))")
                .font(.subheadline).foregroundStyle(.secondary)
            Label(piece.status.label, systemImage: piece.status.symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("piece.\(piece.name)")
    }
}

#Preview {
    ArtView().modelContainer(for: ArtPiece.self, inMemory: true)
}
