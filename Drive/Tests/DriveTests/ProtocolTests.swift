import ClientCore
@testable import TallyDrive
import XCTest

/// Feed protocol lines a conforming Spock process would never send.
@MainActor
final class ProtocolTests: XCTestCase {
    private var header: String {
        let alphabet = (0..<8).map { #"{"action":"State::submit","args":[\#($0 / 4),\#($0 % 4)]}"# }
        return #"{"protocol":1,"inputs":[\#(alphabet.joined(separator: ","))]}"#
    }
    private let start = #"{"start":{"seed":7}}"#

    private func exchange(_ lines: [String]) async throws -> [String] {
        let server = try FakeServer(.correct)
        defer { withExtendedLifetime(server) {} }
        let http = try HTTPTransport(baseURL: XCTUnwrap(URL(string: server.baseURL)))
        let requests = Pipe()
        let replies = Pipe()
        try requests.fileHandleForWriting.write(contentsOf: Data((lines.joined(separator: "\n") + "\n").utf8))
        try requests.fileHandleForWriting.close()
        try await serve(model: .server, http: http, reader: requests.fileHandleForReading,
                        writer: replies.fileHandleForWriting)
        try replies.fileHandleForWriting.close()
        let data = replies.fileHandleForReading.readDataToEndOfFile()
        return String(decoding: data, as: UTF8.self).components(separatedBy: "\n").filter { !$0.isEmpty }
    }

    func testRejectsWrongVersionBeforeDecodingItsInputs() async {
        do {
            _ = try await exchange([#"{"protocol":2,"inputs":"new format"}"#])
            XCTFail("Accepted a different protocol")
        } catch {
            XCTAssertTrue(String(describing: error).contains("expected protocol 1, got 2"), "\(error)")
        }
    }

    func testMissingHandshakeDuplicateInputsRemoteErrorAndEarlyEOF() async {
        let duplicate = header.replacingOccurrences(of: "[1,3]", with: "[1,2]")
        for (lines, expected) in [
            ([start], "header first"),
            ([duplicate], "unexpected inputs"),
            ([header, #"{"error":"remote failure"}"#], "remote failure"),
            ([header], "before done"),
        ] {
            do {
                _ = try await exchange(lines)
                XCTFail("Accepted invalid exchange: \(lines)")
            } catch {
                XCTAssertTrue(String(describing: error).contains(expected), "\(error)")
            }
        }
    }

    func testUnknownActionAndInvalidArgumentsGetErrorsWithoutUnsupportedSkips() async throws {
        for input in [#"{"action":"State::other","args":[]}"#, #"{"action":"State::submit","args":[2,0]}"#] {
            let replies = try await exchange([header, start, #"{"apply":\#(input)}"#, #"{"done":{"failure":"runtime"}}"#])
            XCTAssertEqual(replies.count, 2)
            let error = try JSONDecoder().decode([String: String].self, from: Data(XCTUnwrap(replies.last).utf8))
            XCTAssertTrue(try XCTUnwrap(error["error"]).contains("unknown input"))
        }
    }

    func testSpecFailureBeforeHeaderGetsNoReply() async throws {
        let replies = try await exchange([#"{"done":{"failure":"spec","message":"invalid model"}}"#])
        XCTAssertTrue(replies.isEmpty)
    }
}
