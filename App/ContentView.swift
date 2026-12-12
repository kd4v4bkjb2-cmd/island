import SwiftUI
import ActivityKit

struct ContentView: View {
    @State private var delivery: Activity<DeliveryAttributes>?
    @State private var timer: Activity<TimerAttributes>?
    @State private var advanceTask: Task<Void, Never>?

    @State private var status = "骑手已取餐"
    @State private var step = 1
    @State private var progress = 0.35
    @State private var distance = "距你 1.2 公里"
    @State private var delivered = false
    @State private var minutesLeft = 28
    @State private var etaDate = Date().addingTimeInterval(28 * 60)

    var body: some View {
        NavigationStack {
            List {
                Section("配送实时活动") {
                    LabeledContent("状态", value: status)
                    LabeledContent("预计送达") {
                        Text(etaDate, style: .time)
                    }
                    LabeledContent("索引进度", value: String(format: "%.0f%%", progress * 100))
                    Button("开始配送活动") { startDelivery() }
                    Button("推进一段") { advance() }
                    Button("标记已送达") { markDelivered() }
                    Button("结束活动") { endDelivery() }
                        .foregroundStyle(.red)
                }

                Section("计时器（可与配送同挂锁屏）") {
                    Button("开始 5 分钟计时") { startTimer() }
                    Button("结束计时") { endTimer() }
                        .foregroundStyle(.red)
                }

                Section("怎么看到") {
                    Text("锁屏后长按屏幕 → 卡片出现在锁屏顶部；或在通知中心下拉查看。")
                        .font(.footnote)
                    Text("倒计时由系统驱动，App 退到后台也会继续走秒，不需要服务器。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("顶部胶囊（灵动岛）在 iPhone 14 上不渲染，属硬件限制；替代方案见「顶部悬浮胶囊」页。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("实时活动控制台")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink("悬浮胶囊") { PiPIslandView() }
                }
            }
        }
    }

    // MARK: - 配送

    private func endAllDeliveryActivities() {
        let alive = Activity<DeliveryAttributes>.activities
        Task {
            for act in alive {
                await act.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    func startDelivery() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        endAllDeliveryActivities()

        // 倒计时终点：创建时固定，之后不再变
        etaDate = Date().addingTimeInterval(28 * 60)
        minutesLeft = 28
        step = 1
        progress = 0.35
        status = "骑手已取餐"
        distance = "距你 1.2 公里"
        delivered = false

        let attrs = DeliveryAttributes(orderTitle: "牛肉面 + 冰美式",
                                       rider: "王师傅",
                                       etaDate: etaDate)
        let state = DeliveryAttributes.ContentState(status: status,
                                                    step: step,
                                                    progress: progress,
                                                    distance: distance,
                                                    delivered: delivered,
                                                    minutesLeft: minutesLeft)
        do {
            delivery = try Activity<DeliveryAttributes>.request(attributes: attrs,
                                                                contentState: state,
                                                                pushType: nil)
            startAutoAdvance()
        } catch {
            print("request failed: \(error)")
        }
    }

    func advance() {
        step = min(3, step + 1)
        progress = min(1.0, progress + 0.22)
        minutesLeft = max(0, minutesLeft - 6)
        distance = step >= 3 ? "已到达" : "距你 \(String(format: "%.1f", max(0.1, 1.2 - progress * 1.2))) 公里"
        switch step {
        case 2: status = "骑手正在赶来"
        case 3: status = "已送达"; delivered = true
        default: status = "骑手已取餐"
        }

        let state = DeliveryAttributes.ContentState(status: status,
                                                    step: step,
                                                    progress: progress,
                                                    distance: distance,
                                                    delivered: delivered,
                                                    minutesLeft: minutesLeft)
        let act = delivery
        Task { await act?.update(using: state) }
    }

    func markDelivered() {
        step = 3
        progress = 1
        delivered = true
        status = "已送达"
        distance = "已到达"
        minutesLeft = 0

        let state = DeliveryAttributes.ContentState(status: status,
                                                    step: step,
                                                    progress: progress,
                                                    distance: distance,
                                                    delivered: true,
                                                    minutesLeft: 0)
        let act = delivery
        Task {
            await act?.update(using: state)
            // 送达后 30 秒自动收起卡片
            try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)
            await act?.end(nil, dismissalPolicy: .default)
        }
        delivery = nil
    }

    func endDelivery() {
        advanceTask?.cancel()
        let act = delivery
        Task {
            await act?.end(nil, dismissalPolicy: .immediate)
        }
        delivery = nil
    }

    /// App 在前台时每 6 秒自动推进一段，方便演示
    func startAutoAdvance() {
        advanceTask?.cancel()
        advanceTask = Task {
            for _ in 0..<3 {
                try? await Task.sleep(nanoseconds: 6 * 1_000_000_000)
                if Task.isCancelled { return }
                await MainActor.run { advance() }
            }
        }
    }

    // MARK: - 计时器

    func startTimer() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let alive = Activity<TimerAttributes>.activities
        Task {
            for act in alive {
                await act.end(nil, dismissalPolicy: .immediate)
            }
        }

        let attrs = TimerAttributes(totalSeconds: 300)
        let state = TimerAttributes.ContentState(endDate: Date().addingTimeInterval(300), label: "泡面")
        do {
            timer = try Activity<TimerAttributes>.request(attributes: attrs,
                                                          contentState: state,
                                                          pushType: nil)
        } catch {
            print("request failed: \(error)")
        }
    }

    func endTimer() {
        let act = timer
        Task {
            await act?.end(nil, dismissalPolicy: .immediate)
        }
        timer = nil
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
