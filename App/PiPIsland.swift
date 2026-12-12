import SwiftUI
import AVKit
import AVFoundation
import UIKit

// =====================================================================
// 顶部悬浮胶囊（iPhone 14 可用）
// iOS 不给画中画窗口暴露坐标 API：位置只能用手拖，拖到哪停哪，
// 贴边会自动吸附，系统会记住上次位置。所以这里做的是——
//   1) 四种尺寸随便选
//   2) 静音音频保活，切到任何 App 都不掉
//   3) 拖拽完全交给系统，手感就是原生的
// =====================================================================

// MARK: - 静音保活
// PiP 依赖活跃的音频会话；没有持续音频，切后台几秒就被系统回收。
// 这里用 AVAudioEngine 循环播放一段全零 PCM 缓冲（完全静音，不占音量）。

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
    case wide  = "宽胶囊"
    case mid   = "中胶囊"
    case slim  = "窄胶囊"
    case dot   = "圆点"

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .wide: return CGSize(width: 371, height: 96)
        case .mid:  return CGSize(width: 300, height: 84)
        case .slim: return CGSize(width: 220, height: 70)
        case .dot:  return CGSize(width: 64,  height: 64)
        }
    }

    var compact: Bool {
        switch self {
        case .slim, .dot: return true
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
                HStack(spacing: size.compact ? 8 : 11) {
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
                    Spacer(minLength: 4)
                    rightSide
                }
                .padding(.horizontal, size.compact ? 12 : 16)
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

    @ViewBuilder private var icon: some View {
        switch mode {
        case .music:
            RoundedRectangle(cornerRadius: size == .dot ? 10 : 8)
                .fill(LinearGradient(colors: [.red, .orange, .purple],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size == .dot ? 34 : 30, height: size == .dot ? 34 : 30)
        case .delivery:
            ZStack {
                Circle().fill(Color.orange.opacity(0.18))
                    .frame(width: size == .dot ? 38 : 34, height: size == .dot ? 38 : 34)
                Image(systemName: "bicycle")
                    .font(.system(size: size == .dot ? 17 : 15, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        case .timer:
            ZStack {
                Circle().fill(Color.orange.opacity(0.18))
                    .frame(width: size == .dot ? 38 : 34, height: size == .dot ? 38 : 34)
                Image(systemName: "timer")
                    .font(.system(size: size == .dot ? 17 : 15, weight: .semibold))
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
                .font(.system(size: size == .slim ? 14 : 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.green)
        } else {
            Text(timerInterval: range(countdown), countsDown: true, showsHours: false)
                .font(.system(size: size == .slim ? 15 : 19, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.orange)
        }
    }

    private func range(_ d: Date) -> ClosedRange<Date> {
        let n = Date()
        return n...max(d, n.addingTimeInterval(1))
    }
}

// MARK: - 画中画控制器

@MainActor
final class PiPIslandController: NSObject, ObservableObject, AVPictureInPictureControllerDelegate {

    @Published var active = false
    @Published var hint = "未启动"

    private var pip: AVPictureInPictureController?
    private var contentVC: AVPictureInPictureVideoCallViewController?
    private var possibleObs: NSKeyValueObservation?

    func start(in sourceView: UIView, content: AnyView, size: CGSize) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            hint = "此设备不支持画中画"
            return
        }

        SilentKeeper.shared.start()

        let vc = AVPictureInPictureVideoCallViewController()
        vc.preferredContentSize = size
        vc.view.backgroundColor = .black
        vc.view.clipsToBounds = true

        let host = UIHostingController(rootView: content)
        host.view.backgroundColor = .black
        host.view.translatesAutoresizingMaskIntoConstraints = false
        vc.addChild(host)
        vc.view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: vc.view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor)
        ])
        host.didMove(toParent: vc)
        contentVC = vc

        let source = AVPictureInPictureController.ContentSource(
            activeVideoCallSourceView: sourceView,
            contentViewController: vc
        )

        let pip = AVPictureInPictureController(contentSource: source)
        pip.delegate = self
        pip.canStartPictureInPictureAutomaticallyFromInline = true
        self.pip = pip

        possibleObs = pip.observe(\.isPictureInPicturePossible, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                guard let self, let p = self.pip else { return }
                if p.isPictureInPicturePossible, !p.isPictureInPictureActive {
                    p.startPictureInPicture()
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            Task { @MainActor in
                if pip.isPictureInPicturePossible {
                    pip.startPictureInPicture()
                    self.hint = "已悬浮 · 手指按住窗口拖到任意位置"
                } else {
                    self.hint = "启动中…若失败，先播一段音频再点一次"
                }
            }
        }
    }

    func stop() {
        pip?.stopPictureInPicture()
        pip = nil
        contentVC = nil
        possibleObs = nil
        SilentKeeper.shared.stop()
        active = false
        hint = "已停止"
    }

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
}

// MARK: - 锚点视图

final class AnchorBox { static var view: UIView? }

struct PiPAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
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
                IslandPill(mode: mode, size: size, countdown: Date().addingTimeInterval(28 * 60))
                    .frame(width: size.size.width, height: size.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: min(size.size.height / 2, 40), style: .continuous))
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8)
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
                    ctl.start(in: v,
                              content: AnyView(IslandPill(mode: mode,
                                                          size: size,
                                                          countdown: Date().addingTimeInterval(28 * 60))),
                              size: size.size)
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

            PiPAnchor().frame(width: 2, height: 2)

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
                    Text("• 窗口圆角由系统决定，比真岛略大")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 锁屏时不显示，只在解锁状态悬浮")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("• 上架 App Store 会被拒，自签 / AltStore / TrollStore 正常使用")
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
