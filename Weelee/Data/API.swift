import Foundation

/// An error whose message can be shown to the person using the app.
struct APIError: LocalizedError, Equatable {
    let status: Int
    let message: String
    var errorDescription: String? { message }
    var isOffline: Bool { status == 0 }

    static let generic = "Something went wrong. Please try again."
    static let offline = APIError(status: 0, message: "We can’t reach Weelee. Check your connection and try again.")
}

extension Error {
    /// Text that is safe to show on screen.
    var displayText: String { (self as? APIError)?.message ?? APIError.generic }
    var isOffline: Bool { (self as? APIError)?.isOffline ?? false }
}

/// Talks to weeleeapi. Every call is async and throws an `APIError`.
final class API {
    static let shared = API()

    /// From the `WEELEE_API_URL` build setting, through Info.plist: localhost in Debug (the simulator on this Mac),
    /// the live server in Release.
    let baseURL: String = {
        let configured = Bundle.main.object(forInfoDictionaryKey: "WeeleeAPIURL") as? String ?? "http://localhost:3002"
        return configured.hasSuffix("/") ? String(configured.dropLast()) : configured
    }()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func photoURL(_ path: String?, width: Int) -> URL? {
        guard let path else { return nil }
        return URL(string: "\(baseURL)\(path)&w=\(width)")
    }

    func sellPhotoRequest(sellId: Int, slot: Slot, version: Int) -> URLRequest? {
        guard let url = URL(string: "\(baseURL)/api/sell/\(sellId)/photos/\(slot.rawValue)?v=\(version)") else { return nil }
        var request = URLRequest(url: url)
        if let token = Session.shared.token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return request
    }

    // MARK: Core request

    private struct ErrorBody: Decodable { let error: String? }
    private struct Empty: Decodable {}

    @discardableResult
    private func send(_ path: String, method: String = "GET", body: Data? = nil, contentType: String? = nil, timeout: TimeInterval = 15) async throws -> Data {
        guard let url = URL(string: "\(baseURL)/api\(path)") else { throw APIError(status: 0, message: APIError.generic) }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        request.httpBody = body
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        let token = Session.shared.token
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.offline
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            // A login that has expired on the server is forgotten here too.
            if status == 401, let token, Session.shared.token == token { Session.shared.signOutLocally() }
            let message = (try? decoder.decode(ErrorBody.self, from: data))?.error ?? APIError.generic
            throw APIError(status: status, message: message)
        }
        return data
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try decode(try await send(path))
    }

    private func json<T: Decodable>(_ path: String, method: String = "POST", _ payload: some Encodable) async throws -> T {
        try decode(try await send(path, method: method, body: try encoder.encode(payload), contentType: "application/json"))
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do { return try decoder.decode(T.self, from: data) } catch { throw APIError(status: -1, message: APIError.generic) }
    }

    // MARK: Cars

    struct HomeSection: Decodable, Identifiable {
        let title: String
        let filters: [String: JSONValue]
        let cars: [CarCard]
        var id: String { title }
    }
    private struct Home: Decodable { let sections: [HomeSection] }
    private struct Cars: Decodable { let cars: [CarCard] }
    private struct Suggestions: Decodable { let suggestions: [Suggestion] }

    func home() async throws -> [HomeSection] { (try await get("/home") as Home).sections }

    func recommended(viewed: [Int], saved: [Int], limit: Int = 10) async throws -> [CarCard] {
        let v = viewed.map(String.init).joined(separator: ","), s = saved.map(String.init).joined(separator: ",")
        return (try await get("/recommended?viewed=\(v)&saved=\(s)&limit=\(limit)") as Cars).cars
    }

    func filterOptions() async throws -> FilterOptions { try await get("/filters") }

    func cars(_ filters: Filters, limit: Int = 20, offset: Int = 0) async throws -> CarList {
        let query = filters.query
        return try await get("/cars?\(query)\(query.isEmpty ? "" : "&")limit=\(limit)&offset=\(offset)")
    }

    func count(_ filters: Filters) async throws -> Int { try await cars(filters, limit: 0).total }

    func newest(_ filters: Filters) async throws -> CarList {
        var f = filters
        f.sort = .newest
        return try await cars(f, limit: 50)
    }

    func cars(ids: [Int]) async throws -> [CarCard] {
        guard !ids.isEmpty else { return [] }
        return (try await get("/cars?ids=\(ids.map(String.init).joined(separator: ","))&limit=200") as CarList).cars
    }

    /// Car pages are kept for the session, since the photos, specs and finance screens all need the same car.
    private var carCache: [Int: CarPage] = [:]

    func cachedCar(_ id: Int) -> CarPage? { carCache[id] }

    func car(_ id: Int) async throws -> CarPage {
        if let page = carCache[id] { return page }
        let page: CarPage = try await get("/cars/\(id)")
        carCache[id] = page
        return page
    }

    func suggest(_ text: String) async throws -> [Suggestion] {
        let q = text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text
        return (try await get("/suggest?q=\(q)") as Suggestions).suggestions
    }

    // MARK: Login and profile

    struct LoginStart: Decodable {
        let email: String?
        let demoCode: String?

        /// A demo server (DEMO_LOGIN=1, no email set up) hands the code back. Only debug builds show it,
        /// so an App Store build never signs anyone in without their email, even against a misconfigured server.
        var shownCode: String? {
            #if DEBUG
            return demoCode.flatMap { $0.isEmpty ? nil : $0 }
            #else
            return nil
            #endif
        }
    }
    struct LoginDone: Decodable { let token: String; let user: User }

    func startLogin(email: String) async throws -> LoginStart { try await json("/login", ["email": email]) }

    func verifyLogin(email: String, code: String) async throws -> LoginDone {
        try await json("/login/verify", ["email": email, "code": code])
    }

    func logout() async { _ = try? await send("/logout", method: "POST") }

    func me() async throws -> User { try await get("/me") }

    struct ProfileUpdate: Encodable {
        var firstName: String, lastName: String, phone: String, area: String, contactBy: ContactBy, marketing: Bool
    }
    func saveProfile(_ update: ProfileUpdate) async throws -> User { try await json("/me", method: "PUT", update) }

    func deleteAccount() async throws { try await send("/me", method: "DELETE") }

    // MARK: Activity

    func activity() async throws -> Activity { try await get("/activity") }

    struct NewEnquiry: Encodable {
        var kind: EnquiryKind
        var topic: String
        var message: String
        var contactBy: ContactBy
        var vehicleId: Int?
        var viewingAt: String?
    }
    func sendEnquiry(_ enquiry: NewEnquiry) async throws -> Enquiry { try await json("/enquiries", enquiry) }

    func enquiry(_ id: Int) async throws -> Enquiry { try await get("/enquiries/\(id)") }

    func reply(to id: Int, message: String) async throws -> Enquiry {
        try await json("/enquiries/\(id)/messages", ["message": message])
    }

    // MARK: Selling

    struct NewSell: Encodable {
        let category: SellCategory?
        let year: Int?
        let make: String
        let model: String
        let variant: String
        let mileageKm: Int?
        let colour: String
        let fuel: String?
        let gearbox: String?
        let condition: String?
        let hasPapers: Bool?
        let warranty: Bool?
        let isOwner: Bool?
        let financed: Bool?
        let settlement: Int?
        let name: String
        let email: String
        let location: String
        let when: String?
        let alsoBuying: Bool
    }
    func sell(_ request: NewSell) async throws -> SellRequest { try await json("/sell", request) }

    func sellRequest(_ id: Int) async throws -> SellRequest { try await get("/sell/\(id)") }

    func uploadSellPhoto(sellId: Int, slot: Slot, jpeg: Data) async throws {
        try await send("/sell/\(sellId)/photos/\(slot.rawValue)", method: "PUT", body: jpeg, contentType: "image/jpeg", timeout: 60)
    }

    func acceptOffer(sellId: Int, offerId: Int) async throws -> SellRequest {
        try decode(try await send("/sell/\(sellId)/offers/\(offerId)/accept", method: "POST"))
    }
}
