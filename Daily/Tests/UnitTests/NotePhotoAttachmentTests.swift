import Foundation
import SwiftData
import UIKit
import XCTest
@testable import Daily

private final class StubPhotoProcessor: PhotoProcessingProtocol, @unchecked Sendable {
    var shouldFailProcessing: Bool = false

    func process(rawImageData: Data) throws -> ProcessedPhotoPayload {
        if shouldFailProcessing || rawImageData.isEmpty {
            throw DailyError.photoProcessingFailed
        }
        let thumbData = Data(rawImageData.prefix(2))
        return ProcessedPhotoPayload(
            jpegData: rawImageData,
            thumbnailData: thumbData,
            pixelWidth: 800,
            pixelHeight: 600
        )
    }
}

@MainActor
final class NotePhotoAttachmentTests: XCTestCase {
    private var container: ModelContainer!
    private var modelContext: ModelContext!
    private var processor: StubPhotoProcessor!
    private var repository: SwiftDataDailyRepository!
    private var clock: MockClock!

    override func setUpWithError() throws {
        let schema = Schema([
            DailyRecord.self,
            NoteDraft.self,
            NotePhotoAttachment.self,
            UserSettings.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, configurations: [config])
        modelContext = ModelContext(container)
        processor = StubPhotoProcessor()
        repository = SwiftDataDailyRepository(
            modelContext: modelContext,
            photoProcessor: processor
        )
        clock = MockClock(year: 2026, month: 12, day: 19, hour: 9, minute: 30)
        _ = try repository.loadOrInitializeSettings(clock: clock)
    }

    override func tearDownWithError() throws {
        repository = nil
        processor = nil
        modelContext = nil
        container = nil
        clock = nil
    }

    private func persistedAttachmentCount() throws -> Int {
        try modelContext.fetch(FetchDescriptor<NotePhotoAttachment>()).count
    }

    func testSwiftDataBinaryStoragePersistsImageAndThumbnailDataAndEnforcesMaxFour() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])
        for index in 0..<NoteConstraints.maxPhotosPerDay {
            let updated = try repository.addPhotoAttachment(
                for: "2026-12-19",
                imageData: sampleData,
                clock: clock
            )
            XCTAssertEqual(updated.photos.count, index + 1)
            XCTAssertEqual(updated.photos.last?.sortOrder, index)
            XCTAssertEqual(updated.photos.last?.imageData, sampleData)
            XCTAssertEqual(updated.photos.last?.thumbnailData, Data([0xFF, 0xD8]))
            XCTAssertEqual(updated.photos.last?.byteSize, sampleData.count)
        }

        XCTAssertEqual(try persistedAttachmentCount(), NoteConstraints.maxPhotosPerDay)

        // 5th attachment is rejected without modifying SwiftData store
        XCTAssertThrowsError(
            try repository.addPhotoAttachment(
                for: "2026-12-19",
                imageData: sampleData,
                clock: clock
            )
        ) { error in
            XCTAssertEqual(error as? DailyError, .photoLimitExceeded(max: NoteConstraints.maxPhotosPerDay))
        }
        XCTAssertEqual(try persistedAttachmentCount(), NoteConstraints.maxPhotosPerDay)
    }

    func testFutureDatePhotoAttachmentRejected() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0])
        XCTAssertThrowsError(
            try repository.addPhotoAttachment(
                for: "2026-12-20",
                imageData: sampleData,
                clock: clock
            )
        ) { error in
            XCTAssertEqual(error as? DailyError, .futureDateNotAllowed)
        }
        XCTAssertEqual(try persistedAttachmentCount(), 0)
    }

    func testPastDatePhotoAttachmentAllowedWithoutChangingCheckIn() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0])
        let updated = try repository.addPhotoAttachment(
            for: "2026-12-15",
            imageData: sampleData,
            clock: clock
        )
        XCTAssertFalse(updated.isCheckedIn)
        XCTAssertEqual(updated.photos.count, 1)
        XCTAssertEqual(updated.photos.first?.dateKey, "2026-12-15")
        XCTAssertEqual(updated.photos.first?.imageData, sampleData)
    }

    func testCommitFailureRollsBackSwiftDataBinaryStorageAtomically() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0])
        repository.shouldSimulateCommitFailure = true

        XCTAssertThrowsError(
            try repository.addPhotoAttachment(
                for: "2026-12-19",
                imageData: sampleData,
                clock: clock
            )
        ) { error in
            XCTAssertEqual(error as? DailyError, .persistenceFailed)
        }

        repository.shouldSimulateCommitFailure = false
        let snap = try repository.snapshot(for: "2026-12-19")
        XCTAssertTrue(snap.photos.isEmpty)
        XCTAssertEqual(try persistedAttachmentCount(), 0)
    }

    func testDeleteNoteRemovesSwiftDataBinaryPhotosWhilePreservingCheckIn() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0])
        _ = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        _ = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Morning Walk",
            content: "Sunny sky",
            clock: clock
        )
        _ = try repository.addPhotoAttachment(for: "2026-12-19", imageData: sampleData, clock: clock)
        _ = try repository.addPhotoAttachment(for: "2026-12-19", imageData: sampleData, clock: clock)
        XCTAssertEqual(try persistedAttachmentCount(), 2)

        let afterDelete = try repository.deleteNoteAndDraft(for: "2026-12-19")
        XCTAssertTrue(afterDelete.isCheckedIn)
        XCTAssertFalse(afterDelete.hasCommittedNote)
        XCTAssertTrue(afterDelete.photos.isEmpty)
        XCTAssertEqual(try persistedAttachmentCount(), 0)
    }

    func testCancelCheckInPreservesAttachedBinaryPhotos() throws {
        let sampleData = Data([0xFF, 0xD8, 0xFF, 0xE0])
        _ = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        _ = try repository.addPhotoAttachment(for: "2026-12-19", imageData: sampleData, clock: clock)

        let afterCancel = try repository.cancelCheckIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertFalse(afterCancel.isCheckedIn)
        XCTAssertEqual(afterCancel.photos.count, 1)
        XCTAssertEqual(afterCancel.photos.first?.imageData, sampleData)
        XCTAssertEqual(try persistedAttachmentCount(), 1)
    }

    func testRemoveSinglePhotoDeletesOnlyThatSwiftDataAttachment() throws {
        let firstBytes = Data([0xFF, 0xD8, 0x01])
        let secondBytes = Data([0xFF, 0xD8, 0x02])
        let firstSnap = try repository.addPhotoAttachment(for: "2026-12-19", imageData: firstBytes, clock: clock)
        let secondSnap = try repository.addPhotoAttachment(for: "2026-12-19", imageData: secondBytes, clock: clock)
        let firstID = try XCTUnwrap(firstSnap.photos.first?.id)
        let secondID = try XCTUnwrap(secondSnap.photos.last?.id)

        let remaining = try repository.removePhotoAttachment(id: firstID, dateKey: "2026-12-19")
        XCTAssertEqual(remaining.photos.map(\.id), [secondID])
        XCTAssertEqual(remaining.photos.first?.imageData, secondBytes)
        XCTAssertEqual(try persistedAttachmentCount(), 1)
    }

    func testOnDevicePhotoProcessorDownscalesFullImageAndCreatesCompactThumbnail() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1200), format: format)
        let image = renderer.image { ctx in
            UIColor.systemGreen.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2400, height: 1200))
        }
        let rawData = try XCTUnwrap(image.pngData())

        let payload = try OnDevicePhotoProcessor().process(rawImageData: rawData)
        XCTAssertEqual(payload.pixelWidth, 1600)
        XCTAssertEqual(payload.pixelHeight, 800)
        XCTAssertFalse(payload.jpegData.isEmpty)
        XCTAssertFalse(payload.thumbnailData.isEmpty)
        XCTAssertLessThanOrEqual(payload.thumbnailData.count, payload.jpegData.count)

        let decodedThumb = try XCTUnwrap(UIImage(data: payload.thumbnailData))
        XCTAssertLessThanOrEqual(max(decodedThumb.size.width, decodedThumb.size.height), 320.5)
    }
}
