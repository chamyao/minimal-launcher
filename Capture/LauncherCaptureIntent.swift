import AppIntents

// Camera apps declare a capture intent, shared by the app and its extension.
@available(iOS 18.0, *)
struct LauncherCaptureIntent: CameraCaptureIntent {
    typealias AppContext = String
    static let title: LocalizedStringResource = "Open Launcher"
    static let description = IntentDescription("Opens Launcher.")

    @MainActor
    func perform() async throws -> some IntentResult {
        #if CAMERA_APP
        // Runs in the app when the camera button opens it while unlocked.
        CameraKeepAlive.shared.run()
        #endif
        return .result()
    }
}
