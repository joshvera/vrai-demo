import ClientCore
import Foundation

struct DriveError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

private struct Version: Decodable { let `protocol`: Int }
private struct Header: Decodable { let inputs: [Input] }
private struct Start: Decodable { let seed: UInt64 }
private struct Done: Decodable {
    let failure: String?
    let seeds_run: UInt64?
}

// Successful runs have no done.trace. Record the same observations sent to Spock.
private struct TraceLine: Encodable {
    let action: String?
    let args: [Int]?
    let state: Observation
}

/// Read exactly one request at a time. Only start and apply get a reply.
/// The raw terminal line goes to the wrapper so no report fields are lost.
@MainActor
func serve(model: Model, http: HTTPTransport, reader: FileHandle, writer: FileHandle) async throws {
    let decoder = JSONDecoder()
    let encoder = JSONEncoder()
    let directory = ProcessInfo.processInfo.environment["TALLY_TRACES"]
    var trace: FileHandle?
    if directory != nil { encoder.outputFormatting = .sortedKeys }
    defer { try? trace?.close() }
    var ready = false
    var adapter: Adapter?
    for try await line in reader.bytes.lines {
        let data = Data(line.utf8)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DriveError("expected a protocol object")
        }
        if let error = object["error"] { throw DriveError("spock: \(error)") }
        if object["done"] != nil {
            let done = try decoder.decode([String: Done].self, from: data)["done"]
            // drive.rs can fail to load the spec before emitting any header.
            guard done?.failure == "spec" || (ready && (done?.failure != nil || done?.seeds_run != nil)) else {
                throw DriveError("unexpected done")
            }
            print(line)
            return
        }
        if !ready {
            guard object["protocol"] != nil else { throw DriveError("expected protocol header first") }
            let version = try decoder.decode(Version.self, from: data).protocol
            guard version == 1 else { throw DriveError("expected protocol 1, got \(version)") }
            let header = try decoder.decode(Header.self, from: data)
            guard header.inputs.count == model.inputs.count, Set(header.inputs) == model.inputs else {
                throw DriveError("unexpected inputs for \(model.rawValue)")
            }
            ready = true
            continue
        }
        guard object.count == 1, object["start"] != nil || object["apply"] != nil else {
            throw DriveError("unexpected protocol request: \(line)")
        }
        var reply: Data
        do {
            let input: Input?
            let answer: Answer
            if object["start"] != nil {
                guard let start = try decoder.decode([String: Start].self, from: data)["start"] else {
                    throw DriveError("missing seed")
                }
                if let directory {
                    try trace?.close()
                    let url = URL(fileURLWithPath: directory).appending(path: "\(start.seed).jsonl")
                    try Data().write(to: url, options: .withoutOverwriting)
                    trace = try FileHandle(forWritingTo: url)
                }
                let fresh = try await Adapter(model: model, http: http)
                adapter = fresh
                input = nil
                answer = Answer(state: fresh.observation)
            } else {
                guard let adapter else { throw DriveError("apply before start") }
                input = try decoder.decode([String: Input].self, from: data)["apply"]
                guard let input else { throw DriveError("missing input") }
                answer = try await adapter.apply(input)
            }
            reply = try encoder.encode(answer)
            if let trace {
                var row = try encoder.encode(TraceLine(action: input?.action, args: input?.args, state: answer.state))
                row.append(0x0a)
                try trace.write(contentsOf: row)
            }
        } catch {
            reply = try encoder.encode(["error": String(describing: error)])
        }
        reply.append(0x0a)
        try writer.write(contentsOf: reply)
    }
    throw DriveError("spock closed stdout before done")
}
