@preconcurrency import AVFoundation
import AppKit
import SwiftUI

/// Local-only live camera mirror preview (inspired by Atoll & Vorssaint).
/// Never records, saves, or transmits video — purely live preview while active.
struct CameraMirrorView: NSViewRepresentable {
    let isActive: Bool

    func makeNSView(context: Context) -> CameraPreviewNSView {
        CameraPreviewNSView()
    }

    func updateNSView(_ nsView: CameraPreviewNSView, context: Context) {
        if isActive {
            nsView.startSession()
        } else {
            nsView.stopSession()
        }
    }

    static func dismantleNSView(_ nsView: CameraPreviewNSView, coordinator: ()) {
        nsView.stopSession()
    }
}

final class CameraPreviewNSView: NSView {
    private var session: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var statusLabel: NSTextField?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        previewLayer?.frame = bounds
    }

    func startSession() {
        guard session == nil else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureAndRun()
                    } else {
                        self?.showMessage("Camera permission denied")
                    }
                }
            }
        default:
            showMessage("Enable Camera in System Settings")
        }
    }

    func stopSession() {
        session?.stopRunning()
        session = nil
        previewLayer?.removeFromSuperlayer()
        previewLayer = nil
    }

    private func configureAndRun() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            showMessage("No camera detected")
            return
        }
        statusLabel?.removeFromSuperview()
        statusLabel = nil

        let cap = AVCaptureSession()
        cap.sessionPreset = .medium
        if cap.canAddInput(input) {
            cap.addInput(input)
        }
        let pl = AVCaptureVideoPreviewLayer(session: cap)
        pl.videoGravity = .resizeAspectFill
        pl.frame = bounds
        if let conn = pl.connection, conn.isVideoMirroringSupported {
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = true
        }
        layer?.addSublayer(pl)
        self.previewLayer = pl
        self.session = cap
        DispatchQueue.global(qos: .userInitiated).async {
            cap.startRunning()
        }
    }

    private func showMessage(_ text: String) {
        statusLabel?.removeFromSuperview()
        let label = NSTextField(labelWithString: text)
        label.textColor = .secondaryLabelColor
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.alignment = .center
        label.frame = NSRect(x: 8, y: bounds.midY - 10, width: max(100, bounds.width - 16), height: 20)
        label.autoresizingMask = [.width, .minYMargin, .maxYMargin]
        addSubview(label)
        statusLabel = label
    }
}
