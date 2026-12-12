import ClientCore
import Foundation

private struct Options {
    let baseURL: URL
    let model: Model
    let arguments: [String]

    init() throws {
        let usage = DriveError("usage: tally-drive --base-url http://127.0.0.1:PORT --model server|system [--seeds A..B|N] [--disabled-every N]")
        var flags: [String: String] = [:]
        var args = CommandLine.arguments.dropFirst().makeIterator()
        while let flag = args.next() {
            guard ["--base-url", "--model", "--seeds", "--disabled-every"].contains(flag),
                  flags[flag] == nil, let value = args.next() else { throw usage }
            flags[flag] = value
        }
        guard let model = Model(rawValue: flags["--model"] ?? ""),
              let url = URL(string: flags["--base-url"] ?? "") else { throw usage }
        self.model = model
        baseURL = url
        let seeds = ProcessInfo.processInfo.environment["SPOCK_DRIVE_SEED"] ?? flags["--seeds"] ?? "0..100"
        let bounds = seeds.components(separatedBy: "..")
        var command = ["trace", "drive", "model/sync.spock", "--model", model.rawValue,
                       "--seeds", seeds, "--steps", "20"]
        if bounds.count == 2, ProcessInfo.processInfo.environment["SPOCK_DRIVE_SEED"] == nil {
            guard let first = UInt64(bounds[0]), let end = UInt64(bounds[1]), first < end else { throw usage }
            if end - first > 1 {
                command += ["--require-all-actions", "--require-fields", model.fields]
            }
        } else {
            guard let seed = UInt64(seeds), seed < UInt64.max else { throw usage }
        }
        if let every = flags["--disabled-every"] {
            guard UInt32(every) != nil else { throw usage }
            command += ["--disabled-every", every]
        }
        arguments = command
    }
}

@main
struct Command {
    @MainActor
    static func main() async {
        do {
            let options = try Options()
            let http = try HTTPTransport(baseURL: options.baseURL)
            let process = Process()
            let path = ProcessInfo.processInfo.environment["SPOCK"]
                ?? FileManager.default.currentDirectoryPath + "/.spock/bin/spock"
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = options.arguments
            let requests = Pipe()
            let replies = Pipe()
            process.standardOutput = requests
            process.standardInput = replies
            try process.run()
            signal(SIGPIPE, SIG_IGN)
            var failed = false
            do {
                try await serve(model: options.model, http: http, reader: requests.fileHandleForReading,
                                writer: replies.fileHandleForWriting)
            } catch {
                failed = true
                diagnose(error)
            }
            try? replies.fileHandleForWriting.close()
            try? requests.fileHandleForReading.close()
            process.waitUntilExit()
            let status = process.terminationStatus
            exit(failed && status == 0 ? 150 : status)
        } catch {
            diagnose(error)
            exit(150)
        }
    }

    private static func diagnose(_ error: Error) {
        FileHandle.standardError.write(Data("tally-drive: \(error)\n".utf8))
    }
}
