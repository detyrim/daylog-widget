import SwiftUI
import WidgetKit

@main
struct DaylogApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}

/// 주소와 열쇠를 넣는 화면 하나뿐이다. 연결되면 받은 값을 위젯 모양 그대로 보여 준다.
struct HomeView: View {
    @Environment(\.scenePhase) private var phase
    @State private var saved: Connection?
    /// 연결해 둔 폰에서는 지어낸 예시 숫자를 보이지 않는다. 받기 전에는 빈칸이다.
    @State private var data = ScreenData.empty("받는 중")
    @State private var address = ""
    @State private var key = ""
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                WidgetScreen(data: data, wide: true)
                    .frame(maxWidth: 342).frame(height: 162)
                    .background(Look.card, in: RoundedRectangle(cornerRadius: 26))
                    .privacySensitive()
                if let saved {
                    Text(saved.base?.host() ?? "").font(.subheadline).foregroundStyle(Look.ink2)
                    Button("새로 받기") { Task { await refresh() } }.disabled(busy)
                    Button("연결 끊기", role: .destructive) { disconnect() }.disabled(busy)
                } else {
                    Group {
                        TextField("서버 주소 (https://…)", text: $address).keyboardType(.URL).textContentType(.URL)
                        SecureField("열쇠 붙여넣기", text: $key)
                    }
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(14).background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                    .frame(maxWidth: 342)
                    Button(busy ? "확인하는 중" : "연결") { Task { await connect() } }
                        .disabled(busy || address.isEmpty || key.isEmpty)
                }
                Text(message).font(.footnote).foregroundStyle(Look.ink2)
            }
            .padding(24).frame(maxWidth: .infinity)
        }
        .font(.headline).tint(Look.olive)
        .background(Look.field)
        .preferredColorScheme(.light)
        .onChange(of: phase, initial: true) { _, now in
            if now == .active { Task { await start() } }
        }
    }

    private func start() async {
        guard !busy else { return }
        switch Vault.read() {
        case .none: (saved, data) = (nil, .sample)
        case .locked: message = "아직 열쇠를 읽을 수 없습니다. 잠시 뒤 다시 열어 주세요."
        case .some(let c):
            if saved != c { (saved, data) = (c, Vault.last(for: c).map { ScreenData($0, now: .now) } ?? .empty("받는 중")) }
            await refresh()
        }
    }

    /// 맞는 열쇠인지 서버에 한 번 물어본 뒤에만 저장한다.
    private func connect() async {
        let trim = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let new = Connection(address: trim(address), key: trim(key))
        guard new.base != nil else { message = "https로 시작하는 주소를 넣어 주세요."; return }
        guard new.hasValidKey else { message = "열쇠 모양이 아닙니다."; return }
        guard let payload = await ask(new) else { return }
        guard Vault.save(new) else { message = "폰에 저장하지 못했습니다."; return }
        (key, address, saved) = ("", "", new)
        show(payload, for: new, message: "연결했습니다. 홈 화면에 위젯을 더해 보세요.")
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func refresh() async {
        guard let saved, !busy else { return }
        if let payload = await ask(saved), self.saved == saved {
            show(payload, for: saved, message: "")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 둘 자리가 있을 때만 화면에 보인다. 거절된 열쇠의 늦은 답은 보이지 않는다.
    private func show(_ payload: Payload, for connection: Connection, message text: String) {
        switch Vault.keep(payload, for: connection) {
        case .saved: (data, message) = (ScreenData(payload, now: .now), text)
        case .failed: (data, message) = (ScreenData(payload, now: .now), "받았지만 폰에 저장하지 못했습니다. 새로 받기를 눌러 주세요.")
        case .gone: (data, message) = (.empty("열쇠 확인"), "거절된 적이 있는 열쇠입니다. 연결을 끊고 다시 연결해 주세요.")
        }
    }

    private func ask(_ connection: Connection) async -> Payload? {
        busy = true
        defer { busy = false }
        do { return try await API.fetch(connection) } catch FetchError.rejected {
            message = saved == nil ? "서버가 이 열쇠를 받지 않습니다." : "서버가 이 열쇠를 받지 않습니다. 연결을 끊고 다시 연결해 주세요."
            if saved != nil {
                if !Vault.revoke(connection) { message = "열쇠가 거절됐는데 예전 값을 지우지 못했습니다. 연결 끊기를 눌러 주세요." }
                data = .empty("열쇠 확인")
            }
        } catch {
            message = "서버에 연결하지 못했습니다."
            if let saved { data = Vault.last(for: saved).map { ScreenData($0, now: .now, badge: "연결 안 됨") } ?? .empty("연결 안 됨") }
        }
        return nil
    }

    private func disconnect() {
        guard Vault.removeAll() else { message = "다 지우지 못했습니다. 다시 눌러 주세요."; return }
        (saved, data, message) = (nil, .sample, "이 폰에서 주소, 열쇠, 받은 값을 지웠습니다.")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
