import ClientCore
import SwiftUI

@main
struct TallyApp: App {
    var body: some Scene {
        WindowGroup {
            TallyScreen()
                .preferredColorScheme(.light)
        }
    }
}

extension Device {
    var name: String { self == .a ? "A" : "B" }

    var tint: Color {
        self == .a ? Color(red: 0, green: 0.42, blue: 0.37)
                   : Color(red: 0.32, green: 0.27, blue: 0.78)
    }
}

struct TallyScreen: View {
    // The built-in IPv4 loopback address is a valid ClientCore endpoint.
    @State private var model: TallyModel = {
        if let address = ProcessInfo.processInfo.environment["TALLY_URL"],
           let custom = try? TallyModel(address: address) { return custom }
        return try! TallyModel()
    }()
    @State private var editing = false
    @State private var address = ""
    @State private var confirmingReset = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Image(systemName: "chart.bar.fill")
                        .foregroundStyle(Device.a.tint)
                    Text("Tally")
                    Spacer()
                    Button("Reset", systemImage: "arrow.counterclockwise") {
                        confirmingReset = true
                    }
                    .font(.subheadline.bold())
                    .buttonStyle(.bordered)
                }
                .font(.largeTitle.bold())

                HStack(spacing: 12) {
                    ForEach(Device.allCases, id: \.self) { device in
                        DeviceCard(model: model, device: device)
                    }
                }
                NetworkPanel(model: model)
                Button {
                    address = model.address
                    editing = true
                } label: {
                    HStack {
                        Image(systemName: "server.rack")
                        Text(model.address).font(.footnote.monospaced())
                        Spacer()
                        Image(systemName: "pencil")
                    }
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Server URL, \(model.address)")
            }
            .frame(maxWidth: 550)
            .padding()
            .disabled(model.busy)
        }
        .background(Color(red: 0.95, green: 0.96, blue: 0.97))
        .foregroundStyle(Color(red: 0.08, green: 0.12, blue: 0.21))
        .tint(Color(red: 0.08, green: 0.12, blue: 0.21))
        .fontDesign(.rounded)
        .task {
            guard ProcessInfo.processInfo.environment["TALLY_WALKTHROUGH"] == "1",
                  model.client(.a).local == 0 else { return }
            model.setOffline(true, for: .a)
            for _ in 1...2 {
                model.client(.a).increment()
                await model.sync(.a)
            }
        }
        .alert("Reset both devices and server?", isPresented: $confirmingReset) {
            Button("Reset", role: .destructive) { Task { await model.reset() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears all counts and queued messages.")
        }
        .alert("Server URL", isPresented: $editing) {
            TextField("http://127.0.0.1:8080", text: $address)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Change server") {
                guard address != model.address else { return }
                do {
                    model = try TallyModel(address: address)
                } catch {
                    model.errorMessage = "Use http://127.0.0.1 followed by a valid port."
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Changing servers clears local counts and the queue. Server counts stay intact.")
        }
        .alert("Server error", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
