import ActivityKit
import Foundation

// 外卖配送活动：锁屏卡片 + 倒计时
// etaDate 放在 attributes 里，创建后不变，倒计时由系统自动走秒（不需要后台任务）
struct DeliveryAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var status: String        // 骑手已取餐 / 配送中 / 已送达
        var step: Int             // 0 已下单 1 已取餐 2 配送中 3 已送达
        var progress: Double      // 0...1
        var distance: String      // 距你 1.2 公里
        var delivered: Bool
        var minutesLeft: Int
    }
    var orderTitle: String        // 牛肉面 + 冰美式
    var rider: String             // 王师傅
    var etaDate: Date             // 预计送达时刻（倒计时终点）
}

// 计时器活动（可与配送同时挂锁屏）
struct TimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var endDate: Date
        var label: String
    }
    var totalSeconds: Int
}
