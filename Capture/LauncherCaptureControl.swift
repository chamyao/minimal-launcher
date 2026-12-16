#if CAMERA_BUILD
import AppIntents
import SwiftUI
import WidgetKit

/// Control Center / Lock Screen control for the capture extension. Apple asks
/// for the capture intent in the app, the extension and a control widget.
struct LauncherCaptureControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.chamyao.launcher.capture-control") {
            ControlWidgetButton(action: LauncherCaptureIntent()) {
                Label("Launcher", systemImage: "list.bullet")
            }
        }
        .displayName("Launcher")
    }
}
#endif
