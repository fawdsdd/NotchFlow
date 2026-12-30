import Foundation

/// Serializes all `NSAppleScript` executions onto a single dedicated queue.
/// Apple's Open Scripting Architecture (OSA / `NSAppleScript`) is not thread-safe;
/// concurrent calls from different background queues can corrupt OSA state and crash.
final class AppleScriptRunner {
    static let shared = AppleScriptRunner()

    private let serialQueue = DispatchQueue(
        label: "com.fawdsdd.notchflow.applescript.serial",
        qos: .utility
    )

    private init() {}

    /// Executes AppleScript synchronously on the shared serial queue.
    /// Always call from a background queue so the main thread is never blocked.
    func run(_ source: String) -> String? {
        serialQueue.sync {
            autoreleasepool {
                var errorDict: NSDictionary?
                guard let script = NSAppleScript(source: source) else {
                    return nil
                }
                let result = script.executeAndReturnError(&errorDict)
                if errorDict != nil {
                    return nil
                }
                return result.stringValue
            }
        }
    }
}
