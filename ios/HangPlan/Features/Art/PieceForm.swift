import HangPlanCore
import PhotosUI
import SwiftData
import SwiftUI

/// Add (in a sheet) or edit (pushed) a piece. Changes are kept in a draft until Save.
struct PieceForm: View {
    let piece: ArtPiece?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var all: [ArtPiece]
    @AppStorage(AppSettings.unitsKey) private var unitsRaw: String = AppSettings.defaultUnit.rawValue

    @State private var name = ""
    @State private var widthMm: Double?
    @State private var heightMm: Double?
    @State private var hangType: HangType = .wire
    @State private var dropMm: Double? = Hanging.defaultWireDropMm
    @State private var insetMm: Double? = Hanging.defaultDringInsetMm
    @State private var status: PieceStatus = .owned
    @State private var tags = ""
    @State private var notes = ""
    @State private var imageFile: String?
    @State private var newImages: [String] = []
    @State private var photo: PhotosPickerItem?
    @State private var loaded = false
    @State private var confirmDelete = false

    private var units: LengthUnit { LengthUnit(rawValue: unitsRaw) ?? AppSettings.defaultUnit }
    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (widthMm ?? 0) > 0 && (heightMm ?? 0) > 0
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
                    .accessibilityIdentifier("piece.name")
            }
            Section {
                LengthField(title: "Width", valueMm: $widthMm, unit: units)
                LengthField(title: "Height", valueMm: $heightMm, unit: units)
            } header: {
                Text("Size")
            } footer: {
                Text("Outer size including the frame: the space it takes on the wall.")
            }
            Section("Photo") {
                HStack(spacing: 16) {
                    PieceThumb(imageFile: imageFile, aspect: (widthMm ?? 1) / max(heightMm ?? 1, 1), label: name.isEmpty ? "No photo" : name)
                        .frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 8) {
                        PhotosPicker(selection: $photo, matching: .images) {
                            Label(imageFile == nil ? "Add Photo" : "Replace Photo", systemImage: "photo.badge.plus")
                        }
                        if imageFile != nil {
                            Button("Remove Photo", systemImage: "trash", role: .destructive) { imageFile = nil }
                        }
                    }
                }
            }
            Section {
                Picker("Hanger", selection: $hangType) {
                    ForEach(HangType.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                LengthField(title: hangType == .wire ? "Top to taut wire" : hangType == .dring2 ? "Top to D-rings" : "Top to hanger", valueMm: $dropMm, unit: units)
                if hangType == .dring2 {
                    LengthField(title: "Side to each D-ring", valueMm: $insetMm, unit: units)
                }
            } header: {
                Text("How It Hangs")
            } footer: {
                if hangType == .wire { Text("Pull the wire up as if it were on a nail, then measure down from the top edge to the wire.") }
            }
            Section {
                Picker("Status", selection: $status) {
                    ForEach(PieceStatus.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                TextField("Tags (comma separated)", text: $tags)
                TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...6)
            }
            if let piece {
                Section {
                    LabeledContent("Size source", value: piece.measuredBy == "manual" ? "Typed by you" : "Measured from a photo")
                }
                Section {
                    Button("Delete Piece", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle(piece == nil ? "Add Art" : "Edit Art")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if piece == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { cancel() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark") { save() }
                    .disabled(!valid)
                    .accessibilityIdentifier("piece.save")
            }
        }
        .onChange(of: hangType) { _, t in
            let d = Hanging.defaultParams(t)
            dropMm = d.dropMm
            if t == .dring2 { insetMm = d.insetMm }
        }
        .onChange(of: photo) { _, item in Task { await loadPhoto(item) } }
        .confirmationDialog("Delete this piece?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deletePiece() }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let p = piece {
            name = p.name
            widthMm = p.widthMm
            heightMm = p.heightMm
            hangType = p.hangType
            dropMm = p.hangDropMm
            insetMm = p.hangInsetMm
            status = p.status
            tags = p.tags.joined(separator: ", ")
            notes = p.notes
            imageFile = p.imageFile
        } else {
            name = Naming.nextPieceNames(existing: all.map(\.name), count: 1)[0]
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self), let file = try? ImageStore.save(data, maxPixel: 1600) else { return }
        newImages.append(file)
        imageFile = file
    }

    private func save() {
        guard valid, let w = widthMm, let h = heightMm else { return }
        let p = piece ?? ArtPiece(name: name, widthMm: w, heightMm: h)
        if piece != nil, p.widthMm != w || p.heightMm != h { p.measuredBy = "manual" }
        let oldImage = p.imageFile
        p.name = name.trimmingCharacters(in: .whitespaces)
        p.widthMm = w
        p.heightMm = h
        p.hangType = hangType
        p.hangDropMm = dropMm ?? Hanging.defaultParams(hangType).dropMm
        p.hangInsetMm = hangType == .dring2 ? (insetMm ?? Hanging.defaultDringInsetMm) : 0
        p.status = status
        p.tags = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        p.notes = notes
        p.imageFile = imageFile
        p.updatedAt = .now
        if piece == nil { context.insert(p) }
        // Drop images replaced or abandoned during this edit.
        let candidates: [String?] = newImages.map { Optional($0) } + [oldImage]
        for f in candidates where f != nil && f != imageFile { ImageStore.delete(f) }
        dismiss()
    }

    private func cancel() {
        newImages.forEach { ImageStore.delete($0) }
        dismiss()
    }

    private func deletePiece() {
        guard let p = piece else { return }
        ImageStore.delete(p.imageFile)
        newImages.forEach { ImageStore.delete($0) }
        context.delete(p)
        dismiss()
    }
}
