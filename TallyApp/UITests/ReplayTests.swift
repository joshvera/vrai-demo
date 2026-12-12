import XCTest

private struct Replay: Decodable {
    struct Step: Decodable {
        let action: String
        let args: [Int]
        let display: [Int]
        let sent: [Int]
    }
    let steps: [Step]
    let delay: Double
}

final class ReplayTests: XCTestCase {
    @MainActor
    private func launch(replaying: Bool, walkthrough: Bool = false) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["TALLY_URL"] = try XCTUnwrap(ProcessInfo.processInfo.environment["TALLY_URL"])
        if replaying { app.launchEnvironment["TALLY_REPLAY_CONTROLS"] = "1" }
        if walkthrough { app.launchEnvironment["TALLY_WALKTHROUGH"] = "1" }
        app.launch()
        return app
    }

    @MainActor
    private func element(_ label: String, in app: XCUIApplication) -> XCUIElement {
        let match = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(match.exists || match.waitForExistence(timeout: 6), "Missing \(label)")
        return match
    }

    @MainActor
    func testSavedInputs() throws {
        let encoded = try XCTUnwrap(ProcessInfo.processInfo.environment["TALLY_REPLAY"])
        let replay = try JSONDecoder().decode(Replay.self, from: XCTUnwrap(Data(base64Encoded: encoded)))
        let app = try launch(replaying: true)
        _ = element("Refresh A", in: app)
        print("Tally replay ready")
        for name in ["A", "B"] { element("Offline \(name)", in: app).tap() }
        var previous = [0, 0]
        for (index, step) in replay.steps.enumerated() {
            let d = step.args[0]
            let name = ["A", "B"][d]
            let label: String
            switch step.action {
            case "State::increment": label = "Increment \(name)"
            case "State::send": label = "Sync \(name)"
            case "State::retry": label = "Retry \(name)"
            case "State::refresh": label = "Refresh \(name)"
            case "State::drop": label = "Drop \(name) count \(step.args[1])"
            case "State::deliver": label = "Deliver \(name) count \(step.args[1])"
            default: return XCTFail("Unknown action \(step.action)")
            }
            print("Tap \(index + 1) · \(label)")
            Thread.sleep(forTimeInterval: replay.delay)
            element(label, in: app).tap()
            switch step.action {
            case "State::send", "State::retry":
                _ = element("Deliver \(name) count \(step.sent[d])", in: app)
            case "State::deliver", "State::refresh":
                _ = element("Server total on \(name), \(step.display[d])", in: app)
                if step.display[d] < previous[d] {
                    _ = element("Server total on \(name) fell from \(previous[d]) to \(step.display[d])", in: app)
                }
            default: break
            }
            previous = step.display
        }
        for (index, name) in ["A", "B"].enumerated() {
            _ = element("Server total on \(name), \(previous[index])", in: app)
        }
        print("Tally displays A=\(previous[0]) B=\(previous[1])")
        Thread.sleep(forTimeInterval: 3)
        print("Tally replay finished")
    }

    @MainActor
    func testWalkthrough() throws {
        let scenario = ProcessInfo.processInfo.environment["TALLY_REPLAY"] ?? ""
        try XCTSkipUnless(["client", "server", "fixed"].contains(scenario), "Run just bug-taps")
        let app = try launch(replaying: false, walkthrough: true)
        element("Deliver A count 2", in: app).tap()
        _ = element("Server total on A, 2", in: app)
        element("Deliver A count 1", in: app).tap()
        let a = scenario == "fixed" ? 2 : 1
        let b = scenario == "server" ? 1 : 2
        XCTAssertTrue(app.buttons["Deliver A count 1"].waitForNonExistence(timeout: 6))
        _ = element("Server total on A, \(a)", in: app)
        if a == 1 { _ = element("Server total on A fell from 2 to 1", in: app) }
        element("Sync B", in: app).tap()
        _ = element("Server total on B, \(b)", in: app)
        print("Walkthrough \(scenario) A=\(a) B=\(b)")
    }

    @MainActor
    func testCountAtTwoDoors() throws {
        let app = try launch(replaying: false)
        for label in ["Offline A", "Offline B", "Increment A", "Increment A", "Increment B"] {
            element(label, in: app).tap()
        }
        for name in ["A", "B"] {
            _ = element("Server total on \(name), 0", in: app)
            element("Offline \(name)", in: app).tap()
        }
        for (name, total) in [("A", 2), ("B", 3), ("A", 3)] {
            element("Sync \(name)", in: app).tap()
            _ = element("Server total on \(name), \(total)", in: app)
        }
        print("Tally opening A=3 B=3")
    }
}
