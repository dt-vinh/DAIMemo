import PhotosUI
import SwiftUI
import UIKit

/// Quiet, distraction-free horizontal photo strip used in NoteEditorView (editable) and DailyDetailView (read-only).
/// Supports capturing new photos on-device via Camera or selecting existing photos via PhotosPicker,
/// rendering thumbnails directly from SwiftData binary storage (`@Attribute(.externalStorage)`).
struct PhotoAttachmentStripView: View {
    let photos: [NotePhotoSnapshot]
    let maxPhotos: Int
    let isEditable: Bool
    let isImporting: Bool
    let errorMessage: String?
    let localization: LocalizationService
    @Binding var pickerItems: [PhotosPickerItem]
    let onRequestCamera: (() -> Void)?
    let onTapPhoto: (NotePhotoSnapshot) -> Void
    let onRemovePhoto: ((UUID) -> Void)?

    @State private var showPhotoLibraryPicker = false

    init(
        photos: [NotePhotoSnapshot],
        maxPhotos: Int = NoteConstraints.maxPhotosPerDay,
        isEditable: Bool,
        isImporting: Bool = false,
        errorMessage: String? = nil,
        localization: LocalizationService,
        pickerItems: Binding<[PhotosPickerItem]> = .constant([]),
        onRequestCamera: (() -> Void)? = nil,
        onTapPhoto: @escaping (NotePhotoSnapshot) -> Void,
        onRemovePhoto: ((UUID) -> Void)? = nil
    ) {
        self.photos = photos
        self.maxPhotos = maxPhotos
        self.isEditable = isEditable
        self.isImporting = isImporting
        self.errorMessage = errorMessage
        self.localization = localization
        self._pickerItems = pickerItems
        self.onRequestCamera = onRequestCamera
        self.onTapPhoto = onTapPhoto
        self.onRemovePhoto = onRemovePhoto
    }

    private var remainingSlots: Int {
        max(0, maxPhotos - photos.count)
    }

    var body: some View {
        Group {
            if isEditable {
                editableBody
                    .dailyCard(padding: 14)
                    .photosPicker(
                        isPresented: $showPhotoLibraryPicker,
                        selection: $pickerItems,
                        maxSelectionCount: max(1, remainingSlots),
                        matching: .images,
                        photoLibrary: .shared()
                    )
            } else if !photos.isEmpty {
                readOnlyBody
            }
        }
    }

    private var editableBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            editableHeader

            if !photos.isEmpty || isImporting {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(photos) { photo in
                            thumbnailTile(for: photo)
                        }

                        if isImporting {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(DailyColors.surfaceElevated)
                                .frame(width: 76, height: 76)
                                .overlay {
                                    ProgressView()
                                        .tint(DailyColors.primary)
                                }
                                .accessibilityLabel(localization.string("note.photos_importing"))
                        }

                        if remainingSlots > 0 && !isImporting {
                            addPhotoMenu {
                                VStack(spacing: 4) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 18, weight: .semibold))
                                    Text("\(photos.count)/\(maxPhotos)")
                                        .font(DailyTypography.caption.monospacedDigit())
                                }
                                .foregroundStyle(DailyColors.primary)
                                .frame(width: 76, height: 76)
                                .background(DailyColors.primarySoft.opacity(0.65))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(
                                            DailyColors.primary.opacity(0.3),
                                            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                                        )
                                )
                            }
                            .accessibilityLabel(localization.string("note.photos_add"))
                            .accessibilityIdentifier("note_add_more_photos_button")
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            if let errorMessage {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(DailyColors.destructive)
                    Text(errorMessage)
                        .font(DailyTypography.caption)
                        .foregroundStyle(DailyColors.destructive)
                }
            }
        }
    }

    private var readOnlyBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "photo.on.rectangle")
                    .font(.caption)
                    .foregroundStyle(DailyColors.textSecondary)
                Text(localization.string("note.photos_count_simple", photos.count))
                    .font(DailyTypography.caption.monospacedDigit())
                    .foregroundStyle(DailyColors.textSecondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(photos) { photo in
                        thumbnailTile(for: photo)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var editableHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "photo.on.rectangle")
                    .font(.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)
                Text(
                    photos.isEmpty
                        ? localization.string("note.photos_optional")
                        : localization.string("note.photos_count", photos.count, maxPhotos)
                )
                .font(DailyTypography.footnote.monospacedDigit())
                .foregroundStyle(DailyColors.textSecondary)
            }

            Spacer()

            if remainingSlots > 0 {
                addPhotoMenu {
                    HStack(spacing: 5) {
                        Image(systemName: "camera.badge.ellipsis")
                            .font(.subheadline)
                        Text(localization.string("note.photos_add"))
                            .font(DailyTypography.subheadline.weight(.medium))
                    }
                    .foregroundStyle(DailyColors.primary)
                    .frame(minHeight: DailySpacing.minTouchTarget)
                }
                .disabled(isImporting)
                .accessibilityIdentifier("note_add_photo_button")
            }
        }
    }

    @ViewBuilder
    private func addPhotoMenu<Label: View>(@ViewBuilder label: () -> Label) -> some View {
        if let onRequestCamera {
            Menu {
                Button {
                    onRequestCamera()
                } label: {
                    SwiftUI.Label(
                        localization.string("note.photos_take_photo"),
                        systemImage: "camera"
                    )
                }
                .accessibilityIdentifier("note_take_photo_action")

                Button {
                    showPhotoLibraryPicker = true
                } label: {
                    SwiftUI.Label(
                        localization.string("note.photos_choose_library"),
                        systemImage: "photo.on.rectangle"
                    )
                }
                .accessibilityIdentifier("note_choose_library_action")
            } label: {
                label()
            }
        } else {
            Button {
                showPhotoLibraryPicker = true
            } label: {
                label()
            }
        }
    }

    private func thumbnailTile(for photo: NotePhotoSnapshot) -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                onTapPhoto(photo)
            } label: {
                BinaryPhotoThumbnailView(
                    thumbnailData: photo.thumbnailData,
                    fallbackImageData: photo.imageData
                )
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(DailyColors.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(localization.string("a11y.photo_open"))

            if isEditable, let onRemovePhoto {
                Button {
                    onRemovePhoto(photo.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color.black.opacity(0.68))
                        .frame(width: 32, height: 32, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .offset(x: 4, y: -4)
                .accessibilityLabel(localization.string("a11y.photo_remove"))
                .accessibilityIdentifier("note_remove_photo_\(photo.id.uuidString)")
            }
        }
    }
}

/// Asynchronously decodes a SwiftData binary thumbnail (with full-data fallback) off the main thread.
struct BinaryPhotoThumbnailView: View {
    let thumbnailData: Data
    let fallbackImageData: Data
    @State private var thumbnail: UIImage?

    private var cacheKey: Int {
        var hasher = Hasher()
        hasher.combine(thumbnailData.count)
        hasher.combine(fallbackImageData.count)
        return hasher.finalize()
    }

    var body: some View {
        Group {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(DailyColors.surfaceElevated)
                    .overlay {
                        Image(systemName: "photo")
                            .font(.callout)
                            .foregroundStyle(DailyColors.textSecondary.opacity(0.6))
                    }
            }
        }
        .task(id: cacheKey) {
            let sourceData = thumbnailData.isEmpty ? fallbackImageData : thumbnailData
            guard !sourceData.isEmpty else {
                thumbnail = nil
                return
            }
            let decoded: UIImage? = await Task.detached(priority: .userInitiated) {
                guard let image = UIImage(data: sourceData) else {
                    return nil
                }
                return image.preparingThumbnail(of: CGSize(width: 228, height: 228)) ?? image
            }.value
            thumbnail = decoded
        }
    }
}

/// Full-screen on-device photo viewer decoding directly from SwiftData binary `imageData`
/// with pinch-to-zoom, double-tap zoom, and optional delete.
struct PhotoLightboxView: View {
    let photo: NotePhotoSnapshot
    let localization: LocalizationService
    let onDelete: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var fullImage: UIImage?
    @State private var zoomScale: CGFloat = 1.0
    @State private var steadyZoomScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let fullImage {
                Image(uiImage: fullImage)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(zoomScale)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                let proposed = steadyZoomScale * value.magnification
                                zoomScale = min(max(proposed, 1.0), 4.0)
                            }
                            .onEnded { _ in
                                steadyZoomScale = zoomScale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if zoomScale > 1.05 {
                                zoomScale = 1.0
                                steadyZoomScale = 1.0
                            } else {
                                zoomScale = 2.2
                                steadyZoomScale = 2.2
                            }
                        }
                    }
            } else {
                ProgressView()
                    .tint(.white)
            }

            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                            .background(Color.white.opacity(0.16), in: Circle())
                    }
                    .accessibilityLabel(localization.string("note.done"))

                    Spacer()

                    if let onDelete {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: DailySpacing.minTouchTarget, height: DailySpacing.minTouchTarget)
                                .background(Color.red.opacity(0.75), in: Circle())
                        }
                        .accessibilityLabel(localization.string("a11y.photo_remove"))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                Spacer()
            }
        }
        .task(id: photo.id) {
            let binaryData = photo.imageData
            guard !binaryData.isEmpty else { return }
            let loaded: UIImage? = await Task.detached(priority: .userInitiated) {
                UIImage(data: binaryData)
            }.value
            fullImage = loaded
        }
    }
}
