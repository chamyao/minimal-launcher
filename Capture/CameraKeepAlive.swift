#if CAMERA_APP
import AVFoundation
import AVKit
import UIKit

/// When the camera button opens Launcher while the phone is unlocked, iOS
/// closes the app after a few seconds unless the camera is actually in use.
/// So run a real capture session, with an AVCaptureEventInteraction on a
/// hidden view, for about two seconds and then stop it.
@MainActor
final class CameraKeepAlive {
    static let shared = CameraKeepAlive()

    private var session: AVCaptureSession?
    private var holder: UIView?

    func run() {
        guard session == nil else { return }
        let session = AVCaptureSession()
        if let device = AVCaptureDevice.default(for: .video),
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input) {
            session.addInput(input)
        }
        let output = AVCaptureVideoDataOutput()
        if session.canAddOutput(output) { session.addOutput(output) }
        self.session = session
        installInteraction(attempts: 10)
        let box = SessionBox(session)
        DispatchQueue.global(qos: .userInitiated).async { box.session.startRunning() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.stop() }
    }

    /// The window may not exist yet when the intent runs, so retry briefly.
    private func installInteraction(attempts: Int) {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows.first }
            .first
        guard let window else {
            if attempts > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                    self?.installInteraction(attempts: attempts - 1)
                }
            }
            return
        }
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        view.isHidden = true
        window.addSubview(view)
        if #available(iOS 17.2, *) {
            view.addInteraction(AVCaptureEventInteraction { _ in })
        }
        holder = view
    }

    private func stop() {
        holder?.removeFromSuperview()
        holder = nil
        if let session {
            let box = SessionBox(session)
            DispatchQueue.global(qos: .userInitiated).async { box.session.stopRunning() }
        }
        session = nil
    }
}

private final class SessionBox: @unchecked Sendable {
    let session: AVCaptureSession
    init(_ session: AVCaptureSession) { self.session = session }
}
#endif
