import Foundation
import Network
import Combine

class WebServer: ObservableObject {
    static let shared = WebServer()
    static let defaultPort: UInt16 = 3000
    private var listener: NWListener?
    @Published var currentPort: UInt16 = WebServer.defaultPort

    // UI State
    @Published var status: String = "Initializing..."
    @Published var isConnected: Bool = false
    @Published var lastSignalTime: Date? = nil

    var statusColor: String { isConnected ? "green" : "red" }

    private func resolvePort() -> UInt16 {
        let stored = UserDefaults.standard.integer(forKey: "webServerPort")
        if stored >= 1024 && stored <= 65535 { return UInt16(stored) }
        return WebServer.defaultPort
    }

    func start() {
        let port = resolvePort()
        DispatchQueue.main.async { self.currentPort = port }
        do {
            let parameters = NWParameters.tcp
            let nwPort = NWEndpoint.Port(rawValue: port)!
            listener = try NWListener(using: parameters, on: nwPort)

            listener?.stateUpdateHandler = { state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self.status = "Listening on Port \(port)"
                        self.isConnected = true
                    case .failed(let error):
                        self.status = "Failed: \(error.localizedDescription)"
                        self.isConnected = false
                    case .waiting(let error):
                         self.status = "Waiting: \(error.localizedDescription)"
                         self.isConnected = false
                    default:
                        self.isConnected = false
                    }
                }
            }

            listener?.newConnectionHandler = { connection in
                connection.start(queue: .global())
                self.handleConnection(connection)
            }

            listener?.start(queue: .global())
        } catch {
            DispatchQueue.main.async {
                self.status = "Port \(port) in use"
                self.isConnected = false
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        DispatchQueue.main.async {
            self.status = "Stopped"
            self.isConnected = false
        }
    }

    func restart() {
        stop()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) {
            self.start()
        }
    }
    
    private func handleConnection(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
            if let data = data, let message = String(data: data, encoding: .utf8) {
                DispatchQueue.main.async {
                    self.lastSignalTime = Date()
                }

                let isOptions = message.hasPrefix("OPTIONS ")
                var origin = "*"
                for line in message.split(separator: "\r\n") {
                    let s = String(line)
                    if s.lowercased().hasPrefix("origin:") {
                        origin = String(s.dropFirst("origin:".count)).trimmingCharacters(in: .whitespaces)
                        break
                    }
                }
                let corsHeaders =
                    "Access-Control-Allow-Origin: \(origin)\r\n" +
                    "Access-Control-Allow-Credentials: true\r\n" +
                    "Access-Control-Allow-Methods: GET, POST, OPTIONS\r\n" +
                    "Access-Control-Allow-Headers: Content-Type\r\n" +
                    "Access-Control-Allow-Private-Network: true\r\n" +
                    "Access-Control-Max-Age: 86400\r\n" +
                    "Vary: Origin\r\n"

                let response: String
                if isOptions {
                    response = "HTTP/1.1 204 No Content\r\n" + corsHeaders + "Content-Length: 0\r\n\r\n"
                } else {
                    if let bodyRange = message.range(of: "\r\n\r\n") {
                        let bodyString = String(message[bodyRange.upperBound...])
                        self.processJson(bodyString)
                    }
                    response = "HTTP/1.1 200 OK\r\n" + corsHeaders + "Content-Length: 2\r\n\r\nok"
                }

                connection.send(content: response.data(using: .utf8), completion: .contentProcessed({ _ in
                    connection.cancel()
                }))
            }
        }
    }

    private func processJson(_ jsonString: String) {
        if UserDefaults.standard.bool(forKey: "allowWebHaptics") == false { return }
        guard let data = jsonString.data(using: .utf8) else { return }
        do {
            if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                let pattern = (json["pattern"] as? String) ?? "single"
                HapticEngine.shared.playPattern(pattern)
            }
        } catch {}
    }
}
