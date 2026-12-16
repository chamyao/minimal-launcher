import AppIntents

// Camera apps declare a capture intent, shared by the app and its extension.
@available(iOS 18.0, *)
struct LauncherCaptureIntent: CameraCaptureIntent {
    typealias AppContext = String
    static let title: LocalizedStringResource = "Open Launcher"
    static let description = IntentDescription("Opens Launcher.")

    @MainActor
    func perform() async throws -> some IntentResult {
        .result()
    }
}
