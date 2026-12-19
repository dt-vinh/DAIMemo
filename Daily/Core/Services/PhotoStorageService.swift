import Foundation
import UIKit

/// Processed, privacy-sanitized JPEG binary payload (full image + thumbnail) ready for SwiftData storage.
struct ProcessedPhotoPayload: Equatable, Sendable {
    let jpegData: Data
    let thumbnailData: Data
    let pixelWidth: Int
    let pixelHeight: Int
}

/// Abstraction over on-device image normalization & compression so repositories and unit tests stay deterministic.
protocol PhotoProcessingProtocol: Sendable {
    func process(rawImageData: Data) throws -> ProcessedPhotoPayload
}

/// Normalizes orientation, downscales large photos, generates a compact thumbnail, and re-encodes to JPEG
/// so EXIF/GPS metadata is stripped before persisting binary data into SwiftData (NFR-01, NFR-02).
enum PhotoProcessor {
    static let maxLongEdgePixels: CGFloat = 1600
    static let maxThumbnailEdgePixels: CGFloat = 320
    static let jpegCompressionQuality: CGFloat = 0.82
    static let thumbnailCompressionQuality: CGFloat = 0.72

    static func process(_ rawData: Data) throws -> ProcessedPhotoPayload {
        guard !rawData.isEmpty, let image = UIImage(data: rawData) else {
            throw DailyError.photoProcessingFailed
        }

        let sourcePixelWidth = image.size.width * image.scale
        let sourcePixelHeight = image.size.height * image.scale
        guard sourcePixelWidth > 0, sourcePixelHeight > 0 else {
            throw DailyError.photoProcessingFailed
        }

        let fullSize = scaledSize(
            width: sourcePixelWidth,
            height: sourcePixelHeight,
            maxLongEdge: maxLongEdgePixels
        )
        let fullImage = render(image: image, to: fullSize)
        guard let jpegData = fullImage.jpegData(compressionQuality: jpegCompressionQuality) else {
            throw DailyError.photoProcessingFailed
        }

        let thumbSize = scaledSize(
            width: CGFloat(fullSize.width),
            height: CGFloat(fullSize.height),
            maxLongEdge: maxThumbnailEdgePixels
        )
        let thumbImage = render(image: fullImage, to: thumbSize)
        let thumbnailData = thumbImage.jpegData(compressionQuality: thumbnailCompressionQuality) ?? jpegData

        return ProcessedPhotoPayload(
            jpegData: jpegData,
            thumbnailData: thumbnailData,
            pixelWidth: Int(fullSize.width),
            pixelHeight: Int(fullSize.height)
        )
    }

    private static func scaledSize(width: CGFloat, height: CGFloat, maxLongEdge: CGFloat) -> CGSize {
        let longestEdge = max(width, height)
        let scaleFactor = longestEdge > maxLongEdge ? (maxLongEdge / longestEdge) : 1.0
        let targetWidth = max(1, Int((width * scaleFactor).rounded()))
        let targetHeight = max(1, Int((height * scaleFactor).rounded()))
        return CGSize(width: targetWidth, height: targetHeight)
    }

    private static func render(image: UIImage, to targetSize: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

/// Default on-device image processor producing SwiftData-ready JPEG binary payloads.
struct OnDevicePhotoProcessor: PhotoProcessingProtocol {
    init() {}

    func process(rawImageData: Data) throws -> ProcessedPhotoPayload {
        try PhotoProcessor.process(rawImageData)
    }
}
