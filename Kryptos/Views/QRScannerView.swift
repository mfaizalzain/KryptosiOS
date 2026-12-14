@preconcurrency import AVFoundation
import SwiftUI

/// Camera QR scanner with sleek viewfinder reticle, torch toggle, and clear
/// permission fallback.
struct QRScannerView: View {
    let onResult: (String) -> Void

    @Environment(\.ambientMotionEnabled) private var ambientMotionEnabled
    @State private var permission: CameraPermission = .undetermined
    @State private var torchOn = false
    @State private var scanLineOffset: CGFloat = -96

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            switch permission {
            case .undetermined:
                ProgressView()
                    .tint(Theme.accent)
            case .granted:
                QRScannerRepresentable(torchOn: $torchOn, onResult: onResult)
                    .ignoresSafeArea()
                    .overlay { scannerReticleOverlay }
                    .overlay(alignment: .bottom) { scanControls }
            case .denied:
                permissionDenied
            case .unavailable:
                unavailable
            }
        }
        .task { permission = await CameraPermission.current() }
    }

    private var scannerReticleOverlay: some View {
        GeometryReader { proxy in
            let boxSize: CGFloat = min(proxy.size.width * 0.68, 256)
            ZStack {
                // Soft dark mask with rounded-square cutout
                Color.black.opacity(0.55)
                    .mask(
                        Rectangle()
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .frame(width: boxSize, height: boxSize)
                                    .blendMode(.destinationOut)
                            )
                            .compositingGroup()
                    )
                    .ignoresSafeArea()

                // Glowing corner brackets + animated laser line
                ZStack {
                    ViewfinderCorners(size: boxSize, cornerLength: 28, lineWidth: 3.5, radius: 22)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .shadow(color: Theme.accent.opacity(0.75), radius: 10)

                    if ambientMotionEnabled {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [.clear, Theme.accent.opacity(0.9), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: boxSize - 28, height: 2)
                            .shadow(color: Theme.accent.opacity(0.8), radius: 6)
                            .offset(y: scanLineOffset)
                            .onAppear {
                                scanLineOffset = -(boxSize / 2 - 22)
                                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                                    scanLineOffset = (boxSize / 2 - 22)
                                }
                            }
                    }
                }
                .frame(width: boxSize, height: boxSize)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var scanControls: some View {
        VStack(spacing: Theme.space4) {
            Button {
                Haptics.light()
                torchOn.toggle()
            } label: {
                Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(torchOn ? Color.black : .white)
                    .frame(width: 48, height: 48)
                    .background(torchOn ? Color.white : Color.black.opacity(0.55), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(PressableButtonStyle(amount: 0.92))
            .accessibilityLabel(torchOn ? "Turn off flashlight" : "Turn on flashlight")

            HStack(spacing: 8) {
                Image(systemName: "qrcode.viewfinder")
                    .foregroundStyle(Theme.accent)
                Text("Align QR code inside the frame")
                    .font(Theme.caption)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.black.opacity(0.68), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
        }
        .padding(.bottom, Theme.space8)
    }

    private var permissionDenied: some View {
        VStack(spacing: Theme.space5) {
            ZStack {
                Circle()
                    .fill(Theme.surfaceRaised)
                    .frame(width: 84, height: 84)
                Image(systemName: "camera.metering.unknown")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(spacing: Theme.space2) {
                Text("Camera access is off")
                    .font(Theme.titleMedium)
                    .foregroundStyle(Theme.textPrimary)
                Text("Kryptos needs the camera to scan QR codes. Nothing is recorded or uploaded.")
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }

            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                Link(destination: settingsURL) {
                    Label("Open Settings", systemImage: "gear")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(Theme.space6)
    }

    private var unavailable: some View {
        ContentUnavailableView(
            "Camera unavailable",
            systemImage: "camera.badge.ellipsis",
            description: Text("This device has no camera available for scanning.")
        )
    }
}

private nonisolated struct ViewfinderCorners: Shape {
    let size: CGFloat
    let cornerLength: CGFloat
    let lineWidth: CGFloat
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let r = radius
        let l = cornerLength

        // Top-left
        path.move(to: CGPoint(x: 0, y: l))
        path.addLine(to: CGPoint(x: 0, y: r))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: l, y: 0))

        // Top-right
        path.move(to: CGPoint(x: w - l, y: 0))
        path.addLine(to: CGPoint(x: w - r, y: 0))
        path.addQuadCurve(to: CGPoint(x: w, y: r), control: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: l))

        // Bottom-right
        path.move(to: CGPoint(x: w, y: h - l))
        path.addLine(to: CGPoint(x: w, y: h - r))
        path.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
        path.addLine(to: CGPoint(x: w - l, y: h))

        // Bottom-left
        path.move(to: CGPoint(x: l, y: h))
        path.addLine(to: CGPoint(x: r, y: h))
        path.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
        path.addLine(to: CGPoint(x: 0, y: h - l))

        return path
    }
}

enum CameraPermission {
    case undetermined
    case granted
    case denied
    case unavailable

    static func current() async -> CameraPermission {
        guard AVCaptureDevice.default(for: .video) != nil else { return .unavailable }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .granted
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }
}

private struct QRScannerRepresentable: UIViewControllerRepresentable {
    @Binding var torchOn: Bool
    let onResult: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerController {
        let controller = QRScannerController()
        controller.onResult = onResult
        return controller
    }

    func updateUIViewController(_ uiViewController: QRScannerController, context: Context) {
        uiViewController.setTorch(torchOn)
    }
}

final class QRScannerController: UIViewController, @preconcurrency AVCaptureMetadataOutputObjectsDelegate {
    var onResult: ((String) -> Void)?

    private let session = AVCaptureSession()
    private let captureQueue = DispatchQueue(label: "com.fmz.kryptos.qr-capture", qos: .userInitiated)
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasDelivered = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        guard
            let device = AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else { return }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview

        startSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        setTorch(false)
        captureQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    func setTorch(_ enabled: Bool) {
        captureQueue.async {
            guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
            try? device.lockForConfiguration()
            device.torchMode = enabled ? .on : .off
            device.unlockForConfiguration()
        }
    }

    private func startSession() {
        captureQueue.async { [session] in
            if !session.isRunning { session.startRunning() }
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !hasDelivered,
              let value = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue
        else { return }
        hasDelivered = true

        captureQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss(animated: true) { [onResult] in
            onResult?(value)
        }
    }
}
