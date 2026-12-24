import Foundation

// 지어낸 자료로 날짜 표시, 응답 모양, 주소 검사, 통신을 확인한다. 틀리면 멈춘다.
let seoul = TimeZone(identifier: "Asia/Seoul")!
let testNow = ISO8601DateFormatter().date(from: "2030-01-14T03:00:00Z")!
let testTomorrow = testNow.addingTimeInterval(86400)
let testPayload = Payload(
    title: "DAYLOG", sample: true, today: "2030-01-14",
    tiles: [
        .init(label: "수면", text: "11.5h", day: "2030-01-14"), .init(label: "HRV", text: "128ms", day: "2030-01-13"),
        .init(label: "쉴 때 심박", text: "101bpm", day: "2030-01-02"), .init(label: "운동", text: nil, day: nil),
    ],
    bars: .init(label: "운동 부하", values: [360, 0, nil, 0, 810, 270, 0, 990, nil, 630, 0, 900, 0, 450]))

func check(_ ok: Bool, _ what: String) { if !ok { print("틀림:", what); exit(1) } }

func runChecks() {
    check(Day.note("2030-01-14", now: testNow, zone: seoul) == nil, "오늘")
    check(Day.note("2030-01-13", now: testNow, zone: seoul) == "어제", "어제")
    check(Day.note("2030-01-02", now: testNow, zone: seoul) == "1/2", "더 전")
    check(Day.string(Day.nextMidnight(after: testNow, zone: seoul), zone: seoul) == "2030-01-15", "자정")
    check(Day.isDay("2028-02-29") && !Day.isDay("2030-02-30") && !Day.isDay("2030-1-14") && !Day.isDay("+030-01-14"), "날짜 모양")
    let later = ScreenData(testPayload, now: testTomorrow, zone: seoul)
    check(later.lastDay == "어제" && later.tiles[0].note == "어제" && later.tiles[3].note == nil, "하루 지난 화면")

    check(WidgetScreen.number(0) == "0" && WidgetScreen.number(0.4) == "<1" && WidgetScreen.number(50) == "50", "막대 숫자")
    check(testPayload.isValid, "맞는 모양")
    func broken(_ change: (inout Payload) -> Void) -> Bool { var p = testPayload; change(&p); return !p.isValid }
    check(broken { $0.bars.values.removeLast() }, "막대 13개")
    check(broken { $0.bars.values[0] = -1 }, "음수 막대")
    check(broken { $0.tiles = [] }, "칸 없음")
    check(broken { $0.tiles[0].text = "너무 긴 글자입니다" }, "긴 글자")
    check(broken { $0.tiles[0].day = nil }, "날짜 없는 값")
    var mine = testPayload
    mine.sample = nil
    check(ScreenData(testPayload, now: testNow, zone: seoul).badge == "예시", "예시 표시")
    check(ScreenData(testPayload, now: testNow, badge: "연결 안 됨", zone: seoul).badge == "예시 · 연결 안 됨", "예시와 끊김")
    check(ScreenData(mine, now: testNow, zone: seoul).badge == nil, "내 숫자에는 표시 없음")
    check(broken { $0.today = "2030-02-30" }, "없는 날")

    func ok(_ s: String) -> Bool { Connection(address: s, key: "").base != nil }
    check(ok("https://example.com") && ok("https://example.com:8443/widget") && ok("http://127.0.0.1:8788"), "되는 주소")
    for s in ["http://example.com", "http://localhost:8788", "http://127.0.0.1.example.com", "https://x@example.com", "https://example.com/?a=1", "example.com", "file:///etc", ""] {
        check(!ok(s), "막을 주소 " + s)
    }
    func key(_ k: String) -> Bool { Connection(address: "", key: k).hasValidKey }
    check(key(String(repeating: "a", count: 43)) && !key("짧음") && !key(String(repeating: "a", count: 40) + "\n"), "열쇠 모양")
}

/// 시험 서버(preview/fake.py)는 열쇠 첫 글자에 따라 다르게 답한다.
func runFetchChecks(base: String) async {
    for (k, want) in [("a", "ok"), ("b", "rejected"), ("c", "unavailable"), ("d", "unavailable"), ("e", "unavailable")] {
        var got = "ok"
        do { check(try await API.fetch(Connection(address: base, key: String(repeating: k, count: 43))).title == "DAYLOG", "받은 값") } catch FetchError.rejected {
            got = "rejected"
        } catch { got = "unavailable" }
        check(got == want, "통신 \(k): \(got)")
    }
}
