import ClientCore
import XCTest
@testable import TallyApp

@MainActor
final class TallyModelTests: XCTestCase {
    func testReorderedDeliveryAgainstSwiftServer() async throws {
        let environment = ProcessInfo.processInfo.environment
        let address = try XCTUnwrap(environment["TALLY_SMOKE_URL"])
        let merge = try XCTUnwrap(environment["TALLY_SMOKE_MERGE"])
        guard ["max", "assign"].contains(merge) else {
            return XCTFail("Use scripts/app-smoke.sh [--bug assign] to start an isolated server")
        }
        let model = try TallyModel(address: address)
        let a = model.client(.a)
        let b = model.client(.b)
        let first = Submission(device: .a, count: 1)
        let second = Submission(device: .a, count: 2)
        model.setOffline(true, for: .a)
        for _ in 1...2 {
            XCTAssertTrue(a.increment())
            await model.sync(.a)
        }
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.queue, [first, second])
        await model.sync(.b)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(b.display, 0, "Offline sends must not reach the server")

        await model.deliver(second)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.queue, [first])
        let peak = a.display
        XCTAssertEqual(peak, 2)
        await model.deliver(first)
        XCTAssertNil(model.errorMessage)
        XCTAssertTrue(model.queue.isEmpty)
        XCTAssertEqual(a.local, 2)
        XCTAssertEqual(a.display, merge == "assign" ? 1 : 2)
        XCTAssertEqual(a.ack, a.display)
        XCTAssertEqual(model.lastDrop?.from, merge == "assign" ? 2 : nil)
        XCTAssertEqual(b.display, 0, "A's replies must not update B")
        print("SwiftServer \(merge): A delivered 2 then 1, totals \(peak) -> \(a.display)")
        await model.sync(.b)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(b.display, a.display, "GET /state must agree with the last delivery")

        model.setOffline(false, for: .a)
        await model.sync(.a)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(a.display, 2, "Retry should repair the stale assignment")
        XCTAssertTrue(b.increment())
        await model.sync(.b)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(b.display, 3)
        XCTAssertEqual(a.display, 2)
        await model.reset()
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.client(.a).local, 0)
        XCTAssertEqual(model.client(.b).local, 0)
        await model.sync(.a)
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.client(.a).display, 0)
    }

    func testDropAndRetryOnlyTheSelectedDevice() async throws {
        let model = try TallyModel()
        let first = Submission(device: .a, count: 1)
        let other = Submission(device: .b, count: 1)
        for device in Device.allCases {
            model.setOffline(true, for: device)
            model.client(device).increment()
            await model.sync(device)
            XCTAssertFalse(model.canSync(device))
        }
        model.drop(first)
        XCTAssertEqual(model.queue, [other])
        XCTAssertTrue(model.canSync(.a))
        await model.sync(.a)
        model.setOffline(false, for: .a)
        XCTAssertEqual(model.queue, [first, other])
        XCTAssertNil(model.errorMessage)
    }
}
