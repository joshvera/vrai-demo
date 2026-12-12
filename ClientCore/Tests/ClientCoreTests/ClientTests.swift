import ClientCore
import XCTest

@MainActor
private final class Transport: TallyTransport {
    var result: Result<Delivery, URLError> = .success(.queued)
    var last: Submission?

    func submit(_ message: Submission) throws -> Delivery {
        last = message
        return try result.get()
    }

    func state() throws -> TallyState {
        try TallyState(total: 3, counts: [1, 2])
    }
}

@MainActor
final class ClientTests: XCTestCase {
    func testRetryUsesDroppedCountEvenAfterAnotherIncrement() async throws {
        let transport = Transport()
        let client = TallyClient(device: .b, transport: transport)
        client.increment()
        try await client.sync()
        client.increment()
        let duplicate = try await client.retry()
        XCTAssertFalse(duplicate)
        XCTAssertTrue(client.drop(1))
        try await client.retry()
        XCTAssertEqual(transport.last, Submission(device: .b, count: 1))
        try await client.send()
        XCTAssertEqual(client.pending, [1, 2])
        try await client.refresh()
        XCTAssertEqual(client.display, 3)
        XCTAssertEqual(client.ack, 0)
        XCTAssertTrue(client.hasPendingChanges)
        try client.acknowledge(2, response: TallyState(total: 3, counts: [1, 2]))
        XCTAssertEqual(client.pending, [1])
        XCTAssertEqual(client.ack, 2)
        XCTAssertFalse(client.hasPendingChanges)
        try client.acknowledge(1, response: TallyState(total: 1, counts: [0, 1]))
        XCTAssertEqual(client.ack, 1)
        XCTAssertEqual(client.display, 1)
        XCTAssertTrue(client.pending.isEmpty)
    }

    func testSyncRecoversAfterHTTPFailureAndStopsAtLimit() async throws {
        let transport = Transport()
        let client = TallyClient(device: .a, transport: transport)
        let empty = try await client.sync()
        XCTAssertFalse(empty)
        for _ in 1...3 { XCTAssertTrue(client.increment()) }
        XCTAssertFalse(client.increment())
        transport.result = .failure(URLError(.timedOut))
        do {
            try await client.sync()
            XCTFail("Expected a timeout")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .timedOut)
        }
        XCTAssertTrue(client.pending.isEmpty)
        XCTAssertTrue(client.hasPendingChanges)
        XCTAssertEqual(client.sent, 3)
        XCTAssertEqual(client.ack, 0)
        transport.result = .success(.delivered(try TallyState(total: 4, counts: [3, 1])))
        try await client.sync()
        XCTAssertEqual(client.display, 4)
        XCTAssertEqual(client.ack, 3)
        let repeated = try await client.sync()
        XCTAssertFalse(repeated)
    }

    func testIncompleteCountsCannotReachClient() {
        XCTAssertThrowsError(try JSONDecoder().decode(TallyState.self, from: Data(#"{"total":1,"counts":[1]}"#.utf8)))
    }
}
