import ClientCore

struct Input: Decodable, Hashable {
    let action: String
    let args: [Int]
}

enum Model: String {
    case server, system

    var fields: String {
        let store = "store.total,store.counts,stale"
        return self == .server ? store : store + ",local,sent,ack,display,net.pending"
    }

    /// Validate the whole advertised alphabet, including disabled inputs.
    var inputs: Set<Input> {
        var inputs = Set<Input>()
        for d in 0...1 {
            switch self {
            case .server:
                for c in 0...3 { inputs.insert(Input(action: "State::submit", args: [d, c])) }
            case .system:
                for name in ["increment", "send", "retry", "refresh"] {
                    inputs.insert(Input(action: "State::\(name)", args: [d]))
                }
                for c in 1...3 {
                    inputs.insert(Input(action: "State::deliver", args: [d, c]))
                    inputs.insert(Input(action: "State::drop", args: [d, c]))
                }
            }
        }
        return inputs
    }
}

struct Observation: Encodable {
    struct Network: Encodable {
        let pending: [[Int]]
    }
    let store: TallyState
    let stale: Bool
    let local, sent, ack, display: [Int]?
    let net: Network?
}

struct Answer: Encodable {
    let state: Observation
    var applied: String?
    var why: String?
}

/// ClientCore retains queued snapshots in each client's pending set.
private struct QueuedTransport: TallyTransport {
    let http: HTTPTransport
    func submit(_ message: Submission) -> Delivery { .queued }
    func state() async throws -> TallyState { try await http.state() }
}

@MainActor
final class Adapter {
    private let http: HTTPTransport
    private let inputs: Set<Input>
    private let clients: [TallyClient]?
    private var store: TallyState

    init(model: Model, http: HTTPTransport) async throws {
        self.http = http
        inputs = model.inputs
        store = try await http.reset()
        let queue = QueuedTransport(http: http)
        clients = model == .system ? Device.allCases.map { TallyClient(device: $0, transport: queue) } : nil
    }

    var observation: Observation {
        let net = clients.map { devices in
            Observation.Network(pending: devices.flatMap { client in
                client.pending.sorted().map { [client.device.rawValue, $0] }
            })
        }
        return Observation(store: store, stale: http.lastResponseWasStale,
                           local: clients?.map(\.local), sent: clients?.map(\.sent),
                           ack: clients?.map(\.ack), display: clients?.map(\.display), net: net)
    }

    func apply(_ input: Input) async throws -> Answer {
        guard inputs.contains(input), let device = Device(rawValue: input.args[0]) else {
            throw DriveError("unknown input: \(input)")
        }
        let took: Bool
        if let clients {
            let client = clients[device.rawValue]
            switch input.action {
            case "State::increment": took = client.increment()
            case "State::send": took = try await client.send()
            case "State::retry": took = try await client.retry()
            case "State::drop": took = client.drop(input.args[1])
            case "State::deliver":
                let count = input.args[1]
                if client.pending.contains(count) {
                    store = try await http.post(Submission(device: device, count: count))
                    took = client.acknowledge(count, response: store)
                } else {
                    took = false
                }
            case "State::refresh":
                store = try await client.refresh()
                took = true
            default: throw DriveError("unknown action: \(input.action)")
            }
        } else {
            store = try await http.post(Submission(device: device, count: input.args[1]))
            took = true
        }
        return Answer(state: observation, applied: took ? "took" : "refused",
                      why: took ? nil : "guard disabled \(input.action)\(input.args)")
    }
}
