import ActivityKit
import SwiftUI
import WidgetKit

@main
struct DemoWidgetBundle: WidgetBundle {
    var body: some Widget {
        DeliveryLockActivity()
        TimerLockActivity()
    }
}

/// 安全倒计时区间：eta 已过期时钳到 +1s，避免 Date()...eta 反向区间崩溃
func countdownRange(_ eta: Date) -> ClosedRange<Date> {
    let now = Date()
    return now...max(eta, now.addingTimeInterval(1))
}

// MARK: - 配送：锁屏卡片

struct DeliveryLockActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeliveryAttributes.self) { context in
            DeliveryLockCard(context: context)
                .activityBackgroundTint(Color.black)
                .activitySystemActionForegroundColor(Color.white)

        } dynamicIsland: { context in
            // iPhone 14 Pro 及以上才渲染；iPhone 14 走不到这里，保留不影响编译
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "bicycle")
                        .font(.title2)
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: countdownRange(context.attributes.etaDate),
                         countsDown: true, showsHours: false)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.status).font(.subheadline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.progress).tint(.orange)
                }
            } compactLeading: {
                Image(systemName: "bicycle").foregroundStyle(.orange)
            } compactTrailing: {
                Text(timerInterval: countdownRange(context.attributes.etaDate),
                     countsDown: true, showsHours: false)
                    .monospacedDigit()
                    .font(.caption2)
                    .frame(width: 40)
                    .foregroundStyle(.orange)
            } minimal: {
                Image(systemName: "bicycle").foregroundStyle(.orange)
            }
            .keylineTint(.orange)
        }
    }
}

struct DeliveryLockCard: View {
    let context: ActivityViewContext<DeliveryAttributes>

    private let steps = ["已下单", "已取餐", "配送中", "已送达"]

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {

            // 顶部：图标 + 状态 + 倒计时
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: "bicycle")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.orange)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(context.attributes.orderTitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(context.state.status)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 0) {
                    if context.state.delivered {
                        Text("已送达")
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .foregroundStyle(.green)
                    } else {
                        Text(timerInterval: countdownRange(context.attributes.etaDate),
                             countsDown: true,
                             showsHours: false)
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.orange)
                    }
                    Text("预计 \(context.attributes.etaDate, style: .time)")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }

            // 进度条
            ProgressView(value: min(max(context.state.progress, 0), 1))
                .progressViewStyle(.linear)
                .tint(.orange)

            // 四段进度点
            HStack(spacing: 0) {
                ForEach(0..<steps.count, id: \.self) { i in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(i <= context.state.step ? Color.orange : Color.white.opacity(0.22))
                            .frame(width: 5, height: 5)
                        Text(steps[i])
                            .font(.system(size: 9.5))
                            .foregroundStyle(i <= context.state.step ? Color.white : Color.white.opacity(0.35))
                    }
                    if i < steps.count - 1 { Spacer(minLength: 2) }
                }
            }

            // 底部：骑手 + 距离
            HStack {
                Text("骑手 \(context.attributes.rider)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                if !context.state.delivered {
                    Text(context.state.distance)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
    }
}

// MARK: - 计时器：锁屏卡片

struct TimerLockActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: "timer")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(context.state.label)
                        .font(.system(size: 14, weight: .semibold))
                    Text("计时器")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(timerInterval: countdownRange(context.state.endDate),
                     countsDown: true,
                     showsHours: false)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.orange)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .activityBackgroundTint(Color.black)
            .activitySystemActionForegroundColor(Color.white)

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(timerInterval: countdownRange(context.state.endDate),
                         countsDown: true,
                         showsHours: false)
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(.orange)
            } compactTrailing: {
                Text(timerInterval: countdownRange(context.state.endDate),
                     countsDown: true,
                     showsHours: false)
                    .monospacedDigit()
                    .font(.caption2)
                    .frame(width: 40)
                    .foregroundStyle(.orange)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(.orange)
            }
            .keylineTint(.orange)
        }
    }
}
