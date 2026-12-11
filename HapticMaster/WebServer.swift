import Foundation
import Network
import Combine

class WebServer: ObservableObject {
    static let shared = WebServer()
    private var listener: NWListener?
    private let port: NWEndpoint.Port = 3000
    
    // UI State
    @Published var status: String = "Initializing..."
    @Published var isConnected: Bool = false
    @Published var lastSignalTime: Date? = nil
    
    // Helper for UI formatting
    var statusColor: String { isConnected ? "green" : "red" }
    
    func start() {
        do {
            let parameters = NWParameters.tcp
            // Bind loopback-only. Without an explicit local endpoint the
            // listener binds the wildcard address (*:3000), which leaves the
            // haptic trigger reachable from anyone on the network.
            parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: port)
            listener = try NWListener(using: parameters)
            
            listener?.stateUpdateHandler = { state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self.status = "Listening on 127.0.0.1:\(self.port)"
                        self.isConnected = true
                        print("Server ready on port \(self.port)")
                    case .failed(let error):
                        self.status = "Failed: \(error.localizedDescription)"
                        self.isConnected = false
                        print("Server failed: \(error)")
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
            print("Failed to create listener: \(error)")
            DispatchQueue.main.async {
                self.status = "Error starting server"
                self.isConnected = false
            }
        }
    }
    
    func stop() {
        listener?.cancel()
        DispatchQueue.main.async {
            self.status = "Stopped"
            self.isConnected = false
        }
    }
    
    private func handleConnection(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
            if let data = data, let message = String(data: data, encoding: .utf8) {
                // Refuse requests coming from web pages. Any site you visit can
                // otherwise POST here with mode:"no-cors" and drive the motor.
                // Browsers always attach Origin to such requests and scripts
                // cannot forge it, so an http(s) Origin means the caller is a
                // page rather than our extension.
                guard self.isAllowedOrigin(message) else {
                    let denied = "HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n"
                    connection.send(content: denied.data(using: .utf8), completion: .contentProcessed({ _ in
                        connection.cancel()
                    }))
                    return
                }
                
                // Update Last Signal on Main Thread
                DispatchQueue.main.async {
                    self.lastSignalTime = Date()
                }
                
                if let bodyRange = message.range(of: "\r\n\r\n") {
                    let bodyString = String(message[bodyRange.upperBound...])
                    self.processJson(bodyString)
                }
                
                let response = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"
                connection.send(content: response.data(using: .utf8), completion: .contentProcessed({ _ in
                    connection.cancel()
                }))
            }
        }
    }
    
    /// Extension callers (chrome-extension://, moz-extension://) and local
    /// tools that send no Origin are allowed. Anything served over http(s) is
    /// a web page, as is the opaque "null" origin of a sandboxed frame.
    private func isAllowedOrigin(_ request: String) -> Bool {
        guard let origin = WebServer.headerValue("Origin", in: request) else {
            return true
        }
        let value = origin.lowercased()
        if value == "null" || value.hasPrefix("http://") || value.hasPrefix("https://") {
            print("Rejected request from web origin: \(origin)")
            return false
        }
        return true
    }
    
    /// Reads a single header out of the request head, ignoring the body.
    private static func headerValue(_ name: String, in request: String) -> String? {
        let head = request.components(separatedBy: "\r\n\r\n").first ?? request
        for line in head.components(separatedBy: "\r\n").dropFirst() {
            let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2,
                  parts[0].trimmingCharacters(in: .whitespaces)
                      .caseInsensitiveCompare(name) == .orderedSame else {
                continue
            }
            return parts[1].trimmingCharacters(in: .whitespaces)
        }
        return nil
    }
    
    private func processJson(_ jsonString: String) {
        if UserDefaults.standard.bool(forKey: "allowWebHaptics") == false {
            print("Web ignored (User Disabled)")
            return
        }
        
        guard let data = jsonString.data(using: .utf8) else { return }
        
        do {
            if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                if let pattern = json["pattern"] as? String {
                    HapticEngine.shared.playPattern(pattern)
                } else {
                    HapticEngine.shared.playPattern("single")
                }
            }
        } catch {
            print("JSON Error: \(error)")
        }
    }
}
