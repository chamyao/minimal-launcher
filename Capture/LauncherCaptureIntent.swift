import AppIntents

// Camera apps declare a capture intent, shared by Launcher Cam, its capture extension and its control.
@available(iOS 18.0, *)
struct LauncherCaptureIntent: CameraCaptureIntent {
    typealias AppContext = String
    static let title: LocalizedStringResource = "Open Launcher"
    static let description = IntentDescription("Opens Launcher.")

    @MainActor
    func perform() async throws -> some IntentResult {
        // The app itself hands off to Launcher as soon as it's in front.
        .result()
    }
}
