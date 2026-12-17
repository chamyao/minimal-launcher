import AVFoundation
import SwiftUI
import UIKit

/// A stand-in camera app so the Camera Control button can open Launcher.
/// It carries the capture extension (which SideStore can't install), and
/// whenever it comes to the front it hands straight off to Launcher.
@main
struct LauncherCamApp: App {
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Color.black
                .ignoresSafeArea()
                .onChange(of: phase, initial: true) { _, now in
                    if now == .active { Task { await HandOff.toLauncher() } }
                }
        }
    }
}

@MainActor
enum HandOff {
    private static var last = Date.distantPast

    static func toLauncher() async {
        // The camera button only works once this app has asked for camera access.
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        guard Date().timeIntervalSince(last) > 1, let url = URL(string: "minimallauncher://") else { return }
        last = Date()
        await UIApplication.shared.open(url)
    }
}
