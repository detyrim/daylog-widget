import AppKit
import CoreText
import SwiftUI

// 맥에서 확인을 돌리고 위젯 화면을 그림으로 뽑는다. 앱에는 들어가지 않는다. 부르는 법은 preview/run.sh

let args = CommandLine.arguments
for name in ["SpaceMono-Regular.ttf", "SpaceMono-Bold.ttf"] {
    let url = URL(fileURLWithPath: args[1]).appendingPathComponent(name)
    precondition(CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil), "글꼴을 못 읽음: \(name)")
}

func framed(_ data: ScreenData, wide: Bool) -> some View {
    WidgetScreen(data: data, wide: wide)
        .frame(width: wide ? 342 : 162, height: 162).background(Look.card).clipShape(RoundedRectangle(cornerRadius: 26))
}

func draw(_ view: some View, to path: String) {
    let renderer = MainActor.assumeIsolated {
        let r = ImageRenderer(content: view.padding(24).background(Color(hex: 0x5B6B55)))
        r.scale = 3
        return r.cgImage
    }
    try! NSBitmapImageRep(cgImage: renderer!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

runChecks()
await runFetchChecks(base: args[3])
draw(HStack(spacing: 24) { framed(.sample, wide: false); framed(.sample, wide: true) }, to: args[2] + "/widget.png")
draw(
    HStack(spacing: 24) {
        framed(ScreenData(testPayload, now: testTomorrow, badge: "연결 안 됨", zone: seoul), wide: false)
        framed(ScreenData(testPayload, now: testNow, zone: seoul), wide: true)
    }, to: args[2] + "/states.png")
print("확인 통과, 그림 저장됨")
