import SwiftUI
import AVFoundation

/// The camera: a capture session with photo and video outputs.
@available(iOS 26.0, *)
final class KCameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "kestrel.camera")
    private var input: AVCaptureDeviceInput?

    @Published var authorized = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    @Published var denied = false
    @Published var recording = false
    @Published var front = false
    @Published var flash = false
    @Published var lastThumb: UIImage?
    @Published var flashScreen = false

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    self.authorized = ok
                    self.denied = !ok
                    if ok { self.configure() }
                }
            }
        default:
            denied = true
        }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    private func configure() {
        authorized = true
        queue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .high
            if self.session.outputs.isEmpty {
                if self.session.canAddOutput(self.photoOutput) { self.session.addOutput(self.photoOutput) }
                if self.session.canAddOutput(self.movieOutput) { self.session.addOutput(self.movieOutput) }
            }
            self.setInput(front: self.front)
            if let mic = AVCaptureDevice.default(for: .audio), let micInput = try? AVCaptureDeviceInput(device: mic),
               !self.session.inputs.contains(where: { ($0 as? AVCaptureDeviceInput)?.device.hasMediaType(.audio) ?? false }),
               self.session.canAddInput(micInput) {
                self.session.addInput(micInput)
            }
            self.session.commitConfiguration()
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func setInput(front: Bool) {
        if let input { session.removeInput(input) }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back)
                ?? AVCaptureDevice.default(for: .video),
              let newInput = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(newInput) else { return }
        session.addInput(newInput)
        input = newInput
    }

    func flip() {
        front.toggle()
        let wantFront = front
        queue.async {
            self.session.beginConfiguration()
            self.setInput(front: wantFront)
            self.session.commitConfiguration()
        }
    }

    func capture() {
        let settings = AVCapturePhotoSettings()
        if photoOutput.supportedFlashModes.contains(.on) { settings.flashMode = flash ? .on : .off }
        withAnimation(.easeOut(duration: 0.1)) { flashScreen = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { withAnimation { self.flashScreen = false } }
        queue.async { self.photoOutput.capturePhoto(with: settings, delegate: self) }
    }

    func toggleRecording() {
        if movieOutput.isRecording {
            queue.async { self.movieOutput.stopRecording() }
            recording = false
        } else {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("VID_\(Int(Date().timeIntervalSince1970)).mov")
            queue.async { self.movieOutput.startRecording(to: url, recordingDelegate: self) }
            recording = true
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation() else { return }
        DispatchQueue.main.async {
            KPhotoLibrary.shared.add(data: data, ext: "jpg")
            self.lastThumb = UIImage(data: data)?.preparingThumbnail(of: CGSize(width: 120, height: 120))
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        DispatchQueue.main.async {
            KPhotoLibrary.shared.addFile(movedFrom: outputFileURL)
            self.recording = false
        }
    }
}

/// The camera preview layer.
@available(iOS 26.0, *)
struct KCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let connection = previewLayer.connection else { return }
            let angle: CGFloat
            switch window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait {
            case .landscapeLeft: angle = 180
            case .landscapeRight: angle = 0
            case .portraitUpsideDown: angle = 270
            default: angle = 90
            }
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
        }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}

@available(iOS 26.0, *)
struct KCameraApp: View {
    @EnvironmentObject private var os: OSState
    @StateObject private var camera = KCameraModel()
    @State private var mode = 1
    @State private var grid = false
    private let modes = ["Video", "Photo", "Square"]

    var body: some View {
        ZStack {
            Color.black
            if camera.authorized {
                KCameraPreview(session: camera.session)
                    .aspectRatio(mode == 2 ? 1 : nil, contentMode: .fit)
                    .overlay { if grid { gridLines } }
            } else if camera.denied {
                ContentUnavailableView("Camera Access Is Off", systemImage: "camera.fill",
                                       description: Text("Turn on camera access for Kestrel OS in the Settings app on your iPad."))
            }
            if camera.flashScreen { Color.white.opacity(0.7) }
            VStack {
                HStack {
                    Button { camera.flash.toggle() } label: { Image(systemName: camera.flash ? "bolt.fill" : "bolt.slash.fill") }
                        .buttonStyle(.glass)
                    Button { grid.toggle() } label: { Image(systemName: "grid") }
                        .buttonStyle(.glass)
                        .tint(grid ? .yellow : nil)
                    Spacer()
                    if camera.recording {
                        Label("REC", systemImage: "record.circle").foregroundStyle(.red).font(.headline)
                    }
                }
                .padding()
                Spacer()
                // The mode wheel: swipe or tap to change modes.
                HStack(spacing: 18) {
                    ForEach(modes.indices, id: \.self) { i in
                        Text(modes[i].uppercased())
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(mode == i ? .yellow : .white)
                            .onTapGesture { withAnimation { mode = i } }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .kestrelGlass(Capsule())
                .gesture(DragGesture(minimumDistance: 20).onEnded { value in
                    withAnimation { mode = min(max(mode + (value.translation.width < 0 ? 1 : -1), 0), modes.count - 1) }
                })
                HStack {
                    Button { os.open(.photos) } label: {
                        Group {
                            if let thumb = camera.lastThumb {
                                Image(uiImage: thumb).resizable().scaledToFill()
                            } else {
                                Color.white.opacity(0.15)
                            }
                        }
                        .frame(width: 54, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    Spacer()
                    Button {
                        if mode == 0 { camera.toggleRecording() } else { camera.capture() }
                    } label: {
                        ZStack {
                            Circle().stroke(.white, lineWidth: 4).frame(width: 76, height: 76)
                            if mode == 0 {
                                RoundedRectangle(cornerRadius: camera.recording ? 6 : 30)
                                    .fill(.red)
                                    .frame(width: camera.recording ? 30 : 60, height: camera.recording ? 30 : 60)
                            } else {
                                Circle().fill(.white).frame(width: 62, height: 62)
                            }
                        }
                    }
                    .accessibilityLabel(mode == 0 ? (camera.recording ? "Stop recording" : "Record") : "Take photo")
                    Spacer()
                    Button { camera.flip() } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera").font(.title2).frame(width: 54, height: 54)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Switch camera")
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 24)
                .foregroundStyle(.white)
            }
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
    }

    private var gridLines: some View {
        GeometryReader { geo in
            Path { p in
                for i in 1..<3 {
                    let x = geo.size.width * CGFloat(i) / 3
                    let y = geo.size.height * CGFloat(i) / 3
                    p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: geo.size.height))
                    p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
            }
            .stroke(.white.opacity(0.35), lineWidth: 1)
        }
    }
}
