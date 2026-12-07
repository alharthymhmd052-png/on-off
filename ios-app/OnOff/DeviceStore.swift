import Foundation
import Combine

enum PowerState: String, Codable {
    case unknown, online, offline, busy
}

struct DeviceConfig: Codable, Equatable {
    var name: String = "My PC"
    var topic: String = ""
    var authToken: String = ""
    var macAddress: String = ""
    var broadcastIP: String = "255.255.255.255"
}

@MainActor
final class DeviceStore: ObservableObject {
    @Published var config: DeviceConfig {
        didSet { persist() }
    }
    @Published var state: PowerState = .unknown
    @Published var lastAction: String = ""
    @Published var isSending: Bool = false

    private let key = "on-off.device.config.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let cfg = try? JSONDecoder().decode(DeviceConfig.self, from: data) {
            self.config = cfg
        } else {
            self.config = DeviceConfig()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func configured() -> Bool {
        !config.topic.isEmpty && !config.authToken.isEmpty
    }
}
