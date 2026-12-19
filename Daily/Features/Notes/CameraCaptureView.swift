import AVFoundation
import SwiftUI
import UIKit

/// Result of checking hardware camera availability and user permission before presenting the camera.
enum CameraAccessResult: Equatable, Sendable {
    case authorized
    case unavailable
    case denied
}

/// Checks camera hardware availability and requests `AVCaptureDevice` authorization on-device.
enum CameraAuthorizationService {
    @MainActor
    static func requestAccessIfNeeded() async -> CameraAccessResult {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            return .unavailable
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .authorized
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            return granted ? .authorized : .denied
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }
}

/// Native iOS camera sheet wrapping `UIImagePickerController` (`.camera`) for on-device photo capture.
/// Returns compressed image bytes directly in-memory so nothing is written to the public Camera Roll or cloud.
struct CameraCaptureView: UIViewControllerRepresentable {
    let onCaptureData: (Data) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCaptureData: onCaptureData, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = ["public.image"]
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let onCaptureData: (Data) -> Void
        private let onCancel: () -> Void

        init(onCaptureData: @escaping (Data) -> Void, onCancel: @escaping () -> Void) {
            self.onCaptureData = onCaptureData
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            guard let image = (info[.originalImage] as? UIImage),
                  let data = image.jpegData(compressionQuality: 0.92) else {
                onCancel()
                return
            }
            onCaptureData(data)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}
