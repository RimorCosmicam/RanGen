import Foundation
import os

/// How much more memory iOS will let this app take before killing it.
///
/// This is the number that decides whether a model can load at all. It is
/// not the phone's RAM: iOS gives each app a ceiling well below that, and a
/// sideloaded app only gets the raised ceiling if the signing kept the
/// increased-memory-limit entitlement. Reading it is the only way to know.
enum MemoryBudget {

    static var availableBytes: Int64 {
        #if targetEnvironment(simulator)
        // The simulator has no per-app ceiling, so it reports nothing useful.
        return Int64(ProcessInfo.processInfo.physicalMemory)
        #else
        return Int64(os_proc_available_memory())
        #endif
    }

    static func describe(_ bytes: Int64) -> String {
        String(format: "%.1f GB", Double(bytes) / 1_073_741_824)
    }

    static var availableDescription: String { describe(availableBytes) }
}
