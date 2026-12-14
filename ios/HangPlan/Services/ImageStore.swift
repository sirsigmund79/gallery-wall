import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Photos live as JPEG files in Application Support/Images (never uploaded anywhere).
@MainActor
enum ImageStore {
    private static let thumbs = NSCache<NSString, UIImage>()

    static var directory: URL {
        let dir = URL.applicationSupportDirectory.appending(path: "Images", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Save image data (any format UIKit reads), downscaled to `maxPixel` on the long edge. Returns the file name.
    static func save(_ data: Data, maxPixel: Int = 3000) throws -> String {
        guard let image = downsample(data, maxPixel: maxPixel), let jpeg = image.jpegData(compressionQuality: 0.9) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let name = UUID().uuidString + ".jpg"
        try jpeg.write(to: directory.appending(path: name), options: .atomic)
        return name
    }

    static func image(_ file: String) -> UIImage? {
        UIImage(contentsOfFile: directory.appending(path: file).path(percentEncoded: false))
    }

    /// Small cached thumbnail for grids and lists.
    static func thumbnail(_ file: String, maxPixel: Int = 400) -> UIImage? {
        let key = "\(file)@\(maxPixel)" as NSString
        if let t = thumbs.object(forKey: key) { return t }
        guard let data = try? Data(contentsOf: directory.appending(path: file)), let t = downsample(data, maxPixel: maxPixel) else { return nil }
        thumbs.setObject(t, forKey: key)
        return t
    }

    static func delete(_ file: String?) {
        guard let file else { return }
        try? FileManager.default.removeItem(at: directory.appending(path: file))
    }

    static func duplicate(_ file: String?) -> String? {
        guard let file, let data = try? Data(contentsOf: directory.appending(path: file)) else { return nil }
        let name = UUID().uuidString + ".jpg"
        return (try? data.write(to: directory.appending(path: name))) != nil ? name : nil
    }

    /// Decode at reduced size (memory-friendly), honouring EXIF orientation.
    static func downsample(_ data: Data, maxPixel: Int) -> UIImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}
