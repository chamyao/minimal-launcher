import Foundation
import LockedCameraCapture
import SwiftUI

// Makes Launcher count as a camera app, so Camera Control can launch it.
// Pressed on the lock screen, iOS runs this extension; it asks right away to
// unlock and open Launcher.
@main
struct LauncherCaptureExtension: LockedCameraCaptureExtension {
    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { session in
            CaptureView(session: session)
        }
    }
}

struct CaptureView: View {
    let session: LockedCameraCaptureSession

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Button("Open Launcher", action: open)
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.white)
        }
        .task { open() }
    }

    private func open() {
        Task {
            try? await session.openApplication(
                for: NSUserActivity(activityType: NSUserActivityTypeLockedCameraCapture))
        }
    }
}
