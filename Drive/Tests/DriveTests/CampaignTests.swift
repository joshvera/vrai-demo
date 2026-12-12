import ClientCore
import XCTest

final class CampaignTests: XCTestCase {
    private let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    private var driver: URL {
        Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appending(path: "tally-drive")
    }

    private struct Report: Decodable {
        let seeds_run, steps, unsupported, refused, seed, step: Int?
        let failure, trace, message: String?
    }

    private func drive(_ mode: FakeServer.Mode, model: String, seeds: String,
                       expected: Int32, extra: [String] = []) throws -> Report {
        let server = try FakeServer(mode)
        defer { withExtendedLifetime(server) {} }
        let process = Process()
        process.currentDirectoryURL = root
        process.executableURL = driver
        var environment = ProcessInfo.processInfo.environment
        environment["SPOCK_DRIVE_SEED"] = nil
        process.environment = environment
        process.arguments = ["--model", model, "--seeds", seeds, "--base-url", server.baseURL] + extra
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let done = try XCTUnwrap(JSONDecoder().decode([String: Report].self, from: data)["done"])
        print("\(mode) \(model) \(seeds) exit \(process.terminationStatus)", terminator: " ")
        if let failure = done.failure {
            print("\(failure) seed=\(done.seed ?? -1) step=\(done.step ?? -1)")
        } else {
            print("seeds_run=\(done.seeds_run ?? -1) steps=\(done.steps ?? -1) refused=\(done.refused ?? -1) unsupported=\(done.unsupported ?? -1)")
        }
        XCTAssertEqual(process.terminationStatus, expected, done.message ?? "")
        return done
    }

    @MainActor
    func testAppSyncAndRefreshOverLoopback() async throws {
        let server = try FakeServer(.correct)
        defer { withExtendedLifetime(server) {} }
        let http = try HTTPTransport(baseURL: XCTUnwrap(URL(string: server.baseURL)))
        let a = TallyClient(device: .a, transport: http)
        let b = TallyClient(device: .b, transport: http)
        a.increment()
        b.increment()
        b.increment()
        try await a.sync()
        try await b.sync()
        XCTAssertEqual(a.display, 1)
        XCTAssertEqual(b.display, 3)
        XCTAssertEqual(b.ack, 2)
        XCTAssertFalse(b.hasPendingChanges)
        XCTAssertTrue(b.pending.isEmpty)
        try await a.refresh()
        XCTAssertEqual(a.display, 3)
        XCTAssertEqual(a.ack, 1)
    }

    func testBothCampaignsCoverAllActions() throws {
        for model in ["system", "server"] {
            let done = try drive(.correct, model: model, seeds: "0..100", expected: 0)
            XCTAssertEqual(done.seeds_run, 100)
            XCTAssertEqual(done.steps, 2000)
            XCTAssertEqual(done.unsupported, 0)
        }
    }

    func testDisabledActionsRefusedWithoutDivergence() throws {
        let done = try drive(.correct, model: "system", seeds: "0..100", expected: 0,
                             extra: ["--disabled-every", "3"])
        XCTAssertGreaterThan(try XCTUnwrap(done.refused), 0)
        XCTAssertEqual(done.unsupported, 0)
    }

    func testDisabledOnlyCampaignFailsCoverageGate() throws {
        let done = try drive(.correct, model: "system", seeds: "0..2", expected: 16,
                             extra: ["--disabled-every", "1"])
        XCTAssertEqual(done.failure, "coverage")
    }

    func testAssignmentSavesReproducibleStaleDelivery() throws {
        let server = try FakeServer(.assign)
        defer { withExtendedLifetime(server) {} }
        let keep = ProcessInfo.processInfo.environment["TALLY_KEEP_FAILURES"] == "1"
        let output = root.appending(path: keep ? "failures" : "Drive/.build/\(UUID().uuidString)")
        defer { if !keep { try? FileManager.default.removeItem(at: output) } }
        let folder = output.appending(path: "swift-system-seed867")

        func run(replay: Bool) throws -> Report {
            let process = Process()
            process.currentDirectoryURL = root
            process.executableURL = root.appending(path: "run")
            var environment = ProcessInfo.processInfo.environment
            environment["TALLY_DRIVE"] = driver.path
            environment["TALLY_FAILURES"] = output.path
            environment["SPOCK_DRIVE_SEED"] = replay ? "867" : nil
            process.environment = environment
            let args = ["--backend", "swift", "--model", "system", "--base-url", server.baseURL, "--bug", "assign"]
            process.arguments = replay ? args : args + ["--seeds", "867..967"]
            let stdout = Pipe()
            process.standardOutput = stdout
            try process.run()
            let text = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            print("assign system exit \(process.terminationStatus)", text.split(separator: "\n").suffix(2).joined(separator: "\n"))
            XCTAssertEqual(process.terminationStatus, 14)
            XCTAssertTrue(text.contains("just drive swift system 867 --base-url \(server.baseURL) --bug assign"))
            return try JSONDecoder().decode(Report.self, from: Data(contentsOf: folder.appending(path: "done.json")))
        }

        let done = try run(replay: false)
        XCTAssertEqual(done.failure, "conformance")
        XCTAssertEqual(done.seed, 867)
        XCTAssertEqual(done.step, 16)
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "seed"), encoding: .utf8), "867\n")
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "trace.jsonl"), encoding: .utf8), done.trace)
        struct Input: Decodable { let action: String; let args: [Int] }
        let inputs = try JSONDecoder().decode([Input].self, from: Data(contentsOf: folder.appending(path: "inputs.json")))
        XCTAssertEqual(inputs.last?.action, "State::deliver")
        XCTAssertEqual(inputs.last?.args, [0, 1])
        struct Check: Decodable {
            struct Outcome: Decodable { let kind: String; let line: Int }
            let outcome: Outcome
        }
        let check = try JSONDecoder().decode(Check.self, from: Data(contentsOf: folder.appending(path: "report.json")))
        XCTAssertEqual(check.outcome.kind, "diverges")
        XCTAssertEqual(check.outcome.line, 17)
        XCTAssertEqual(try run(replay: true).trace, done.trace)
    }

    func testEarlyEOFRecordsDiagnosticsWithoutInventingADonePayload() throws {
        let output = root.appending(path: "Drive/.build/\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }
        let process = Process()
        process.currentDirectoryURL = root
        process.executableURL = root.appending(path: "run")
        var environment = ProcessInfo.processInfo.environment
        environment["TALLY_DRIVE"] = driver.path
        environment["TALLY_FAILURES"] = output.path
        environment["SPOCK"] = "/usr/bin/true"
        environment["SPOCK_DRIVE_SEED"] = "6"
        process.environment = environment
        process.arguments = ["--backend", "rust", "--model", "server", "--base-url", "http://127.0.0.1:1"]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 150)
        let folder = output.appending(path: "rust-server-driver")
        let diagnostic = folder.appending(path: "diagnostic.txt")
        XCTAssertTrue(FileManager.default.fileExists(atPath: diagnostic.path), "Lost driver diagnostics on EOF")
        let text = try String(contentsOf: diagnostic, encoding: .utf8)
        XCTAssertTrue(text.contains("before done"))
        XCTAssertTrue(text.contains("SPOCK_DRIVE_SEED=6 ./run --backend rust --model server"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appending(path: "done.json").path))
    }

    func testIncompleteAndRejectedResponsesAreRuntimeErrors() throws {
        for mode in [FakeServer.Mode.malformed, .unavailable] {
            let done = try drive(mode, model: "server", seeds: "9", expected: 150)
            XCTAssertEqual(done.failure, "runtime")
            XCTAssertEqual(done.step, 0)
            XCTAssertEqual(done.seed, 9)
        }
    }
}
