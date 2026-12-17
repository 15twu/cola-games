import SwiftUI
import AVFoundation
import Vision

struct ContentView: View {
    @StateObject private var handTracker = HandTracker()

    @State private var canColors: [CanType] = [.empty, .empty, .empty]
    @State private var usedRollers: Set<RollerType> = []
    @State private var statusText = "伸出食指喺鏡頭前郁，掂到滾筒就會自動掃！"
    @State private var statusColor: Color = .yellow

    @State private var redOffsetY: CGFloat = 0
    @State private var orangeOffsetY: CGFloat = 0
    @State private var greenOffsetX: CGFloat = 0
    @State private var isBobbing = false

    @State private var rollerFrames: [RollerType: CGRect] = [:]

    var body: some View {
        ZStack {
            // 1. 背景即時前置鏡頭
            CameraPreview(session: handTracker.session)
                .ignoresSafeArea()

            // 2. 遊戲 UI 疊層
            VStack {
                HStack {
                    VStack(spacing: 4) {
                        Text("TARGET")
                            .font(.system(size: 15, weight: .black))
                            .foregroundColor(.yellow)
                            .shadow(color: .black, radius: 2)
                        HStack(spacing: 6) {
                            MiniCanView(type: .cola)
                            MiniCanView(type: .fanta)
                            MiniCanView(type: .sprite)
                        }
                    }
                    Spacer()
                    Text(handTracker.fingerPoint != nil ? "✋ 已偵測手指" : "請舉起食指")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.6))
                        .foregroundColor(handTracker.fingerPoint != nil ? .green : .yellow)
                        .clipShape(Capsule())
                }
                .padding()

                Spacer()

                // 中央 AR 舞台
                ZStack {
                    HStack(spacing: 16) {
                        CanView(type: canColors[0])
                        CanView(type: canColors[1])
                        CanView(type: canColors[2])
                    }
                    .offset(x: -16, y: 10)

                    // 橙色短滾筒（上，向下掃）
                    if !usedRollers.contains(.orange) {
                        RollerView(color: .orange, length: 78, isVertical: false)
                            .offset(x: -16, y: -95 + orangeOffsetY + (isBobbing ? 6 : -6))
                            .background(frameReader(for: .orange))
                            .onTapGesture { useRoller(.orange) }
                    }

                    // 紅色長滾筒（下，向上掃）
                    if !usedRollers.contains(.red) {
                        RollerView(color: .red, length: 164, isVertical: false)
                            .offset(x: -60, y: 105 + redOffsetY + (isBobbing ? -6 : 6))
                            .background(frameReader(for: .red))
                            .onTapGesture { useRoller(.red) }
                    }

                    // 綠色直滾筒（右，向左掃）
                    if !usedRollers.contains(.green) {
                        RollerView(color: .green, length: 120, isVertical: true)
                            .offset(x: 118 + greenOffsetX + (isBobbing ? -6 : 6), y: 10)
                            .background(frameReader(for: .green))
                            .onTapGesture { useRoller(.green) }
                    }
                }
                .frame(height: 280)

                Spacer()

                VStack(spacing: 12) {
                    Text(statusText)
                        .font(.headline.bold())
                        .foregroundColor(statusColor)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black, radius: 3)

                    Button("重新開始") {
                        resetGame()
                    }
                    .font(.subheadline.bold())
                    .padding(.horizontal, 28)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.6))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 1))
                }
                .padding(.bottom, 30)
            }

            // 3. 跟住你隻食指郁嘅發光游標
            if let point = handTracker.fingerPoint {
                Circle()
                    .fill(Color.yellow.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: .orange, radius: 10)
                    .position(point)
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                isBobbing = true
            }
            handTracker.start()
        }
        .onChange(of: handTracker.fingerPoint) { newPoint in
            guard let pt = newPoint else { return }
            checkFingerHit(point: pt)
        }
    }

    private func frameReader(for type: RollerType) -> some View {
        GeometryReader { geo in
            Color.clear
                .onAppear {
                    rollerFrames[type] = geo.frame(in: .global)
                }
                .onChange(of: geo.frame(in: .global)) { newFrame in
                    rollerFrames[type] = newFrame
                }
        }
    }

    private func checkFingerHit(point: CGPoint) {
        let padding: CGFloat = 18
        for type in RollerType.allCases where !usedRollers.contains(type) {
            if let rect = rollerFrames[type]?.insetBy(dx: -padding, dy: -padding),
               rect.contains(point) {
                useRoller(type)
            }
        }
    }

    private func useRoller(_ type: RollerType) {
        guard !usedRollers.contains(type) else { return }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            switch type {
            case .red:    redOffsetY = -120
            case .orange: orangeOffsetY = 120
            case .green:  greenOffsetX = -85
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            usedRollers.insert(type)
            switch type {
            case .red:
                canColors[0] = .cola
                canColors[1] = .cola
            case .orange:
                canColors[1] = .fanta
            case .green:
                canColors[2] = .sprite
            }
            checkResult()
        }
    }

    private func checkResult() {
        guard usedRollers.count == 3 else { return }
        if canColors == [.cola, .fanta, .sprite] {
            statusText = "🎉 過關！完全同 TARGET 一模一樣！"
            statusColor = .green
        } else {
            statusText = "❌ 次序唔啱，中間被覆蓋咗！重來再試！"
            statusColor = .red
        }
    }

    private func resetGame() {
        usedRollers.removeAll()
        canColors = [.empty, .empty, .empty]
        redOffsetY = 0
        orangeOffsetY = 0
        greenOffsetX = 0
        statusText = "伸出食指喺鏡頭前郁，掂到滾筒就會自動掃！"
        statusColor = .yellow
    }
}

enum CanType {
    case empty, cola, fanta, sprite
    var label: String {
        switch self {
        case .empty: return ""
        case .cola: return "可樂"
        case .fanta: return "芬達"
        case .sprite: return "雪碧"
        }
    }
    var color: Color {
        switch self {
        case .empty: return Color.white.opacity(0.45)
        case .cola: return .red
        case .fanta: return .orange
        case .sprite: return .green
        }
    }
}

enum RollerType: CaseIterable { case red, orange, green }

struct CanView: View {
    let type: CanType
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(type.color.gradient)
            .frame(width: 72, height: 112)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.75), lineWidth: 2))
            .overlay(Text(type.label).font(.headline.bold()).foregroundColor(.white))
            .shadow(radius: 6)
    }
}

struct MiniCanView: View {
    let type: CanType
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(type.color.gradient)
            .frame(width: 28, height: 44)
            .overlay(Text(type.label).font(.system(size: 8, weight: .bold)).foregroundColor(.white))
    }
}

struct RollerView: View {
    let color: Color
    let length: CGFloat
    let isVertical: Bool

    var body: some View {
        Group {
            if isVertical {
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 10).fill(color.gradient).frame(width: 20, height: length)
                    Rectangle().fill(Color.gray).frame(width: 14, height: 4)
                    RoundedRectangle(cornerRadius: 4).fill(Color.red).frame(width: 18, height: 26)
                }
            } else {
                VStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 10).fill(color.gradient).frame(width: length, height: 20)
                    Rectangle().fill(Color.gray).frame(width: 4, height: 14)
                    RoundedRectangle(cornerRadius: 4).fill(Color.red).frame(width: 24, height: 18)
                }
            }
        }
        .shadow(radius: 5)
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = UIScreen.main.bounds
        view.layer.addSublayer(layer)
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

class HandTracker: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    @Published var fingerPoint: CGPoint? = nil

    private let videoQueue = DispatchQueue(label: "videoQueue")
    private let handPoseRequest = VNDetectHumanHandPoseRequest()

    override init() {
        super.init()
        handPoseRequest.maximumHandCount = 1
        setupCamera()
    }

    private func setupCamera() {
        session.beginConfiguration()
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(output) {
            session.addOutput(output)
        }
        session.commitConfiguration()
    }

    func start() {
        videoQueue.async {
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer, orientation: .leftMirrored, options: [:])
        do {
            try handler.perform([handPoseRequest])
            guard let observation = handPoseRequest.results?.first,
                  let indexTip = try? observation.recognizedPoint(.indexTip),
                  indexTip.confidence > 0.6 else {
                DispatchQueue.main.async { self.fingerPoint = nil }
                return
            }
            let screen = UIScreen.main.bounds
            let x = (1 - indexTip.location.x) * screen.width
            let y = (1 - indexTip.location.y) * screen.height

            DispatchQueue.main.async {
                self.fingerPoint = CGPoint(x: x, y: y)
            }
        } catch {
            DispatchQueue.main.async { self.fingerPoint = nil }
        }
    }
}
