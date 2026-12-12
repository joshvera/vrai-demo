import Observation

/// The wire IDs in API.md, also the order of per-device observations.
public enum Device: Int, Codable, CaseIterable, Sendable {
    case a, b
}

/// An immutable absolute count. Multiple snapshots may be in flight at once.
public struct Submission: Codable, Hashable, Sendable {
    public let device: Device
    public let count: Int

    public init(device: Device, count: Int) {
        self.device = device
        self.count = count
    }
}

/// Immediate HTTP responses and deferred delivery share the same client transitions.
public enum Delivery: Sendable {
    case delivered(TallyState)
    case queued
}

@MainActor
public protocol TallyTransport {
    func submit(_ message: Submission) async throws -> Delivery
    func state() async throws -> TallyState
}

/// One logical device. Use sync() for the newest count and retry() for the last send.
/// Serialize network actions per client. Offline increments are safe during a request.
@Observable @MainActor
public final class TallyClient {
    public let device: Device
    public private(set) var local = 0
    public private(set) var sent = 0
    public private(set) var ack = 0
    public private(set) var display = 0
    /// Counts in flight, including deferred messages held for the driver.
    public private(set) var pending: Set<Int> = []
    public var hasPendingChanges: Bool { local > ack }
    private let transport: any TallyTransport

    public init(device: Device, transport: any TallyTransport) {
        self.device = device
        self.transport = transport
    }

    /// Returns false at the demo limit.
    @discardableResult
    public func increment() -> Bool {
        guard local < 3 else { return false }
        local += 1
        return true
    }

    /// Send new work or retry the last unacknowledged snapshot. False means no work.
    @discardableResult
    public func sync() async throws -> Bool {
        if local > sent { return try await send() }
        return try await retry()
    }

    /// Enqueue a fresh snapshot only. A failed request leaves sent available for retry.
    @discardableResult
    public func send() async throws -> Bool {
        guard local > sent else { return false }
        sent = local
        return try await enqueue(sent)
    }

    /// Resend the last sent count, even when newer increments exist.
    @discardableResult
    public func retry() async throws -> Bool {
        guard sent > ack, !pending.contains(sent) else { return false }
        return try await enqueue(sent)
    }

    private func enqueue(_ count: Int) async throws -> Bool {
        pending.insert(count)
        do {
            switch try await transport.submit(Submission(device: device, count: count)) {
            case .queued: break
            case .delivered(let state): acknowledge(count, response: state)
            }
            return true
        } catch {
            pending.remove(count)
            throw error
        }
    }

    /// Remove just this deferred snapshot, leaving sent and ack unchanged.
    @discardableResult
    public func drop(_ count: Int) -> Bool {
        pending.remove(count) != nil
    }

    /// Consume a queued reply exactly as received, including stale results.
    @discardableResult
    public func acknowledge(_ count: Int, response: TallyState) -> Bool {
        guard drop(count) else { return false }
        ack = response.counts[device.rawValue]
        display = response.total
        return true
    }

    /// Read the server total without acknowledging local changes.
    @discardableResult
    public func refresh() async throws -> TallyState {
        let state = try await transport.state()
        display = state.total
        return state
    }
}
