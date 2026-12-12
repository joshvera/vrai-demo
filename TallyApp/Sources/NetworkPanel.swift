import ClientCore
import SwiftUI

struct NetworkPanel: View {
    let model: TallyModel

    var body: some View {
        let queue = model.queue
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Network", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.title3.bold())
                Spacer()
                if model.busy { ProgressView() }
                Text("\(queue.count) queued")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            if let drop = model.lastDrop {
                Label("Server total on \(drop.device.name) fell from \(drop.from) to \(drop.to)",
                      systemImage: "arrow.down.right.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.red)
                    // Keep frames arriving during the final pause in simulator recordings.
                    .symbolEffect(.pulse, isActive: ProcessInfo.processInfo.environment["TALLY_REPLAY_CONTROLS"] == "1")
            }
            if queue.isEmpty {
                Text("Turn on Offline, then tap + and Sync to queue each update.")
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            }
            ForEach(queue, id: \.self) { message in
                Divider()
                HStack {
                    Text(message.device.name)
                        .font(.headline)
                        .foregroundStyle(message.device.tint)
                        .frame(width: 32, height: 32)
                        .background(message.device.tint.opacity(0.12), in: Circle())
                    Text("Count \(message.count)").font(.subheadline.bold())
                    Spacer(minLength: 0)
                    Button("Deliver") { Task { await model.deliver(message) } }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(.white)
                        .accessibilityLabel("Deliver \(message.device.name) count \(message.count)")
                    Button("Drop", role: .destructive) { model.drop(message) }
                        .foregroundStyle(Color(red: 0.72, green: 0.14, blue: 0.18))
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityLabel("Drop \(message.device.name) count \(message.count)")
                }
                .font(.subheadline.weight(.semibold))
                .accessibilityElement(children: .contain)
            }
        }
        .padding(18)
        .background(.white, in: .rect(cornerRadius: 24))
    }
}
