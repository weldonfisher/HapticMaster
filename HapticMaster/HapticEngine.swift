import Foundation
import CoreGraphics

class HapticEngine {
    static let shared = HapticEngine()

    // Cmd+Ctrl+Opt+Shift+U via CGEvent (avoids System Events / Automation perms)
    private let keyCodeU: CGKeyCode = 32
    private let modifiers: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
    
    func playPattern(_ pattern: String) {
        print("Playing pattern: \(pattern)")
        
        Task {
            switch pattern {
            case "double":
                trigger(); try? await Task.sleep(nanoseconds: 150 * 1_000_000); trigger()
            case "pulse":
                trigger(); try? await Task.sleep(nanoseconds: 75 * 1_000_000); trigger(); try? await Task.sleep(nanoseconds: 75 * 1_000_000); trigger()
            case "heartbeat":
                trigger(); try? await Task.sleep(nanoseconds: 120 * 1_000_000); trigger()
            case "triple":
                // Slower, longer triple (250ms gaps)
                trigger(); try? await Task.sleep(nanoseconds: 250 * 1_000_000); trigger(); try? await Task.sleep(nanoseconds: 250 * 1_000_000); trigger()
            case "gallop":
                trigger(); try? await Task.sleep(nanoseconds: 80 * 1_000_000); trigger(); try? await Task.sleep(nanoseconds: 200 * 1_000_000); trigger()
            case "single":
                trigger()
            
            // --- NEW PATTERNS ---
            case "long": // Simulates a buzz by rapid firing
                for _ in 0..<15 {
                    trigger()
                    try? await Task.sleep(nanoseconds: 30 * 1_000_000)
                }
            case "sos": // ... --- ...
                for _ in 0..<3 { trigger(); try? await Task.sleep(nanoseconds: 100 * 1_000_000) } // S
                try? await Task.sleep(nanoseconds: 200 * 1_000_000)
                for _ in 0..<3 { trigger(); try? await Task.sleep(nanoseconds: 300 * 1_000_000) } // O
                try? await Task.sleep(nanoseconds: 200 * 1_000_000)
                for _ in 0..<3 { trigger(); try? await Task.sleep(nanoseconds: 100 * 1_000_000) } // S
            case "engine_start": // Revving up
                trigger(); try? await Task.sleep(nanoseconds: 200 * 1_000_000)
                trigger(); try? await Task.sleep(nanoseconds: 150 * 1_000_000)
                trigger(); try? await Task.sleep(nanoseconds: 100 * 1_000_000)
                trigger(); try? await Task.sleep(nanoseconds: 80 * 1_000_000)
                trigger(); try? await Task.sleep(nanoseconds: 60 * 1_000_000)
                trigger(); try? await Task.sleep(nanoseconds: 50 * 1_000_000)
                trigger()
            case "blaster": // Fast burst
                for _ in 0..<6 {
                    trigger()
                    try? await Task.sleep(nanoseconds: 40 * 1_000_000)
                }
            
            default:
                trigger()
            }
        }
    }
    
    private func trigger() {
        let src = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: src, virtualKey: keyCodeU, keyDown: true),
              let up   = CGEvent(keyboardEventSource: src, virtualKey: keyCodeU, keyDown: false) else {
            return
        }
        down.flags = modifiers
        up.flags = modifiers
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
