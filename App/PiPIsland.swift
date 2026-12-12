import SwiftUI
import AVKit
import AVFoundation
import UIKit

// =====================================================================
// 顶部悬浮胶囊（iPhone 14 可用）
//
// 关键点：AVPictureInPictureVideoCallViewController 只渲染视频图层，
// SwiftUI 视图层级不会被画出来 —— 之前那条黑条就是这么来的。
// 所以这里改成「自渲染帧」方案：
//   1) ImageRenderer 把胶囊画面画成位图
//   2) 位图塞进 CVPixelBuffer，包成 CMSampleBuffer
//   3) 用 AVSampleBufferDisplayLayer 播放，画中画显示的就是我们画的像素
//   4) 位置仍由系统决定：只能手拖，贴边吸附，系统记住上次位置
// =====================================================================

// MARK: - 静音保活
// 画中画依赖活跃的音频会话；没有持续音频，切后台几秒就被系统回收。
// AVAudioEngine 循环播放一段全零 PCM（完全静音，不占音量、听不到）。

final class SilentKeeper {
    static let shared = SilentKeeper()
    private let engine = AVAudioEngine()
    private var node: AVAudioPlayerNode?
    private var running = false

    func start() {
        guard !running else { return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? s.setActive(true)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1),
              let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100) else { return }

        buf.frameLength = 44100               // 全零 = 静音
        let n = AVAudioPlayerNode()
        engine.attach(n)
        engine.connect(n, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
            n.scheduleBuffer(buf, at: nil, options: .loops)
            n.play()
            node = n
            running = true
        } catch {
            print("silent keeper failed: \(error)")
        }
    }

    func stop() {
        node?.stop()
        engine.stop()
        running = false
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}

// MARK: - 胶囊尺寸

enum PillSize: String, CaseIterable, Identifiable {
    case island = "灵动岛"
    case wide   = "宽胶囊"
    case mid    = "中胶囊"
    case slim   = "窄胶囊"
    case dot    = "圆点"

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .island: return CGSize(width: 126, height: 37)   // 14 Pro 真岛尺寸
        case .wide:   return CGSize(width: 371, height: 96)
        case .mid:    return CGSize(width: 300, height: 84)
        case .slim:   return CGSize(width: 220, height: 70)
        case .dot:    return CGSize(width: 64,  height: 64)
        }
    }

    var compact: Bool {
        switch self {
        case .island, .slim, .dot: return true
        default: return false
        }
    }
}

enum PillMode: String, CaseIterable, Identifiable {
    case music   = "音乐"
    case delivery = "配送"
    case timer   = "计时"

    var id: String { rawValue }
}

// MARK: - 悬浮胶囊 UI

struct IslandPill: View {
    let mode: PillMode
    let size: PillSize
    let countdown: Date
    var delivered = false

    var body: some View {
        Group {
            if size == .dot {
                icon
            } else {
                HStack(spacing: size.compact ? 6 : 11) {
                    icon
                    if !size.compact {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(subtitle)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.white.opacity(0.5))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 2)
                    rightSide
                }
                .padding(.horizontal, pad)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }

    private var title: String {
        switch mode {
        case .music:    return "Sunset Drive"
        case .delivery: return delivered ? "已送达" : "骑手正在赶来"
        case .timer:    return "泡面"
        }
    }

    private var subtitle: String {
        switch mode {
        case .music:    return "Neon Coast · 正在播放"
        case .delivery: return delivered ? "牛肉面 + 冰美式" : "距你 0.6 公里"
        case .timer:    return "计时器"
        }
    }

    /// 倒计时字符串：逐帧渲染时每帧重算，预览页由 TimelineView 每秒刷新
    private var remainingText: String {
        let s = max(0, Int(countdown.timeIntervalSinceNow.rounded()))
        let m = s / 60
        let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }

    /// 图标与字号随尺寸缩放，37pt 高的真岛尺寸也放得下
    private var iconSide: CGFloat {
        switch size {
        case .dot:    return 34
        case .island: return 24
        case .slim:   return 26
        default:      return 30
        }
    }
    private var glyphSize: CGFloat { iconSide * 0.5 }
    private var pad: CGFloat {
        switch size {
        case .island, .dot: return 7
        case .slim:         return 12
        default:            return 16
        }
    }

    private var labelFont: CGFloat {
        switch size {
        case .island: return 13
        case .dot:    return 12
        case .slim:   return 14
        default:      return 17
        }
    }

    @ViewBuilder private var icon: some View {
        switch mode {
        case .music:
            RoundedRectangle(cornerRadius: iconSide * 0.27)
                .fill(LinearGradient(colors: [.red, .orange, .purple],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: iconSide, height: iconSide)
        case .delivery:
            ZStack {
                Circle().fill(Color.orange.opacity(0.18))
                    .frame(width: iconSide, height: iconSide)
                Image(systemName: "bicycle")
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        case .timer:
            ZStack {
                Circle().fill(Color.orange.opacity(0.18))
                    .frame(width: iconSide, height: iconSide)
                Image(systemName: "timer")
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder private var rightSide: some View {
        if mode == .music {
            HStack(spacing: 2.5) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(Color.orange)
                        .frame(width: 2.5, height: CGFloat(6 + (i % 3) * 5))
                }
            }
        } else if delivered {
            Text("已送达")
                .font(.system(size: labelFont, weight: .semibold, design: .rounded))
                .foregroundStyle(.green)
        } else {
            Text(remainingText)
                .font(.system(size: labelFont + 2, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.orange)
        }
    }
}

// MARK: - 帧泵：SwiftUI 画面 → 视频帧

@MainActor
final class FramePump {

    let layer = AVSampleBufferDisplayLayer()
    private var timer: Timer?
    private var builder: () -> AnyView = { AnyView(Color.black) }
    private var pixelSize = CGSize(width: 742, height: 192)
    private var timebase: CMTimebase?
    private let scale: CGFloat = 2

    init() {
        layer.videoGravity = .resize
        layer.backgroundColor = UIColor.black.cgColor
        layer.isOpaque = true

        var tb: CMTimebase?
        let st = CMTimebaseCreateWithSourceClock(allocator: kCFAllocatorDefault,
                                                 sourceClock: CMClockGetHostTimeClock(),
                                                 timebaseOut: &tb)
        if st == noErr, let timebase = tb {
            CMTimebaseSetTime(timebase, time: CMClockGetTime(CMClockGetHostTimeClock()))
            CMTimebaseSetRate(timebase, rate: 1.0)
            layer.controlTimebase = timebase
            self.timebase = timebase
        }
    }

    func configure(size: CGSize, builder: @escaping () -> AnyView) {
        self.pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        self.builder = builder
    }

    func start() {
        stopTimer()
        render()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.render() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        stopTimer()
        layer.flushAndRemoveImage()
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: 渲染

    private func render() {
        let w = pixelSize.width / scale
        let h = pixelSize.height / scale
        let renderer = ImageRenderer(content: builder().frame(width: w, height: h))
        renderer.scale = scale
        renderer.isOpaque = true
        guard let cg = renderer.cgImage else {
            print("frame render: cgImage nil")
            return
        }
        guard let sample = makeSampleBuffer(from: cg) else {
            print("frame render: sample buffer failed")
            return
        }
        if layer.status == .failed { layer.flush() }
        layer.enqueue(sample)
    }

    private func makeSampleBuffer(from image: CGImage) -> CMSampleBuffer? {
        let w = Int(pixelSize.width)
        let h = Int(pixelSize.height)
        guard w > 0, h > 0 else { return nil }

        // AVSampleBufferDisplayLayer 要求 IOSurface 背部存储，否则整帧渲成黑色
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferMetalCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
        ]
        var pbOut: CVPixelBuffer?
        let cs = CVPixelBufferCreate(kCFAllocatorDefault, w, h,
                                     kCVPixelFormatType_32BGRA,
                                     attrs as CFDictionary, &pbOut)
        guard cs == kCVReturnSuccess, let pb = pbOut else { return nil }

        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }

        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb),
                                  width: w, height: h,
                                  bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                            | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }

        ctx.setFillColor(UIColor.black.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        // 视频像素行序是自上而下，CG 坐标系是自下而上，这里翻转一次
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        var fdOut: CMFormatDescription?
        let fs = CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                                             imageBuffer: pb,
                                                             formatDescriptionOut: &fdOut)
        guard fs == noErr, let fd = fdOut else { return nil }

        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 2),
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var sbOut: CMSampleBuffer?
        let ss = CMSampleBufferCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                                   imageBuffer: pb,
                                                   dataReady: true,
                                                   makeDataReadyCallback: nil,
                                                   refcon: nil,
                                                   formatDescription: fd,
                                                   sampleTiming: &timing,
                                                   sampleBufferOut: &sbOut)
        guard ss == noErr, let sb = sbOut else { return nil }
        return sb
    }
}

// MARK: - 画中画控制器

@MainActor
final class PiPIslandController: NSObject, ObservableObject,
                                 AVPictureInPictureControllerDelegate,
                                 AVPictureInPictureSampleBufferPlaybackDelegate {

    @Published var active = false
    @Published var hint = "未启动"

    private let pump = FramePump()
    private var pip: AVPictureInPictureController?
    private var retryTimer: Timer?
    private var attempts = 0

    func start(in host: UIView, content: @escaping () -> AnyView, size: CGSize) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            hint = "此设备不支持画中画"
            return
        }

        stop()

        SilentKeeper.shared.start()

        // 视频层挂到一个真实存在于屏幕上的视图里（尺寸很小，看不见）
        pump.layer.removeFromSuperlayer()
        pump.layer.frame = CGRect(x: 0, y: 0, width: 8, height: 8)
        host.layer.masksToBounds = true
        host.layer.addSublayer(pump.layer)

        pump.configure(size: size, builder: content)
        pump.start()

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: pump.layer,
            playbackDelegate: self
        )
        let p = AVPictureInPictureController(contentSource: source)
        p.delegate = self
        p.canStartPictureInPictureAutomaticallyFromInline = true
        p.requiresLinearPlayback = true      // 去掉快进/快退 10 秒按钮
        pip = p

        attempts = 0
        tryStart()
        let t = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tryStart() }
        }
        RunLoop.main.add(t, forMode: .common)
        retryTimer = t
    }

    private func tryStart() {
        guard let p = pip else { returnStop(); return }
        attempts += 1

        if p.isPictureInPictureActive {
            hint = "已悬浮 · 手指按住窗口拖到任意位置"
            returnStop()
            return
        }
        if p.isPictureInPicturePossible {
            p.startPictureInPicture()
            hint = "已悬浮 · 手指按住窗口拖到任意位置"
            returnStop()
            return
        }
        if attempts > 30 {
            hint = "没能启动：请确认 设置 → 通用 → 画中画 已开启"
            returnStop()
        }
    }

    private func returnStop() {
        retryTimer?.invalidate()
        retryTimer = nil
    }

    func stop() {
        returnStop()
        pip?.stopPictureInPicture()
        pip = nil
        pump.stop()
        pump.layer.removeFromSuperlayer()
        SilentKeeper.shared.stop()
        active = false
        hint = "已停止"
    }

    // MARK: AVPictureInPictureControllerDelegate

    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) {
        Task { @MainActor in
            self.active = true
            self.hint = "已悬浮 · 手指按住窗口拖到任意位置"
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) {
        Task { @MainActor in
            self.active = false
            self.hint = "已停止"
        }
    }

    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController,
                                                failedToStartPictureInPictureWithError error: Error) {
        Task { @MainActor in
            self.hint = "启动失败：\(error.localizedDescription)"
        }
    }

    // MARK: AVPictureInPictureSampleBufferPlaybackDelegate

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ c: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ c: AVPictureInPictureController) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController,
                                                didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}

    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController,
                                                skipByInterval skipInterval: CMTime,
                                                completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }

    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController, setPlaying playing: Bool) {}

    nonisolated func pictureInPictureControllerShouldProhibitBackgroundAudioPlayback(_ c: AVPictureInPictureController) -> Bool {
        false
    }
}

// MARK: - 锚点视图

final class AnchorBox { static var view: UIView? }

struct PiPAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 8))
        v.backgroundColor = .clear
        v.isUserInteractionEnabled = false
        AnchorBox.view = v
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) { AnchorBox.view = uiView }
}

// MARK: - 页面

struct PiPIslandView: View {
    @StateObject private var ctl = PiPIslandController()
    @State private var mode: PillMode = .delivery
    @State private var size: PillSize = .wide
    @State private var endDate = Date().addingTimeInterval(28 * 60)

    var body: some View {
        VStack(spacing: 14) {
            Picker("形态", selection: $mode) {
                ForEach(PillMode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            Picker("尺寸", selection: $size) {
                ForEach(PillSize.allCases) { s in
                    Text(s.rawValue).tag(s)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            VStack(spacing: 8) {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    IslandPill(mode: mode, size: size, countdown: endDate)
                        .frame(width: size.size.width, height: size.size.height)
                        .clipShape(RoundedRectangle(cornerRadius: min(size.size.height / 2, 40),
                                                    style: .continuous))
                        .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
                }
                Text("预览 · 实际尺寸 1:1")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)

            Text(ctl.hint)
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 10) {
                Button {
                    guard let v = AnchorBox.view else { return }
                    let fixed = mode
                    let fixedSize = size
                    let fixedEnd = Date().addingTimeInterval(28 * 60)
                    endDate = fixedEnd
                    ctl.start(in: v,
                              content: {
                                  AnyView(IslandPill(mode: fixed,
                                                     size: fixedSize,
                                                     countdown: fixedEnd))
                              },
                              size: fixedSize.size)
                } label: {
                    Label("启动悬浮胶囊", systemImage: "pip.enter")
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                Button(role: .destructive) {
                    ctl.stop()
                } label: {
                    Text("停止").frame(width: 74).padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal)

            PiPAnchor().frame(width: 8, height: 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 7) {
                    Text("拖拽与位置").font(.caption.weight(.semibold))
                    Text("• 手指按住悬浮窗口直接拖，iOS 不给 App 设置坐标的接口，位置只能手拖")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 贴到屏幕边缘会自动吸附，系统记住上次位置，下次启动仍在原处")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 拖到最顶部再往上轻推一下，就是灵动岛的位置")
                        .font(.caption2).foregroundStyle(.secondary)

                    Text("保活").font(.caption.weight(.semibold)).padding(.top, 4)
                    Text("• 已内置静音音频循环，切到微信、抖音、游戏都不会掉")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• Info.plist 必须有 UIBackgroundModes: audio")
                        .font(.caption2).foregroundStyle(.secondary)

                    Text("已知限制").font(.caption.weight(.semibold)).padding(.top, 4)
                    Text("• 窗口圆角由系统决定，比例按你选的尺寸，绝对大小系统会放大到最小可读值")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 想要 126×37 的绝对尺寸只能是应用内模拟，系统级画中画不允许")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 锁屏时不显示，只在解锁状态悬浮")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 画中画暂停/播放按钮可能出现在窗口上，属于系统行为")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 上架 App Store 会被拒，自签 / SideStore / TrollStore 正常使用")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
        }
        .padding(.top, 10)
        .navigationTitle("悬浮胶囊")
        .navigationBarTitleDisplayMode(.inline)
    }
}
