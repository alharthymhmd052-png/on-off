import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: DeviceStore
    @State private var showSettings = false
    @State private var showActions = false
    @State private var toast: Toast?

    var body: some View {
        ZStack {
            background

            VStack(spacing: 32) {
                header

                Spacer()

                PowerButton(isOn: store.state == .online, busy: store.isSending) {
                    if store.configured() {
                        showActions = true
                    } else {
                        showSettings = true
                    }
                }
                .accessibilityLabel("Power")

                statusLabel

                Spacer()

                quickActions
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 32)

            if let toast {
                VStack {
                    Spacer()
                    ToastView(toast: toast)
                        .padding(.bottom, 180)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(store)
        }
        .confirmationDialog("Power", isPresented: $showActions, titleVisibility: .visible) {
            Button("Turn On (Wake)") { Task { await wake() } }
            Button("Shut Down", role: .destructive) { Task { await send("shutdown") } }
            Button("Restart") { Task { await send("restart") } }
            Button("Sleep") { Task { await send("sleep") } }
            Button("Lock Screen") { Task { await send("lock") } }
            Button("Cancel Pending Shutdown") { Task { await send("cancel") } }
            Button("Dismiss", role: .cancel) { }
        } message: {
            Text(store.config.name)
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.04), Color(white: 0.0)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(store.state == .online ? Color.cyan.opacity(0.08) : Color.red.opacity(0.06))
                .frame(width: 600, height: 600)
                .blur(radius: 80)
                .offset(y: -80)
                .ignoresSafeArea()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("on/off")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(colors: [.white, .white.opacity(0.6)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                Text(store.config.name.isEmpty ? "No device" : store.config.name)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(12)
                    .background(Circle().fill(Color.white.opacity(0.06)))
            }
        }
    }

    private var statusLabel: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(store.state == .online ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
        }
    }

    private var statusText: String {
        switch store.state {
        case .online: return "Device is reachable"
        case .offline: return "Device is offline"
        case .busy: return "Working…"
        case .unknown: return store.lastAction.isEmpty ? "Tap to power" : store.lastAction
        }
    }

    private var quickActions: some View {
        HStack(spacing: 14) {
            QuickActionButton(title: "Wake", icon: "bolt.fill", tint: .cyan) {
                Task { await wake() }
            }
            QuickActionButton(title: "Off", icon: "poweroff", tint: .red) {
                Task { await send("shutdown") }
            }
            QuickActionButton(title: "Lock", icon: "lock.fill", tint: .orange) {
                Task { await send("lock") }
            }
            QuickActionButton(title: "Sleep", icon: "moon.fill", tint: .indigo) {
                Task { await send("sleep") }
            }
        }
    }

    private func wake() async {
        guard !store.config.macAddress.isEmpty else {
            await presentToast("Add the PC MAC address in Settings first.", kind: .warning)
            return
        }
        store.isSending = true
        defer { store.isSending = false }
        do {
            try await WakeOnLan.send(mac: store.config.macAddress, broadcast: store.config.broadcastIP)
            store.lastAction = "Wake packet sent"
            await presentToast("Wake-on-LAN packet sent", kind: .success)
        } catch {
            await presentToast(error.localizedDescription, kind: .error)
        }
    }

    private func send(_ cmd: String) async {
        guard store.configured() else {
            showSettings = true
            return
        }
        store.isSending = true
        defer { store.isSending = false }
        do {
            let svc = NtfyService(topic: store.config.topic, authToken: store.config.authToken)
            try await svc.send(command: cmd)
            store.lastAction = "\(cmd.capitalized) sent"
            await presentToast("\(cmd.capitalized) command sent", kind: .success)
        } catch {
            await presentToast(error.localizedDescription, kind: .error)
        }
    }

    @MainActor
    private func presentToast(_ text: String, kind: Toast.Kind) async {
        withAnimation(.spring) { toast = Toast(text: text, kind: kind) }
        try? await Task.sleep(nanoseconds: 2_400_000_000)
        withAnimation(.easeOut) { toast = nil }
    }
}

struct QuickActionButton: View {
    let title: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(tint.opacity(0.25), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct Toast: Equatable {
    enum Kind { case success, warning, error }
    let text: String
    let kind: Kind
}

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(toast.text)
                .font(.subheadline)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Capsule().fill(.ultraThinMaterial)
                .overlay(Capsule().stroke(color.opacity(0.4), lineWidth: 1))
        )
        .shadow(color: color.opacity(0.3), radius: 18)
    }

    private var icon: String {
        switch toast.kind {
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
    private var color: Color {
        switch toast.kind {
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
