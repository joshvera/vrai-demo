import Foundation

/// The server's actual observation. Never infer a total or merge counts here.
public struct TallyState: Codable, Equatable, Sendable {
    public let total: Int
    public let counts: [Int]

    public init(total: Int, counts: [Int]) throws {
        guard counts.count == 2, counts.allSatisfy({ (0...3).contains($0) }),
              (0...6).contains(total) else { throw URLError(.cannotParseResponse) }
        self.total = total
        self.counts = counts
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(total: fields.decode(Int.self, forKey: .total),
                      counts: fields.decode([Int].self, forKey: .counts))
    }
}

/// Shared loopback transport. Use http://127.0.0.1:PORT as the base URL.
@MainActor
public final class HTTPTransport: TallyTransport {
    private let baseURL: URL
    private let session: URLSession

    /// Drive serializes requests and observes this alongside the last successful body.
    public private(set) var lastResponseWasStale = false

    public init(baseURL: URL) throws {
        guard baseURL.scheme == "http", baseURL.host == "127.0.0.1",
              ["", "/"].contains(baseURL.path), baseURL.query == nil, baseURL.fragment == nil,
              baseURL.user == nil, baseURL.password == nil,
              (1...65535).contains(baseURL.port ?? 80) else { throw URLError(.badURL) }
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
    }

    public func submit(_ message: Submission) async throws -> Delivery {
        .delivered(try await post(message))
    }

    /// Direct submission for the server model and explicit delivery of queued messages.
    public func post(_ message: Submission) async throws -> TallyState {
        try await request("submit", body: JSONEncoder().encode(message))
    }

    public func state() async throws -> TallyState {
        try await request("state")
    }

    /// For exclusive campaigns only. Clears both devices.
    public func reset() async throws -> TallyState {
        try await request("reset", body: Data())
    }

    private func request(_ path: String, body: Data? = nil) async throws -> TallyState {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.setValue("close", forHTTPHeaderField: "Connection")
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            if !body.isEmpty {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        let (data, response) = try await session.data(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let state = try JSONDecoder().decode(TallyState.self, from: data)
        // API.md mandates a compact body, exact keys and decimal integers.
        let expected = #"{"total":\#(state.total),"counts":[\#(state.counts[0]),\#(state.counts[1])]}"#
        guard data.elementsEqual(expected.utf8) else { throw URLError(.cannotParseResponse) }
        switch http.value(forHTTPHeaderField: "Tally-Stale") {
        case nil: lastResponseWasStale = false
        case "1": lastResponseWasStale = true
        default: throw URLError(.cannotParseResponse)
        }
        return state
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
