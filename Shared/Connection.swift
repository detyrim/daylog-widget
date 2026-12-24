import Foundation
import Security

/// 어디에 묻고 어떤 열쇠를 보내는지. 둘을 한 덩어리로 보관해서, 열쇠가 다른 주소로 나갈 일이 없게 한다.
struct Connection: Codable, Equatable {
    /// 연결할 때마다 새로 만든다. 다시 연결하면 예전에 받은 값과 섞이지 않는다.
    var id = UUID()
    var address: String
    var key: String

    /// http는 맥에서 시험할 때(시뮬레이터) 127.0.0.1만 된다. 진짜 아이폰에서는 https만 받는다.
    private static var allowsLocal: Bool {
        #if targetEnvironment(simulator) || os(macOS)
            true
        #else
            false
        #endif
    }

    var base: URL? {
        guard let parts = URLComponents(string: address), let host = parts.host, !host.isEmpty,
            parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil
        else { return nil }
        let here = Self.allowsLocal && host == "127.0.0.1"
        guard parts.scheme == "https" || (parts.scheme == "http" && here) else { return nil }
        return parts.url
    }

    var hasValidKey: Bool {
        (32...256).contains(key.count) && key.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_".contains($0)) }
    }
}

/// 연결 정보와 마지막으로 받은 값을 키체인에 둔다. 앱과 위젯이 함께 읽고, 앱이 둘 다 지울 수 있다.
/// 이 기기에만 있고 iCloud나 백업으로 옮겨 가지 않는다.
enum Vault {
    /// "없다"와 "지금은 못 읽는다"(재부팅 뒤 첫 잠금 해제 전)는 다르다.
    enum Found: Equatable { case none, locked, some(Connection) }

    /// 연결 정보와 받은 값을 서로 다른 묶음에 둔다. 받은 값만 한꺼번에 지울 수 있게.
    private static let main = "daylog-widget", received = "daylog-widget.received"

    private static func item(_ account: String?, in service: String) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecUseDataProtectionKeychain: true,
        ]
        query[kSecAttrAccount] = account
        return query
    }

    private static let place = item("connection", in: main)
    /// 받은 값은 연결 번호를 이름으로 따로 둔다. 옛 연결이 새 연결의 값을 읽거나 지울 수 없다.
    private static func slot(_ connection: Connection) -> [CFString: Any] { item(connection.id.uuidString, in: received) }

    private static func load(_ item: [CFString: Any]) -> (OSStatus, Data?) {
        var query = item
        query[kSecReturnData] = true
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        return (status, out as? Data)
    }

    private static func add(_ data: Data, _ item: [CFString: Any]) -> Bool {
        var new = item
        new[kSecValueData] = data
        new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
    }

    /// 있는 자리만 고쳐 쓴다. 지워진 자리를 다시 만들지 않는다.
    private static func update(_ data: Data, _ item: [CFString: Any]) -> OSStatus {
        SecItemUpdate(item as CFDictionary, [kSecValueData: data] as CFDictionary)
    }

    private static func gone(_ item: [CFString: Any]) -> Bool {
        [errSecSuccess, errSecItemNotFound].contains(SecItemDelete(item as CFDictionary))
    }

    static func read() -> Found {
        let (status, data) = load(place)
        if status == errSecItemNotFound { return .none }
        guard status == errSecSuccess, let data else { return .locked }
        return (try? JSONDecoder().decode(Connection.self, from: data)).map(Found.some) ?? .none
    }

    /// 예전 것을 모두 지우고 새로 연결한다. 받은 값을 둘 자리도 여기서만 만든다.
    static func save(_ connection: Connection) -> Bool {
        guard let data = try? JSONEncoder().encode(connection) else { return false }
        return removeAll() && add(Data(), slot(connection)) && add(data, place)
    }

    /// 연결이 안 될 때 날짜와 함께 보일 값
    static func last(for connection: Connection) -> Payload? {
        guard let data = load(slot(connection)).1, let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.isValid
        else { return nil }
        return payload
    }

    /// gone은 연결이 끊겼거나 열쇠가 거절돼 둘 자리가 없다는 뜻이다. 그때 받은 값은 보이지도 않는다. failed면 예전 값이 그 날짜 그대로 남고, 다음에 받을 때 다시 적는다.
    enum Kept { case saved, gone, failed }

    @discardableResult
    static func keep(_ payload: Payload, for connection: Connection) -> Kept {
        guard let data = try? JSONEncoder().encode(payload) else { return .failed }
        switch update(data, slot(connection)) {
        case errSecSuccess: return .saved
        case errSecItemNotFound: return .gone
        default: return .failed
        }
    }

    /// 거절된 열쇠: 받은 값을 자리째 지운다. 먼저 떠난 요청의 답이 늦게 와도 남을 곳이 없다.
    /// 다시 쓰려면 새로 연결해야 한다. 못 지웠으면 false이고, 부른 쪽이 다시 해야 한다.
    static func revoke(_ connection: Connection) -> Bool { gone(slot(connection)) }

    /// 받은 값을 먼저, 연결 정보를 마지막에 지운다. 중간에 실패하면 연결이 남아 있어 다시 누를 수 있다. 앱만 부른다.
    static func removeAll() -> Bool { gone(item(nil, in: received)) && gone(place) }
}

enum FetchError: Error { case rejected, unavailable }

enum API {
    /// 열쇠가 다른 주소로 따라가지 않게 넘겨주기(redirect)를 받지 않는다.
    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
        ) { completionHandler(nil) }
    }

    static func fetch(_ connection: Connection) async throws -> Payload {
        guard let base = connection.base, connection.hasValidKey else { throw FetchError.unavailable }
        var request = URLRequest(url: base.appending(path: "api/widget"), timeoutInterval: 15)
        request.setValue("Bearer \(connection.key)", forHTTPHeaderField: "Authorization")
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, response) = try? await session.data(for: request) else { throw FetchError.unavailable }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw FetchError.rejected }
        guard status == 200, data.count < 20_000, let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.isValid
        else { throw FetchError.unavailable }
        return payload
    }
}
