import Darwin
import Foundation

/// Serial, ephemeral IPv4 listener for the driver's HTTP requests only.
final class FakeServer {
    enum Mode { case correct, assign, malformed, unavailable }
    let baseURL: String
    private let source: DispatchSourceRead

    init(_ mode: Mode) throws {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.ENFILE) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var size = socklen_t(address.sin_len)
        let bound = withUnsafeMutablePointer(to: &address) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, size) == 0 && getsockname(fd, $0, &size) == 0
            }
        }
        guard bound, listen(fd, 8) == 0 else {
            let error = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            close(fd)
            throw error
        }
        let host = "127.0.0.1:\(UInt16(bigEndian: address.sin_port))"
        baseURL = "http://" + host
        let queue = DispatchQueue(label: "tally.fake")
        source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        var counts = [0, 0] // accessed only by this serial event handler
        source.setEventHandler {
            let peer = accept(fd, nil, nil)
            guard peer >= 0 else { return }
            let connection = FileHandle(fileDescriptor: peer, closeOnDealloc: true)
            defer { try? connection.close() }
            let response = Self.handle(connection, host: host, mode: mode, counts: &counts)
            try? connection.write(contentsOf: response)
        }
        source.setCancelHandler { close(fd) }
        source.resume()
    }

    deinit { source.cancel() }

    private static func handle(_ connection: FileHandle, host: String, mode: Mode, counts: inout [Int]) -> Data {
        func response(_ status: String, _ body: String, stale: Bool = false) -> Data {
            let marker = stale ? "Tally-Stale: 1\r\n" : ""
            let headers = "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\n\(marker)Connection: close\r\n\r\n"
            return Data((headers + body).utf8)
        }
        let bad = response("400 Bad Request", #"{"error":"bad_request"}"#)
        var bytes = Data()
        let separator = Data("\r\n\r\n".utf8)
        while bytes.range(of: separator) == nil {
            let chunk = connection.availableData
            guard !chunk.isEmpty else { return bad }
            bytes.append(chunk)
        }
        guard let split = bytes.range(of: separator) else { return bad }
        let lines = String(decoding: bytes[..<split.lowerBound], as: UTF8.self).components(separatedBy: "\r\n")
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { return bad }
            headers[parts[0].lowercased()] = parts[1].trimmingCharacters(in: .whitespaces)
        }
        guard headers["host"] == host, headers["transfer-encoding"] == nil,
              let length = Int(headers["content-length"] ?? "0"), length >= 0 else { return bad }
        var body = Data(bytes[split.upperBound...])
        while body.count < length {
            let chunk = connection.availableData
            guard !chunk.isEmpty else { return bad }
            body.append(chunk)
        }
        guard body.count == length else { return bad }
        if mode == .unavailable { return bad }
        if mode == .malformed { return response("200 OK", #"{"total":0,"counts":[0]}"#) }
        var stale = false
        switch lines.first {
        case "POST /reset HTTP/1.1":
            guard body.isEmpty else { return bad }
            counts = [0, 0]
        case "GET /state HTTP/1.1":
            guard body.isEmpty else { return bad }
        case "POST /submit HTTP/1.1":
            guard headers["content-type"] == "application/json",
                  let fields = try? JSONDecoder().decode([String: Int].self, from: body),
                  fields.count == 2, let d = fields["device"], let c = fields["count"],
                  (0...1).contains(d), (0...3).contains(c) else { return bad }
            stale = c < counts[d]
            counts[d] = mode == .assign ? c : max(counts[d], c)
        default: return response("404 Not Found", #"{"error":"not_found"}"#)
        }
        return response("200 OK", #"{"total":\#(counts[0] + counts[1]),"counts":[\#(counts[0]),\#(counts[1])]}"#, stale: stale)
    }
}
