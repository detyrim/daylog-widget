import SwiftUI

// 위젯 화면. 판단이나 점수는 넣지 않고 받은 값만 보인다.
// 없는 값은 "—", 부하가 0인 날(쉰 날 포함)은 옅은 밑줄, 모르는 날은 점선 동그라미.

struct ScreenData {
    struct Tile { var label: String; var text: String?; var note: String? }
    var title: String
    /// 오른쪽 위 글자 ("예시", "열쇠 확인", "연결 안 됨"). 평소에는 없다.
    var badge: String?
    var tiles: [Tile]
    var barsLabel: String
    var bars: [Double?]
    /// 마지막 막대의 날 이름 ("오늘", "어제", "12/22")
    var lastDay: String

    init(_ payload: Payload, now: Date, badge: String? = nil, zone: TimeZone = .current) {
        title = payload.title
        // 지어낸 숫자는 연결된 뒤에도 늘 "예시"라고 적는다
        self.badge = payload.sample == true ? (badge.map { "예시 · \($0)" } ?? "예시") : badge
        tiles = payload.tiles.map { t in
            Tile(label: t.label, text: t.text, note: t.text == nil ? nil : t.day.flatMap { Day.note($0, now: now, zone: zone) })
        }
        barsLabel = payload.bars.label
        bars = payload.bars.values
        lastDay = Day.note(payload.today, now: now, zone: zone) ?? "오늘"
    }

    /// 받은 값이 하나도 없을 때
    static func empty(_ badge: String) -> ScreenData {
        var d = sample
        d.badge = badge
        d.tiles = d.tiles.map { Tile(label: $0.label) }
        d.bars = Array(repeating: nil, count: 14)
        return d
    }

    /// 모두 지어낸 숫자다.
    static var sample: ScreenData {
        let today = Day.string(.now)
        return ScreenData(
            Payload(
                title: "DAYLOG", sample: true, today: today,
                tiles: [
                    .init(label: "수면", text: "6.7h", day: today), .init(label: "HRV", text: "60ms", day: today),
                    .init(label: "쉴 때 심박", text: "55bpm", day: today), .init(label: "운동", text: "45분", day: today),
                ],
                bars: .init(label: "운동 부하", values: [40, 0, 120, 0, 90, 30, 0, 110, nil, 70, 0, 100, 0, 50])),
            now: .now)
    }
}

enum Look {
    static let card = Color(hex: 0xFBF8F0)
    static let field = Color(hex: 0xE5DFC9)
    static let deep = Color(hex: 0x2E3320)
    static let olive = Color(hex: 0x63702F)
    static let sage = Color(hex: 0x8E9560)
    static let khaki = Color(hex: 0xC7B98A)
    static let track = Color(hex: 0xD5CBAC)
    static let ink2 = Color(hex: 0x6B6554)

    static func mono(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "SpaceMono-Bold" : "SpaceMono-Regular", fixedSize: size)
    }

    /// 14일 가운데 가장 큰 날에 견준 크기만 나타낸다. 좋고 나쁨이 아니다.
    static func tone(_ value: Double, max: Double) -> Color {
        let r = max > 0 ? value / max : 0
        if r >= 0.8 { return deep }
        if r >= 0.5 { return olive }
        if r >= 0.25 { return sage }
        return value > 0 ? khaki : track
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct WidgetScreen: View {
    let data: ScreenData
    let wide: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                ForEach(Array(data.tiles.prefix(wide ? 4 : 2).enumerated()), id: \.offset) { _, t in tile(t) }
            }
            Spacer(minLength: 4)
            HStack {
                Text(wide ? "\(data.barsLabel) · 14일" : data.barsLabel)
                    .font(Look.mono(10)).foregroundStyle(Look.ink2)
                Spacer(minLength: 2)
                Text(data.lastDay + " " + ((data.bars.last ?? nil).map(Self.number) ?? "—"))
                    .font(Look.mono(10, bold: true)).foregroundStyle(Look.deep)
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            bars.frame(height: 34).padding(.top, 3).accessibilityHidden(true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    static func number(_ value: Double) -> String { value > 0 && value < 1 ? "<1" : String(format: "%.0f", value) }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(data.title).font(Look.mono(13, bold: true)).foregroundStyle(Look.deep)
            Spacer(minLength: 4)
            if let badge = data.badge { Text(badge).font(Look.mono(10)).foregroundStyle(Look.olive) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }

    private func tile(_ t: ScreenData.Tile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(t.note.map { "\(t.label) \($0)" } ?? t.label).font(Look.mono(9.5)).foregroundStyle(Look.ink2)
            Text(t.text ?? "—").font(Look.mono(18, bold: true)).foregroundStyle(Look.deep)
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 47)
        .background(Look.field, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var bars: some View {
        let top = max(1, data.bars.compactMap { $0 }.max() ?? 0)
        return GeometryReader { geo in
            HStack(alignment: .bottom, spacing: wide ? 5 : 3) {
                ForEach(data.bars.indices, id: \.self) { i in
                    if let value = data.bars[i] {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Look.tone(value, max: top))
                            // 0은 얇은 밑줄, 조금이라도 있으면 그보다 높게
                            .frame(height: value > 0 ? max(5, geo.size.height * value / top) : 2)
                    } else {
                        Circle().stroke(Look.ink2, style: StrokeStyle(lineWidth: 1, dash: [1.6, 1.4]))
                            .frame(width: 6, height: 6).frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}
