import Foundation
import Network

enum WolError: Error, LocalizedError {
    case badMac
    case send(Error)
    var errorDescription: String? {
        switch self {
        case .badMac: return "Invalid MAC address."
        case .send(let e): return "WOL send failed: \(e.localizedDescription)"
        }
    }
}

struct WakeOnLan {
    static func send(mac: String, broadcast: String = "255.255.255.255", port: UInt16 = 9) async throws {
        let bytes = try parseMac(mac)
        var packet = Data(repeating: 0xFF, count: 6)
        for _ in 0..<16 { packet.append(contentsOf: bytes) }

        let host = NWEndpoint.Host(broadcast)
        let port = NWEndpoint.Port(rawValue: port)!
        let params = NWParameters.udp
        if let ip = params.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let connection = NWConnection(host: host, port: port, using: params)

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: packet, completion: .contentProcessed { error in
                        connection.cancel()
                        if let error { cont.resume(throwing: WolError.send(error)) }
                        else { cont.resume() }
                    })
                case .failed(let err):
                    cont.resume(throwing: WolError.send(err))
                default: break
                }
            }
            connection.start(queue: .global(qos: .userInitiated))
        }
    }

    private static func parseMac(_ mac: String) throws -> [UInt8] {
        let cleaned = mac.replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
        guard cleaned.count == 12 else { throw WolError.badMac }
        var out: [UInt8] = []
        var idx = cleaned.startIndex
        while idx < cleaned.endIndex {
            let next = cleaned.index(idx, offsetBy: 2)
            guard let b = UInt8(cleaned[idx..<next], radix: 16) else { throw WolError.badMac }
            out.append(b)
            idx = next
        }
        return out
    }
}
