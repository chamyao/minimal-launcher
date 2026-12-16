import LockedCameraCapture
import SwiftUI
import UIKit

@main
struct LauncherCaptureExtension: LockedCameraCaptureExtension {
    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { session in
            CaptureView(session: session)
        }
    }
}

/// iOS ends a capture extension that has no live camera view, so this shows
/// the system camera behind the button, then hands straight off to Launcher.
struct CaptureView: View {
    let session: LockedCameraCaptureSession

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            CameraView().ignoresSafeArea()
            Button("Open Launcher", action: open)
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.white)
                .padding(.vertical, 14)
                .padding(.horizontal, 28)
                .background(.black.opacity(0.6), in: Capsule())
                .padding(.bottom, 60)
        }
        .task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            open()
        }
    }

    private func open() {
        Task {
            try? await session.openApplication(for: NSUserActivity(activityType: NSUserActivityTypeLockedCameraCapture))
        }
    }
}

/// UIImagePickerController handles the hardware camera buttons itself,
/// which is what keeps the extension alive.
struct CameraView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            picker.sourceType = .camera
            picker.cameraDevice = .rear
        }
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
}
