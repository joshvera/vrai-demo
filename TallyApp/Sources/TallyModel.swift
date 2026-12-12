import ClientCore
import Foundation
import Observation

@MainActor @Observable
private final class Network: TallyTransport {
    let server: HTTPTransport
    var offline: Set<Device> = []

    init(server: HTTPTransport) {
        self.server = server
    }

    func submit(_ message: Submission) async throws -> Delivery {
        if offline.contains(message.device) { return .queued }
        return try await server.submit(message)
    }

    func state() async throws -> TallyState {
        try await server.state()
    }
}

@MainActor @Observable
final class TallyModel {
    let address: String
    private let network: Network
    private var a: TallyClient
    private var b: TallyClient
    private(set) var busy = false
    private(set) var lastDrop: (device: Device, from: Int, to: Int)?
    var errorMessage: String?

    init(address: String = "http://127.0.0.1:8080") throws {
        guard let url = URL(string: address) else { throw URLError(.badURL) }
        self.address = address
        let network = Network(server: try HTTPTransport(baseURL: url))
        self.network = network
        a = TallyClient(device: .a, transport: network)
        b = TallyClient(device: .b, transport: network)
    }

    func client(_ device: Device) -> TallyClient {
        device == .a ? a : b
    }

    func offline(_ device: Device) -> Bool {
        network.offline.contains(device)
    }

    func setOffline(_ offline: Bool, for device: Device) {
        if offline { network.offline.insert(device) }
        else { network.offline.remove(device) }
    }

    var queue: [Submission] {
        Device.allCases.flatMap { device in
            client(device).pending.sorted().map { Submission(device: device, count: $0) }
        }
    }

    func canSync(_ device: Device) -> Bool {
        let client = client(device)
        return !offline(device) || client.local > client.sent
            || (client.sent > client.ack && !client.pending.contains(client.sent))
    }

    func sync(_ device: Device) async {
        guard canSync(device) else { return }
        await perform {
            let client = client(device)
            let previous = client.display
            if try await !client.sync() {
                try await client.refresh()
            }
            if !offline(device) { recordTotal(client, previous: previous) }
        }
    }

    // Drive can read or retry the last snapshot even with newer work to send.
    func refresh(_ device: Device) async {
        await perform {
            let client = client(device)
            let previous = client.display
            try await client.refresh()
            recordTotal(client, previous: previous)
        }
    }

    func retry(_ device: Device) async {
        await perform { try await client(device).retry() }
    }

    func deliver(_ message: Submission) async {
        guard queue.contains(message) else { return }
        await perform {
            let response = try await network.server.post(message)
            let client = client(message.device)
            let previous = client.display
            client.acknowledge(message.count, response: response)
            recordTotal(client, previous: previous)
        }
    }

    func drop(_ message: Submission) {
        guard !busy else { return }
        client(message.device).drop(message.count)
    }

    func reset() async {
        await perform {
            _ = try await network.server.reset()
            a = TallyClient(device: .a, transport: network)
            b = TallyClient(device: .b, transport: network)
            lastDrop = nil
        }
    }

    private func recordTotal(_ client: TallyClient, previous: Int) {
        lastDrop = client.display < previous ? (client.device, previous, client.display) : nil
    }

    // A single presenter orders all actions, including across devices.
    private func perform(_ action: () async throws -> Void) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        errorMessage = nil
        do {
            try await action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
