import Darwin
import Foundation

enum Request {
    case state
    case reset
    case submit(device: Int, count: Int)
}

enum Failure: Error {
    case badRequest
    case notFound
}

private func isToken(_ token: Substring) -> Bool {
    !token.isEmpty && token.utf8.allSatisfy {
        (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
            || "!#$%&'*+-.^_`|~".utf8.contains($0)
    }
}

// API.md permits just two literal keys and single-digit values.
private func submit(_ body: String) throws(Failure) -> Request {
    let whitespace = CharacterSet(charactersIn: " \t\r\n")
    let object = body.trimmingCharacters(in: whitespace)
    guard object.first == "{", object.last == "}" else { throw .badRequest }
    var device: Int?
    var count: Int?
    let fields = object.dropFirst().dropLast().split(separator: ",", omittingEmptySubsequences: false)
    guard fields.count == 2 else { throw .badRequest }
    for field in fields {
        let pair = field.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard pair.count == 2 else { throw .badRequest }
        let value = pair[1].trimmingCharacters(in: whitespace)
        guard ["-0", "0", "1", "2", "3"].contains(value), let number = Int(value) else {
            throw .badRequest
        }
        switch pair[0].trimmingCharacters(in: whitespace) {
        case "\"device\"" where number <= 1: device = number
        case "\"count\"": count = number
        default: throw .badRequest
        }
    }
    guard let device, let count else { throw .badRequest }
    return .submit(device: device, count: count)
}

struct Reader {
    let socket: Int32
    private var buffer = Data()

    init(socket: Int32) {
        self.socket = socket
    }

    private mutating func receive() throws(Failure) {
        var bytes = [UInt8](repeating: 0, count: 8192)
        let size = recv(socket, &bytes, bytes.count, 0)
        guard size > 0 else { throw .badRequest }
        buffer.append(contentsOf: bytes.prefix(size))
    }

    private mutating func line() throws(Failure) -> String {
        while !buffer.contains(10) { try receive() }
        let bytes = buffer.prefix { $0 != 10 }
        guard bytes.last == 13,
            bytes.dropLast().allSatisfy({ $0 == 9 || ($0 >= 32 && $0 != 127) }),
            let line = String(data: bytes.dropLast(), encoding: .utf8)
        else { throw .badRequest }
        buffer.removeFirst(bytes.count + 1)
        return line
    }

    mutating func request() throws(Failure) -> Request {
        let fields = try line().split(separator: " ", omittingEmptySubsequences: false)
        guard fields.count == 3, fields[2] == "HTTP/1.1", isToken(fields[0]),
            !fields[1].isEmpty, !fields[1].contains("\t")
        else { throw .badRequest }

        var length: UInt64?
        while true {
            let header = try line()
            if header.isEmpty { break }
            let bytes = header.utf8
            guard let colon = bytes.firstIndex(of: 0x3A) else { throw .badRequest }
            let name = header[..<colon]
            guard isToken(name) else { throw .badRequest }
            switch name.lowercased() {
            case "transfer-encoding": throw .badRequest
            case "content-length":
                let raw = bytes[bytes.index(after: colon)...]
                let value = String(decoding: raw, as: UTF8.self).trimmingCharacters(
                    in: CharacterSet(charactersIn: " \t"))
                guard length == nil, value.utf8.allSatisfy({ (48...57).contains($0) }),
                    let size = UInt64(value)
                else { throw .badRequest }
                length = size
            default: break
            }
        }

        let size = length ?? 0
        while buffer.count < size { try receive() }
        guard let body = String(data: buffer.prefix(Int(size)), encoding: .utf8) else {
            throw .badRequest
        }
        switch (fields[0], fields[1]) {
        case ("GET", "/state") where body.isEmpty: return .state
        case ("POST", "/reset") where body.isEmpty: return .reset
        case ("GET", "/state"), ("POST", "/reset"): throw .badRequest
        case ("POST", "/submit"): return try submit(body)
        default: throw .notFound
        }
    }
}

func response(status: String, body: String, stale: Bool = false) -> Data {
    let head = "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\n"
        + "Content-Length: \(body.utf8.count)\r\n"
        + (stale ? "Tally-Stale: 1\r\n" : "")
        + "Connection: close\r\n\r\n"
    return Data((head + body).utf8)
}
