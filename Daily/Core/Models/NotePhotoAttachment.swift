import Foundation
import SwiftData

/// Persisted on-device photo attached to a specific business dateKey.
/// Stores privacy-sanitized JPEG binary data and a lightweight thumbnail directly inside SwiftData
/// using `@Attribute(.externalStorage)` for transactional atomicity, automatic cleanup on delete/rollback,
/// and fast SQLite queries while remaining 100% offline on-device (NFR-01, NFR-02).
@Model
final class NotePhotoAttachment {
    @Attribute(.unique) var id: UUID
    var dateKey: String
    @Attribute(.externalStorage) var imageData: Data
    @Attribute(.externalStorage) var thumbnailData: Data
    var createdAt: Date
    var pixelWidth: Int
    var pixelHeight: Int
    var byteSize: Int
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        dateKey: String,
        imageData: Data,
        thumbnailData: Data,
        createdAt: Date = Date(),
        pixelWidth: Int,
        pixelHeight: Int,
        byteSize: Int,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.dateKey = dateKey
        self.imageData = imageData
        self.thumbnailData = thumbnailData
        self.createdAt = createdAt
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.byteSize = byteSize
        self.sortOrder = sortOrder
    }
}

/// Immutable DTO passed from repositories to SwiftUI views so UI never holds SwiftData model references directly.
struct NotePhotoSnapshot: Equatable, Identifiable, Sendable {
    let id: UUID
    let dateKey: String
    let imageData: Data
    let thumbnailData: Data
    let createdAt: Date
    let pixelWidth: Int
    let pixelHeight: Int
    let byteSize: Int
    let sortOrder: Int
}
