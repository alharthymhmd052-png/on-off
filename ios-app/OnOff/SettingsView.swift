import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: DeviceStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DeviceConfig = DeviceConfig()

    var body: some View {
        NavigationStack {
            Form {
                Section("Device") {
                    TextField("Name", text: $draft.name)
                        .textInputAutocapitalization(.words)
                    TextField("MAC address (AA:BB:CC:DD:EE:FF)", text: $draft.macAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                    TextField("Broadcast IP", text: $draft.broadcastIP)
                        .keyboardType(.decimalPad)
                }

                Section("Cloud Relay (ntfy.sh)") {
                    TextField("Topic", text: $draft.topic)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    SecureField("Auth Token", text: $draft.authToken)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } footer: {
                    Text("Get these two values from install.ps1 output on your PC.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button("Save", action: save)
                        .frame(maxWidth: .infinity)
                        .font(.headline)
                }
                .listRowBackground(Color.accentColor)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { save() }
                }
            }
        }
        .onAppear { draft = store.config }
    }

    private func save() {
        store.config = draft
        dismiss()
    }
}
