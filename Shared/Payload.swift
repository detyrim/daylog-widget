import Foundation

/// 서버가 돌려주는 값 (GET <주소>/api/widget). 칸 이름과 글자는 서버가 정한다.
struct Payload: Codable, Equatable {
    struct Tile: Codable, Equatable {
        var label: String
        /// 없으면 "—"
        var text: String?
        /// 그 값의 날짜. 값이 있으면 꼭 있어야 한다. 오늘이 아니면 이름 옆에 붙는다.
        var day: String?
    }
    struct Bars: Codable, Equatable {
        var label: String
        /// 오래된 날부터 14개. 0은 부하가 0인 날(쉰 날 포함), null은 모르는 날
        var values: [Double?]
    }
    var title: String
    /// 지어낸 숫자면 true. 화면에 "예시"라고 적는다.
    var sample: Bool?
    var today: String
    var tiles: [Tile]
    var bars: Bars

    /// 화면이 깨지거나 엉뚱한 응답이 그려지지 않게, 모양이 맞을 때만 받는다.
    var isValid: Bool {
        (1...12).contains(title.count) && Day.isDay(today)
            && (1...4).contains(tiles.count)
            && tiles.allSatisfy { (1...8).contains($0.label.count) && ($0.text?.count ?? 1) <= 8 && ($0.day.map(Day.isDay) ?? ($0.text == nil)) }
            && (1...12).contains(bars.label.count) && bars.values.count == 14
            && bars.values.allSatisfy { $0.map { $0.isFinite && $0 >= 0 && $0 < 1_000_000 } ?? true }
    }
}

enum Day {
    static func calendar(_ zone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    static func string(_ date: Date, zone: TimeZone = .current) -> String {
        let p = calendar(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }

    static func isDay(_ text: String) -> Bool {
        let p = text.split(separator: "-", omittingEmptySubsequences: false)
        guard text.utf8.count == 10, p.map(\.count) == [4, 2, 2], text.allSatisfy({ $0 == "-" || ("0"..."9").contains($0) }),
            let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2])
        else { return false }
        return DateComponents(calendar: calendar(), year: y, month: m, day: d).isValidDate
    }

    static func nextMidnight(after date: Date, zone: TimeZone = .current) -> Date {
        let c = calendar(zone)
        return c.date(byAdding: .day, value: 1, to: c.startOfDay(for: date))!
    }

    /// 오늘이면 nil, 어제면 "어제", 그 밖에는 "12/22"
    static func note(_ day: String, now: Date, zone: TimeZone = .current) -> String? {
        if day == string(now, zone: zone) { return nil }
        if day == string(calendar(zone).date(byAdding: .day, value: -1, to: now)!, zone: zone) { return "어제" }
        let p = day.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? "\(p[1])/\(p[2])" : "—"
    }
}
