import Foundation
import CryptoKit

enum NtfyError: Error, LocalizedError {
    case badResponse(Int)
    case network(Error)
    var errorDescription: String? {
        switch self {
        case .badResponse(let c): return "Server returned \(c)"
        case .network(let e): return e.localizedDescription
        }
    }
}

struct NtfyService {
    let topic: String
    let authToken: String

    private var endpoint: URL { URL(string: "https://ntfy.sh/\(topic)")! }

    func send(command: String) async throws {
        let ts = Int(Date().timeIntervalSince1970)
        let body = "\(command)|\(ts)"
        let sig = sign(body: body, key: authToken)
        let payload: [String: Any] = [
            "type": "command",
            "cmd": command,
            "ts": ts,
            "sig": sig
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("on-off", forHTTPHeaderField: "Title")
        req.setValue("power", forHTTPHeaderField: "Tags")
        req.httpBody = data

        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw NtfyError.badResponse(http.statusCode)
            }
        } catch let e as NtfyError {
            throw e
        } catch {
            throw NtfyError.network(error)
        }
    }

    private func sign(body: String, key: String) -> String {
        let keyData = SymmetricKey(data: Data(key.utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(body.utf8), using: keyData)
        return mac.map { String(format: "%02x", $0) }.joined()
    }
}
