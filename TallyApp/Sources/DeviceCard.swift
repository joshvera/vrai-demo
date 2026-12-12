import ClientCore
import SwiftUI

struct DeviceCard: View {
    let model: TallyModel
    let device: Device

    var body: some View {
        let client = model.client(device)
        VStack(spacing: 12) {
            Label("Device \(device.name)", systemImage: "iphone")
                .font(.headline)
            VStack(spacing: 0) {
                Text("\(client.local)")
                    .font(.system(size: 68, weight: .bold, design: .rounded))
                Text("Local count")
                    .font(.subheadline)
            }
            Button {
                client.increment()
            } label: {
                Image(systemName: "plus")
                    .font(.title.bold())
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(.white)
                    .background(device.tint, in: .rect(cornerRadius: 16))
            }
            .accessibilityLabel("Increment \(device.name)")
            .disabled(client.local >= 3)
            .opacity(client.local >= 3 ? 0.45 : 1)

            Button {
                Task { await model.sync(device) }
            } label: {
                Label("Sync", systemImage: "arrow.triangle.2.circlepath")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(.white, in: .rect(cornerRadius: 14))
            }
            .accessibilityLabel("Sync \(device.name)")
            .disabled(!model.canSync(device))
            .opacity(model.canSync(device) ? 1 : 0.5)
            if !model.canSync(device) {
                Text("Offline: nothing new to send")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("Sync hint \(device.name)")
            }
            Toggle("Offline", isOn: Binding(
                get: { model.offline(device) },
                set: { model.setOffline($0, for: device) }
            ))
            .accessibilityLabel("Offline \(device.name)")
            .font(.subheadline.weight(.medium))
            if ProcessInfo.processInfo.environment["TALLY_REPLAY_CONTROLS"] == "1" {
                HStack {
                    Button("Refresh") { Task { await model.refresh(device) } }
                        .accessibilityLabel("Refresh \(device.name)")
                    Button("Retry") { Task { await model.retry(device) } }
                        .accessibilityLabel("Retry \(device.name)")
                }
                .font(.subheadline.bold())
                .buttonStyle(.bordered)
            }
            Divider()
            HStack {
                Text("Server total").font(.subheadline)
                Spacer(minLength: 4)
                Text("\(client.display)").font(.title.bold())
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Server total on \(device.name), \(client.display)")
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .tint(device.tint)
        .foregroundStyle(device.tint)
        .background(device.tint.opacity(0.09), in: .rect(cornerRadius: 24))
    }
}
