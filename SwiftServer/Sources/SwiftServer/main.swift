import Darwin
import Foundation
import os

struct Tally: Sendable {
    private let storage = OSAllocatedUnfairLock(initialState: [0, 0])
    let assign: Bool

    func apply(_ request: Request) -> (counts: [Int], stale: Bool) {
        storage.withLock { counts in
            var stale = false
            switch request {
            case .state: break
            case .reset: counts = [0, 0]
            case let .submit(device, count):
                stale = count < counts[device]
                counts[device] = assign ? count : max(counts[device], count)
            }
            return (counts, stale)
        }
    }
}

func serve(_ socket: Int32, tally: Tally) {
    let client = FileHandle(fileDescriptor: socket, closeOnDealloc: true)
    defer { try? client.close() }
    var timeout = timeval(tv_sec: 5, tv_usec: 0)
    guard setsockopt(socket, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout))) == 0
    else { return }
    var reader = Reader(socket: socket)
    let reply: Data
    do {
        let (counts, stale) = tally.apply(try reader.request())
        let body = #"{"total":\#(counts[0] + counts[1]),"counts":[\#(counts[0]),\#(counts[1])]}"#
        reply = response(status: "200 OK", body: body, stale: stale)
    } catch {
        switch error {
        case .badRequest:
            reply = response(status: "400 Bad Request", body: #"{"error":"bad_request"}"#)
        case .notFound:
            reply = response(status: "404 Not Found", body: #"{"error":"not_found"}"#)
        }
    }
    try? client.write(contentsOf: reply)
}

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(EXIT_FAILURE)
}

func port() -> UInt16 {
    let args = CommandLine.arguments
    let value: String
    if args.count == 1 {
        value = ProcessInfo.processInfo.environment["TALLY_PORT"] ?? "8080"
    } else if args.count == 3, args[1] == "--port" {
        value = args[2]
    } else {
        stop("usage: SwiftServer [--port N]")
    }
    guard value.utf8.allSatisfy({ (48...57).contains($0) }), let number = UInt16(value), number > 0
    else { stop("expected a decimal port from 1 through 65535") }
    return number
}

var address = sockaddr_in()
address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
address.sin_family = sa_family_t(AF_INET)
address.sin_addr.s_addr = INADDR_LOOPBACK.bigEndian
address.sin_port = port().bigEndian

signal(SIGPIPE, SIG_IGN)
let listener = socket(AF_INET, SOCK_STREAM, 0)
var reuse: Int32 = 1
guard listener >= 0,
    setsockopt(listener, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size)) == 0
else { stop("socket failed: \(String(cString: strerror(errno)))") }
let bound = withUnsafePointer(to: &address) { pointer in
    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        bind(listener, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
    }
}
guard bound == 0, listen(listener, SOMAXCONN) == 0 else {
    stop("listen failed: \(String(cString: strerror(errno)))")
}
let tally = Tally(assign: ProcessInfo.processInfo.environment["TALLY_BUG"] == "assign")
while true {
    let client = accept(listener, nil, nil)
    if client < 0 {
        if errno == EINTR { continue }
        stop("accept failed: \(String(cString: strerror(errno)))")
    }
    DispatchQueue.global().async { serve(client, tally: tally) }
}
