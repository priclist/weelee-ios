import Foundation

/// A Weelee showroom or buying pod, with opening hours in South African time.
struct Branch: Identifiable, Hashable {
    /// Opening and closing hour for each weekday, Sunday first.
    let name: String
    let address: String
    let hours: [ClosedRange<Int>]
    let buys: Bool
    var id: String { name }

    init(name: String, address: String, weekday: ClosedRange<Int>, saturday: ClosedRange<Int>, sunday: ClosedRange<Int>, buys: Bool) {
        self.name = name
        self.address = address
        self.hours = [sunday, weekday, weekday, weekday, weekday, weekday, saturday]
        self.buys = buys
    }

    static let all: [Branch] = [
        Branch(name: "Weelee Centurion", address: "Eco Glades Office Park, 70 Ribbon Grass Street, Eco-Park Estate, Centurion, 0144", weekday: 9...18, saturday: 8...15, sunday: 10...14, buys: true),
        Branch(name: "Buying Pod Silver Lakes", address: "Chamberlain Shopping Centre, Bendeman Boulevard, Six Fountains Residential Estate, Pretoria, 0081", weekday: 9...17, saturday: 9...15, sunday: 10...14, buys: false),
        Branch(name: "Buying Pod North Riding", address: "Bel Air Shopping Centre, Bellairs Drive, Northriding, Randburg, 2169", weekday: 9...18, saturday: 9...15, sunday: 10...14, buys: false),
        Branch(name: "Buying Pod Hatfield", address: "Gateway PTA, 1337 Pretorius Street, Hatfield, Pretoria, 0028", weekday: 9...18, saturday: 9...15, sunday: 10...14, buys: false),
        Branch(name: "Buying Pod Alberton", address: "Mall at Newmarket, Voortrekker Road, Newmarket Park, Alberton, 1449", weekday: 9...18, saturday: 9...15, sunday: 10...14, buys: false),
    ]
    static let showroom = all[0]

    private static func range(_ r: ClosedRange<Int>) -> String { "\(r.lowerBound):00–\(r.upperBound):00" }
    var hoursLines: [String] { ["Mon–Fri \(Self.range(hours[1]))", "Sat \(Self.range(hours[6]))", "Sun \(Self.range(hours[0]))"] }

    func openStatus(now: Date = .now) -> (open: Bool, label: String) {
        let calendar = Format.saCalendar
        let weekday = calendar.component(.weekday, from: now) - 1
        let hour = calendar.component(.hour, from: now)
        let today = hours[weekday]
        if hour < today.lowerBound { return (false, "Opens today at \(today.lowerBound):00") }
        if hour < today.upperBound { return (true, "Open today until \(today.upperBound):00") }
        return (false, "Opens tomorrow at \(hours[(weekday + 1) % 7].lowerBound):00")
    }

    struct ViewingDay: Identifiable, Hashable {
        let id: String
        let dayName: String
        let day: Int
        let times: [Date]
    }

    /// Hourly slots on the next days the branch is open, with at least two hours' notice.
    func viewingDays(count: Int = 7, now: Date = .now) -> [ViewingDay] {
        let calendar = Format.saCalendar
        let start = calendar.startOfDay(for: now)
        var days: [ViewingDay] = []
        var offset = 0
        while days.count < count && offset < 30 {
            defer { offset += 1 }
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let open = hours[calendar.component(.weekday, from: date) - 1]
            let times = (open.lowerBound..<open.upperBound)
                .compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: date) }
                .filter { $0.timeIntervalSince(now) >= 2 * 3600 }
            guard !times.isEmpty else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            days.append(ViewingDay(id: "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)",
                                   dayName: calendar.shortWeekdaySymbols[calendar.component(.weekday, from: date) - 1],
                                   day: parts.day ?? 0, times: times))
        }
        return days
    }
}
