import Foundation
import Observation

/// One clock per visit, shared by every map, the HUD, lighting and NPC shifts.
/// The visible dial steps in fives; the sky gets the intervening minutes too.
@Observable final class JadeClock {
    private static let secondsPerMinute: TimeInterval = 2
    private(set) var minutes: Int
    @ObservationIgnored private var anchor: TimeInterval?

    init(start: JadeTime) { minutes = Self.startHour(start) * 60 }
    init(minutes: Int) { self.minutes = max(0, minutes) }

    private static func startHour(_ time: JadeTime) -> Int {
        switch time {
        case .morning: 8
        case .midday: 12
        case .golden: 17
        case .night: 21
        }
    }

    func jump(to time: JadeTime) {
        minutes = (day - 1) * 1440 + Self.startHour(time) * 60
        pause()
    }

    func pause() { anchor = nil }

    func tick(at uptime: TimeInterval) {
        guard let anchor, uptime >= anchor else { self.anchor = uptime; return }
        let elapsed = Int((uptime - anchor) / Self.secondsPerMinute)
        guard elapsed > 0 else { return }
        minutes += elapsed
        self.anchor = anchor + Double(elapsed) * Self.secondsPerMinute
    }

    var day: Int { minutes / 1440 + 1 }
    var date: String {
        let weekday = ["一", "二", "三", "四", "五", "六", "日"][(day - 1) % 7]
        return "星期\(weekday) 第\(day)天"
    }

    var time: String { String(format: "%02d:%02d", minutes / 60 % 24, minutes % 60 / 5 * 5) }
    var sky: JadeDaylight { JadeDaylight(minute: minutes % 1440) }
    var period: JadeTime { sky.period }
}

/// Crossfade the four authored looks around shift boundaries. Editor stills
/// and manual time jumps use the exact, unmixed lighting presets.
struct JadeDaylight {
    let from: JadeTime
    let to: JadeTime
    let blend: Double
    var period: JadeTime { blend < 0.5 ? from : to }
    var night: Double { from == .night ? 1 - blend : to == .night ? blend : 0 }

    init(_ time: JadeTime) {
        from = time
        to = time
        blend = 0
    }

    private static let shifts: [(hour: Int, time: JadeTime)] = [
        (6, .morning), (10, .midday), (16, .golden), (19, .night)
    ]

    init(minute: Int) {
        var current = JadeTime.night
        for (hour, next) in Self.shifts {
            let delta = minute - hour * 60
            if delta <= -30 { break }
            if delta < 30 {
                from = current
                to = next
                let t = Double(delta + 30) / 60
                blend = t * t * (3 - 2 * t)
                return
            }
            current = next
        }
        self = JadeDaylight(current)
    }
}
