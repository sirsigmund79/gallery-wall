import SwiftUI

/// A piece's photo at its true proportions, or a neutral labelled frame when it has none.
struct PieceThumb: View {
    let imageFile: String?
    let aspect: Double
    let label: String
    var maxPixel: Int = 400

    var body: some View {
        Group {
            if let file = imageFile, let img = ImageStore.thumbnail(file, maxPixel: maxPixel) {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(aspect, contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(.secondarySystemFill))
                    .overlay {
                        RoundedRectangle(cornerRadius: 2).strokeBorder(Color(.separator), lineWidth: 2)
                    }
                    .overlay {
                        Text(label).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(4)
                    }
                    .aspectRatio(aspect, contentMode: .fit)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        .accessibilityHidden(true)
    }
}
