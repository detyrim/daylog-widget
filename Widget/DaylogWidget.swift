import SwiftUI
import WidgetKit

struct DayEntry: TimelineEntry {
    let date: Date
    let data: ScreenData
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DayEntry { DayEntry(date: .now, data: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        let found = context.isPreview ? .none : Vault.read()
        let data: ScreenData
        switch found {
        case .none: data = .sample
        case .locked: data = .empty("잠김")
        case .some(let c): data = Vault.last(for: c).map { ScreenData($0, now: .now) } ?? .empty("받는 중")
        }
        completion(DayEntry(date: .now, data: data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        Task {
            let now = Date.now
            let connection: Connection
            switch Vault.read() {
            case .none:
                return completion(Timeline(entries: [DayEntry(date: now, data: .sample)], policy: .never))
            case .locked:
                // 아직 못 읽을 뿐이다. 아무것도 지우지 않고 조금 뒤에 다시 본다.
                return completion(Timeline(entries: [DayEntry(date: now, data: .empty("잠김"))], policy: .after(now.addingTimeInterval(10 * 60))))
            case .some(let c): connection = c
            }
            var payload: Payload?
            var badge: String?
            var wait: TimeInterval = 60 * 60
            do {
                let fresh = try await API.fetch(connection)
                switch Vault.keep(fresh, for: connection) {
                case .saved: payload = fresh
                case .failed: (payload, wait) = (fresh, 5 * 60)
                case .gone:
                    // 거절된 적이 있는 열쇠면 다시 연결할 때까지 값을 보이지 않는다. 받는 사이에 연결이 바뀌었으면 곧 다시 받는다.
                    let same = Vault.read() == .some(connection)
                    (badge, wait) = same ? ("열쇠 확인", wait) : ("받는 중", 60)
                }
            } catch FetchError.rejected {
                if !Vault.revoke(connection) { wait = 5 * 60 }
                badge = "열쇠 확인"
            } catch {
                payload = Vault.last(for: connection)
                badge = "연결 안 됨"
            }
            // 자정에 "오늘"이 "어제"로 바뀌게 한 장 더 만들어 둔다
            let entries = [now, Day.nextMidnight(after: now)].map { date in
                DayEntry(date: date, data: payload.map { ScreenData($0, now: date, badge: badge) } ?? .empty(badge ?? "값 없음"))
            }
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(wait))))
        }
    }
}

struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    var body: some View {
        WidgetScreen(data: entry.data, wide: family == .systemMedium)
            .privacySensitive()
            .containerBackground(Look.card, for: .widget)
    }
}

@main
struct DaylogWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DaylogWidget", provider: Provider()) { EntryView(entry: $0) }
            .configurationDisplayName("Daylog")
            .description("내 숫자 네 개와 14일 막대")
            .supportedFamilies([.systemSmall, .systemMedium])
            .contentMarginsDisabled()
    }
}
